#pragma once

// Het tekenblad van de spelkast. Een spel rekent in 512x300, het beeld is 1024x600 met gladde randen.
//
// Tekenen gaat in twee stappen, zoals bij Doom (components/doom). Eerst komt elke opdracht in een lijst, per strook van
// het beeld. Daarna rekenen beide kernen de stroken uit in snel intern geheugen; een vak waarvan de opdrachten
// hetzelfde zijn als in het vorige beeld wordt overgeslagen. Wat onder iets anders verdwijnt komt nooit in PSRAM.

#include <cstddef>
#include <cstdint>
#include <vector>

namespace esphome::arcade {

static constexpr int WIDTH = 512;
static constexpr int HEIGHT = 300;
static constexpr int ZOOM = 2;
static constexpr int SCREEN_WIDTH = WIDTH * ZOOM;
static constexpr int SCREEN_HEIGHT = HEIGHT * ZOOM;
static constexpr int STRIP_ROWS = 12;
static constexpr int STRIPS = SCREEN_HEIGHT / STRIP_ROWS;
/// Een strook bestaat uit vakken; alleen vakken die veranderen worden getekend
static constexpr int CELLS = 8;
static constexpr int CELL_WIDTH = SCREEN_WIDTH / CELLS;
/// Deze kleur is in een plaatje doorzichtig
static constexpr uint16_t TRANSPARENT = 0xF81F;

/// Kleurpunten met eventueel een dekking van 0 tot 32 per punt; in schermpunten
struct Image {
  uint32_t id;
  int16_t w, h;
  uint16_t *pixels;  // null: alleen dekking (letters)
  uint8_t *alpha;    // null: alles dekt
  Image *next;
};

enum Kind : uint8_t { FILL, BOX, GRADIENT, DISC, RING, BALL, GLOW, LINE, TRIANGLE, IMAGE, ROTATED };

/// Een tekenopdracht
struct Op {
  Kind kind;
  uint8_t alpha;  // 0..32
  uint16_t color;
  int16_t x0, y0, x1, y1;  // binnen dit vak tekenen, in schermpunten
  union {
    float f[9];
    int32_t i[9];
  };
  const Image *image;

  Op(Kind kind, uint16_t color, int alpha) : kind(kind), alpha(alpha), color(color), i{}, image(nullptr) {}
  /// Over alles behalve het adres van het plaatje; dat heeft een nummer
  uint32_t hash() const;
};

class Canvas {
 public:
  ~Canvas() { this->reset(); }
  /// Alles weg: opdrachten, letters en weggegooide plaatjes
  void reset();
  /// Een nieuw beeld. Pas nu gaan plaatjes weg die het vorige beeld nog nodig had.
  void begin();

  // ── Opdrachten; maten in punten van het spel, met breuken ──
  void clear(uint16_t color);
  void set_clip(int x0, int y0, int x1, int y1);
  void set_camera(float x, float y);
  /// Welk deel nu getekend kan worden, in de maten van de opdrachten
  void visible(float &x0, float &y0, float &x1, float &y1) const {
    x0 = static_cast<float>(this->clip_x0_) / ZOOM + this->camera_x_;
    y0 = static_cast<float>(this->clip_y0_) / ZOOM + this->camera_y_;
    x1 = static_cast<float>(this->clip_x1_ - 1) / ZOOM + this->camera_x_;
    y1 = static_cast<float>(this->clip_y1_ - 1) / ZOOM + this->camera_y_;
  }
  void fill(float x, float y, float w, float h, uint16_t color, int alpha = 32);
  void box(float x, float y, float w, float h, float radius, uint16_t color, int alpha = 32);
  void gradient(float x, float y, float w, float h, uint16_t top, uint16_t bottom);
  void disc(float x, float y, float radius, uint16_t color, int alpha = 32);
  void ring(float x, float y, float radius, uint16_t color, int alpha = 32);
  /// Bol met licht van linksboven
  void ball(float x, float y, float radius, uint16_t color);
  /// Zachte gloed: het sterkst in het midden, weg op radius
  void glow(float x, float y, float radius, uint16_t color, int alpha);
  void line(float x0, float y0, float x1, float y1, float thickness, uint16_t color, int alpha = 32);
  void triangle(float x0, float y0, float x1, float y1, float x2, float y2, uint16_t color);
  /// Geeft de breedte; draw false: alleen meten
  float text(const char *text, float x, float y, int scale, uint16_t color, bool draw);
  /// tint -1: eigen kleuren
  void image(const Image *image, float x, float y, int flip, int zoom, int32_t tint);
  void image_rotated(const Image *image, float cx, float cy, float angle, float zoom, int32_t tint);

  // ── Plaatjes ──
  /// Vergroot w x h punten zo dat elk punt scale spelpunten groot is, met gladde randen
  Image *smooth(const uint16_t *pixels, int w, int h, int scale);
  /// Wat er tot nu toe getekend is; null als er geen geheugen is
  Image *grab(int x, int y, int w, int h, bool transparent);
  /// Weggooien zodra geen opdracht hem meer gebruikt
  void discard(Image *image);
  size_t image_bytes() const { return this->image_bytes_; }

  // ── Uitrekenen; mag vanaf twee kernen tegelijk ──
  /// Een getal over alles wat er in een vak getekend is, voor elk van de CELLS vakken van een strook
  const uint32_t *hashes(int strip) const { return this->strips_[strip].hashes; }
  /// Tekent de punten van x0 tot x1 van een strook. out: de hele strook, SCREEN_WIDTH * STRIP_ROWS punten
  void render(int strip, int x0, int x1, uint16_t *out) const { this->render_(strip, x0, x1, out, TRANSPARENT, false); }

 protected:
  struct Strip {
    uint32_t hashes[CELLS];
    std::vector<uint16_t> ops;
  };

  void add_(Op &op, float x0, float y0, float x1, float y1, bool covers = false);
  // fine: kleurverloop zonder zichtbare stappen; kost meer tijd, dus alleen voor plaatjes die bewaard worden
  void render_(int strip, int x0, int x1, uint16_t *out, uint16_t clear, bool fine) const;
  const Image *glyph_(int index, int scale);
  Image *new_image_(int w, int h, bool pixels, bool alpha);
  void free_image_(Image *image);

  std::vector<Op> ops_;
  Strip strips_[STRIPS]{};
  int clip_x0_{0}, clip_y0_{0}, clip_x1_{SCREEN_WIDTH}, clip_y1_{SCREEN_HEIGHT};
  float camera_x_{0}, camera_y_{0};
  uint32_t next_id_{0};
  size_t image_bytes_{0};
  Image *discarded_{nullptr};
  Image *old_{nullptr};
  static constexpr int GLYPH_SCALES = 12;
  Image **glyphs_[GLYPH_SCALES]{};
};

}  // namespace esphome::arcade
