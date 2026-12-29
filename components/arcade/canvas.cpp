#include "canvas.h"

// ESPHome bouwt op grootte; hier telt alleen snelheid
#pragma GCC optimize("O3")

#include "font_data.h"

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <cstring>

#ifdef USE_ESP32
#include <esp_heap_caps.h>
#endif

namespace esphome::arcade {

uint32_t Op::hash() const {
  uint32_t words[12];
  memcpy(words, static_cast<const void *>(this), 12);
  memcpy(words + 3, this->i, 36);
  uint32_t h = 2166136261u;
  for (const uint32_t word : words) {
    h = (h ^ word) * 0x9E3779B1u;
    h ^= h >> 15;
  }
  return h;
}

static constexpr size_t MAX_OPS = 12000;

static void *allocate(size_t size) {
#ifdef USE_ESP32
  return heap_caps_aligned_alloc(64, size, MALLOC_CAP_SPIRAM | MALLOC_CAP_8BIT);
#else
  return malloc(size);
#endif
}
static int to_int(float v) { return static_cast<int>(floorf(v)); }

static inline uint16_t mix(uint16_t a, uint16_t b, int alpha) {
  // alpha 0..32: hoeveel van b
  const uint32_t aa = (a | static_cast<uint32_t>(a) << 16) & 0x07E0F81F;
  const uint32_t bb = (b | static_cast<uint32_t>(b) << 16) & 0x07E0F81F;
  const uint32_t m = (aa + (((bb - aa) * alpha) >> 5)) & 0x07E0F81F;
  return static_cast<uint16_t>(m | m >> 16);
}

static void fill_pair(uint16_t *to, int count, uint16_t even, uint16_t odd) {
  if (count > 0 && (reinterpret_cast<uintptr_t>(to) & 2) != 0) {
    *to++ = even;
    std::swap(even, odd);
    count--;
  }
  const uint32_t word = even | static_cast<uint32_t>(odd) << 16;
  auto *words = reinterpret_cast<uint32_t *>(to);
  for (; count >= 8; count -= 8, words += 4) {
    words[0] = word;
    words[1] = word;
    words[2] = word;
    words[3] = word;
  }
  for (; count >= 2; count -= 2)
    *words++ = word;
  if (count > 0)
    *reinterpret_cast<uint16_t *>(words) = even;
}

// ── Lijst ───────────────────────────────────────────────────────────────────

void Canvas::reset() {
  // Echt teruggeven, niet alleen leegmaken: anders blijft het interne geheugen in stukjes achter en past een
  // volgende keer de speltaak er niet meer in
  std::vector<Op>().swap(this->ops_);
  for (auto &strip : this->strips_) {
    std::vector<uint16_t>().swap(strip.ops);
    std::fill(std::begin(strip.hashes), std::end(strip.hashes), 1);
  }
  for (Image **list : {&this->discarded_, &this->old_}) {
    while (*list != nullptr) {
      Image *image = *list;
      *list = image->next;
      this->free_image_(image);
    }
  }
  for (auto &set : this->glyphs_) {
    if (set == nullptr)
      continue;
    for (int i = 0; i < FONT_COUNT; i++) {
      if (set[i] != nullptr)
        this->free_image_(set[i]);
    }
    free(set);
    set = nullptr;
  }
}

void Canvas::begin() {
  while (this->discarded_ != nullptr) {
    Image *image = this->discarded_;
    this->discarded_ = image->next;
    this->free_image_(image);
  }
  this->camera_x_ = this->camera_y_ = 0;
  this->set_clip(0, 0, WIDTH, HEIGHT);
  this->clear(0);
}

void Canvas::set_clip(int x0, int y0, int x1, int y1) {
  this->clip_x0_ = std::clamp(x0, 0, WIDTH) * ZOOM;
  this->clip_y0_ = std::clamp(y0, 0, HEIGHT) * ZOOM;
  this->clip_x1_ = std::clamp(x1 * ZOOM, this->clip_x0_, SCREEN_WIDTH);
  this->clip_y1_ = std::clamp(y1 * ZOOM, this->clip_y0_, SCREEN_HEIGHT);
}

// Op hele schermpunten, anders krijgen tegels naden
void Canvas::set_camera(float x, float y) {
  this->camera_x_ = floorf(x * ZOOM) / ZOOM;
  this->camera_y_ = floorf(y * ZOOM) / ZOOM;
}

// covers: elk punt van het vak krijgt een nieuwe kleur, wat eronder ligt doet niet meer mee
void Canvas::add_(Op &op, float x0, float y0, float x1, float y1, bool covers) {
  if (!(x1 > this->clip_x0_ && x0 < this->clip_x1_ && y1 > this->clip_y0_ && y0 < this->clip_y1_))
    return;
  op.x0 = std::max(to_int(std::max(x0, -1.0f)), this->clip_x0_);
  op.y0 = std::max(to_int(std::max(y0, -1.0f)), this->clip_y0_);
  op.x1 = std::min(static_cast<int>(ceilf(std::min(x1, 2000.0f))), this->clip_x1_);
  op.y1 = std::min(static_cast<int>(ceilf(std::min(y1, 2000.0f))), this->clip_y1_);
  if (op.x0 >= op.x1 || op.y0 >= op.y1 || op.alpha == 0 || this->ops_.size() >= MAX_OPS)
    return;
  covers = covers && op.alpha == 32 && op.x0 == 0 && op.x1 == SCREEN_WIDTH;
  const uint32_t hash = op.hash();
  const auto index = static_cast<uint16_t>(this->ops_.size());
  this->ops_.push_back(op);
  for (int s = op.y0 / STRIP_ROWS; s <= (op.y1 - 1) / STRIP_ROWS; s++) {
    Strip &strip = this->strips_[s];
    if (covers && op.y0 <= s * STRIP_ROWS && op.y1 >= (s + 1) * STRIP_ROWS) {
      strip.ops.clear();
      std::fill(std::begin(strip.hashes), std::end(strip.hashes), 1);
    }
    strip.ops.push_back(index);
    for (int cell = op.x0 / CELL_WIDTH; cell <= (op.x1 - 1) / CELL_WIDTH; cell++) {
      uint32_t &mixed = strip.hashes[cell];
      mixed = (mixed ^ hash) * 0x9E3779B1u;
      mixed ^= mixed >> 15;
    }
  }
}

void Canvas::clear(uint16_t color) {
  this->ops_.clear();
  this->camera_x_ = this->camera_y_ = 0;
  this->set_clip(0, 0, WIDTH, HEIGHT);
  Op op(FILL, color, 32);
  this->add_(op, 0, 0, SCREEN_WIDTH, SCREEN_HEIGHT, true);
}

void Canvas::fill(float x, float y, float w, float h, uint16_t color, int alpha) {
  const float x0 = floorf((x - this->camera_x_) * ZOOM), y0 = floorf((y - this->camera_y_) * ZOOM);
  Op op(FILL, color, alpha);
  this->add_(op, x0, y0, x0 + floorf(w * ZOOM), y0 + floorf(h * ZOOM), true);
}

void Canvas::box(float x, float y, float w, float h, float radius, uint16_t color, int alpha) {
  const float x0 = floorf((x - this->camera_x_) * ZOOM), y0 = floorf((y - this->camera_y_) * ZOOM);
  const float x1 = x0 + floorf(w * ZOOM), y1 = y0 + floorf(h * ZOOM);
  const float r = std::min({radius * ZOOM, (x1 - x0) / 2, (y1 - y0) / 2});
  Op op(BOX, color, alpha);
  op.f[0] = x0;
  op.f[1] = y0;
  op.f[2] = x1;
  op.f[3] = y1;
  op.f[4] = r;
  if (r < 1)
    op.kind = FILL;
  this->add_(op, x0, y0, x1, y1);
}

void Canvas::gradient(float x, float y, float w, float h, uint16_t top, uint16_t bottom) {
  const float x0 = floorf((x - this->camera_x_) * ZOOM), y0 = floorf((y - this->camera_y_) * ZOOM);
  Op op(GRADIENT, top, 32);
  op.i[0] = static_cast<int>(y0);
  op.i[1] = static_cast<int>(floorf(h * ZOOM));
  op.i[2] = bottom;
  this->add_(op, x0, y0, x0 + floorf(w * ZOOM), y0 + op.i[1], true);
}

// Een punt van het spel is een vak van 2x2: het midden ligt een schermpunt verder. Kwart punten zijn fijn genoeg.
static float center(float v) { return roundf((v * ZOOM + 1) * 4) / 4; }

static void round_shape(Op &op, float x, float y, float r) {
  op.f[0] = center(x);
  op.f[1] = center(y);
  op.f[2] = r;
}

void Canvas::disc(float x, float y, float radius, uint16_t color, int alpha) {
  if (radius < 0 || radius > 4000)
    return;
  Op op(DISC, color, alpha);
  const float r = radius * ZOOM + 1;
  round_shape(op, x - this->camera_x_, y - this->camera_y_, r);
  this->add_(op, op.f[0] - r - 1, op.f[1] - r - 1, op.f[0] + r + 1, op.f[1] + r + 1);
}

void Canvas::ring(float x, float y, float radius, uint16_t color, int alpha) {
  if (radius < 0 || radius > 4000)
    return;
  Op op(RING, color, alpha);
  const float r = radius * ZOOM + 1;
  round_shape(op, x - this->camera_x_, y - this->camera_y_, r);
  op.f[3] = std::max(0.0f, r - ZOOM);
  this->add_(op, op.f[0] - r - 1, op.f[1] - r - 1, op.f[0] + r + 1, op.f[1] + r + 1);
}

void Canvas::ball(float x, float y, float radius, uint16_t color) {
  if (radius < 0 || radius > 1000)
    return;
  Op op(BALL, color, 32);
  const float r = radius * ZOOM + 1;
  round_shape(op, x - this->camera_x_, y - this->camera_y_, r);
  this->add_(op, op.f[0] - r - 1, op.f[1] - r - 1, op.f[0] + r + 1, op.f[1] + r + 1);
}

void Canvas::glow(float x, float y, float radius, uint16_t color, int alpha) {
  if (radius <= 0 || radius > 1000)
    return;
  Op op(GLOW, color, alpha);
  const float r = radius * ZOOM;
  round_shape(op, x - this->camera_x_, y - this->camera_y_, r);
  this->add_(op, op.f[0] - r, op.f[1] - r, op.f[0] + r, op.f[1] + r);
}

void Canvas::line(float x0, float y0, float x1, float y1, float thickness, uint16_t color, int alpha) {
  x0 -= this->camera_x_;
  x1 -= this->camera_x_;
  y0 -= this->camera_y_;
  y1 -= this->camera_y_;
  if (!(fabsf(x0) < 8000 && fabsf(x1) < 8000 && fabsf(y0) < 8000 && fabsf(y1) < 8000))
    return;
  const float t = std::max(1.0f, floorf(thickness)), half = floorf(t / 2);
  if (floorf(x0) == floorf(x1) || floorf(y0) == floorf(y1)) {
    // Recht: precies op de punten
    const float left = floorf(std::min(x0, x1) * ZOOM) - half * ZOOM, right = floorf(std::max(x0, x1) * ZOOM) - half * ZOOM;
    const float top = floorf(std::min(y0, y1) * ZOOM) - half * ZOOM, bottom = floorf(std::max(y0, y1) * ZOOM) - half * ZOOM;
    Op op(FILL, color, alpha);
    this->add_(op, left, top, right + t * ZOOM, bottom + t * ZOOM);
    return;
  }
  const float shift = t / 2 - half - 0.5f;
  Op op(LINE, color, alpha);
  op.f[0] = center(x0 + shift);
  op.f[1] = center(y0 + shift);
  op.f[2] = center(x1 + shift) - op.f[0];
  op.f[3] = center(y1 + shift) - op.f[1];
  op.f[4] = t * ZOOM / 2;
  const float length = sqrtf(op.f[2] * op.f[2] + op.f[3] * op.f[3]);
  op.f[5] = length;
  const float r = op.f[4] + 1;
  this->add_(op, op.f[0] + std::min(0.0f, op.f[2]) - r, op.f[1] + std::min(0.0f, op.f[3]) - r,
             op.f[0] + std::max(0.0f, op.f[2]) + r, op.f[1] + std::max(0.0f, op.f[3]) + r);
}

// Per rand: afstand tot de lijn, naar binnen positief. Een punt naar buiten, zodat driehoeken die tegen elkaar liggen
// geen naad laten zien.
void Canvas::triangle(float x0, float y0, float x1, float y1, float x2, float y2, uint16_t color) {
  float px[3] = {center(x0 - this->camera_x_), center(x1 - this->camera_x_), center(x2 - this->camera_x_)};
  float py[3] = {center(y0 - this->camera_y_), center(y1 - this->camera_y_), center(y2 - this->camera_y_)};
  const float area = (px[1] - px[0]) * (py[2] - py[0]) - (px[2] - px[0]) * (py[1] - py[0]);
  if (!(fabsf(area) > 0.5f && fabsf(area) < 1e8f)) {
    return;
  }
  Op op(TRIANGLE, color, 32);
  for (int i = 0; i < 3; i++) {
    const int j = (i + 1) % 3;
    float a = py[i] - py[j], b = px[j] - px[i];
    const float scale = (area > 0 ? 1.0f : -1.0f) / std::max(0.01f, sqrtf(a * a + b * b));
    a *= scale;
    b *= scale;
    op.f[i * 3] = a;
    op.f[i * 3 + 1] = b;
    op.f[i * 3 + 2] = 1.0f - a * px[i] - b * py[i];
  }
  this->add_(op, std::min({px[0], px[1], px[2]}) - 1, std::min({py[0], py[1], py[2]}) - 1,
             std::max({px[0], px[1], px[2]}) + 1, std::max({py[0], py[1], py[2]}) + 1);
}

void Canvas::image(const Image *image, float x, float y, int flip, int zoom, int32_t tint) {
  const float x0 = floorf((x - this->camera_x_) * ZOOM), y0 = floorf((y - this->camera_y_) * ZOOM);
  if (!(fabsf(x0) < 16000 && fabsf(y0) < 16000))
    return;
  Op op(IMAGE, tint >= 0 ? tint : 0, 32);
  op.i[0] = static_cast<int>(x0);
  op.i[1] = static_cast<int>(y0);
  op.i[2] = flip & 3;
  op.i[3] = zoom;
  op.i[4] = image->id;
  op.i[5] = tint >= 0;
  op.image = image;
  this->add_(op, x0, y0, x0 + image->w * zoom, y0 + image->h * zoom, image->alpha == nullptr);
}

void Canvas::image_rotated(const Image *image, float cx, float cy, float angle, float zoom, int32_t tint) {
  if (!(zoom > 0.02f && zoom < 40))
    return;
  cx = roundf((cx - this->camera_x_) * ZOOM * 4) / 4;
  cy = roundf((cy - this->camera_y_) * ZOOM * 4) / 4;
  const float c = cosf(angle), s = sinf(angle);
  const float hw = image->w * 0.5f, hh = image->h * 0.5f;
  const float ex = (fabsf(c) * hw + fabsf(s) * hh) * zoom + 1, ey = (fabsf(s) * hw + fabsf(c) * hh) * zoom + 1;
  Op op(ROTATED, tint >= 0 ? tint : 0, 32);
  op.f[0] = cx;
  op.f[1] = cy;
  op.f[2] = c / zoom;
  op.f[3] = s / zoom;
  op.i[4] = image->id;
  op.i[5] = tint >= 0;
  op.image = image;
  this->add_(op, cx - ex, cy - ey, cx + ex, cy + ey);
}

float Canvas::text(const char *text, float x, float y, int scale, uint16_t color, bool draw) {
  int at = 0;  // in schermpunten bij schaal 1
  const float left = floorf((x - this->camera_x_) * ZOOM), top = floorf((y - this->camera_y_) * ZOOM);
  for (const auto *p = reinterpret_cast<const uint8_t *>(text); *p != 0; p++) {
    unsigned code = *p;
    if (code == 0xC2 && p[1] != 0) {
      code = *++p;
    } else if (code == 0xC3 && p[1] != 0) {
      code = *++p + 0x40;
    } else if (code >= 0x80) {
      continue;
    }
    int index;
    if (code >= 32 && code < 127) {
      index = code - 32;
    } else if (code >= 0xA0 && code < 0x100) {
      index = code - 0xA0 + 95;
    } else {
      continue;
    }
    const float px = left + at * scale;
    if (draw && px < this->clip_x1_ && px + 30 * scale > this->clip_x0_ && fabsf(top) < 8000) {
      const Image *glyph = this->glyph_(index, scale);
      if (glyph != nullptr && glyph->w > 0) {
        const auto &g = scale == 1 ? FONT_SMALL[index] : FONT_BIG[index];
        const float gx = px + (scale <= 2 ? g.x : floorf(g.x * scale * 0.5f)),
                    gy = top + (scale <= 2 ? g.y : floorf(g.y * scale * 0.5f));
        Op op(IMAGE, color, 32);
        op.i[0] = static_cast<int>(gx);
        op.i[1] = static_cast<int>(gy);
        op.i[3] = 1;
        op.i[4] = glyph->id;
        op.i[5] = 1;
        op.image = glyph;
        this->add_(op, gx, gy, gx + glyph->w, gy + glyph->h);
      }
    }
    at += FONT_ADVANCE[index];
  }
  return at * scale / static_cast<float>(ZOOM);
}

// ── Plaatjes ────────────────────────────────────────────────────────────────

Image *Canvas::new_image_(int w, int h, bool pixels, bool alpha) {
  const size_t points = (static_cast<size_t>(w) * h + 3) & ~size_t{3};
  const size_t header = (sizeof(Image) + 15) & ~size_t{15};
  auto *memory = static_cast<uint8_t *>(allocate(header + (pixels ? points * 2 : 0) + (alpha ? points : 0)));
  if (memory == nullptr)
    return nullptr;
  auto *image = reinterpret_cast<Image *>(memory);
  *image = {++this->next_id_, static_cast<int16_t>(w), static_cast<int16_t>(h), nullptr, nullptr, nullptr};
  if (pixels)
    image->pixels = reinterpret_cast<uint16_t *>(memory + header);
  if (alpha)
    image->alpha = memory + header + (pixels ? points * 2 : 0);
  this->image_bytes_ += points * ((pixels ? 2 : 0) + (alpha ? 1 : 0));
  return image;
}

void Canvas::free_image_(Image *image) {
  const size_t points = (static_cast<size_t>(image->w) * image->h + 3) & ~size_t{3};
  this->image_bytes_ -= points * ((image->pixels != nullptr ? 2 : 0) + (image->alpha != nullptr ? 1 : 0));
  free(image);
}

void Canvas::discard(Image *image) {
  if (image == nullptr)
    return;
  image->next = this->discarded_;
  this->discarded_ = image;
}

// Letters staan op twee maten in flash; grotere komen uit de grootste, met weer een scherpe rand
const Image *Canvas::glyph_(int index, int scale) {
  scale = std::clamp(scale, 1, GLYPH_SCALES);
  Image **&set = this->glyphs_[scale - 1];
  if (set == nullptr) {
    set = static_cast<Image **>(calloc(FONT_COUNT, sizeof(Image *)));
    if (set == nullptr)
      return nullptr;
  }
  if (set[index] != nullptr)
    return set[index];
  const FontGlyph &g = scale == 1 ? FONT_SMALL[index] : FONT_BIG[index];
  const uint8_t *bits = g.w == 0 ? nullptr : scale == 1 ? FONT_SMALL_DATA + g.offset : font_big_data(g.offset);
  const auto at = [&](int x, int y) {
    if (x < 0 || y < 0 || x >= g.w || y >= g.h)
      return 0;
    const int i = y * ((g.w + 1) / 2) * 2 + x;
    return (bits[i / 2] >> (i & 1 ? 4 : 0) & 15);
  };
  const float zoom = scale <= 2 ? 1.0f : scale * 0.5f;
  const int w = static_cast<int>(ceilf(g.w * zoom)), h = static_cast<int>(ceilf(g.h * zoom));
  Image *image = this->new_image_(w, h, false, true);
  if (image == nullptr)
    return nullptr;
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      float value;
      if (scale <= 2) {
        value = at(x, y) / 15.0f;
      } else {
        const float sx = (x + 0.5f) / zoom - 0.5f, sy = (y + 0.5f) / zoom - 0.5f;
        const int ix = to_int(sx), iy = to_int(sy);
        const float fx = sx - ix, fy = sy - iy;
        value = ((at(ix, iy) * (1 - fx) + at(ix + 1, iy) * fx) * (1 - fy) +
                 (at(ix, iy + 1) * (1 - fx) + at(ix + 1, iy + 1) * fx) * fy) / 15.0f;
        value = std::clamp((value - 0.5f) * zoom + 0.5f, 0.0f, 1.0f);
      }
      image->alpha[y * w + x] = static_cast<uint8_t>(value * 32 + 0.5f);
    }
  }
  return set[index] = image;
}

