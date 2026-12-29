#include "engine.h"

#include "kernel_lua.h"

#include "lua_api.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>

#ifdef USE_ESP32
#include <esp_heap_caps.h>
#include <esp_memory_utils.h>
#endif

namespace esphome::arcade {

// Langer dan dit in één beeld bezig zijn is een fout in het spel
static constexpr uint32_t CALL_LIMIT_US = 4000000;
[[maybe_unused]] static constexpr uint32_t STOP_LIMIT_US = 300000;
static constexpr int HOOK_INSTRUCTIONS = 20000;
static constexpr int32_t RAW_COLOR = 0x10000;
#ifdef USE_ESP32
static constexpr size_t INTERNAL_BLOCK = 256;
static constexpr size_t INTERNAL_LIMIT = 100 * 1024;
static constexpr size_t INTERNAL_KEEP_FREE = 140 * 1024;
#endif
// Een achtergrond van het hele beeld is 1,2 MB
static constexpr size_t KEEP_IMAGES = 3 * 1024 * 1024;
static constexpr size_t IMAGE_LIMIT = 8 * 1024 * 1024;
static constexpr const char *SPRITE_TYPE = "sprite";
static constexpr const char *MAP_TYPE = "map";

static constexpr uint16_t to_565(uint32_t rgb) {
  return ((rgb >> 8) & 0xF800) | ((rgb >> 5) & 0x07E0) | ((rgb >> 3) & 0x001F);
}

// Palet DB32 van DawnBringer. Tekens in een plaatje: 0-9 en a-v zijn kleur 0-31, een punt is doorzichtig.
static constexpr uint16_t PALETTE[32] = {
    to_565(0x000000), to_565(0x222034), to_565(0x45283C), to_565(0x663931), to_565(0x8F563B), to_565(0xDF7126),
    to_565(0xD9A066), to_565(0xEEC39A), to_565(0xFBF236), to_565(0x99E550), to_565(0x6ABE30), to_565(0x37946E),
    to_565(0x4B692F), to_565(0x524B24), to_565(0x323C39), to_565(0x3F3F74), to_565(0x306082), to_565(0x5B6EE1),
    to_565(0x639BFF), to_565(0x5FCDE4), to_565(0xCBDBFC), to_565(0xFFFFFF), to_565(0x9BADB7), to_565(0x847E87),
    to_565(0x696A6A), to_565(0x595652), to_565(0x76428A), to_565(0xAC3232), to_565(0xD95763), to_565(0xD77BBA),
    to_565(0x8F974A), to_565(0x8A6F30),
};

// Een plaatje van Lua. Wat uit tekst komt wordt per maat één keer vloeiend vergroot; wat met grab() bewaard is staat
// al in schermpunten.
struct Sprite {
  static constexpr int SIZES = 4;
  int16_t w, h;  // in punten van het spel
  Image *grabbed;
  struct {
    Image *image;
    int scale;
  } smooth[SIZES];
  uint16_t pixels[1];
};

struct Map {
  int16_t w, h;
  uint8_t cells[1];
};

const Engine::TouchButton Engine::TOUCH_BUTTONS[5] = {
    {462, 250, 26, BUTTON_A, "A"}, {404, 264, 22, BUTTON_B, "B"},     {482, 190, 19, BUTTON_X, "X"},
    {430, 204, 19, BUTTON_Y, "Y"}, {494, 16, 15, BUTTON_START, "II"},
};

static inline int to_int(float value) { return static_cast<int>(floorf(value)); }

static inline uint16_t mix(uint16_t a, uint16_t b, int alpha) {
  // alpha 0..32: hoeveel van b
  const uint32_t aa = (a | static_cast<uint32_t>(a) << 16) & 0x07E0F81F;
  const uint32_t bb = (b | static_cast<uint32_t>(b) << 16) & 0x07E0F81F;
  const uint32_t m = (aa + (((bb - aa) * alpha) >> 5)) & 0x07E0F81F;
  return static_cast<uint16_t>(m | m >> 16);
}

static uint32_t next_random(uint32_t &state) {
  state ^= state << 13;
  state ^= state >> 17;
  state ^= state << 5;
  return state;
}

// ── Tekenen ─────────────────────────────────────────────────────────────────

void Engine::draw_touch_pad_() {
  this->canvas_.set_clip(0, 0, WIDTH, HEIGHT);
  this->canvas_.set_camera(0, 0);
  const auto ring = [this](float x, float y, float r, bool on) {
    this->canvas_.disc(x, y, r, 0xFFFF, on ? 14 : 5);
    this->canvas_.ring(x, y, r, 0xFFFF, on ? 28 : 16);
  };
  const Pad &pad = this->input_.pads[0];
  ring(TOUCH_STICK_X, TOUCH_STICK_Y, 46, false);
  ring(TOUCH_STICK_X + pad.x * 24, TOUCH_STICK_Y + pad.y * 24, 18, true);
  for (const auto &button : TOUCH_BUTTONS) {
    ring(button.x, button.y, button.radius, pad.buttons & button.button);
    const float w = this->canvas_.text(button.label, 0, 0, 1, 0, false);
    this->canvas_.text(button.label, button.x - w / 2, button.y - 6, 1, 0xFFFF, true);
  }
}

void Engine::step_particles_() {
  for (size_t i = 0; i < this->particles_.size();) {
    Particle &p = this->particles_[i];
    if (--p.life <= 0) {
      p = this->particles_.back();
      this->particles_.pop_back();
      continue;
    }
    p.x += p.vx;
    p.y += p.vy;
    p.vy += p.gravity;
    p.vx *= 0.98f;
    i++;
  }
}

// ── Koppeling met Lua ───────────────────────────────────────────────────────

struct Engine::Bindings {
  static Engine *self(lua_State *L) { return *static_cast<Engine **>(lua_getextraspace(L)); }

