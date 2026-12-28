#!/usr/bin/env python3
"""Makes components/arcade/font_*.h from DejaVu Sans Condensed Bold: two sizes, 16 steps of coverage per point.

Needs Pillow and the DejaVu fonts (Debian and Ubuntu: python3-pil fonts-dejavu-extra).
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent.parent / "components" / "arcade"
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf"
SIZE = 19.75
BASELINE = 18
FILES = 4
CODES = [*range(32, 127), *range(0xA0, 0x100)]


def draw(font, baseline):
    glyphs, data = [], []
    for code in CODES:
        image = Image.new("L", (110, 110))
        ImageDraw.Draw(image).text((30, 30 + baseline), chr(code), font=font, fill=255, anchor="ls")
        area = image.getbbox()
        if area is None:
            glyphs.append((0, 0, 0, 0, len(data)))
            continue
        x0, y0, x1, y1 = area
        glyphs.append((x0 - 30, y0 - 30, x1 - x0, y1 - y0, len(data)))
        for y in range(y0, y1):
            row = [(image.getpixel((x, y)) * 15 + 127) // 255 for x in range(x0, x1)]
            row += [0] * (len(row) % 2)
            data += [row[i] | row[i + 1] << 4 for i in range(0, len(row), 2)]
    return glyphs, data


def numbers(values, width):
    rows = (values[i : i + width] for i in range(0, len(values), width))
    return ",\n    ".join(",".join(map(str, row)) for row in rows)


def table(glyphs):
    rows = (glyphs[i : i + 6] for i in range(0, len(glyphs), 6))
    return ",\n    ".join(", ".join("{%d,%d,%d,%d,%d}" % glyph for glyph in row) for row in rows)


small_font, big_font = ImageFont.truetype(FONT, SIZE), ImageFont.truetype(FONT, SIZE * 2)
advance = [max(1, round(small_font.getlength(chr(code)))) for code in CODES]
small, small_data = draw(small_font, BASELINE)
big, big_data = draw(big_font, BASELINE * 2)

starts = [0]
for part in range(1, FILES):
    starts.append(min((abs(g[4] - part * len(big_data) // FILES), g[4]) for g in big)[1])
starts.append(len(big_data))

includes = "\n".join(f'#include "font_big{n + 1}.h"' for n in range(FILES))
(OUT / "font_data.h").write_text(f"""#pragma once
// Gemaakt met tools/font.py uit DejaVu Sans Condensed Bold (vrije licentie), {SIZE} en {SIZE * 2} punten hoog
{includes}

#include <cstdint>

namespace esphome::arcade {{

static constexpr int FONT_COUNT = {len(CODES)};
struct FontGlyph {{
  int8_t x, y;  // van linksboven van de regel
  uint8_t w, h;
  uint32_t offset;
}};
static const uint8_t FONT_ADVANCE[FONT_COUNT] = {{
    {numbers(advance, 32)}}};
static const FontGlyph FONT_SMALL[FONT_COUNT] = {{
    {table(small)}}};
static const uint8_t FONT_SMALL_DATA[{len(small_data)}] = {{
    {numbers(small_data, 48)}}};
static const FontGlyph FONT_BIG[FONT_COUNT] = {{
    {table(big)}}};
// De punten van de grote maat staan in {FILES} bestanden, zodat elk bestand in een webeditor te openen is
static const uint8_t *const FONT_BIG_DATA[] = {{{", ".join(f"FONT_BIG_{n + 1}" for n in range(FILES))}}};
static constexpr uint32_t FONT_BIG_START[] = {{{", ".join(map(str, starts))}}};
inline const uint8_t *font_big_data(uint32_t offset) {{
  int part = 0;
  while (offset >= FONT_BIG_START[part + 1])
    part++;
  return FONT_BIG_DATA[part] + offset - FONT_BIG_START[part];
}}

}}  // namespace esphome::arcade
""")
for n in range(FILES):
    (OUT / f"font_big{n + 1}.h").write_text(f"""#pragma once
// Hoort bij font_data.h
#include <cstdint>

namespace esphome::arcade {{

static const uint8_t FONT_BIG_{n + 1}[] = {{
    {numbers(big_data[starts[n]:starts[n + 1]], 40)}}};

}}  // namespace esphome::arcade
""")