// Scale2x: verdubbelt en maakt van trapjes schuine lijnen, zonder nieuwe kleuren
static void scale2x(const uint16_t *from, int w, int h, uint16_t *to) {
  for (int y = 0; y < h; y++) {
    const uint16_t *row = from + y * w, *up = y > 0 ? row - w : row, *down = y < h - 1 ? row + w : row;
    uint16_t *a = to + y * 4 * w, *b = a + 2 * w;
    for (int x = 0; x < w; x++) {
      const uint16_t e = row[x], n = up[x], s = down[x], l = x > 0 ? row[x - 1] : e, r = x < w - 1 ? row[x + 1] : e;
      const bool any = n != s && l != r;
      *a++ = any && l == n ? l : e;
      *a++ = any && n == r ? r : e;
      *b++ = any && l == s ? l : e;
      *b++ = any && s == r ? r : e;
    }
  }
}

Image *Canvas::smooth(const uint16_t *pixels, int w, int h, int scale) {
  const int target = scale * ZOOM;
  // Eerst minstens twee keer zo groot als nodig, dan verkleinen: dat geeft de zachte rand
  int size = 1;
  uint16_t *large = nullptr;
  while (size < target * 2 && w * size * 2 * h * size * 2 <= 1 << 20) {
    auto *next = static_cast<uint16_t *>(allocate(static_cast<size_t>(w) * h * size * size * 4 * 2));
    if (next == nullptr)
      break;
    scale2x(large != nullptr ? large : pixels, w * size, h * size, next);
    free(large);
    large = next;
    size *= 2;
  }
  const uint16_t *source = large != nullptr ? large : pixels;
  const int tw = w * target, th = h * target, sw = w * size;
  Image *image = this->new_image_(tw, th, true, true);
  if (image != nullptr) {
    const int samples = size == target * 2 ? 2 : 3;
    bool opaque = true;
    for (int y = 0; y < th; y++) {
      for (int x = 0; x < tw; x++) {
        int count = 0, r = 0, g = 0, b = 0;
        for (int j = 0; j < samples; j++) {
          const int sy = (y * samples * 2 + j * 2 + 1) * size / (target * samples * 2);
          for (int i = 0; i < samples; i++) {
            const uint16_t c = source[sy * sw + (x * samples * 2 + i * 2 + 1) * size / (target * samples * 2)];
            if (c == TRANSPARENT)
              continue;
            count++;
            r += c >> 11;
            g += c >> 5 & 63;
            b += c & 31;
          }
        }
        const int half = count / 2;
        image->pixels[y * tw + x] =
            count == 0 ? 0 : ((r + half) / count) << 11 | ((g + half) / count) << 5 | ((b + half) / count);
        const int alpha = count * 32 / (samples * samples);
        image->alpha[y * tw + x] = alpha;
        opaque &= alpha == 32;
      }
    }
    if (opaque) {
      // De dekking is overbodig; het geheugen daarvan blijft bij het plaatje horen
      this->image_bytes_ -= (static_cast<size_t>(tw) * th + 3) & ~size_t{3};
      image->alpha = nullptr;
    }
  }
  free(large);
  return image;
}