  static int integer(lua_State *L, int index) { return to_int(luaL_checknumber(L, index)); }
  static int integer(lua_State *L, int index, int otherwise) {
    return lua_isnoneornil(L, index) ? otherwise : integer(L, index);
  }
  static uint16_t color_of(int value) {
    return value >= RAW_COLOR ? static_cast<uint16_t>(value & 0xFFFF) : PALETTE[value & 31];
  }
  static uint16_t color(lua_State *L, int index) { return color_of(integer(L, index)); }
  static int32_t tint(lua_State *L, int index) {
    return lua_isnoneornil(L, index) ? -1 : static_cast<int32_t>(color(L, index));
  }
  static float number(lua_State *L, int index) { return luaL_checknumber(L, index); }
  static Canvas &canvas(lua_State *L) { return self(L)->canvas_; }
  static int alpha(lua_State *L, int index, float otherwise) {
    return std::clamp(to_int(luaL_optnumber(L, index, otherwise) * 32 + 0.5f), 0, 32);
  }
  static Sprite *sprite(lua_State *L, int index) {
    return static_cast<Sprite *>(luaL_checkudata(L, index, SPRITE_TYPE));
  }
  // Het plaatje op deze schaal; zoom is wat er bij het tekenen nog bij moet
  static const Image *image_of(Canvas &canvas, Sprite *sprite, int scale, int &zoom) {
    zoom = scale;
    if (sprite->grabbed != nullptr)
      return sprite->grabbed;
    zoom = 1;
    for (auto &size : sprite->smooth) {
      if (size.image == nullptr) {
        size.image = canvas.smooth(sprite->pixels, sprite->w, sprite->h, scale);
        size.scale = scale;
      }
      if (size.scale == scale)
        return size.image;
    }
    canvas.discard(sprite->smooth[Sprite::SIZES - 1].image);
    sprite->smooth[Sprite::SIZES - 1] = {canvas.smooth(sprite->pixels, sprite->w, sprite->h, scale), scale};
    return sprite->smooth[Sprite::SIZES - 1].image;
  }
  // De opruimer van Lua gooit een plaatje weg
  static int sprite_gone(lua_State *L) {
    Sprite *s = sprite(L, 1);
    Canvas &c = canvas(L);
    c.discard(s->grabbed);
    s->grabbed = nullptr;
    for (auto &size : s->smooth) {
      c.discard(size.image);
      size.image = nullptr;
    }
    return 0;
  }

  static int cls(lua_State *L) {
    canvas(L).clear(color_of(integer(L, 1, 0)));
    return 0;
  }
  static int cam(lua_State *L) {
    canvas(L).set_camera(luaL_optnumber(L, 1, 0), luaL_optnumber(L, 2, 0));
    return 0;
  }
  static int clip(lua_State *L) {
    const int cx = integer(L, 1, 0), cy = integer(L, 2, 0);
    canvas(L).set_clip(cx, cy, cx + integer(L, 3, WIDTH), cy + integer(L, 4, HEIGHT));
    return 0;
  }
  // rectf(x, y, b, h, kleur, dekking)
  static int rectf(lua_State *L) {
    canvas(L).fill(number(L, 1), number(L, 2), number(L, 3), number(L, 4), color(L, 5), alpha(L, 6, 1));
    return 0;
  }
  static int rect(lua_State *L) {
    Canvas &c = canvas(L);
    const float px = number(L, 1), py = number(L, 2), w = number(L, 3), h = number(L, 4);
    const uint16_t k = color(L, 5);
    const float t = integer(L, 6, 1);
    c.fill(px, py, w, t, k);
    c.fill(px, py + h - t, w, t, k);
    c.fill(px, py + t, t, h - 2 * t, k);
    c.fill(px + w - t, py + t, t, h - 2 * t, k);
    return 0;
  }
  // Vak met ronde hoeken: box(x, y, b, h, kleur, straal, dekking)
  static int box(lua_State *L) {
    canvas(L).box(number(L, 1), number(L, 2), number(L, 3), number(L, 4), luaL_optnumber(L, 6, 4), color(L, 5),
                  alpha(L, 7, 1));
    return 0;
  }
  static int shade(lua_State *L) {
    canvas(L).fill(number(L, 1), number(L, 2), number(L, 3), number(L, 4), color(L, 5), alpha(L, 6, 0.5f));
    return 0;
  }
  // circ en circf(x, y, straal, kleur, dekking)
  static int circ(lua_State *L) {
    canvas(L).ring(number(L, 1), number(L, 2), number(L, 3), color(L, 4), alpha(L, 5, 1));
    return 0;
  }
  static int circf(lua_State *L) {
    canvas(L).disc(number(L, 1), number(L, 2), number(L, 3), color(L, 4), alpha(L, 5, 1));
    return 0;
  }
  // ball(x, y, straal, kleur): bol met licht van linksboven
  static int ball(lua_State *L) {
    canvas(L).ball(number(L, 1), number(L, 2), number(L, 3), color(L, 4));
    return 0;
  }
  // glow(x, y, straal, kleur, sterkte): zachte gloed
  static int glow(lua_State *L) {
    canvas(L).glow(number(L, 1), number(L, 2), number(L, 3), color(L, 4), alpha(L, 5, 0.5f));
    return 0;
  }
  static int line(lua_State *L) {
    canvas(L).line(number(L, 1), number(L, 2), number(L, 3), number(L, 4), integer(L, 6, 1), color(L, 5),
                   alpha(L, 7, 1));
    return 0;
  }
  static int tri(lua_State *L) {
    canvas(L).triangle(number(L, 1), number(L, 2), number(L, 3), number(L, 4), number(L, 5), number(L, 6),
                       color(L, 7));
    return 0;
  }
  static int pset(lua_State *L) {
    canvas(L).fill(number(L, 1), number(L, 2), 1, 1, color(L, 3));
    return 0;
  }
  // Verloop van boven naar beneden
  static int grad(lua_State *L) {
    canvas(L).gradient(number(L, 1), number(L, 2), number(L, 3), number(L, 4), color(L, 5), color(L, 6));
    return 0;
  }
  static int text(lua_State *L) {
    Canvas &c = canvas(L);
    lua_settop(L, 7);  // luaL_tolstring zet zijn uitkomst erachter
    const char *t = luaL_tolstring(L, 1, nullptr);
    float px = number(L, 2);
    const float py = number(L, 3);
    const uint16_t k = color(L, 4);
    const int scale = std::clamp(integer(L, 5, 1), 1, 12);
    const int align = integer(L, 6, 0);
    if (align != 0)
      px -= c.text(t, 0, 0, scale, 0, false) / (align == 1 ? 2 : 1);
    if (!lua_isnoneornil(L, 7)) {
      const float away = scale == 1 ? 1 : scale * 0.75f;
      c.text(t, px + away, py + away, scale, color(L, 7), true);
    }
    c.text(t, px, py, scale, k, true);
    return 0;
  }
  static int textw(lua_State *L) {
    const int scale = integer(L, 2, 1);
    lua_pushnumber(L, canvas(L).text(luaL_tolstring(L, 1, nullptr), 0, 0, std::clamp(scale, 1, 12), 0, false));
    return 1;
  }

