# Making a game

A game is one Lua 5.4 file. Numbers are 32 bits. See [Add your own games](../README.md#add-your-own-games)
for where to put it.

```lua
-- title: Example
-- title.nl: Voorbeeld
-- text: One line for the menu.
-- icon: ..rr.. .rrrr. rrllrr rrllrr .rrrr. ..rr..
-- color: 16
-- players: 1 player
info = {modes = {'1 speler'}, players = {1}, levels = {'Easy', 'Hard'}, help = {'Move with the stick, jump with A.'}}
local x, time

function init(mode, level) x, time = 256, 0 end        -- at every start
function update()                                      -- exactly 60 times per second
  x = clamp(x + stick(1) * 3, 0, W)
  time = time + 1
  if btnp(A, 1) then sfx(0, 400, 800, 80, 0.3) end
  if time > 1800 then finish('Done!', time) end        -- result, with a score for the record
end
function draw()                                        -- only draw; never change the game here
  cls(NAVY)
  glow(x, 150, 40, YELLOW, 0.5)
  ball(x, 150, 10, YELLOW)
end
```

The first lines are for the menu. The Dutch keys `titel`, `tekst`, `icoon`, `kleur` and `spelers` work too.

`info.touch = true`: the game handles touch itself; otherwise buttons appear on the screen when there is no gamepad.
`info.low = true`: a lower score is better. `info.level`: the level that is selected at first.

## Drawing

Coordinates run from 0 to `W` (512) and `H` (300), and fractions count: the real picture is twice as fine. Always start
`draw()` with `cls()` or a background; nothing of the previous frame is kept. The last argument `alpha` runs from 0 to 1.

| Function | Meaning |
| --- | --- |
| `cls(color)` | clear everything |
| `rectf(x, y, w, h, color, alpha)`, `rect(x, y, w, h, color, thickness)` | filled rectangle, outline |
| `box(x, y, w, h, color, radius, alpha)` | rounded box |
| `circf(x, y, r, color, alpha)`, `circ(x, y, r, color, alpha)` | disc, circle |
| `ball(x, y, r, color)` | ball with light from the top left |
| `glow(x, y, r, color, alpha)` | soft light; with `BLACK` a soft shadow |
| `line(x1, y1, x2, y2, color, thickness, alpha)`, `tri(x1, y1, x2, y2, x3, y3, color)` | line, triangle |
| `beam(x1, y1, x2, y2, color, thickness)`, `orb(x, y, r, color, reach)` | laser, glowing bullet |
| `grad(x, y, w, h, top, bottom)` | gradient |
| `pset(x, y, color)`, `shade(x, y, w, h, color, alpha)` | point, transparent area |
| `text(s, x, y, color, scale, align, shadow)`, `ctext(s, y, color, scale, shadow)` | align: 0 left, 1 centre, 2 right |
| `textw(s, scale)`, `wrap(s, width)` | width of a text, split into lines |
| `sprite('..11.. .1221.', colors)` | small picture: `0-9a-v` is colour 0-31, a dot is transparent. Edges are smoothed |
| `spr(p, x, y, flip, scale, color)`, `sprr(p, cx, cy, angle, scale, color)` | draw it, or rotated |
| `grab(x, y, w, h, transparent)` | keep what is drawn now as a picture |
| `map(w, h, value)`, `mget`, `mset`, `mdraw(map, pictures, x, y, size)` | tile map |
| `cam(x, y)`, `clip(x, y, w, h)` | move, limit |
| `burst(x, y, n, color, speed, time, gravity, size)`, `parts()` | make sparks, draw them |
| `hud(h)`, `space(color, color)` | bar at the top; starry sky as a picture |

Colours: `BLACK NAVY PLUM BROWN RUST ORANGE TAN SKIN YELLOW LIME GREEN TEAL OLIVE MUD SLATE INDIGO OCEAN BLUE SKY CYAN
ICE WHITE SILVER MAUVE GREY DARK PURPLE RED CORAL PINK MOSS GOLD`, and `P1` and `P2` for the players. Mix your own with
`rgb(r, g, b)` and `mixc(a, b, 0..1)`.

### Keep it fast

- Draw a background once and keep it: `if not back then cls(NAVY) ... back = grab() end spr(back, 0, 0)`. A kept picture
  also gets finer gradients. One full background takes 1.2 MB; all pictures together may take 8 MB.
- For a shape you use often: `cls(CLEAR)`, draw it, `grab(0, 0, w, h, true)`. After that only `spr`.
- Only what moves costs time. A large `glow` that changes every frame is the most expensive thing you can draw.

## Languages

Put `tr` before a text that has to be translated, and give the translations at the top of the file:

```lua
translations = {nl = {['Game over'] = 'Einde', ['Wave '] = 'Golf '}}
...
text(tr'Wave ' .. wave, 10, 5, WHITE)
```

A text without a translation is shown as it is. Titles and descriptions get a language in the first lines, such as
`title.nl`. `lang()` gives the current language. A new language has to be added to `LANGUAGES` and `shared` in
`components/arcade/kernel.lua` too, for the menu.

## Input and sound

`btn(button, player)` held, `btnp` just pressed, `btnr` repeats while held. Buttons: `LEFT RIGHT UP DOWN A B X Y L R START
SELECT`. `stick(player)` gives x and y from -1 to 1. `touch()` gives x, y, down, just pressed, just released.

`sfx(wave, from Hz, to Hz, ms, volume)`; wave 0 square, 1 triangle, 2 saw, 3 noise, 4 sine. `music(bpm, 'C4 E4 . G4',
'C2 . . .')` repeats by itself.

## Help functions

`clamp lerp sgn dist hit pick each shuffle turn rnd rndi time_text ended best`; see `components/arcade/kernel.lua`.

A game cannot reach files, the network or the rest of the screen, and may use 6 MB of memory.