Image *Canvas::grab(int x, int y, int w, int h, bool transparent) {
  x *= ZOOM;
  y *= ZOOM;
  w *= ZOOM;
  h *= ZOOM;
  Image *image = this->new_image_(w, h, true, transparent);
  auto *rows = static_cast<uint16_t *>(allocate(SCREEN_WIDTH * STRIP_ROWS * 2 * (transparent ? 2 : 1)));
  if (image == nullptr || rows == nullptr) {
    if (image != nullptr)
      this->free_image_(image);
    free(rows);
    return nullptr;
  }
  uint16_t *white = rows + SCREEN_WIDTH * STRIP_ROWS;
  for (int s = y / STRIP_ROWS; s <= (y + h - 1) / STRIP_ROWS; s++) {
    // Doorzichtig: op zwart en op wit tekenen. Het verschil zegt hoeveel van de achtergrond te zien is.
    this->render_(s, x, x + w, rows, transparent ? 0 : TRANSPARENT, true);
    if (transparent)
      this->render_(s, x, x + w, white, 0xFFFF, true);
    for (int row = std::max(y, s * STRIP_ROWS); row < std::min(y + h, (s + 1) * STRIP_ROWS); row++) {
      const uint16_t *black = rows + (row - s * STRIP_ROWS) * SCREEN_WIDTH + x;
      uint16_t *to = image->pixels + (row - y) * w;
      if (!transparent) {
        memcpy(to, black, w * 2);
        continue;
      }
      const uint16_t *light = white + (row - s * STRIP_ROWS) * SCREEN_WIDTH + x;
      uint8_t *alpha = image->alpha + (row - y) * w;
      for (int i = 0; i < w; i++) {
        const int a = 63 - std::max(0, (light[i] >> 5 & 63) - (black[i] >> 5 & 63));
        alpha[i] = (a * 32 + 31) / 63;
        if (alpha[i] >= 31) {
          alpha[i] = 32;
          to[i] = black[i];
        } else if (alpha[i] <= 1) {
          alpha[i] = 0;
          to[i] = 0;
        } else {
          to[i] = std::min(31, (black[i] >> 11) * 63 / a) << 11 | std::min(63, (black[i] >> 5 & 63) * 63 / a) << 5 |
                  std::min(31, (black[i] & 31) * 63 / a);
        }
      }
    }
  }
  free(rows);
  return image;
}