  // sprite("..12.. .3344. ...") : rijen gescheiden door witruimte
  static int new_sprite(lua_State *L) {
    size_t length;
    const char *s = luaL_checklstring(L, 1, &length);
    int w = 0, h = 0, run = 0;
    for (size_t i = 0; i <= length; i++) {
      const char c = i < length ? s[i] : ' ';
      if (c == ' ' || c == '\n' || c == '\r' || c == '\t') {
        if (run > 0) {
          if (w != 0 && run != w)
            return luaL_error(L, "sprite: row %d is %d wide instead of %d", h + 1, run, w);
          w = run;
          h++;
        }
        run = 0;
      } else {
        run++;
      }
    }
    if (w == 0 || w > 256 || h > 256)
      return luaL_error(L, "sprite: wrong size");
    // Tweede argument: andere kleuren, bijvoorbeeld {[27]=18}
    uint16_t colors[32];
    for (int i = 0; i < 32; i++) {
      colors[i] = PALETTE[i];
      if (lua_istable(L, 2)) {
        lua_rawgeti(L, 2, i);
        if (!lua_isnil(L, -1))
          colors[i] = color(L, -1);
        lua_pop(L, 1);
      }
    }
    auto *sprite = static_cast<Sprite *>(lua_newuserdatauv(L, sizeof(Sprite) + w * h * sizeof(uint16_t), 0));
    *sprite = {};
    sprite->w = w;
    sprite->h = h;
    size_t at = 0;
    for (size_t i = 0; i < length; i++) {
      const char c = s[i];
      if (c == ' ' || c == '\n' || c == '\r' || c == '\t')
        continue;
      int index = -1;
      if (c >= '0' && c <= '9') {
        index = c - '0';
      } else if (c >= 'a' && c <= 'v') {
        index = c - 'a' + 10;
      }
      sprite->pixels[at++] = index < 0 ? TRANSPARENT : colors[index];
    }
    luaL_setmetatable(L, SPRITE_TYPE);
    return 1;
  }
  // grab(x, y, w, h, doorzichtig): wat er nu getekend staat als plaatje, voor een achtergrond of figuur die niet
  // verandert. Met doorzichtig blijft alles weg wat de kleur CLEAR heeft
  static int grab(lua_State *L) {
    Engine *e = self(L);
    const int px = std::clamp(integer(L, 1, 0), 0, WIDTH - 1), py = std::clamp(integer(L, 2, 0), 0, HEIGHT - 1);
    const int w = std::clamp(integer(L, 3, WIDTH), 1, WIDTH - px),
              h = std::clamp(integer(L, 4, HEIGHT), 1, HEIGHT - py);
    // Lua ziet niet hoe groot deze plaatjes zijn: zelf op tijd laten opruimen
    if (e->canvas_.image_bytes() - e->kept_bytes_ > KEEP_IMAGES) {
      lua_gc(L, LUA_GCCOLLECT);
      e->kept_bytes_ = e->canvas_.image_bytes();
    }
    auto *sprite = static_cast<Sprite *>(lua_newuserdatauv(L, sizeof(Sprite), 0));
    *sprite = {};
    sprite->w = w;
    sprite->h = h;
    luaL_setmetatable(L, SPRITE_TYPE);
    if (e->canvas_.image_bytes() < IMAGE_LIMIT)
      sprite->grabbed = e->canvas_.grab(px, py, w, h, lua_toboolean(L, 5));
    if (sprite->grabbed == nullptr)
      return luaL_error(L, "grab: no memory left for pictures");
    return 1;
  }
  // spr(plaatje, x, y, spiegelen, schaal, kleur)
  static int spr(lua_State *L) {
    int zoom;
    const Image *image = image_of(canvas(L), sprite(L, 1), std::clamp(integer(L, 5, 1), 1, 16), zoom);
    if (image != nullptr)
      canvas(L).image(image, number(L, 2), number(L, 3), integer(L, 4, 0), zoom, tint(L, 6));
    return 0;
  }
  // sprr(plaatje, midden x, midden y, hoek, schaal, kleur)
  static int sprr(lua_State *L) {
    const float scale = luaL_optnumber(L, 5, 1);
    const int size = std::clamp(static_cast<int>(ceilf(scale - 0.5f)), 1, 4);
    int zoom;
    const Image *image = image_of(canvas(L), sprite(L, 1), size, zoom);
    if (image != nullptr)
      canvas(L).image_rotated(image, number(L, 2), number(L, 3), luaL_optnumber(L, 4, 0),
                              zoom == 1 && size > 1 ? scale / size : scale, tint(L, 6));
    return 0;
  }

