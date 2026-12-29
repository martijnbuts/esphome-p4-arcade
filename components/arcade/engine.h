#pragma once

// De spelmotor: speelt spellen die in Lua geschreven zijn. Een spel rekent in 512x300 punten; canvas.h tekent dat op
// 1024x600. Zonder ESPHome, zodat hij ook op
// een computer draait en alle spellen daar te testen zijn. Alles hier draait in één taak, behalve audio().

#include "canvas.h"

#include <atomic>
#include <cstddef>
#include <cstdint>
#include <string>
#include <vector>

struct lua_State;

namespace esphome::arcade {

static constexpr int SAMPLE_RATE = 22050;
static constexpr int PLAYERS = 2;
static constexpr int UPDATES_PER_SECOND = 60;

// Knoppen van een speler, zelfde volgorde als de namen in Lua (LEFT, RIGHT, ...)
enum Button : uint16_t {
  BUTTON_LEFT = 1 << 0,
  BUTTON_RIGHT = 1 << 1,
  BUTTON_UP = 1 << 2,
  BUTTON_DOWN = 1 << 3,
  BUTTON_A = 1 << 4,
  BUTTON_B = 1 << 5,
  BUTTON_X = 1 << 6,
  BUTTON_Y = 1 << 7,
  BUTTON_L = 1 << 8,
  BUTTON_R = 1 << 9,
  BUTTON_START = 1 << 10,
  BUTTON_SELECT = 1 << 11,
};

struct Pad {
  uint16_t buttons;
  float x;  // stick, -1..1
  float y;
};

struct Input {
  Pad pads[PLAYERS];
  bool connected[PLAYERS];  // er is een gamepad voor deze speler
  bool touch_down;
  bool touch_mode;  // laatst bediend met aanraken: teken de knoppen op het scherm
  bool cursor;      // teken een muisaanwijzer
  int16_t touch_x;
  int16_t touch_y;
};

struct Cartridge {
  std::string name;  // bestandsnaam zonder .lua, ook de sleutel van de records
  std::string source;
};

class Host {
 public:
  virtual uint32_t micros() = 0;
  virtual uint32_t random() = 0;
  virtual bool should_stop() = 0;
  virtual int32_t load_value(uint32_t key) = 0;
  virtual void store_value(uint32_t key, int32_t value) = 0;
  virtual void log(const char *text) = 0;
  /// Een spel dat geen Lua is, zoals Doom: de motor stopt daarna
  virtual void launch(const char *name) = 0;
};

/// Onder welk getal een waarde van Lua bewaard wordt
inline uint32_t value_key(const char *name) {
  uint32_t hash = 2166136261u;
  for (; *name != '\0'; name++)
    hash = (hash ^ static_cast<uint8_t>(*name)) * 16777619u;
  return hash == 0 ? 1 : hash;
}

class Engine {
 public:
  explicit Engine(Host *host) : host_(host) {}
  ~Engine() { this->end(); }

  /// "nl" of "en"; geldt tot de speler in het menu een taal kiest
  void set_language(const char *language) { this->language_ = language; }
  /// note: melding voor onder in het menu, bijvoorbeeld als de server er niet is
  bool begin(std::vector<Cartridge> &&cartridges, const std::string &note = "");
  void end();
  /// Het laatste beeld, om uit te rekenen; geldig tot de volgende frame()
  const Canvas &canvas() const { return this->canvas_; }
  /// Vanaf een andere kern: loopt een spel vast, laat het dan stoppen
  void check_time();
  /// Rekent updates stappen van 1/60 s door en tekent daarna. Geeft false als de speler wil stoppen.
  bool frame(const Input &input, int updates);
  /// Meteen een spel starten (voor testen)
  void start(const char *name, int mode, int level);
  void set_paused(bool paused);
  size_t memory_used() const { return this->memory_; }
  int players() const { return this->players_; }

  /// Geluid, 1 kanaal; mag in een andere taak
  void audio(int16_t *out, size_t count);

  static constexpr int TOUCH_STICK_X = 62;
  static constexpr int TOUCH_STICK_Y = 236;
  struct TouchButton {
    int16_t x, y, radius;
    uint16_t button;
    const char *label;
  };
  static const TouchButton TOUCH_BUTTONS[5];

  struct Bindings;

 protected:
  friend struct Bindings;
  static constexpr size_t MEMORY_LIMIT = 6 * 1024 * 1024;
  static constexpr int PARTICLES = 320;
  static constexpr int VOICES = 8;
  static constexpr int SOUND_QUEUE = 32;

  struct Particle {
    float x, y, vx, vy, gravity;
    int16_t life, full;
    uint16_t color;
    uint8_t size;
  };
  struct Sound {
    float phase, step, slide;
    float volume, fade;
    uint32_t left;
    uint32_t noise;
    uint8_t wave;
  };

  bool call_(const char *function, int arguments, int results);
  void draw_touch_pad_();
  void step_particles_();

  Host *host_;
  lua_State *lua_{nullptr};
  Canvas canvas_;
  size_t kept_bytes_{0};
  std::vector<Cartridge> cartridges_;
  std::string note_;
  const char *language_{"en"};
  size_t memory_{0};
  size_t internal_memory_{0};
  uint32_t call_start_{0};
  std::atomic<bool> calling_{false};
  std::atomic<bool> hooked_{false};
  Input input_{};
  uint16_t previous_[PLAYERS]{};
  uint16_t held_[PLAYERS][12]{};
  bool previous_touch_{false};
  bool touch_pad_{true};
  bool quit_{false};
  int players_{1};
  uint32_t ticks_{0};
  std::vector<Particle> particles_;

  Sound voices_[VOICES]{};
  Sound queue_[SOUND_QUEUE]{};
  std::atomic<uint32_t> queue_head_{0};
  std::atomic<uint32_t> queue_tail_{0};
  std::atomic<bool> silence_{false};
};

}  // namespace esphome::arcade