// ── Uitrekenen ──────────────────────────────────────────────────────────────

static inline void blend_span(uint16_t *row, int x0, int x1, uint16_t color, int alpha) {
  if (alpha >= 32) {
    if (x1 > x0)
      fill_pair(row + x0, x1 - x0, color, color);
    return;
  }
  for (int x = x0; x < x1; x++)
    row[x] = mix(row[x], color, alpha);
}

static inline void cover(uint16_t *row, int x, uint16_t color, float coverage, int alpha) {
  if (coverage <= 0)
    return;
  const int a = coverage >= 1 ? alpha : static_cast<int>(coverage * alpha + 0.5f);
  row[x] = a >= 32 ? color : mix(row[x], color, a);
}

// Een rij van een cirkel, of van een vak met ronde hoeken: left en right zijn dan de middens van die hoeken
static void round_row(uint16_t *row, const Op &op, float left, float right, float dy, float r) {
  const float outer = (r + 0.5f) * (r + 0.5f) - dy * dy;
  if (outer <= 0)
    return;
  const float wide = sqrtf(outer), inner = (r - 0.5f) * (r - 0.5f) - dy * dy;
  const int from = std::max<int>(op.x0, to_int(left - wide)), to = std::min<int>(op.x1, to_int(right + wide) + 1);
  int solid_from, solid_to;
  if (r > 0.5f && inner > 0) {
    const float narrow = sqrtf(inner);
    solid_from = static_cast<int>(ceilf(left - narrow - 0.5f));
    solid_to = to_int(right + narrow - 0.5f) + 1;
  } else {
    solid_from = solid_to = to_int((left + right) / 2);
  }
  const int middle_from = std::clamp(solid_from, from, std::max(from, to)), middle_to = std::clamp(solid_to, middle_from, std::max(middle_from, to));
  const auto edge = [&](int a, int b) {
    for (int x = a; x < b; x++) {
      const float px = x + 0.5f;
      const float dx = px < left ? left - px : px > right ? px - right : 0;
      cover(row, x, op.color, r + 0.5f - sqrtf(dx * dx + dy * dy), op.alpha);
    }
  };
  edge(from, middle_from);
  blend_span(row, middle_from, middle_to, op.color, op.alpha);
  edge(middle_to, to);
}