  static Map *map(lua_State *L, int index) { return static_cast<Map *>(luaL_checkudata(L, index, MAP_TYPE)); }
  static int new_map(lua_State *L) {
    const int w = integer(L, 1), h = integer(L, 2);
    if (w < 1 || h < 1 || w > 1024 || h > 1024)
      return luaL_error(L, "map: wrong size");
    const int value = integer(L, 3, 0);
    auto *m = static_cast<Map *>(lua_newuserdatauv(L, sizeof(Map) + w * h, 0));
    m->w = w;
    m->h = h;
    memset(m->cells, value, w * h);
    luaL_setmetatable(L, MAP_TYPE);
    return 1;
  }
  // Buiten de kaart: 255, of het vierde argument
  static int mget(lua_State *L) {
    const Map *m = map(L, 1);
    const int cx = integer(L, 2), cy = integer(L, 3);
    if (cx < 0 || cy < 0 || cx >= m->w || cy >= m->h) {
      lua_pushinteger(L, integer(L, 4, 255));
    } else {
      lua_pushinteger(L, m->cells[cy * m->w + cx]);
    }
    return 1;
  }
  static int mset(lua_State *L) {
    Map *m = map(L, 1);
    const int cx = integer(L, 2), cy = integer(L, 3);
    if (cx >= 0 && cy >= 0 && cx < m->w && cy < m->h)
      m->cells[cy * m->w + cx] = integer(L, 4);
    return 0;
  }
  // mdraw(kaart, plaatjes, x, y, maat, schaal): plaatjes[waarde] of niets
  static int mdraw(lua_State *L) {
    Canvas &c = canvas(L);
    const Map *m = map(L, 1);
    luaL_checktype(L, 2, LUA_TTABLE);
    const float ox = number(L, 3), oy = number(L, 4);
    const int size = std::max(1, integer(L, 5)), scale = std::clamp(integer(L, 6, 1), 1, 8);
    struct {
      const Image *image;
      int zoom;
      bool known;
    } cache[256] = {};
    float left, top, right, bottom;
    c.visible(left, top, right, bottom);
    const int x0 = std::max(0, to_int((left - ox) / size)), x1 = std::min<int>(m->w - 1, to_int((right - ox) / size));
    const int y0 = std::max(0, to_int((top - oy) / size)), y1 = std::min<int>(m->h - 1, to_int((bottom - oy) / size));
    for (int cy = y0; cy <= y1; cy++) {
      for (int cx = x0; cx <= x1; cx++) {
        const uint8_t cell = m->cells[cy * m->w + cx];
        auto &tile = cache[cell];
        if (!tile.known) {
          tile.known = true;
          lua_rawgeti(L, 2, cell);
          auto *found = static_cast<Sprite *>(luaL_testudata(L, -1, SPRITE_TYPE));
          if (found != nullptr)
            tile.image = image_of(c, found, scale, tile.zoom);
          lua_pop(L, 1);
        }
        if (tile.image != nullptr)
          c.image(tile.image, ox + cx * size, oy + cy * size, 0, tile.zoom, -1);
      }
    }
    return 0;
  }

