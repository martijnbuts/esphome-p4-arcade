#pragma once

#include "esphome/core/component.h"
#include "esphome/core/helpers.h"
#include "esphome/core/preferences.h"
#include "esphome/components/display/display.h"
#include "esphome/components/font/font.h"
#ifdef USE_ARCADE_HID
#include "esphome/components/hid/hid_input.h"
#endif
#include "esphome/components/speaker/speaker.h"
#ifdef USE_USB_AUDIO
#include "esphome/components/usb_audio/usb_audio.h"
#endif
#include "esphome/components/touchscreen/touchscreen.h"

#include "engine.h"

#include <driver/ppa.h>
#include <freertos/FreeRTOS.h>
#include <freertos/queue.h>
#include <freertos/semphr.h>
#include <freertos/task.h>
#include <lvgl.h>

#include <atomic>
#include <string>
#include <vector>

namespace esphome::arcade {

enum class State : uint8_t { STATE_IDLE, STATE_RUNNING, STATE_FINISHED };

/// Speelt Lua-spellen van een USB-stick, SD-kaart of Home Assistant op een LVGL-scherm van 1024x600.
///
/// Het spel draait in een eigen taak en rekent in 512x300 punten. Beide kernen tekenen daarna de stroken die veranderd
/// zijn op 1024x600 in intern geheugen, en de PPA brengt ze rechtstreeks naar het beeldgeheugen van het paneel (zoals
/// bij components/doom). LVGL en de hoofdlus doen niets.
/// Komt er een ander scherm voor (deurbel), dan pauzeert het spel.
class Arcade final : public Component, public Host {
 public:
  void setup() override;
  void loop() override;
  void dump_config() override;
  float get_setup_priority() const override { return setup_priority::LATE; }

  void set_font(font::Font *font) { this->font_ = font; }
  void set_display(display::Display *display) { this->display_ = display; }
  void set_touchscreen(touchscreen::Touchscreen *touchscreen) { this->touchscreen_ = touchscreen; }
  void set_speaker(speaker::Speaker *speaker) { this->speaker_ = speaker; }
#ifdef USE_USB_AUDIO
  /// USB-koptelefoon: is die er, dan gaat het geluid daarheen en blijft de gewone speaker stil
  void set_headphones(speaker::Speaker *speaker, usb_audio::USBAudioComponent *device) {
    this->headphones_ = speaker;
    this->headphones_device_ = device;
  }
#endif
  /// 0 tot 1; het gehoor is logaritmisch, daarom in het kwadraat
  void set_headphones_volume(float volume) { this->headphones_volume_ = static_cast<int32_t>(volume * volume * 256); }
  void set_language(const char *language) {
    this->english_ = language[0] == 'e';
    this->engine_.set_language(language);
  }
  void set_volume(float volume) { this->volume_ = static_cast<int32_t>(volume * 256); }
  void set_pause_timeout(uint32_t ms) { this->pause_timeout_ = ms; }
#ifdef USE_ARCADE_HID
  void add_hid(hid::HIDInput *input) { this->inputs_.push_back(input); }
#endif
  void add_directory(const char *path) { this->directories_.push_back(path); }
  void add_builtin(const char *name, const char *source) { this->builtins_.push_back({name, source}); }
  /// Spel in de firmware; een spel met dezelfde naam van de server, stick of kaart gaat voor
  void add_included(const char *name, const char *source) { this->included_.push_back({name, source}); }
  /// Adres van een map op een webserver met de spellen en index.txt, dat hun bestandsnamen noemt
  void set_url(const char *url) { this->url_ = url; }