static void ring_row(uint16_t *row, const Op &op, float dy) {
  const float cx = op.f[0], ro = op.f[2] + 0.5f, ri = op.f[3] - 0.5f;
  const float outer = ro * ro - dy * dy;
  if (outer <= 0)
    return;
  const float wide = sqrtf(outer), hole = ri > 0 && ri * ri > dy * dy ? sqrtf(ri * ri - dy * dy) : 0;
  const auto part = [&](float a, float b) {
    const int from = std::max<int>(op.x0, to_int(a)), to = std::min<int>(op.x1, to_int(b) + 1);
    for (int x = from; x < to; x++) {
      const float dx = x + 0.5f - cx, d = sqrtf(dx * dx + dy * dy);
      cover(row, x, op.color, std::min(ro - d, d - ri), op.alpha);
    }
  };
  if (hole > 1) {
    part(cx - wide, cx - hole);
    part(std::max(cx + hole, floorf(cx - hole) + 1), cx + wide);
  } else {
    part(cx - wide, cx + wide);
  }
}

static void ball_row(uint16_t *row, const Op &op, float dy) {
  const float cx = op.f[0], r = op.f[2], outer = (r + 0.5f) * (r + 0.5f) - dy * dy;
  if (outer <= 0)
    return;
  const float wide = sqrtf(outer), scale = 1 / r;
  const int from = std::max<int>(op.x0, to_int(cx - wide)), to = std::min<int>(op.x1, to_int(cx + wide) + 1);
  for (int x = from; x < to; x++) {
    const float dx = x + 0.5f - cx, d2 = dx * dx + dy * dy;
    // Afstand tot de lichtste plek, linksboven van het midden
    const float lx = dx * scale + 0.35f, ly = dy * scale + 0.4f, light = lx * lx + ly * ly;
    const uint16_t c = light < 0.45f ? mix(op.color, 0xFFFF, static_cast<int>((0.45f - light) * 42))
                                     : mix(op.color, 0, std::min(18, static_cast<int>((light - 0.45f) * 11)));
    const float inside = r - 0.5f;
    cover(row, x, c, inside > 0 && d2 < inside * inside ? 1 : r + 0.5f - sqrtf(d2), op.alpha);
  }
}