  static int button_index(lua_State *L) { return std::clamp(integer(L, 1), 0, 11); }
  static int player_index(lua_State *L) { return std::clamp(integer(L, 2, 1) - 1, 0, PLAYERS - 1); }
  static int btn(lua_State *L) {
    lua_pushboolean(L, self(L)->input_.pads[player_index(L)].buttons >> button_index(L) & 1);
    return 1;
  }
  // Net ingedrukt
  static int btnp(lua_State *L) {
    Engine *e = self(L);
    const int p = player_index(L);
    lua_pushboolean(L, (e->input_.pads[p].buttons & ~e->previous_[p]) >> button_index(L) & 1);
    return 1;
  }
  // Net ingedrukt, en herhaald zolang de knop vastgehouden wordt
  static int btnr(lua_State *L) {
    Engine *e = self(L);
    const int held = e->held_[player_index(L)][button_index(L)];
    const int first = integer(L, 3, 16), next = std::max(1, integer(L, 4, 5));
    lua_pushboolean(L, held == 1 || (held > first && (held - first) % next == 0));
    return 1;
  }
  // Stick, of de richtingsknoppen als -1, 0 en 1
  static int stick(lua_State *L) {
    const Pad &pad = self(L)->input_.pads[std::clamp(integer(L, 1, 1) - 1, 0, PLAYERS - 1)];
    float sx = pad.x, sy = pad.y;
    const int bx = (pad.buttons & BUTTON_RIGHT ? 1 : 0) - (pad.buttons & BUTTON_LEFT ? 1 : 0);
    const int by = (pad.buttons & BUTTON_DOWN ? 1 : 0) - (pad.buttons & BUTTON_UP ? 1 : 0);
    if (fabsf(sx) < 0.2f && fabsf(sy) < 0.2f) {
      sx = bx;
      sy = by;
      if (bx != 0 && by != 0) {
        sx *= 0.7071f;
        sy *= 0.7071f;
      }
    }
    lua_pushnumber(L, sx);
    lua_pushnumber(L, sy);
    return 2;
  }
  // x, y, vast, net ingedrukt, net los
  static int touch(lua_State *L) {
    Engine *e = self(L);
    lua_pushinteger(L, e->input_.touch_x);
    lua_pushinteger(L, e->input_.touch_y);
    lua_pushboolean(L, e->input_.touch_down);
    lua_pushboolean(L, e->input_.touch_down && !e->previous_touch_);
    lua_pushboolean(L, !e->input_.touch_down && e->previous_touch_);
    return 5;
  }
  static int touchpad(lua_State *L) {
    self(L)->touch_pad_ = lua_toboolean(L, 1);
    return 0;
  }
  static int touch_mode(lua_State *L) {
    lua_pushboolean(L, self(L)->input_.touch_mode);
    return 1;
  }
  static int players(lua_State *L) {
    self(L)->players_ = std::clamp(integer(L, 1), 1, PLAYERS);
    return 0;
  }
  static int gamepads(lua_State *L) {
    lua_pushboolean(L, self(L)->input_.connected[0]);
    lua_pushboolean(L, self(L)->input_.connected[1]);
    return 2;
  }

  // sfx(golf, van Hz, naar Hz, ms, volume 0..1) golf: 0 blok, 1 driehoek, 2 zaagtand, 3 ruis, 4 sinus
  static int sfx(lua_State *L) {
    Engine *e = self(L);
    const float from = std::clamp(luaL_checknumber(L, 2), 1.0f, 10000.0f);
    const float to = std::clamp(luaL_optnumber(L, 3, from), 1.0f, 10000.0f);
    const uint32_t samples = std::clamp(integer(L, 4, 100), 5, 4000) * (SAMPLE_RATE / 10) / 100;
    const float volume = std::clamp(luaL_optnumber(L, 5, 0.5f), 0.0f, 1.0f);
    const uint32_t tail = e->queue_tail_;
    if (tail - e->queue_head_ >= SOUND_QUEUE)
      return 0;
    Sound &s = e->queue_[tail % SOUND_QUEUE];
    s = {};
    s.wave = std::clamp(integer(L, 1), 0, 4);
    s.step = from / SAMPLE_RATE;
    s.slide = (to - from) / SAMPLE_RATE / samples;
    s.volume = volume * 6500;
    s.fade = s.volume / samples;
    s.left = samples;
    s.noise = 0x1234567 + tail;
    e->queue_tail_ = tail + 1;
    return 0;
  }
  static int hush(lua_State *L) {
    self(L)->silence_ = true;
    return 0;
  }

  // burst(x, y, aantal, kleur, snelheid, stappen, zwaartekracht, grootte)
  static int burst(lua_State *L) {
    Engine *e = self(L);
    const float px = luaL_checknumber(L, 1), py = luaL_checknumber(L, 2);
    const int count = std::min(integer(L, 3), 100);
    const uint16_t c = color(L, 4);
    const float speed = luaL_optnumber(L, 5, 2);
    const int life = std::clamp(integer(L, 6, 30), 1, 600);
    const float gravity = luaL_optnumber(L, 7, 0);
    const int size = std::clamp(integer(L, 8, 2), 1, 8);
    for (int i = 0; i < count && e->particles_.size() < PARTICLES; i++) {
      const float angle = (e->host_->random() & 0xFFFF) * (6.2831853f / 65536);
      const float v = speed * (0.2f + 0.8f * (e->host_->random() & 0xFFFF) / 65536.0f);
      Particle p{px, py, cosf(angle) * v, sinf(angle) * v, gravity, 0, 0, c, static_cast<uint8_t>(size)};
      p.life = p.full = std::max<int>(2, life / 2 + static_cast<int>(e->host_->random() % life) / 2);
      e->particles_.push_back(p);
    }
    return 0;
  }
  // Vonken doven uit: ze worden kleiner en doorzichtig, met een gloed eromheen
  static int parts(lua_State *L) {
    Engine *e = self(L);
    for (const Particle &p : e->particles_) {
      const float left = static_cast<float>(p.life) / p.full;
      const float r = std::max(0.4f, p.size * 0.5f * (0.45f + 0.55f * left));
      const int strength = std::clamp(static_cast<int>(left * 64), 5, 32);
      if (p.size >= 2)
        e->canvas_.glow(p.x, p.y, r * 3.5f, p.color, strength * 3 / 8);
      e->canvas_.disc(p.x, p.y, r - 0.5f + 0.25f, p.color, strength);
    }
    return 0;
  }
  static int parts_step(lua_State *L) {
    self(L)->step_particles_();
    return 0;
  }
  static int parts_clear(lua_State *L) {
    self(L)->particles_.clear();
    return 0;
  }

