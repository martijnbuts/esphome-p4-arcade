#include "arcade.h"

#include "web.h"

#include "esphome/components/mipi_dsi/mipi_dsi.h"
#include "esphome/core/application.h"
#include "esphome/core/hal.h"
#include "esphome/core/log.h"

#include <esp_heap_caps.h>
#include <esp_random.h>
#include <esp_timer.h>

#include <algorithm>
#include <cinttypes>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <dirent.h>
#include <sys/stat.h>

namespace esphome::arcade {

static const char *const TAG = "arcade";

static constexpr uint32_t GAME_STACK = 32768;
static constexpr uint32_t LAUNCH_ID = 0;
static constexpr uint32_t AUDIO_STACK = 6144;
static constexpr int GAME_CORE = 0;
static constexpr int AUDIO_CORE = 1;  // daar draait alleen de hoofdlus
static constexpr int GAME_PRIORITY = 3;
static constexpr int AUDIO_PRIORITY = 4;
static constexpr uint32_t HELPER_STACK = 4096;
static constexpr int HELPER_CORE = 1;
static constexpr int HELPER_PRIORITY = 1;  // deelt de kern met de hoofdlus en het geluid
static constexpr size_t TILE_BYTES = SCREEN_WIDTH * STRIP_ROWS * 2;
static constexpr size_t SPARE_BYTES = 16384;
static constexpr size_t AUDIO_FRAMES = SAMPLE_RATE / 50;
static constexpr size_t MAX_GAME_SIZE = 256 * 1024;
static constexpr size_t MAX_GAMES = 100;
static constexpr uint32_t STATS_MS = 10000;
static constexpr uint32_t SAVE_MS = 5000;
static constexpr int STEP_US = 1000000 / UPDATES_PER_SECOND;
static constexpr int MAX_STEPS = 4;

static constexpr uint16_t PAGE_DESKTOP = 0x01;
static constexpr uint16_t PAGE_KEYBOARD = 0x07;
static constexpr uint16_t PAGE_BUTTON = 0x09;
static constexpr uint16_t DPAD_FIRST = 0x90;
static constexpr uint8_t KIND_GAMEPAD = 1 << 2;

// Knopnummers van de gamepads, vanaf 1. 9 en 10 zijn Select en Start van gewone USB-gamepads.
static constexpr uint16_t PAD_BUTTONS[] = {BUTTON_A,     BUTTON_B,      BUTTON_X,     BUTTON_Y,      BUTTON_L,
                                           BUTTON_R,     BUTTON_SELECT, BUTTON_START, BUTTON_SELECT, BUTTON_START,
                                           BUTTON_START, BUTTON_L,      BUTTON_R};

// Gewone HID-gamepads. Goedkope PlayStation-modellen nummeren met de klok mee vanaf boven, andere vanaf links tegen de
// klok in. A is altijd de onderste knop.
static constexpr uint16_t CLOCKWISE_BUTTONS[] = {BUTTON_Y, BUTTON_B, BUTTON_A, BUTTON_X};
static constexpr uint16_t COUNTERCLOCKWISE_BUTTONS[] = {BUTTON_X, BUTTON_A, BUTTON_B, BUTTON_Y};
// Vanaf knop 5: L1, R1, L2, R2, Select, Start
static constexpr uint16_t OTHER_BUTTONS[] = {BUTTON_L, BUTTON_R, BUTTON_L, BUTTON_R, BUTTON_SELECT, BUTTON_START};
static constexpr float STICK_NOISE = 0.12f;

struct KeyMap {
  uint8_t usage;
  uint16_t button;
};
// Linkerhelft van het toetsenbord: WASD
static constexpr KeyMap LEFT_KEYS[] = {
    {0x1A, BUTTON_UP}, {0x16, BUTTON_DOWN}, {0x04, BUTTON_LEFT}, {0x07, BUTTON_RIGHT}, {0x2C, BUTTON_A},
    {0xE1, BUTTON_B},  {0x14, BUTTON_X},    {0x08, BUTTON_Y},    {0x1D, BUTTON_L},     {0x1B, BUTTON_R}};
// Rechterhelft: pijltjes
static constexpr KeyMap RIGHT_KEYS[] = {
    {0x52, BUTTON_UP}, {0x51, BUTTON_DOWN}, {0x50, BUTTON_LEFT}, {0x4F, BUTTON_RIGHT}, {0x28, BUTTON_A},
    {0xE5, BUTTON_B},  {0xE4, BUTTON_X},    {0x38, BUTTON_Y},    {0x36, BUTTON_L},     {0x37, BUTTON_R}};
static constexpr KeyMap SHARED_KEYS[] = {{0x29, BUTTON_SELECT}, {0x2A, BUTTON_SELECT}, {0x13, BUTTON_START}};

static constexpr uint32_t COLOR_TEXT = 0xE8ECF1;

static QueueHandle_t free_tiles;  // NOLINT(cppcoreguidelines-avoid-non-const-global-variables)

// mipi_dsi heeft geen functie voor het beeldgeheugen van het paneel. Een expliciete instantiatie mag volgens C++ wel
// bij een afgeschermd lid; zo hoeft er geen kopie van het component mee.
struct PanelHandle {
  using type = esp_lcd_panel_handle_t mipi_dsi::MipiDsi::*;
  friend type member_of(PanelHandle);
};
template<typename Tag, typename Tag::type MEMBER> struct Reveal {
  friend typename Tag::type member_of(Tag) { return MEMBER; }
};
template struct Reveal<PanelHandle, &mipi_dsi::MipiDsi::handle_>;

void Arcade::setup() {
#ifdef USE_ARCADE_HID
  for (auto *input : this->inputs_) {
    input->add_on_key_event_callback(
        [this, input](uint16_t page, uint16_t usage, bool pressed) { this->on_key_(input, page, usage, pressed); });
    input->add_on_pointer_callback([this](int16_t dx, int16_t dy, int16_t wheel, int16_t pan, uint8_t buttons) {
      this->on_pointer_(dx, dy, buttons);
    });
    input->add_on_devices_callback([this]() { this->check_gamepads_(); });
  }
#endif
  if (this->speaker_ != nullptr)
    this->speaker_->set_audio_stream_info(audio::AudioStreamInfo(16, 1, SAMPLE_RATE));
  if (this->headphones_ != nullptr)
    this->headphones_->set_audio_stream_info(audio::AudioStreamInfo(16, 2, SAMPLE_RATE));
  this->preference_ = global_preferences->make_preference<Values>(PREFERENCE_KEY);
  if (!this->preference_.load(&this->values_))
    this->values_ = {};
  this->random_ = esp_random() | 1;
  // Blijvend, dus nu al: tijdens het spelen gemaakt zouden ze het interne geheugen versnipperen
  this->panel_lock_ = xSemaphoreCreateMutex();
  this->free_tiles_ = xQueueCreate(TILES, sizeof(uint8_t));
  this->helper_done_ = xSemaphoreCreateBinary();
  if (this->speaker_ != nullptr)
    this->audio_done_ = xSemaphoreCreateBinary();
  this->disable_loop();
}

void Arcade::dump_config() {
  ESP_LOGCONFIG(TAG, "Spelkast:\n  Home Assistant: %s", this->url_ != nullptr ? this->url_ : "nee");
  for (const char *path : this->directories_)
    ESP_LOGCONFIG(TAG, "  Map: %s", path);
}

// ── Scherm ──────────────────────────────────────────────────────────────────

void Arcade::open() {
  if (this->screen_ != nullptr)
    return;
  this->open_callback_.call();
  this->build_screen_();
  lv_screen_load_anim(this->screen_, LV_SCREEN_LOAD_ANIM_MOVE_LEFT, 250, 0, false);
  this->enable_loop();
  if (this->state_ == State::STATE_IDLE) {
    this->release_();
    this->start_();
  } else if (this->stop_ || this->state_ == State::STATE_FINISHED) {
    this->restart_ = true;
  } else {
    this->set_paused_(false);
  }
}

void Arcade::stop() {
  this->stop_ = true;
  if (this->state_ == State::STATE_IDLE && this->screen_ != nullptr && !this->leaving_)
    this->exit_callback_.call();
}

void Arcade::build_screen_() {
  this->leaving_ = this->visible_ = this->restart_ = false;
  this->screen_ = lv_obj_create(nullptr);
  lv_obj_remove_style_all(this->screen_);
  lv_obj_set_scrollable(this->screen_, false);
  lv_obj_set_style_bg_color(this->screen_, lv_color_black(), 0);
  lv_obj_set_style_bg_opa(this->screen_, LV_OPA_COVER, 0);
  this->canvas_ = lv_canvas_create(this->screen_);
  lv_obj_set_hidden(this->canvas_, true);
  this->message_ = lv_label_create(this->screen_);
  lv_obj_set_style_text_font(this->message_, this->font_->get_lv_font(), 0);
  lv_obj_set_style_text_color(this->message_, lv_color_hex(COLOR_TEXT), 0);
  lv_obj_set_style_text_align(this->message_, LV_TEXT_ALIGN_CENTER, 0);
  this->show_message_(this->text_("Spellen laden...", "Loading games..."));
  // Alleen als er geen spel loopt: de motor leest het aanraakscherm zelf
  lv_obj_add_event_cb(
      this->screen_,
      [](lv_event_t *e) {
        auto *self = static_cast<Arcade *>(lv_event_get_user_data(e));
        if (self->state_ == State::STATE_IDLE && !self->leaving_)
          self->exit_callback_.call();
      },
      LV_EVENT_CLICKED, this);
  lv_obj_add_event_cb(
      this->screen_, [](lv_event_t *e) { static_cast<Arcade *>(lv_event_get_user_data(e))->show_panel_(); },
      LV_EVENT_SCREEN_LOADED, this);
  lv_obj_add_event_cb(
      this->screen_, [](lv_event_t *e) { static_cast<Arcade *>(lv_event_get_user_data(e))->left_(); },
      LV_EVENT_SCREEN_UNLOAD_START, this);
  lv_obj_add_event_cb(
      this->screen_, [](lv_event_t *e) { static_cast<Arcade *>(lv_event_get_user_data(e))->close_screen_(); },
      LV_EVENT_SCREEN_UNLOADED, this);
  this->set_lvgl_input_(false);
}

const char *Arcade::text_(const char *dutch, const char *english) {
  const int32_t chosen = this->load_value(value_key("taal"));  // zie LANGUAGES in kernel.lua
  return (chosen == 0 ? this->english_ : chosen == 2) ? english : dutch;
}

void Arcade::show_message_(const char *text) {
  if (this->message_ == nullptr)
    return;
  lv_label_set_text(this->message_, text);
  lv_obj_set_hidden(this->message_, text[0] == '\0');
  lv_obj_center(this->message_);
}

void Arcade::left_() {
  this->leaving_ = true;
  // Hierna komen er geen nieuwe opdrachten voor de PPA meer bij; over het laatste beeld tekent LVGL heen
  if (this->panel_lock_ != nullptr)
    xSemaphoreTake(this->panel_lock_, portMAX_DELAY);
  this->visible_ = false;
  if (this->panel_lock_ != nullptr)
    xSemaphoreGive(this->panel_lock_);
  this->set_lvgl_input_(true);
  this->set_paused_(true);
  this->close_callback_.call();
}

void Arcade::close_screen_() {
  if (this->screen_ == nullptr)
    return;
  lv_obj_delete_async(this->screen_);
  this->screen_ = this->canvas_ = this->message_ = nullptr;
  this->restart_ = false;
}

// Muiscursor en toetsenbordfocus van LVGL uit zolang het spel ze gebruikt
void Arcade::set_lvgl_input_(bool enabled) {
  for (lv_indev_t *indev = lv_indev_get_next(nullptr); indev != nullptr; indev = lv_indev_get_next(indev)) {
    lv_obj_t *cursor = lv_indev_get_cursor(indev);
    if (cursor == nullptr && lv_indev_get_type(indev) != LV_INDEV_TYPE_KEYPAD)
      continue;
    lv_indev_enable(indev, enabled);
    if (cursor != nullptr)
      lv_obj_set_style_opa(cursor, enabled ? LV_OPA_COVER : LV_OPA_TRANSP, 0);
  }
}

bool Arcade::start_() {
  if (this->panel_ == nullptr) {
    void *panel = nullptr;
    auto *display = static_cast<mipi_dsi::MipiDsi *>(this->display_);
    if (display->get_width_internal() != SCREEN_WIDTH || display->get_height_internal() != SCREEN_HEIGHT ||
        esp_lcd_dpi_panel_get_frame_buffer(display->*member_of(PanelHandle{}), 1, &panel) != ESP_OK) {
      ESP_LOGE(TAG, "Het paneel is niet 1024x600 of heeft geen beeldgeheugen");
      this->show_message_(this->text_("Dit scherm wordt niet ondersteund", "This screen is not supported"));
      return false;
    }
    this->panel_ = static_cast<uint16_t *>(panel);
  }
  // De stapel van de speltaak is het grootste blok en kan niet zonder: eerst daar plaats voor houden. Een strook die
  // niet meer past komt in PSRAM.
  const size_t largest = heap_caps_get_largest_free_block(MALLOC_CAP_INTERNAL | MALLOC_CAP_DMA);
  void *stack_space = heap_caps_malloc(GAME_STACK + 512, MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT);
  int slow = 0;
  bool ok = this->panel_lock_ != nullptr && this->free_tiles_ != nullptr;
  for (auto &tile : this->tiles_) {
    tile = static_cast<uint16_t *>(
        heap_caps_aligned_alloc(128, TILE_BYTES, MALLOC_CAP_INTERNAL | MALLOC_CAP_DMA | MALLOC_CAP_8BIT));
    if (tile == nullptr) {
      slow++;
      tile = static_cast<uint16_t *>(heap_caps_aligned_alloc(128, TILE_BYTES, MALLOC_CAP_SPIRAM | MALLOC_CAP_8BIT));
    }
    ok &= tile != nullptr;
  }
  // Tijdens het eerste spel maakt onder andere de geluidsuitvoer buffers die blijven staan. Die komen achter dit
  // blok; zo is de volgende keer het gat ruim genoeg, ook als er intussen iets kleins in terechtkwam.
  this->spare_ = heap_caps_malloc(SPARE_BYTES, MALLOC_CAP_INTERNAL | MALLOC_CAP_DMA | MALLOC_CAP_8BIT);
  if (slow > 0) {
    ESP_LOGW(TAG, "Te weinig intern geheugen (grootste blok %u): %d van %d stroken in PSRAM, dat is veel langzamer",
             (unsigned) largest, slow, TILES);
  } else {
    ESP_LOGI(TAG, "Stroken in intern geheugen; grootste blok was %u, reserve %s", (unsigned) largest,
             this->spare_ != nullptr ? "ja" : "nee");
  }
  ppa_client_config_t config = {};
  config.oper_type = PPA_OPERATION_SRM;
  config.max_pending_trans_num = TILES;
  ppa_event_callbacks_t callbacks = {};
  callbacks.on_trans_done = [](ppa_client_handle_t, ppa_event_data_t *, void *context) {
    BaseType_t woken = pdFALSE;
    const uint8_t index = reinterpret_cast<uintptr_t>(context);
    xQueueSendFromISR(free_tiles, &index, &woken);
    return woken == pdTRUE;
  };
  free_tiles = this->free_tiles_;
  // Elke kern een eigen client
  for (auto &client : this->ppa_) {
    ok = ok && ppa_register_client(&config, &client) == ESP_OK &&
         ppa_client_register_event_callbacks(client, &callbacks) == ESP_OK;
  }
  heap_caps_free(stack_space);
  if (!ok) {
    ESP_LOGE(TAG, "Te weinig geheugen voor het beeld (grootste blok intern %u, voor DMA %u)",
             (unsigned) heap_caps_get_largest_free_block(MALLOC_CAP_INTERNAL),
             (unsigned) heap_caps_get_largest_free_block(MALLOC_CAP_DMA | MALLOC_CAP_INTERNAL));
    this->show_message_(this->text_("Te weinig geheugen", "Not enough memory"));
    this->release_();
    return false;
  }
  xQueueReset(this->free_tiles_);
  for (uint8_t i = 0; i < TILES; i++)
    xQueueSend(this->free_tiles_, &i, 0);
  memset(this->hashes_, 0, sizeof(this->hashes_));
  this->stop_ = false;
  this->paused_ = false;
  this->drawn_ = false;
  this->players_ = 1;
  this->launch_.clear();
  this->shared_input_ = {};
  memset(this->keys_, 0, sizeof(this->keys_));
  memset(this->remote_, 0, sizeof(this->remote_));
  this->remote_until_ = this->cursor_until_ = 0;
  this->mouse_buttons_ = 0;
  this->touch_mode_ = false;
  this->stats_since_ = millis();
  this->frames_ = this->steps_ = this->engine_us_ = this->engine_worst_ = this->wait_us_ = this->render_us_ =
      this->drawn_cells_ = 0;
  this->state_ = State::STATE_RUNNING;
  if (xTaskCreatePinnedToCore(Arcade::game_task, "arcade", GAME_STACK, this, GAME_PRIORITY, nullptr, GAME_CORE) !=
      pdPASS) {
    ESP_LOGE(TAG, "Te weinig geheugen voor de speltaak (grootste blok intern %u)",
             (unsigned) heap_caps_get_largest_free_block(MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT));
    this->show_message_(this->text_("Te weinig geheugen", "Not enough memory"));
    this->state_ = State::STATE_IDLE;
    this->release_();
    return false;
  }
  return true;
}

void Arcade::release_() {
  for (auto &client : this->ppa_) {
    if (client != nullptr)
      ppa_unregister_client(client);
    client = nullptr;
  }
  for (auto &tile : this->tiles_) {
    heap_caps_free(tile);
    tile = nullptr;
  }
  heap_caps_free(this->spare_);
  this->spare_ = nullptr;
}

void Arcade::set_paused_(bool paused) {
  if (this->paused_ == paused)
    return;
  if (paused)
    this->paused_since_ = millis();
  this->paused_ = paused;
}

// De overgang is klaar en er is een beeld: vanaf nu tekent de PPA op het paneel. Het canvas wijst naar het
// beeldgeheugen zelf: tekent LVGL toch iets opnieuw, of voor een schermafdruk, dan staat daar het spel.
void Arcade::show_panel_() {
  if (this->leaving_ || this->canvas_ == nullptr || this->panel_ == nullptr || this->visible_ || !this->drawn_ ||
      lv_screen_active() != this->screen_ || lv_display_get_screen_loading(nullptr) != nullptr)
    return;
  lv_draw_buf_init(&this->draw_buf_, SCREEN_WIDTH, SCREEN_HEIGHT, LV_COLOR_FORMAT_RGB565, SCREEN_WIDTH * 2,
                   this->panel_, PANEL_BYTES);
  lv_canvas_set_draw_buf(this->canvas_, &this->draw_buf_);
  lv_obj_set_hidden(this->canvas_, false);
  this->show_message_("");
  // Wat LVGL nog had staan gaat nu weg, daarna blijft het van het paneel af
  lv_refr_now(nullptr);
  xSemaphoreTake(this->panel_lock_, portMAX_DELAY);
  memset(this->hashes_, 0, sizeof(this->hashes_));
  this->visible_ = true;
  xSemaphoreGive(this->panel_lock_);
}

// Alleen de hoofdlus weet zeker of het apparaat er nog is
void Arcade::check_headphones_() {
#ifdef USE_USB_AUDIO
  if (this->headphones_device_ == nullptr)
    return;
  const bool present = this->headphones_device_->is_speaker_available();
  if (this->headphones_present_.exchange(present) != present)
    ESP_LOGI(TAG, "Geluid naar %s", present ? "de koptelefoon" : "het scherm");
#endif
}

void Arcade::loop() {
  this->check_headphones_();
  if (this->state_ == State::STATE_RUNNING)
    this->engine_.check_time();
  const State state = this->state_;
  if (this->leaving_ && this->screen_ != nullptr && lv_obj_get_display(this->screen_) != nullptr &&
      lv_screen_active() != this->screen_ &&
      lv_display_get_screen_prev(lv_obj_get_display(this->screen_)) != this->screen_)
    this->close_screen_();
  if (this->drawn_ && !this->visible_ && !this->restart_)
    this->show_panel_();

  const uint32_t now = millis();
  if (this->values_changed_ && now - this->values_saved_ > SAVE_MS) {
    this->values_changed_ = false;
    this->values_saved_ = now;
    portENTER_CRITICAL(&this->lock_);
    Values copy = this->values_;
    portEXIT_CRITICAL(&this->lock_);
    this->preference_.save(&copy);
  }
  if (state == State::STATE_RUNNING) {
    if (this->paused_) {
      if (now - this->paused_since_ > this->pause_timeout_)
        this->stop_ = true;
    } else if (this->screen_ != nullptr) {
      this->read_input_();
      lv_display_trigger_activity(lv_display_get_default());
    }
    if (now - this->stats_since_ >= STATS_MS) {
      const uint32_t frames = this->frames_.exchange(0);
      if (frames > 0) {
        const float seconds = (now - this->stats_since_) / 1000.0f;
        ESP_LOGI(TAG,
                 "%.1f beelden/s, %.1f stappen/s; per beeld: spel %.1f ms (hoogstens %.1f), tekenen %.1f ms waarvan "
                 "wachten op het paneel %.1f ms, %.0f van %d vakken; Lua %u KB, plaatjes %u KB",
                 frames / seconds, this->steps_.exchange(0) / seconds, this->engine_us_.exchange(0) / 1000.0f / frames,
                 this->engine_worst_.exchange(0) / 1000.0f, this->render_us_.exchange(0) / 1000.0f / frames,
                 this->wait_us_.exchange(0) / 1000.0f / frames,
                 static_cast<float>(this->drawn_cells_.exchange(0)) / frames, STRIPS * CELLS,
                 (unsigned) (this->engine_.memory_used() / 1024),
                 (unsigned) (this->engine_.canvas().image_bytes() / 1024));
      }
      this->stats_since_ = now;
    }
    return;
  }
  if (state == State::STATE_FINISHED) {
    this->state_ = State::STATE_IDLE;
    this->drawn_ = false;
    if (this->restart_ && this->canvas_ != nullptr)
      lv_obj_set_hidden(this->canvas_, true);
    if (this->restart_) {
      this->restart_ = false;
      this->release_();
      // De stapel van de vorige speltaak komt pas vrij als de ruimtaak van die kern aan de beurt is geweest
      this->set_timeout(LAUNCH_ID, 100, [this]() {
        if (this->state_ == State::STATE_IDLE && this->screen_ != nullptr && !this->leaving_)
          this->start_();
      });
    } else if (this->screen_ != nullptr && !this->leaving_) {
      if (this->launch_.empty()) {
        this->exit_callback_.call();
      } else {
        // Het andere spel heeft hetzelfde nodig: eerst alles teruggeven. De stapel van de speltaak komt pas vrij als
        // de ruimtaak van die kern aan de beurt is geweest
        this->release_();
        this->set_timeout(LAUNCH_ID, 100, [this]() {
          if (this->state_ == State::STATE_IDLE && this->screen_ != nullptr && !this->leaving_)
            this->launch_callback_.call(this->launch_);
        });
      }
    }
    return;
  }
  if (this->screen_ == nullptr && !this->values_changed_) {
    this->release_();
    ESP_LOGI(TAG, "Opgeruimd; vrij: intern %u (grootste blok %u), PSRAM %u",
             (unsigned) heap_caps_get_free_size(MALLOC_CAP_INTERNAL),
             (unsigned) heap_caps_get_largest_free_block(MALLOC_CAP_INTERNAL),
             (unsigned) heap_caps_get_free_size(MALLOC_CAP_SPIRAM));
    this->disable_loop();
  }
}

// ── Invoer ──────────────────────────────────────────────────────────────────

void Arcade::key(uint8_t key, bool pressed) {
  if (pressed) {
    this->keys_[key / 32] |= 1u << (key % 32);
    this->touch_mode_ = false;
  } else {
    this->keys_[key / 32] &= ~(1u << (key % 32));
  }
}

void Arcade::mouse_button(uint8_t button, bool pressed) {
  if (button < 1 || button > 8)
    return;
  const uint8_t bit = 1u << (button - 1);
  // Loslaten telt altijd, ook als het spel intussen dicht is
  if (!pressed) {
    this->mouse_buttons_ &= ~bit;
  } else {
    this->on_pointer_(0, 0, this->mouse_buttons_ | bit);
  }
}

static bool is_clockwise(uint16_t vid) { return vid == 0x0079 || vid == 0x0810 || vid == 0x0E8F; }

void Arcade::gamepad(uint8_t number, bool connected, uint32_t buttons, uint8_t directions, int x, int y,
                     uint16_t vid) {
  if (number < 1 || number > MAX_PADS)
    return;
  PlainPad &pad = this->plain_pads_[number - 1];
  if (!connected) {
    // De speler erachter schuift op
    for (auto &other : this->plain_pads_) {
      if (pad.order != 0 && other.order > pad.order)
        other.order--;
    }
    pad = {};
    return;
  }
  uint16_t mapped = 0;
  const auto &face = is_clockwise(vid) ? CLOCKWISE_BUTTONS : COUNTERCLOCKWISE_BUTTONS;
  for (size_t i = 0; i < std::size(face); i++) {
    if ((buttons >> i & 1) != 0)
      mapped |= face[i];
  }
  for (size_t i = 0; i < std::size(OTHER_BUTTONS); i++) {
    if ((buttons >> (i + std::size(face)) & 1) != 0)
      mapped |= OTHER_BUTTONS[i];
  }
  static constexpr uint16_t DIRECTIONS[] = {BUTTON_UP, BUTTON_DOWN, BUTTON_LEFT, BUTTON_RIGHT};
  for (size_t i = 0; i < std::size(DIRECTIONS); i++) {
    if ((directions >> i & 1) != 0)
      mapped |= DIRECTIONS[i];
  }
  const auto axis = [](int value) {
    const float part = std::clamp(value / 127.0f, -1.0f, 1.0f);
    return fabsf(part) < STICK_NOISE ? 0.0f : part;
  };
  pad.x = axis(x);
  pad.y = axis(y);
  pad.buttons = mapped;
  if (mapped != 0 && pad.order == 0) {
    uint8_t last = 0;
    for (const auto &other : this->plain_pads_)
      last = std::max(last, other.order);
    pad.order = last + 1;
    ESP_LOGI(TAG, "Gamepad %u is speler %u", number, pad.order);
  }
  if (mapped != 0)
    this->touch_mode_ = false;
}

#ifdef USE_ARCADE_HID
void Arcade::on_key_(hid::HIDInput *input, uint16_t page, uint16_t usage, bool pressed) {
  if (page == PAGE_KEYBOARD && usage <= 0xFF) {
    this->key(usage, pressed);
    return;
  }
  uint16_t button = 0;
  if (page == PAGE_BUTTON && usage >= 1 && usage <= std::size(PAD_BUTTONS)) {
    button = PAD_BUTTONS[usage - 1];
  } else if (page == PAGE_DESKTOP && usage >= DPAD_FIRST && usage < DPAD_FIRST + 4) {
    static constexpr uint16_t DIRECTIONS[] = {BUTTON_UP, BUTTON_DOWN, BUTTON_RIGHT, BUTTON_LEFT};
    button = DIRECTIONS[usage - DPAD_FIRST];
  }
  if (button == 0)
    return;
  // De bron is het apparaat zelf; zo zijn ook twee dezelfde gamepads uit elkaar te houden
  auto *device = reinterpret_cast<hid::HIDInput *>(static_cast<uintptr_t>(input->key_source()));
  if (device == nullptr)
    return;
  Gamepad *pad = nullptr;
  for (auto &known : this->gamepads_) {
    if (known.device == device)
      pad = &known;
  }
  if (pad == nullptr) {
    // Een muis meldt zijn knoppen ook zo
    if (!pressed || (device->get_device_kinds() & KIND_GAMEPAD) == 0)
      return;
    // De plaats van een gamepad die weg is gaat eerst
    for (auto &known : this->gamepads_) {
      if (known.device == nullptr && pad == nullptr)
        pad = &known;
    }
    if (pad == nullptr) {
      this->gamepads_.emplace_back();
      pad = &this->gamepads_.back();
    }
    *pad = {device, input, "", 0};
    std::vector<hid::InputDevice> devices;
    input->list_devices(devices);
    for (const auto &item : devices) {
      if (input->device_input(item.key) == device)
        pad->key = item.key;
    }
    ESP_LOGI(TAG, "Gamepad %d: %s", static_cast<int>(pad - this->gamepads_.data()) + 1, input->key_source_label());
  }
  if (pressed) {
    pad->buttons |= button;
    this->touch_mode_ = false;
  } else {
    pad->buttons &= ~button;
  }
}

// Er is iets aangesloten of losgehaald. Alleen wat zeker nog bestaat mag gelezen worden; een tweede gamepad van
// hetzelfde type meldt zich vanzelf weer bij de volgende knop.
void Arcade::check_gamepads_() {
  for (auto &pad : this->gamepads_) {
    if (pad.device != nullptr && (pad.key.empty() || pad.input->device_input(pad.key) != pad.device)) {
      pad.device = nullptr;
      pad.buttons = 0;
    }
  }
}

#endif  // USE_ARCADE_HID

void Arcade::on_pointer_(int dx, int dy, uint8_t buttons) {
  if (this->screen_ == nullptr)
    return;
  this->cursor_x_ = std::clamp(this->cursor_x_ + dx * 0.5f, 0.0f, WIDTH - 1.0f);
  this->cursor_y_ = std::clamp(this->cursor_y_ + dy * 0.5f, 0.0f, HEIGHT - 1.0f);
  this->mouse_buttons_ = buttons;
  this->cursor_until_ = millis() + 4000;
  this->touch_mode_ = false;
}

void Arcade::press(int player, uint16_t buttons) {
  if (player < 1 || player > PLAYERS)
    return;
  this->remote_[player - 1] = buttons;
  this->remote_until_ = millis() + 10000;
}

void Arcade::start_game(const std::string &name, int mode, int level) {
  this->request_ = name;
  this->request_mode_ = mode;
  this->request_level_ = level;
  this->requested_ = true;
}

void Arcade::read_input_() {
  Input next{};
  const auto held = [this](const auto &map) {
    uint16_t buttons = 0;
    for (const KeyMap &item : map) {
      if (this->keys_[item.usage / 32] >> (item.usage % 32) & 1)
        buttons |= item.button;
    }
    return buttons;
  };
  const uint32_t now = millis();
  uint16_t keyboard[2] = {held(LEFT_KEYS), held(RIGHT_KEYS)};
  const uint16_t shared = held(SHARED_KEYS);

  Pad pads[PLAYERS]{};
  int count = 0;
#ifdef USE_ARCADE_HID
  for (const auto &known : this->gamepads_) {
    if (known.device == nullptr || count == PLAYERS)
      continue;
    const auto &state = known.device->get_gamepad_state();
    Pad &pad = pads[count];
    next.connected[count++] = true;
    pad.x = state.axes[hid::PAD_LX] / 32768.0f;
    pad.y = state.axes[hid::PAD_LY] / 32768.0f;
    pad.buttons = known.buttons;
  }
#endif
  for (uint8_t order = 1; order <= MAX_PADS && count < PLAYERS; order++) {
    for (const auto &known : this->plain_pads_) {
      if (known.order != order)
        continue;
      next.connected[count] = true;
      pads[count++] = {.buttons = known.buttons, .x = known.x, .y = known.y};
      break;
    }
  }
  const auto add = [](Pad &to, const Pad &from) {
    to.buttons |= from.buttons;
    if (fabsf(from.x) > fabsf(to.x))
      to.x = from.x;
    if (fabsf(from.y) > fabsf(to.y))
      to.y = from.y;
  };

  // Aanraken: een stick en knoppen op het scherm, met zoveel vingers als het paneel ziet
  Pad finger{};
  if (this->touchscreen_ != nullptr) {
    const auto touches = this->touchscreen_->get_touches();
    if (!touches.empty()) {
      this->touch_mode_ = true;
      this->cursor_until_ = 0;
      next.touch_down = true;
      next.touch_x = std::clamp<int>(touches[0].x / ZOOM, 0, WIDTH - 1);
      next.touch_y = std::clamp<int>(touches[0].y / ZOOM, 0, HEIGHT - 1);
      for (const auto &touch : touches) {
        const int x = touch.x / ZOOM, y = touch.y / ZOOM;
        const float dx = x - Engine::TOUCH_STICK_X, dy = y - Engine::TOUCH_STICK_Y;
        if (fabsf(dx) < 85 && fabsf(dy) < 85) {
          finger.x = std::clamp(dx / 34, -1.0f, 1.0f);
          finger.y = std::clamp(dy / 34, -1.0f, 1.0f);
          continue;
        }
        for (const auto &button : Engine::TOUCH_BUTTONS) {
          const int bx = x - button.x, by = y - button.y;
          if (bx * bx + by * by < (button.radius + 8) * (button.radius + 8))
            finger.buttons |= button.button;
        }
      }
    } else {
      portENTER_CRITICAL(&this->lock_);
      next.touch_x = this->shared_input_.touch_x;
      next.touch_y = this->shared_input_.touch_y;
      portEXIT_CRITICAL(&this->lock_);
    }
  }
  if (static_cast<int32_t>(this->cursor_until_ - now) > 0 || this->mouse_buttons_ != 0) {
    next.cursor = this->cursor_until_ != 0;
    if (!next.touch_down) {
      next.touch_x = static_cast<int16_t>(this->cursor_x_);
      next.touch_y = static_cast<int16_t>(this->cursor_y_);
      next.touch_down = this->mouse_buttons_ & 1;
    }
  }
  next.touch_mode = this->touch_mode_;

  // Wie bestuurt wie: gamepads eerst, daarna het toetsenbord, zo nodig in tweeën
  if (this->players_ == 1) {
    for (const Pad &pad : pads)
      add(next.pads[0], pad);
    next.pads[0].buttons |= keyboard[0] | keyboard[1];
  } else if (count == 1) {
    next.pads[0] = pads[0];
    next.pads[1].buttons = keyboard[0] | keyboard[1];
  } else {
    next.pads[0] = pads[0];
    next.pads[1] = pads[1];
    next.pads[0].buttons |= keyboard[0];
    next.pads[1].buttons |= keyboard[1];
  }
  if (this->touch_mode_)
    add(next.pads[0], finger);
  next.pads[0].buttons |= shared;
  if (static_cast<int32_t>(this->remote_until_ - now) > 0) {
    for (int i = 0; i < PLAYERS; i++)
      next.pads[i].buttons |= this->remote_[i];
  }
  // De stick telt ook als richtingsknop
  for (auto &pad : next.pads) {
    if (pad.x < -0.5f)
      pad.buttons |= BUTTON_LEFT;
    if (pad.x > 0.5f)
      pad.buttons |= BUTTON_RIGHT;
    if (pad.y < -0.5f)
      pad.buttons |= BUTTON_UP;
    if (pad.y > 0.5f)
      pad.buttons |= BUTTON_DOWN;
  }
  portENTER_CRITICAL(&this->lock_);
  this->shared_input_ = next;
  portEXIT_CRITICAL(&this->lock_);
}

// ── Speltaak ────────────────────────────────────────────────────────────────

uint32_t Arcade::micros() { return static_cast<uint32_t>(esp_timer_get_time()); }

uint32_t Arcade::random() {
  uint32_t v = this->random_;
  v ^= v << 13;
  v ^= v >> 17;
  v ^= v << 5;
  return this->random_ = v;
}

int32_t Arcade::load_value(uint32_t key) {
  for (const Value &item : this->values_.items) {
    if (item.key == key)
      return item.value;
  }
  return 0;
}

void Arcade::store_value(uint32_t key, int32_t value) {
  Value *place = nullptr;
  for (Value &item : this->values_.items) {
    if (item.key == key || (item.key == 0 && place == nullptr)) {
      place = &item;
      if (item.key == key)
        break;
    }
  }
  if (place == nullptr) {
    ESP_LOGW(TAG, "Geen plaats meer voor records");
    return;
  }
  if (place->key == key && place->value == value)
    return;
  portENTER_CRITICAL(&this->lock_);
  *place = {key, value};
  portEXIT_CRITICAL(&this->lock_);
  this->values_changed_ = true;
}

void Arcade::log(const char *text) { ESP_LOGI(TAG, "%s", text); }

void Arcade::launch(const char *name) { this->launch_ = name; }

// Leest de spellen uit Home Assistant en van de stick of kaart. Bij dezelfde naam wint Home Assistant, en de stick
// krijgt dan een kopie: zo werkt alles ook zonder verbinding. Wat in de firmware zit vult de rest aan.
std::vector<Cartridge> Arcade::load_cartridges_(std::string &note) {
  std::vector<Cartridge> games;
  for (const auto &builtin : this->builtins_)
    games.push_back({builtin.name, builtin.source});
  const size_t first = games.size();
  const auto is_game = [](const std::string &name) {
    return name.size() > 4 && name.size() < 64 && name[0] != '.' && name.compare(name.size() - 4, 4, ".lua") == 0;
  };
  const auto known = [&games](const std::string &name) {
    return std::any_of(games.begin(), games.end(), [&name](const Cartridge &game) { return game.name == name; });
  };

  if (this->url_ != nullptr) {
    const std::string base = this->url_;
    Web web;
    std::string index;
    const int code = web.get(base + "/index.txt", index, 16384);
    if (code != 200) {
      ESP_LOGW(TAG, "Geen lijst met spellen van Home Assistant (%d)", code);
      note = code < 0 ? "Home Assistant is niet bereikbaar" : "Geen spellen in Home Assistant";
    }
    for (size_t at = 0; code == 200 && at < index.size() && !this->stop_ && games.size() < MAX_GAMES;) {
      const size_t end = std::min(index.find_first_of("\r\n", at), index.size());
      const std::string file = index.substr(at, end - at);
      at = end + 1;
      const std::string name = is_game(file) ? file.substr(0, file.size() - 4) : "";
      if (name.empty() || known(name))
        continue;
      Cartridge game{name, ""};
      if (web.get(base + "/" + file, game.source, MAX_GAME_SIZE) == 200) {
        games.push_back(std::move(game));
      } else {
        ESP_LOGW(TAG, "%s is niet te lezen", file.c_str());
      }
    }
  }
  const size_t from_server = games.size() - first;

  const auto read_file = [](const std::string &path, std::string &text) {
    FILE *file = fopen(path.c_str(), "rb");
    if (file == nullptr)
      return false;
    char part[1024];
    size_t got;
    while ((got = fread(part, 1, sizeof(part), file)) > 0 && text.size() < MAX_GAME_SIZE)
      text.append(part, got);
    const bool ok = ferror(file) == 0;
    fclose(file);
    return ok;
  };
  size_t from_files = 0, copied = 0;
  bool copy_done = false;
  for (const char *directory : this->directories_) {
    if (this->stop_)
      break;
    const std::string path = directory;
    struct stat info{};
    DIR *listing = opendir(directory);
    if (listing == nullptr) {
      // De map maken als de stick er wel is
      const std::string root = path.substr(0, path.rfind('/'));
      DIR *mount = from_server > 0 && !copy_done ? opendir(root.c_str()) : nullptr;
      if (mount == nullptr)
        continue;
      closedir(mount);
      if (mkdir(directory, 0777) != 0)
        continue;
      listing = opendir(directory);
      if (listing == nullptr)
        continue;
    }
    std::vector<std::string> files;
    while (const dirent *entry = readdir(listing))
      files.push_back(entry->d_name);
    closedir(listing);
    for (const auto &file : files) {
      const std::string name = is_game(file) ? file.substr(0, file.size() - 4) : "";
      if (name.empty() || known(name) || games.size() >= MAX_GAMES)
        continue;
      Cartridge game{name, ""};
      if (read_file(path + "/" + file, game.source)) {
        games.push_back(std::move(game));
        from_files++;
      }
    }
    // Alleen de eerste plaats krijgt kopieën
    if (copy_done)
      continue;
    copy_done = true;
    for (size_t i = first; i < first + from_server && !this->stop_; i++) {
      const std::string target = path + "/" + games[i].name + ".lua";
      std::string old;
      if (stat(target.c_str(), &info) == 0 && static_cast<size_t>(info.st_size) == games[i].source.size() &&
          read_file(target, old) && old == games[i].source)
        continue;
      // Eerst onder een andere naam, dan blijft het oude heel als het misgaat
      const std::string temp = path + "/nieuw.tmp";
      FILE *file = fopen(temp.c_str(), "wb");
      if (file == nullptr) {
        ESP_LOGW(TAG, "Kan niet schrijven in %s", directory);
        break;
      }
      const bool written = fwrite(games[i].source.data(), 1, games[i].source.size(), file) == games[i].source.size();
      std::string check;
      if (fclose(file) != 0 || !written || !read_file(temp, check) || check != games[i].source) {
        ESP_LOGW(TAG, "Kopie van %s naar %s is mislukt", games[i].name.c_str(), directory);
        remove(temp.c_str());
        break;
      }
      remove(target.c_str());
      if (rename(temp.c_str(), target.c_str()) == 0)
        copied++;
    }
  }
  size_t from_firmware = 0;
  for (const auto &game : this->included_) {
    if (known(game.name) || games.size() >= MAX_GAMES)
      continue;
    games.push_back({game.name, game.source});
    from_firmware++;
  }
  ESP_LOGI(TAG, "Spellen: %u uit Home Assistant, %u van stick of kaart (%u gekopieerd), %u uit de firmware",
           (unsigned) from_server, (unsigned) from_files, (unsigned) copied, (unsigned) from_firmware);
  return games;
}

// Rekent stroken uit in intern geheugen en laat de PPA ze naar het paneel brengen. Dit doen beide kernen: elk pakt
// steeds de volgende strook.
void Arcade::render_strips_() {
  const Canvas &canvas = this->engine_.canvas();
  ppa_client_handle_t client = this->ppa_[xPortGetCoreID()];
  int next;
  while ((next = this->next_job_.fetch_add(1)) < this->job_count_) {
    const Job job = this->jobs_[next];
    const int strip = job.strip, x0 = job.from * CELL_WIDTH, x1 = job.to * CELL_WIDTH;
    const uint32_t start = this->micros();
    uint8_t index;
    xQueueReceive(this->free_tiles_, &index, portMAX_DELAY);
    if (xPortGetCoreID() == GAME_CORE)
      this->wait_us_ += this->micros() - start;
    canvas.render(strip, x0, x1, this->tiles_[index]);
    ppa_srm_oper_config_t op = {};
    op.in.buffer = this->tiles_[index];
    op.in.pic_w = SCREEN_WIDTH;
    op.in.block_w = x1 - x0;
    op.in.pic_h = op.in.block_h = STRIP_ROWS;
    op.in.block_offset_x = op.out.block_offset_x = x0;
    op.in.srm_cm = PPA_SRM_COLOR_MODE_RGB565;
    op.out.buffer = this->panel_ + strip * STRIP_ROWS * SCREEN_WIDTH;
    op.out.buffer_size = TILE_BYTES;
    op.out.pic_w = SCREEN_WIDTH;
    op.out.pic_h = STRIP_ROWS;
    op.out.srm_cm = PPA_SRM_COLOR_MODE_RGB565;
    op.rotation_angle = PPA_SRM_ROTATION_ANGLE_0;
    op.scale_x = op.scale_y = 1;
    op.mode = PPA_TRANS_MODE_NON_BLOCKING;
    op.user_data = reinterpret_cast<void *>(static_cast<uintptr_t>(index));
    xSemaphoreTake(this->panel_lock_, portMAX_DELAY);
    const bool sent = this->visible_ && ppa_do_scale_rotate_mirror(client, &op) == ESP_OK;
    xSemaphoreGive(this->panel_lock_);
    if (!sent) {
      memset(this->hashes_[strip], 0, sizeof(this->hashes_[strip]));  // volgende keer opnieuw
      xQueueSend(this->free_tiles_, &index, 0);
    }
  }
}

// Tekent de vakken die anders zijn dan wat er op het paneel staat
void Arcade::present_() {
  this->drawn_ = true;
  // Geen paneel (overgang, ander scherm): dit beeld overslaan
  xSemaphoreTake(this->panel_lock_, portMAX_DELAY);
  const bool visible = this->visible_;
  if (visible) {
    this->job_count_ = 0;
    for (int s = 0; s < STRIPS; s++) {
      const uint32_t *hashes = this->engine_.canvas().hashes(s);
      Job *last = nullptr;
      for (int cell = 0; cell < CELLS; cell++) {
        if (hashes[cell] == this->hashes_[s][cell])
          continue;
        this->hashes_[s][cell] = hashes[cell];
        this->drawn_cells_++;
        // Een los vak ertussen meetekenen kost minder dan een opdracht erbij
        if (last != nullptr && cell - last->to <= 1) {
          last->to = cell + 1;
        } else {
          last = &this->jobs_[this->job_count_++];
          *last = {static_cast<uint8_t>(s), static_cast<uint8_t>(cell), static_cast<uint8_t>(cell + 1)};
        }
      }
    }
  }
  xSemaphoreGive(this->panel_lock_);
  if (!visible || this->job_count_ == 0)
    return;
  const uint32_t start = this->micros();
  this->next_job_ = 0;
  if (this->helper_ != nullptr)
    xTaskNotifyGive(this->helper_);
  this->render_strips_();
  if (this->helper_ != nullptr)
    xSemaphoreTake(this->helper_done_, portMAX_DELAY);
  this->render_us_ += this->micros() - start;
}

void Arcade::helper_task(void *arg) {
  auto *self = static_cast<Arcade *>(arg);
  while (true) {
    ulTaskNotifyTake(pdTRUE, portMAX_DELAY);
    if (self->helper_stop_)
      break;
    self->render_strips_();
    xSemaphoreGive(self->helper_done_);
  }
  xSemaphoreGive(self->helper_done_);
  vTaskDelete(nullptr);
}

void Arcade::play_() {
  const uint32_t start = this->micros();
  std::string note;
  auto games = this->load_cartridges_(note);
  if (this->stop_)
    return;
  if (!this->engine_.begin(std::move(games), note)) {
    ESP_LOGE(TAG, "De motor start niet");
    return;
  }
  ESP_LOGI(TAG, "Klaar om te spelen na %.1f s; vrij: intern %u, PSRAM %u", (this->micros() - start) / 1e6f,
           (unsigned) heap_caps_get_free_size(MALLOC_CAP_INTERNAL),
           (unsigned) heap_caps_get_free_size(MALLOC_CAP_SPIRAM));
  int64_t clock = esp_timer_get_time();
  while (!this->stop_) {
    if (this->paused_) {
      this->engine_.set_paused(true);
      while (this->paused_ && !this->stop_)
        vTaskDelay(pdMS_TO_TICKS(20));
      clock = esp_timer_get_time();
      continue;
    }
    if (this->requested_.exchange(false))
      this->engine_.start(this->request_.c_str(), this->request_mode_, this->request_level_);
    int steps = static_cast<int>((esp_timer_get_time() - clock) / STEP_US);
    if (steps == 0) {
      vTaskDelay(1);
      continue;
    }
    clock += static_cast<int64_t>(steps) * STEP_US;
    // Kan het spel het niet bijhouden, dan gaat het langzamer in plaats van vast te lopen
    steps = std::min(steps, MAX_STEPS);
    portENTER_CRITICAL(&this->lock_);
    const Input input = this->shared_input_;
    portEXIT_CRITICAL(&this->lock_);
    const uint32_t before = this->micros();
    if (!this->engine_.frame(input, steps))
      break;
    const uint32_t spent = this->micros() - before;
    this->engine_us_ += spent;
    this->engine_worst_ = std::max<uint32_t>(this->engine_worst_, spent);
    this->players_ = this->engine_.players();
    this->steps_ += steps;
    this->present_();
    this->frames_++;
    // Andere taken op deze kern, zoals de idle-taak, komen ook aan de beurt
    vTaskDelay(1);
  }
}

void Arcade::game_task(void *arg) {
  auto *self = static_cast<Arcade *>(arg);
  if (self->speaker_ != nullptr) {
    self->audio_run_ = true;
    if (self->audio_done_ == nullptr || xTaskCreatePinnedToCore(Arcade::audio_task, "arcade_audio", AUDIO_STACK, self,
                                                                AUDIO_PRIORITY, nullptr, AUDIO_CORE) != pdPASS) {
      ESP_LOGW(TAG, "Geen geheugen voor het geluid");
      self->audio_run_ = false;
    }
  }
  self->helper_stop_ = false;
  if (self->helper_done_ == nullptr || xTaskCreatePinnedToCore(Arcade::helper_task, "arcade_hulp", HELPER_STACK, self,
                                                               HELPER_PRIORITY, &self->helper_, HELPER_CORE) != pdPASS) {
    ESP_LOGW(TAG, "Geen geheugen voor de tweede kern: tekenen gaat met een");
    self->helper_ = nullptr;
  }
  self->play_();
  if (self->helper_ != nullptr) {
    self->helper_stop_ = true;
    xTaskNotifyGive(self->helper_);
    xSemaphoreTake(self->helper_done_, portMAX_DELAY);
    self->helper_ = nullptr;
  }
  // Alle stroken terug: de PPA is klaar
  for (int i = 0; i < TILES; i++) {
    uint8_t index;
    xQueueReceive(self->free_tiles_, &index, portMAX_DELAY);
  }
  if (self->audio_run_.exchange(false))
    xSemaphoreTake(self->audio_done_, portMAX_DELAY);
  self->engine_.end();
  ESP_LOGD(TAG, "Vrije stack: %u", (unsigned) uxTaskGetStackHighWaterMark(nullptr));
  self->state_ = State::STATE_FINISHED;
  App.wake_loop_threadsafe();
  vTaskDelete(nullptr);
}

void Arcade::audio_task(void *arg) {
  auto *self = static_cast<Arcade *>(arg);
  int16_t samples[AUDIO_FRAMES * 2];
  speaker::Speaker *playing = nullptr;
  while (self->audio_run_) {
    const bool headphones = self->headphones_present_;
    speaker::Speaker *output = headphones ? self->headphones_ : self->speaker_;
    // In de pauze is de speaker vrij voor de deurbel en het wekwoord
    if (self->paused_)
      output = nullptr;
    if (playing != nullptr && playing != output)
      playing->stop();
    playing = output;
    if (output == nullptr) {
      vTaskDelay(pdMS_TO_TICKS(20));
      continue;
    }
    self->engine_.audio(samples, AUDIO_FRAMES);
    const int32_t volume = headphones ? self->headphones_volume_.load() : self->volume_;
    for (size_t i = 0; i < AUDIO_FRAMES; i++)
      samples[i] = static_cast<int16_t>(samples[i] * volume / 256);
    size_t left = AUDIO_FRAMES * sizeof(int16_t);
    if (headphones) {
      // Beide oren hetzelfde; van achter naar voren past het in dezelfde buffer
      for (size_t i = AUDIO_FRAMES; i-- > 0;)
        samples[2 * i] = samples[2 * i + 1] = samples[i];
      left *= 2;
    }
    // De volle buffer van de speaker bepaalt het tempo
    const auto *data = reinterpret_cast<const uint8_t *>(samples);
    for (int tries = 0; left > 0 && tries < 4 && self->audio_run_; tries++) {
      const size_t written = output->play(data, left, pdMS_TO_TICKS(20));
      data += written;
      left -= written;
    }
  }
  if (playing != nullptr)
    playing->stop();
  xSemaphoreGive(self->audio_done_);
  vTaskDelete(nullptr);
}

}  // namespace esphome::arcade