// Drempels van 0 tot 15 in een vast patroon, om stappen in kleur te verbergen
static constexpr uint8_t DITHER[4][4] = {{0, 8, 2, 10}, {12, 4, 14, 6}, {3, 11, 1, 9}, {15, 7, 13, 5}};

// strength 0..256
static inline uint16_t mix_fine(uint16_t a, uint16_t b, int strength, int threshold) {
  const auto part = [&](int from, int to) { return from + (((to - from) * strength + threshold * 16 + 8) >> 8); };
  return part(a >> 11, b >> 11) << 11 | part(a >> 5 & 63, b >> 5 & 63) << 5 | part(a & 31, b & 31);
}

static void glow_row(uint16_t *row, const Op &op, float dy, int y, bool fine) {
  const float cx = op.f[0], r = op.f[2], reach = r * r - dy * dy;
  if (reach <= 0)
    return;
  const float wide = sqrtf(reach);
  const int from = std::max<int>(op.x0, to_int(cx - wide)), to = std::min<int>(op.x1, to_int(cx + wide) + 1);
  // Hoeveel er over is: 1 in het midden, 0 op de rand. Loopt per punt met een verschil dat zelf vast groeit.
  const float scale = 1 / (r * r), dx = from + 0.5f - cx;
  float left = 1 - (dx * dx + dy * dy) * scale, step = (2 * dx + 1) * scale;
  const float grow = 2 * scale;
  if (fine) {
    for (int x = from; x < to; x++, left -= step, step += grow) {
      if (left > 0)
        row[x] = mix_fine(row[x], op.color, static_cast<int>(left * left * op.alpha * 8), DITHER[y & 3][x & 3]);
    }
    return;
  }
  // Een half stapje om en om, anders zijn de 32 stappen als ringen te zien
  const float add[2] = {(from ^ y) & 1 ? 0.75f : 0.25f, (from ^ y) & 1 ? 0.25f : 0.75f};
  const float strength = op.alpha;
  for (int x = from; x < to; x++, left -= step, step += grow) {
    const int a = left > 0 ? static_cast<int>(left * left * strength + add[(x - from) & 1]) : 0;
    if (a > 0)
      row[x] = mix(row[x], op.color, a);
  }
}