  static int rgb(lua_State *L) {
    const auto part = [L](int index) { return static_cast<uint32_t>(std::clamp(integer(L, index), 0, 255)); };
    uint16_t c = to_565(part(1) << 16 | part(2) << 8 | part(3));
    if (c == TRANSPARENT)
      c ^= 1;
    lua_pushinteger(L, RAW_COLOR | c);
    return 1;
  }
  // mixc(kleur, kleur, 0..1)
  static int mixc(lua_State *L) {
    const int alpha = std::clamp(to_int(luaL_checknumber(L, 3) * 32), 0, 32);
    lua_pushinteger(L, RAW_COLOR | mix(color(L, 1), color(L, 2), alpha));
    return 1;
  }
  // rnd() 0..1, rnd(n) 0..n
  static int rnd(lua_State *L) {
    lua_pushnumber(L, (self(L)->host_->random() & 0xFFFFFF) * (1.0f / 16777216) * luaL_optnumber(L, 1, 1));
    return 1;
  }
  // rndi(a, b) heel getal van a tot en met b
  static int rndi(lua_State *L) {
    const int a = integer(L, 1), b = integer(L, 2);
    lua_pushinteger(L, b <= a ? a : a + static_cast<int>(self(L)->host_->random() % static_cast<uint32_t>(b - a + 1)));
    return 1;
  }
  static int ticks(lua_State *L) {
    lua_pushinteger(L, self(L)->ticks_);
    return 1;
  }

  static uint32_t key_of(lua_State *L) {
    return value_key(luaL_checkstring(L, 1));
  }
  static int load_value(lua_State *L) {
    lua_pushinteger(L, self(L)->host_->load_value(key_of(L)));
    return 1;
  }
  static int store_value(lua_State *L) {
    self(L)->host_->store_value(key_of(L), integer(L, 2));
    return 0;
  }
  static int cart_count(lua_State *L) {
    lua_pushinteger(L, self(L)->cartridges_.size());
    return 1;
  }
  static int cart(lua_State *L) {
    Engine *e = self(L);
    const size_t index = integer(L, 1) - 1;
    if (index >= e->cartridges_.size())
      return 0;
    lua_pushstring(L, e->cartridges_[index].name.c_str());
    lua_pushlstring(L, e->cartridges_[index].source.data(), e->cartridges_[index].source.size());
    return 2;
  }
  static int quit(lua_State *L) {
    self(L)->quit_ = true;
    return 0;
  }
  static int launch(lua_State *L) {
    self(L)->host_->launch(luaL_checkstring(L, 1));
    self(L)->quit_ = true;
    return 0;
  }
  static int language(lua_State *L) {
    lua_pushstring(L, self(L)->language_);
    return 1;
  }
  static int note(lua_State *L) {
    lua_pushstring(L, self(L)->note_.c_str());
    return 1;
  }
  static int log(lua_State *L) {
    self(L)->host_->log(luaL_tolstring(L, 1, nullptr));
    return 0;
  }