  void open();
  void stop();
  bool is_open() const { return this->screen_ != nullptr; }
  /// Voor testen op afstand: knoppen (bits van Button) van speler 1 of 2, tot de volgende aanroep
  void press(int player, uint16_t buttons);
  void start_game(const std::string &name, int mode, int level);
  /// Toetsenbord en muis van een ander component, zoals usb_hid. key: code van de HID-pagina "Keyboard"
  void key(uint8_t key, bool pressed);
  void mouse_move(int dx, int dy) { this->on_pointer_(dx, dy, this->mouse_buttons_); }
  /// button: 1 = links
  void mouse_button(uint8_t button, bool pressed);
  /// Gamepad van een ander component, zoals usb_hid (on_gamepad). number: vanaf 1; buttons: bit 0 is knop 1 van HID;
  /// directions: 1 omhoog, 2 omlaag, 4 links, 8 rechts; x en y: -127 tot 127. vid kiest de plaats van de knoppen
  void gamepad(uint8_t number, bool connected, uint32_t buttons, uint8_t directions, int x, int y, uint16_t vid = 0);

  template<typename F> void add_on_open_callback(F &&callback) { this->open_callback_.add(std::forward<F>(callback)); }
  template<typename F> void add_on_exit_callback(F &&callback) { this->exit_callback_.add(std::forward<F>(callback)); }
  template<typename F> void add_on_close_callback(F &&callback) {
    this->close_callback_.add(std::forward<F>(callback));
  }
  template<typename F> void add_on_launch_callback(F &&callback) {
    this->launch_callback_.add(std::forward<F>(callback));
  }

  // Host, aangeroepen in de speltaak
  uint32_t micros() override;
  uint32_t random() override;
  bool should_stop() override { return this->stop_; }
  int32_t load_value(uint32_t key) override;
  void store_value(uint32_t key, int32_t value) override;
  void log(const char *text) override;
  void launch(const char *name) override;

 protected:
  static constexpr size_t PANEL_BYTES = SCREEN_WIDTH * SCREEN_HEIGHT * 2;
  static constexpr int TILES = 3;
  static constexpr size_t VALUES = 120;
  static constexpr uint32_t PREFERENCE_KEY = 0x53504B31;

  struct Value {
    uint32_t key;
    int32_t value;
  };
  struct Values {
    Value items[VALUES];
  };
#ifdef USE_ARCADE_HID
  // Een gamepad die mee mag doen, in de volgorde waarin er voor het eerst op een knop gedrukt werd
  struct Gamepad {
    hid::HIDInput *device;  // null = niet meer aangesloten
    hid::HIDInput *input;
    std::string key;
    uint16_t buttons;
  };
#endif
  static constexpr uint8_t MAX_PADS = 8;
  // Wie het eerst op een knop drukt is speler 1; order 0 = doet nog niet mee
  struct PlainPad {
    float x, y;
    uint16_t buttons;
    uint8_t order;
  };
  struct Builtin {
    const char *name;
    const char *source;
  };

  void build_screen_();
  void show_message_(const char *text);
  // Voor meldingen buiten het spel: de keuze in het menu, anders die uit de configuratie
  const char *text_(const char *dutch, const char *english);
  bool english_{true};
  void left_();
  void close_screen_();
  void set_lvgl_input_(bool enabled);
  bool start_();
  void release_();
  void set_paused_(bool paused);
  void show_panel_();
  void read_input_();
#ifdef USE_ARCADE_HID
  void on_key_(hid::HIDInput *input, uint16_t page, uint16_t usage, bool pressed);
  void check_gamepads_();
#endif
  void on_pointer_(int dx, int dy, uint8_t buttons);

  static void game_task(void *arg);
  static void audio_task(void *arg);
  static void helper_task(void *arg);
  void check_headphones_();
  void play_();
  void present_();
  void render_strips_();
  std::vector<Cartridge> load_cartridges_(std::string &note);

  font::Font *font_{nullptr};
  display::Display *display_{nullptr};
  touchscreen::Touchscreen *touchscreen_{nullptr};
  speaker::Speaker *speaker_{nullptr};
  speaker::Speaker *headphones_{nullptr};  // stereo
#ifdef USE_USB_AUDIO
  usb_audio::USBAudioComponent *headphones_device_{nullptr};
#endif
  std::atomic<bool> headphones_present_{false};
  std::atomic<int32_t> headphones_volume_{16};
#ifdef USE_ARCADE_HID
  std::vector<hid::HIDInput *> inputs_;
#endif
  std::vector<const char *> directories_;
  std::vector<Builtin> builtins_;
  std::vector<Builtin> included_;
  const char *url_{nullptr};
  int32_t volume_{256};
  uint32_t pause_timeout_{600000};