static void line_row(uint16_t *row, const Op &op, float y) {
  const float bx = op.f[2], by = op.f[3], length = op.f[5], r = op.f[4] + 0.5f;
  const float ux = bx / length, uy = by / length, dy = y - op.f[1];
  // Waar deze rij de lijn kruist, en hoe breed hij daar is
  float from = op.x0, to = op.x1;
  if (fabsf(uy) > 0.02f) {
    const float x = op.f[0] + dy * ux / uy, half = r / fabsf(uy) + 1;
    from = std::max(from, x - half);
    to = std::min(to, x + half);
  }
  for (int x = static_cast<int>(from); x < to; x++) {
    const float dx = x + 0.5f - op.f[0];
    const float along = std::clamp(dx * ux + dy * uy, 0.0f, length);
    const float ex = dx - along * ux, ey = dy - along * uy, d2 = ex * ex + ey * ey;
    if (d2 < r * r)
      cover(row, x, op.color, r - sqrtf(d2), op.alpha);
  }
}

static void triangle_row(uint16_t *row, const Op &op, float y) {
  float from = op.x0, to = op.x1, solid_from = op.x0, solid_to = op.x1;
  float base[3];
  for (int i = 0; i < 3; i++) {
    const float a = op.f[i * 3];
    base[i] = op.f[i * 3 + 1] * y + op.f[i * 3 + 2];
    if (fabsf(a) < 0.0005f) {
      if (base[i] <= 0)
        return;
      if (base[i] < 1)
        solid_to = -1;
      continue;
    }
    const float none = -base[i] / a - 0.5f, full = (1 - base[i]) / a - 0.5f;
    if (a > 0) {
      from = std::max(from, none);
      solid_from = std::max(solid_from, full);
    } else {
      to = std::min(to, none + 1);
      solid_to = std::min(solid_to, full + 1);
    }
  }
  if (from >= to)
    return;
  const int x0 = std::max<int>(op.x0, to_int(from)), x1 = std::min<int>(op.x1, static_cast<int>(ceilf(to)));
  int s0 = static_cast<int>(ceilf(solid_from)), s1 = to_int(solid_to);
  if (s0 >= s1)
    s0 = s1 = x1;
  s0 = std::clamp(s0, x0, std::max(x0, x1));
  s1 = std::clamp(s1, s0, std::max(s0, x1));
  const auto edge = [&](int a, int b) {
    for (int x = a; x < b; x++) {
      const float px = x + 0.5f;
      cover(row, x, op.color,
            std::min({base[0] + op.f[0] * px, base[1] + op.f[3] * px, base[2] + op.f[6] * px}), op.alpha);
    }
  };
  edge(x0, s0);
  blend_span(row, s0, s1, op.color, op.alpha);
  edge(s1, x1);
}

static void gradient_row(uint16_t *row, const Op &op, int y, bool fine) {
  const uint16_t a = op.color, b = op.i[2];
  const int at = y - op.i[0], span = std::max<int>(1, op.i[1] - 1);
  // Per rij kleuren die elkaar afwisselen: zo zijn de stappen van RGB565 niet te zien
  if (fine) {
    uint16_t four[4];
    for (int x = 0; x < 4; x++)
      four[x] = mix_fine(a, b, at * 256 / span, DITHER[y & 3][x]);
    for (int x = op.x0; x < op.x1; x++)
      row[x] = four[x & 3];
    return;
  }
  const uint16_t c[2] = {mix_fine(a, b, at * 256 / span, y & 1 ? 12 : 0), mix_fine(a, b, at * 256 / span, y & 1 ? 4 : 8)};
  fill_pair(row + op.x0, op.x1 - op.x0, c[op.x0 & 1], c[~op.x0 & 1]);
}