  static void hook(lua_State *L, lua_Debug *) {
    Engine *e = self(L);
    if (e->host_->should_stop())
      luaL_error(L, "stopped");
    if (e->host_->micros() - e->call_start_ > CALL_LIMIT_US)
      luaL_error(L, "the game does not respond");
  }
  static int traceback(lua_State *L) {
    luaL_traceback(L, L, luaL_tolstring(L, 1, nullptr), 1);
    return 1;
  }
  static void *allocate(void *context, void *memory, size_t old_size, size_t new_size) {
    auto *e = static_cast<Engine *>(context);
    if (memory == nullptr)
      old_size = 0;  // Lua geeft dan een soort door, geen grootte
    if (new_size == 0) {
      e->memory_ -= old_size;
#ifdef USE_ESP32
      if (memory != nullptr && esp_ptr_internal(memory))
        e->internal_memory_ -= old_size;
#endif
      free(memory);
      return nullptr;
    }
    if (new_size > old_size && e->memory_ + new_size - old_size > MEMORY_LIMIT)
      return nullptr;
#ifdef USE_ESP32
    // Kleine stukjes (tabellen, functies) worden het meest gelezen: die staan in het snelle interne geheugen,
    // tot een vaste grens en zolang er voor de rest van het scherm genoeg overblijft
    const size_t was_internal = memory != nullptr && esp_ptr_internal(memory) ? old_size : 0;
    void *result = nullptr;
    if (new_size <= INTERNAL_BLOCK && e->internal_memory_ + new_size - was_internal <= INTERNAL_LIMIT &&
        heap_caps_get_free_size(MALLOC_CAP_INTERNAL) > INTERNAL_KEEP_FREE)
      result = heap_caps_realloc(memory, new_size, MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT);
    if (result == nullptr)
      result = heap_caps_realloc(memory, new_size, MALLOC_CAP_SPIRAM | MALLOC_CAP_8BIT);
    if (result != nullptr)
      e->internal_memory_ += (esp_ptr_internal(result) ? new_size : 0) - was_internal;
#else
    void *result = realloc(memory, new_size);
#endif
    if (result != nullptr)
      e->memory_ += new_size - old_size;
    return result;
  }
};

bool Engine::call_(const char *function, int arguments, int results) {
  lua_State *L = this->lua_;
  this->call_start_ = this->host_->micros();
#ifdef USE_ESP32
  if (this->hooked_.exchange(false))
    lua_sethook(L, nullptr, 0, 0);
#endif
  this->calling_ = true;
  lua_getglobal(L, function);
  lua_insert(L, -arguments - 1);
  const bool ok = lua_pcall(L, arguments, results, 0) == LUA_OK;
  this->calling_ = false;
  if (ok)
    return true;
  if (!this->host_->should_stop())
    this->host_->log(lua_tostring(L, -1));
  lua_pop(L, 1);
  return false;
}

// Een teller op elke opdracht kost Lua ongeveer 5 % van zijn snelheid. Daarom gaat hij pas aan als een aanroep te
// lang duurt; lua_sethook() mag daarvoor van buiten de lopende code komen.
void Engine::check_time() {
  if (!this->calling_ || this->hooked_)
    return;
  const uint32_t spent = this->host_->micros() - this->call_start_;
  if (spent > CALL_LIMIT_US || (spent > STOP_LIMIT_US && this->host_->should_stop())) {
    this->hooked_ = true;
    lua_sethook(this->lua_, Bindings::hook, LUA_MASKCOUNT, HOOK_INSTRUCTIONS);
  }
}

bool Engine::begin(std::vector<Cartridge> &&cartridges, const std::string &note) {
  this->end();
  this->cartridges_ = std::move(cartridges);
  this->note_ = note;
  this->particles_.reserve(PARTICLES);
  this->particles_.clear();
  this->quit_ = false;
  this->players_ = 1;
  this->ticks_ = 0;
  memset(this->previous_, 0, sizeof(this->previous_));
  memset(this->held_, 0, sizeof(this->held_));
  this->memory_ = 0;
  this->lua_ = lua_newstate(Bindings::allocate, this);
  if (this->lua_ == nullptr)
    return false;
  lua_State *L = this->lua_;
  *static_cast<Engine **>(lua_getextraspace(L)) = this;

  lua_pushcclosure(
      L,
      [](lua_State *L) -> int {
        static const luaL_Reg LIBRARIES[] = {{LUA_GNAME, luaopen_base},          {LUA_TABLIBNAME, luaopen_table},
                                             {LUA_STRLIBNAME, luaopen_string},   {LUA_MATHLIBNAME, luaopen_math},
                                             {LUA_COLIBNAME, luaopen_coroutine}, {nullptr, nullptr}};
        for (const luaL_Reg *library = LIBRARIES; library->func != nullptr; library++) {
          luaL_requiref(L, library->name, library->func, 1);
          lua_pop(L, 1);
        }
        using B = Bindings;
        static const luaL_Reg FUNCTIONS[] = {{"cls", B::cls},
                                             {"cam", B::cam},
                                             {"clip", B::clip},
                                             {"rect", B::rect},
                                             {"rectf", B::rectf},
                                             {"box", B::box},
                                             {"shade", B::shade},
                                             {"circ", B::circ},
                                             {"circf", B::circf},
                                             {"ball", B::ball},
                                             {"glow", B::glow},
                                             {"line", B::line},
                                             {"tri", B::tri},
                                             {"pset", B::pset},
                                             {"grad", B::grad},
                                             {"text", B::text},
                                             {"textw", B::textw},
                                             {"sprite", B::new_sprite},
                                             {"spr", B::spr},
                                             {"grab", B::grab},
                                             {"sprr", B::sprr},
                                             {"map", B::new_map},
                                             {"mget", B::mget},
                                             {"mset", B::mset},
                                             {"mdraw", B::mdraw},
                                             {"btn", B::btn},
                                             {"btnp", B::btnp},
                                             {"btnr", B::btnr},
                                             {"stick", B::stick},
                                             {"touch", B::touch},
                                             {"touchpad", B::touchpad},
                                             {"touch_mode", B::touch_mode},
                                             {"players", B::players},
                                             {"gamepads", B::gamepads},
                                             {"sfx", B::sfx},
                                             {"hush", B::hush},
                                             {"burst", B::burst},
                                             {"parts", B::parts},
                                             {"_parts_step", B::parts_step},
                                             {"_parts_clear", B::parts_clear},
                                             {"rgb", B::rgb},
                                             {"mixc", B::mixc},
                                             {"rnd", B::rnd},
                                             {"rndi", B::rndi},
                                             {"ticks", B::ticks},
                                             {"_load", B::load_value},
                                             {"_store", B::store_value},
                                             {"_carts", B::cart_count},
                                             {"_cart", B::cart},
                                             {"_quit", B::quit},
                                             {"_launch", B::launch},
                                             {"_note", B::note},
                                             {"_language", B::language},
                                             {"log", B::log},
                                             {"_traceback", B::traceback},
                                             {nullptr, nullptr}};
        lua_pushglobaltable(L);
        luaL_setfuncs(L, FUNCTIONS, 0);
        static const char *const BUTTONS[] = {"LEFT", "RIGHT", "UP", "DOWN", "A",     "B",
                                              "X",    "Y",     "L",  "R",    "START", "SELECT"};
        lua_pushinteger(L, RAW_COLOR | TRANSPARENT);
        lua_setglobal(L, "CLEAR");
        for (int i = 0; i < 12; i++) {
          lua_pushinteger(L, i);
          lua_setfield(L, -2, BUTTONS[i]);
        }
        for (const char *type : {SPRITE_TYPE, MAP_TYPE}) {
          luaL_newmetatable(L, type);
          if (type == SPRITE_TYPE) {
            lua_pushcfunction(L, B::sprite_gone);
            lua_setfield(L, -2, "__gc");
          }
          lua_pop(L, 1);
        }
        return 0;
      },
      0);
#ifndef USE_ESP32
  lua_sethook(L, Bindings::hook, LUA_MASKCOUNT, HOOK_INSTRUCTIONS);
#endif
  this->hooked_ = false;
  this->kept_bytes_ = 0;
  this->call_start_ = this->host_->micros();
  this->calling_ = true;
  if (lua_pcall(L, 0, 0, 0) != LUA_OK || luaL_loadbuffer(L, KERNEL_LUA, strlen(KERNEL_LUA), "=kern") != LUA_OK ||
      lua_pcall(L, 0, 0, 0) != LUA_OK) {
    this->calling_ = false;
    this->host_->log(lua_tostring(L, -1));
    this->end();
    return false;
  }
  this->calling_ = false;
  lua_gc(L, LUA_GCGEN, 0, 0);
  return true;
}

void Engine::end() {
  if (this->lua_ != nullptr)
    lua_close(this->lua_);
  this->lua_ = nullptr;
  this->canvas_.reset();
  std::vector<Cartridge>().swap(this->cartridges_);
  decltype(this->particles_)().swap(this->particles_);
  this->silence_ = true;
}

void Engine::start(const char *name, int mode, int level) {
  lua_pushstring(this->lua_, name);
  lua_pushinteger(this->lua_, mode);
  lua_pushinteger(this->lua_, level);
  this->call_("_start", 3, 0);
}

void Engine::set_paused(bool paused) {
  lua_pushboolean(this->lua_, paused);
  this->call_("_set_pause", 1, 0);
}

bool Engine::frame(const Input &input, int updates) {
  if (this->lua_ == nullptr)
    return false;
  this->input_ = input;
  this->canvas_.begin();
  for (int i = 0; i < updates && !this->quit_; i++) {
    for (int p = 0; p < PLAYERS; p++) {
      for (int b = 0; b < 12; b++) {
        uint16_t &held = this->held_[p][b];
        held = (input.pads[p].buttons >> b & 1) ? std::min(held + 1, 60000) : 0;
      }
    }
    this->ticks_++;
    if (!this->call_("_update", 0, 0))
      return false;
    for (int p = 0; p < PLAYERS; p++)
      this->previous_[p] = input.pads[p].buttons;
    this->previous_touch_ = input.touch_down;
  }
  if (this->quit_ || !this->call_("_draw", 0, 0))
    return false;
  if (input.touch_mode && this->touch_pad_)
    this->draw_touch_pad_();
  if (input.cursor) {
    Canvas &c = this->canvas_;
    c.set_clip(0, 0, WIDTH, HEIGHT);
    c.set_camera(0, 0);
    const float x = input.touch_x, y = input.touch_y;
    c.triangle(x - 1, y - 2, x - 1, y + 12, x + 9, y + 9, 0);
    c.triangle(x, y, x, y + 10, x + 7, y + 7.5f, 0xFFFF);
  }
  return true;
}

// ── Geluid ──────────────────────────────────────────────────────────────────

void Engine::audio(int16_t *out, size_t count) {
  if (this->silence_.exchange(false)) {
    for (auto &voice : this->voices_)
      voice.left = 0;
    this->queue_head_ = this->queue_tail_.load();
  }
  uint32_t head = this->queue_head_;
  while (head != this->queue_tail_) {
    // Een vrije stem, anders de stem die het eerst klaar is
    Sound *best = &this->voices_[0];
    for (auto &voice : this->voices_) {
      if (voice.left < best->left)
        best = &voice;
    }
    *best = this->queue_[head % SOUND_QUEUE];
    this->queue_head_ = ++head;
  }
  memset(out, 0, count * sizeof(int16_t));
  for (auto &voice : this->voices_) {
    const size_t n = std::min<size_t>(count, voice.left);
    for (size_t i = 0; i < n; i++) {
      float value;
      switch (voice.wave) {
        case 0:
          value = voice.phase < 0.5f ? 0.7f : -0.7f;
          break;
        case 1:
          value = voice.phase < 0.5f ? voice.phase * 4 - 1 : 3 - voice.phase * 4;
          break;
        case 2:
          value = voice.phase * 2 - 1;
          break;
        case 3:
          value = static_cast<int32_t>(voice.noise) * (1.0f / 2147483648.0f);
          break;
        default:
          value = sinf(voice.phase * 6.2831853f);
          break;
      }
      out[i] = static_cast<int16_t>(std::clamp<int>(out[i] + static_cast<int>(value * voice.volume), -32767, 32767));
      voice.phase += voice.step;
      if (voice.phase >= 1) {
        voice.phase -= 1;
        next_random(voice.noise);
      }
      voice.step = std::max(voice.step + voice.slide, 0.00001f);
      voice.volume -= voice.fade;
    }
    voice.left -= n;
  }
}

}  // namespace esphome::arcade