  LazyCallbackManager<void()> open_callback_;
  LazyCallbackManager<void()> exit_callback_;
  LazyCallbackManager<void()> close_callback_;
  LazyCallbackManager<void(const std::string &)> launch_callback_;

  lv_obj_t *screen_{nullptr};
  lv_obj_t *canvas_{nullptr};
  lv_obj_t *message_{nullptr};
  lv_draw_buf_t draw_buf_{};
  bool leaving_{false};
  bool visible_{false};  // onder panel_lock_: de overgang is klaar, het paneel is van ons
  bool restart_{false};

  Engine engine_{this};
  uint16_t *tiles_[TILES]{};
  void *spare_{nullptr};  // houdt het gat voor de volgende keer ruim genoeg
  QueueHandle_t free_tiles_{nullptr};
  uint32_t hashes_[STRIPS][CELLS]{};  // van de vakken die op het paneel staan; 0 = onbekend
  // Vakken naast elkaar in een strook, die in een keer getekend worden
  struct Job {
    uint8_t strip, from, to;
  };
  Job jobs_[STRIPS * CELLS / 2]{};
  int job_count_{0};
  std::atomic<int> next_job_{0};
  TaskHandle_t helper_{nullptr};
  SemaphoreHandle_t helper_done_{nullptr};
  std::atomic<bool> helper_stop_{false};
  uint16_t *panel_{nullptr};       // beeldgeheugen van het paneel, 1024x600
  ppa_client_handle_t ppa_[2]{};  // voor elke kern een
  SemaphoreHandle_t panel_lock_{nullptr};  // wie hem heeft mag naar het paneel schrijven
  std::atomic<bool> drawn_{false};  // er staat een eerste beeld klaar

  std::atomic<State> state_{State::STATE_IDLE};
  std::atomic<bool> stop_{false};
  std::atomic<bool> paused_{false};
  std::atomic<bool> audio_run_{false};
  SemaphoreHandle_t audio_done_{nullptr};
  uint32_t paused_since_{0};
  uint32_t random_{1};

  portMUX_TYPE lock_ = portMUX_INITIALIZER_UNLOCKED;
  Input shared_input_{};
  std::atomic<int> players_{1};
  PlainPad plain_pads_[MAX_PADS]{};
#ifdef USE_ARCADE_HID
  std::vector<Gamepad> gamepads_;
#endif
  uint32_t keys_[8]{};
  uint16_t remote_[PLAYERS]{};
  uint32_t remote_until_{0};
  bool touch_mode_{false};
  float cursor_x_{WIDTH / 2.0f};
  float cursor_y_{HEIGHT / 2.0f};
  uint8_t mouse_buttons_{0};
  uint32_t cursor_until_{0};
  std::string request_;  // start_game, onder lock_
  int request_mode_{1};
  int request_level_{1};
  std::atomic<bool> requested_{false};
  std::string launch_;  // geschreven voordat de taak klaar is

  Values values_{};
  std::atomic<bool> values_changed_{false};
  uint32_t values_saved_{0};
  ESPPreferenceObject preference_;

  // Metingen voor de log
  uint32_t stats_since_{0};
  std::atomic<uint32_t> frames_{0};
  std::atomic<uint32_t> steps_{0};
  std::atomic<uint32_t> engine_us_{0};
  std::atomic<uint32_t> engine_worst_{0};
  std::atomic<uint32_t> wait_us_{0};
  std::atomic<uint32_t> render_us_{0};
  std::atomic<uint32_t> drawn_cells_{0};
};

}  // namespace esphome::arcade