static void image_row(uint16_t *row, const Op &op, int y) {
  const Image &image = *op.image;
  const int zoom = op.i[3], flip = op.i[2];
  int sy = (y - op.i[1]) / zoom;
  if (flip & 2)
    sy = image.h - 1 - sy;
  const uint16_t *pixels = image.pixels == nullptr ? nullptr : image.pixels + sy * image.w;
  const uint8_t *alpha = image.alpha == nullptr ? nullptr : image.alpha + sy * image.w;
  const bool tint = op.i[5] != 0;
  if (zoom == 1 && (flip & 1) == 0) {
    const int first = op.x0 - op.i[0], count = op.x1 - op.x0;
    uint16_t *to = row + op.x0;
    if (alpha == nullptr) {
      if (tint) {
        fill_pair(to, count, op.color, op.color);
      } else {
        memcpy(to, pixels + first, count * 2);
      }
      return;
    }
    alpha += first;
    if (tint) {
      for (int i = 0; i < count; i++) {
        const int a = alpha[i];
        if (a != 0)
          to[i] = a == 32 ? op.color : mix(to[i], op.color, a);
      }
    } else {
      pixels += first;
      for (int i = 0; i < count; i++) {
        const int a = alpha[i];
        if (a != 0)
          to[i] = a == 32 ? pixels[i] : mix(to[i], pixels[i], a);
      }
    }
    return;
  }
  for (int x = op.x0; x < op.x1; x++) {
    int sx = (x - op.i[0]) / zoom;
    if (flip & 1)
      sx = image.w - 1 - sx;
    const int a = alpha == nullptr ? 32 : alpha[sx];
    if (a == 0)
      continue;
    const uint16_t c = tint ? op.color : pixels[sx];
    row[x] = a == 32 ? c : mix(row[x], c, a);
  }
}

static void rotated_row(uint16_t *row, const Op &op, float y) {
  const Image &image = *op.image;
  const float c = op.f[2], s = op.f[3], ry = y - op.f[1], rx = op.x0 + 0.5f - op.f[0];
  // Vaste komma, 16 bits achter de komma; het midden van een punt ligt op een heel getal
  auto u = static_cast<int32_t>((rx * c + ry * s + image.w * 0.5f - 0.5f) * 65536);
  auto v = static_cast<int32_t>((-rx * s + ry * c + image.h * 0.5f - 0.5f) * 65536);
  const auto du = static_cast<int32_t>(c * 65536), dv = static_cast<int32_t>(-s * 65536);
  const int w = image.w, h = image.h;
  for (int x = op.x0; x < op.x1; x++, u += du, v += dv) {
    const int sx = u >> 16, sy = v >> 16;
    if (sx < -1 || sy < -1 || sx >= w || sy >= h)
      continue;
    const int fx = u >> 12 & 15, fy = v >> 12 & 15;
    int total = 0, r = 0, g = 0, b = 0;
    const auto tap = [&](int px, int py, int weight) {
      if (weight == 0 || px < 0 || py < 0 || px >= w || py >= h)
        return;
      const int at = py * w + px, a = (image.alpha == nullptr ? 32 : image.alpha[at]) * weight;
      const uint16_t color = image.pixels[at];
      total += a;
      r += (color >> 11) * a;
      g += (color >> 5 & 63) * a;
      b += (color & 31) * a;
    };
    tap(sx, sy, (16 - fx) * (16 - fy));
    tap(sx + 1, sy, fx * (16 - fy));
    tap(sx, sy + 1, (16 - fx) * fy);
    tap(sx + 1, sy + 1, fx * fy);
    if (total < 128)
      continue;
    const uint16_t color =
        op.i[5] ? op.color : static_cast<uint16_t>(r / total << 11 | g / total << 5 | b / total);
    const int a = (total + 128) >> 8;
    row[x] = a >= 32 ? color : mix(row[x], color, a);
  }
}

void Canvas::render_(int index, int x0, int x1, uint16_t *out, uint16_t clear, bool fine) const {
  const int top = index * STRIP_ROWS;
  for (const uint16_t at : this->strips_[index].ops) {
    const Op &whole = this->ops_[at];
    if (whole.x0 >= x1 || whole.x1 <= x0)
      continue;
    Op op = whole;
    op.x0 = std::max<int>(op.x0, x0);
    op.x1 = std::min<int>(op.x1, x1);
    const int y0 = std::max<int>(op.y0, top), y1 = std::min<int>(op.y1, top + STRIP_ROWS);
    for (int y = y0; y < y1; y++) {
      uint16_t *row = out + (y - top) * SCREEN_WIDTH;
      const float py = y + 0.5f;
      switch (op.kind) {
        case FILL:
          blend_span(row, op.x0, op.x1, op.color == TRANSPARENT ? clear : op.color, op.alpha);
          break;
        case BOX: {
          const float r = op.f[4], up = op.f[1] + r, down = op.f[3] - r;
          if (py >= up && py <= down) {
            blend_span(row, op.x0, op.x1, op.color, op.alpha);
          } else {
            round_row(row, op, op.f[0] + r, op.f[2] - r, py < up ? py - up : py - down, r - 0.0f);
          }
          break;
        }
        case GRADIENT:
          gradient_row(row, op, y, fine);
          break;
        case DISC:
          round_row(row, op, op.f[0], op.f[0], py - op.f[1], op.f[2]);
          break;
        case RING:
          ring_row(row, op, py - op.f[1]);
          break;
        case BALL:
          ball_row(row, op, py - op.f[1]);
          break;
        case GLOW:
          glow_row(row, op, py - op.f[1], y, fine);
          break;
        case LINE:
          line_row(row, op, py);
          break;
        case TRIANGLE:
          triangle_row(row, op, py);
          break;
        case IMAGE:
          image_row(row, op, y);
          break;
        case ROTATED:
          rotated_row(row, op, py);
          break;
      }
    }
  }
}

}  // namespace esphome::arcade
