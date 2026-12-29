-- titel: Konijnentuin
-- titel.en: Rabbit Garden
-- tekst: Eet alle zaadjes in de heggendoolhof en ontwijk de dolle maairobots.
-- tekst.en: Eat all seeds in the hedge maze and dodge the mad mowing robots.
-- icoon: .l...l.. .lm..lm. .lm..lm. .llllll. ll0ll0ll lllkklll .llllll. ..llll..
-- kleur: 12
-- spelers: 1 of 2 spelers
translations = {en = {
  ['2 om de punten'] = '2 for the points',
  ['Stuur met de stick of pijltjes. Eet alle zaadjes om naar de volgende tuin te gaan.'] = 'Steer with the stick or arrows. Eat all seeds to go to the next garden.',
  ['Een wortel geeft je reuzenkracht: dan kun je de robots omver lopen voor punten.'] = 'A carrot makes you super strong: run the robots over for points.',
  ['A = sprint, je energie vult zich met zaadjes. Elke tuin is anders.'] = 'A = sprint, seeds refill your energy. Every garden is different.',
  ['Tuin '] = 'Garden ',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers samen', tr'2 om de punten'}, players = {1, 2, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 2,
  help = {tr'Stuur met de stick of pijltjes. Eet alle zaadjes om naar de volgende tuin te gaan.',
    tr'Een wortel geeft je reuzenkracht: dan kun je de robots omver lopen voor punten.',
    tr'A = sprint, je energie vult zich met zaadjes. Elke tuin is anders.'}}
local C, MW, MH, OX, OY = 14, 35, 19, 11, 26
local grid, men, ghosts, stage, score, lives, clock, dots, scared, chain, wait, mode, level, fruit, deadt
local DX, DY = {1, 0, -1, 0}, {0, 1, 0, -1}
local GC = {RED, GOLD, PURPLE, OCEAN}
local THEMES = {{GREEN, LIME, TAN}, {TEAL, GREEN, SKIN}, {OLIVE, MOSS, GOLD}, {MOSS, TAN, BROWN}, {OCEAN, SKY, ICE}}
local tiles, back
local function rabbit(c, d)
  local t = {[10] = c, [11] = d}
  return {sprite('..aa....aa.. ..am....ma.. ..am....ma.. ..am....ma.. ..aaaaaaaa.. .aaaaaaaaaa. .a0aaaaaa0a. .aaaattaaaa. ..aaaaaaaa.. .baaaaaaaab. .bb.aaaa.bb. ....bbbb....', t),
    sprite('.aa......aa. .ama....ama. ..am....ma.. ..aaaaaaaa.. .aaaaaaaaaa. .a0aaaaaa0a. .aaaattaaaa. ..aaaaaaaa.. ..aaaaaaaa.. ..baaaaaab.. .bb.bbbb.bb. bb........bb', t)}
end
local RABBIT = {rabbit(WHITE, SKY), rabbit(SKIN, ORANGE)}
local function carve()
  -- Willekeurig doolhof links, gespiegeld naar rechts, zonder doodlopende gangen
  grid = map(MW, MH, 1)
  local half = 17
  local stack = {{1, 1}}
  mset(grid, 1, 1, 0)
  while #stack > 0 do
    local c = stack[#stack]
    local ways = {}
    for d = 1, 4 do
      local x, y = c[1] + DX[d] * 2, c[2] + DY[d] * 2
      if x >= 1 and x <= half and y >= 1 and y <= MH - 2 and mget(grid, x, y) == 1 then ways[#ways + 1] = d end
    end
    if #ways == 0 then stack[#stack] = nil
    else
      local d = pick(ways)
      mset(grid, c[1] + DX[d], c[2] + DY[d], 0) mset(grid, c[1] + DX[d] * 2, c[2] + DY[d] * 2, 0)
      stack[#stack + 1] = {c[1] + DX[d] * 2, c[2] + DY[d] * 2}
    end
  end
  for y = 1, MH - 2, 2 do for x = 1, half, 2 do
    local n, shut = 0, {}
    for d = 1, 4 do
      local wx, wy = x + DX[d], y + DY[d]
      if mget(grid, wx, wy) == 0 then n = n + 1 elseif wx > 0 and wy > 0 and wx <= half and wy < MH - 1 then shut[#shut + 1] = d end
    end
    if n <= 1 and #shut > 0 then local d = pick(shut) mset(grid, x + DX[d], y + DY[d], 0) end
    if #shut > 1 and rnd() < 0.22 then local d = pick(shut) mset(grid, x + DX[d], y + DY[d], 0) end
  end end
  for y = 0, MH - 1 do for x = 0, half - 1 do mset(grid, MW - 1 - x, y, mget(grid, x, y)) end end
  -- Schuur van de robots en de doorgang
  for y = 8, 10 do for x = 14, 20 do mset(grid, x, y, (y == 9 and x > 14 and x < 20) and 4 or 1) end end
  for x = 13, 21 do mset(grid, x, 7, 0) mset(grid, x, 11, 0) end
  for y = 7, 11 do mset(grid, 13, y, 0) mset(grid, 21, y, 0) end
  mset(grid, 17, 8, 4)
  mset(grid, 0, 9, 0) mset(grid, MW - 1, 9, 0) mset(grid, 1, 9, 0) mset(grid, MW - 2, 9, 0)
  tiles = nil
  dots = 0
  for y = 1, MH - 2 do for x = 1, MW - 2 do if mget(grid, x, y) == 0 and not (y >= 7 and y <= 11 and x >= 13 and x <= 21) then mset(grid, x, y, 2) dots = dots + 1 end end end
  for _, p in ipairs({{1, 3}, {MW - 2, 3}, {1, MH - 4}, {MW - 2, MH - 4}}) do if mget(grid, p[1], p[2]) == 2 then mset(grid, p[1], p[2], 3) end end
end
local function place()
  for i, m in ipairs(men) do m.x, m.y, m.dir, m.want, m.move, m.safe = 17 + (i == 1 and -2 or 2) * (#men - 1), 11, i == 1 and 3 or 1, nil, 0, 60 m.px, m.py = m.x, m.y end
  ghosts = {}
  for i = 1, math.min(4 + (level == 3 and 1 or 0), 2 + level + stage // 3) do
    ghosts[i] = {i = (i - 1) % 4 + 1, x = 15 + i % 5, y = 9, dir = 4, home = 40 + i * 90, move = 0, px = 15 + i % 5, py = 9}
  end
  scared, wait, deadt = 0, 90, nil
end
function init(m, l)
  mode, level, stage, score, lives, clock, fruit = m, l, 1, 0, 3, 0, nil
  men = {{i = 1, score = 0, energy = 60}}
  if m > 1 then men[2] = {i = 2, score = 0, energy = 60} lives = 5 end
  carve() place()
  music(132, 'G4 . A4 . B4 . D5 . C5 B4 A4 . G4 . . . E4 . F#4 . G4 . B4 . A4 G4 F#4 . D4 . . .', 'G2 . D3 . G2 . D3 . A2 . E3 . D3 . A2 . C3 . G2 . E2 . B2 . D3 . A2 . D3 . . .')
end
local function open_(x, y, ghost)
  if y == 9 and (x < 0 or x >= MW) then return true end
  local c = mget(grid, x, y)
  return c ~= 1 and c ~= 255 and (c ~= 4 or ghost)
end
local function wrapx(x) return x < 0 and MW - 1 or x >= MW and 0 or x end
-- Beweegt van vak naar vak; next kiest de richting als hij precies in een vak staat
local function glide(o, speed, next)
  o.move = o.move + speed
  while o.move >= 1 do
    o.move = o.move - 1
    o.px, o.py = o.x, o.y
    local d = next(o)
    if d then
      o.dir = d
      local nx, ny = o.x + DX[d], o.y + DY[d]
      if nx < 0 or nx >= MW then nx = wrapx(nx) o.px = nx - DX[d] end
      o.x, o.y = nx, ny
    end
  end
end
local function pos(o) return (o.px + (o.x - o.px) * o.move) * C + 7, (o.py + (o.y - o.py) * o.move) * C + 7 end
local function chase(g)
  local out = g.y >= 8 and g.y <= 10 and g.x > 13 and g.x < 21
  local tx, ty
  if g.eaten then tx, ty = 17, 9 if out and g.y == 9 then g.eaten, g.home = nil, 60 end
  elseif out then tx, ty = 17, 7
  else
    local t, bd = men[1], 1e9
    for _, m in ipairs(men) do local d = dist(m.x, m.y, g.x, g.y) if d < bd then t, bd = m, d end end
    local rest = clock % 1500 < 330 - level * 60
    if rest then tx, ty = g.i % 2 == 1 and 1 or MW - 2, g.i < 3 and 1 or MH - 2
    elseif g.i == 1 then tx, ty = t.x, t.y
    elseif g.i == 2 then tx, ty = t.x + DX[t.dir] * 5, t.y + DY[t.dir] * 5
    elseif g.i == 3 then tx, ty = 2 * t.x - ghosts[1].x, 2 * t.y - ghosts[1].y
    elseif bd > 8 then tx, ty = t.x, t.y else tx, ty = 1, MH - 2 end
  end
  local best_, bv
  for d = 1, 4 do
    local x, y = g.x + DX[d], g.y + DY[d]
    if d ~= (g.dir + 1) % 4 + 1 and open_(x, y, g.eaten or out) then
      local v = scared > 0 and not g.eaten and not out and rnd(30) or (x - tx) ^ 2 + (y - ty) ^ 2 + rnd(({60, 14, 2})[level])
      if not bv or v < bv then best_, bv = d, v end
    end
  end
  return best_ or (g.dir + 1) % 4 + 1
end
local function steer(m)
  local w = m.want
  if w and open_(m.x + DX[w], m.y + DY[w]) then return w end
  if open_(m.x + DX[m.dir], m.y + DY[m.dir]) then return m.dir end
end
local function points(m, n) score = score + n m.score = m.score + n end
function update()
  clock = clock + 1
  if deadt then
    deadt = deadt - 1
    if deadt <= 0 then
      if lives <= 0 then
        if mode == 3 then local a, b = men[1].score, men[2].score finish(a == b and tr'Gelijk!' or a > b and tr'Blauw wint!' or tr'Oranje wint!', nil, a .. ' - ' .. b)
        else finish(tr'Einde', score, tr'Tuin ' .. stage) end
        return
      end
      place()
    end
    return
  end
  if wait > 0 then wait = wait - 1 return end
  if scared > 0 then scared = scared - 1 if scared % 20 == 0 then sfx(4, 220, 180, 120, 0.2) end if scared == 0 then chain = 0 end end
  for _, m in ipairs(men) do
    m.safe = math.max(0, m.safe - 1)
    local x, y = stick(m.i)
    if math.abs(x) > math.abs(y) then m.want = x > 0.35 and 1 or x < -0.35 and 3 or m.want else m.want = y > 0.35 and 2 or y < -0.35 and 4 or m.want end
    -- Omkeren mag ook midden in een vak
    if m.want == (m.dir + 1) % 4 + 1 and m.move > 0 and (m.px ~= m.x or m.py ~= m.y) and math.abs(m.px - m.x) < 2 then
      m.px, m.py, m.x, m.y = m.x, m.y, m.px, m.py m.move, m.dir = 1 - m.move, m.want
      if m.x < 0 or m.x >= MW then m.x = wrapx(m.x) m.px = m.x - DX[m.dir] end
    end
    local fast = btn(A, m.i) and m.energy > 0
    m.energy = clamp(m.energy - (fast and 0.7 or -0.02), 0, 100)
    glide(m, 0.112 + (fast and 0.055 or 0), steer)
    if fast and clock % 3 == 0 then local ax, ay = pos(m) burst(OX + ax, OY + ay, 1, m.i == 1 and P1 or P2, 0.5, 12) end
    local cx, cy = m.move > 0.5 and m.x or m.px, m.move > 0.5 and m.y or m.py
    local c = mget(grid, cx, cy)
    if c == 2 or c == 3 then
      mset(grid, cx, cy, 0) dots = dots - 1
      m.energy = math.min(100, m.energy + 1.2)
      points(m, c == 2 and 10 or 50)
      m.chomp = not m.chomp
      sfx(1, m.chomp and 420 or 320, m.chomp and 320 or 420, 45, 0.25)
      if c == 3 then
        scared, chain = 420 - level * 60 - math.min(180, stage * 15), 0
        for _, g in ipairs(ghosts) do if not g.eaten then g.dir = (g.dir + 1) % 4 + 1 end end
        sfx(0, 300, 1200, 250, 0.4)
      end
    end
    if fruit and cx == fruit.x and cy == fruit.y then points(m, 300 * stage) burst(OX + cx * C + 7, OY + cy * C + 7, 20, RED, 2, 30) sfx(0, 600, 1400, 200, 0.4) fruit = nil end
  end
  if not fruit and clock % 1100 == 700 then fruit = {x = 17, y = 11, t = 600} end
  if fruit then fruit.t = fruit.t - 1 if fruit.t <= 0 then fruit = nil end end
  for _, g in ipairs(ghosts) do
    if g.home > 0 then g.home = g.home - 1
    else
      local v = g.eaten and 0.24 or scared > 0 and 0.06 or 0.088 + level * 0.008 + math.min(0.03, stage * 0.003)
      glide(g, v, chase)
    end
    local gx, gy = pos(g)
    for _, m in ipairs(men) do
      local mx, my = pos(m)
      if not deadt and dist(gx, gy, mx, my) < 10 and not g.eaten then
        if scared > 0 then
          chain = chain + 1
          local p = 100 * 2 ^ math.min(chain, 5) // 1
          points(m, math.floor(p)) g.eaten = true
          pop = {x = gx, y = gy, t = 50, s = math.floor(p)}
          sfx(0, 400, 1600, 200, 0.4) burst(OX + gx, OY + gy, 15, BLUE, 2, 25)
        elseif m.safe == 0 then
          lives, deadt = lives - 1, 90
          if mode == 3 then m.score = math.max(0, m.score - 500) end
          m.hit = true
          burst(OX + mx, OY + my, 40, m.i == 1 and P1 or P2, 3, 60)
          sfx(2, 700, 60, 900, 0.5)
        end
      end
    end
  end
  if pop then pop.t = pop.t - 1 if pop.t <= 0 then pop = nil end end
  if dots <= 0 then stage = stage + 1 score = score + 500 sfx(0, 500, 1500, 500, 0.4) carve() place() end
end
local function make_garden()
  local th = THEMES[(stage - 1) % #THEMES + 1]
  cls(BLACK)
  rectf(0, 22, W, H - 22, mixc(th[3], BLACK, 0.45))
  for i = 1, 320 do rectf(i * 83 % W, 24 + i * 47 % 276, 2, 1, mixc(th[3], BLACK, 0.35)) end
  cam(-OX, -OY)
  for y = 0, MH - 1 do for x = 0, MW - 1 do
    if mget(grid, x, y) == 1 then
      local px, py = x * C, y * C
      rectf(px, py + 4, C, C, mixc(th[1], BLACK, 0.6)) rectf(px + 3, py + 7, C, C, BLACK, 0.12)
      rectf(px, py, C, C, th[1])
      for i = 0, 4 do local qx, qy, qc = px + 2 + (x * 5 + i * 7 + y * 3) % 10, py + 2 + (y * 7 + i * 5 + x) % 10, i % 2 == 0 and th[2] or mixc(th[1], BLACK, 0.25) circf(qx, qy, 2.5, mixc(qc, BLACK, 0.25)) circf(qx - 0.5, qy - 0.5, 1.8, qc) circf(qx - 1, qy - 1, 0.7, WHITE, 0.3) end
      if (x * 7 + y * 13) % 17 == 0 then circf(px + 7, py + 7, 2, PINK) pset(px + 7, py + 7, YELLOW) end
    elseif mget(grid, x, y) == 4 then rectf(x * C, y * C, C, C, y == 8 and GREY or DARK) end
  end end
  cam()
  back = grab()
end
local function robot(g, x, y)
  local broken = scared > 0
  local c = broken and (scared < 100 and scared % 16 < 8 and WHITE or GREY) or GC[g.i]
  if g.eaten then circ(x, y, 4, SILVER) circ(x, y, 5, GREY) circf(x, y, 1, WHITE) return end
  rectf(x - 7, y + 4, 4, 3, BLACK) rectf(x + 4, y + 4, 4, 3, BLACK)
  box(x - 8, y - 4, 17, 10, c, 3) rectf(x - 8, y + 1, 17, 2, mixc(c, BLACK, 0.35))
  local a = clock * (broken and 0.05 or 0.5)
  line(x - math.cos(a) * 6, y - 6, x + math.cos(a) * 6, y - 6, SILVER, 2)
  local ex = DX[g.dir] * 3
  rectf(x - 4 + ex, y - 3, 9, 4, BLACK)
  if broken then text('x', x + ex, y - 9, RED, 1, 1) if clock % 9 == g.i then burst(OX + x, OY + y - 6, 1, GREY, 0.8, 20, -0.02) end
  else rectf(x - 3 + ex, y - 2, 2, 2, LIME) rectf(x + 2 + ex, y - 2, 2, 2, LIME) end
  if clock // 10 % 2 == 0 then circf(x, y - 8, 1, broken and DARK or YELLOW) end
end
function draw()
  if not tiles then make_garden() tiles = {[2] = sprite('.............. .............. .............. .............. .............. ......l7...... .....l776..... .....7766..... ......66......'),
    [3] = sprite('.............. ......a.a..... .....a.aaa.... ......aaa..... .....555a5.... .....55555.... .....65555.... ......555..... ......655..... .......5...... .......5......')} end
  cls(BLACK)
  spr(back, 0, 0)
  cam(-OX, -OY)
  mdraw(grid, tiles, 0, 0, C)
  if fruit then local x, y = fruit.x * C + 7, fruit.y * C + 7 glow(x, y, 20, PINK, 0.5) ball(x, y + 1, 5, PINK) line(x, y - 4, x - 3, y - 8, LIME, 2) line(x, y - 4, x + 3, y - 8, LIME, 2) tri(x - 2, y + 5, x + 2, y + 5, x, y + 9, PINK) end
  for _, m in ipairs(men) do
    if not deadt or not m.hit then
      m.hit = nil
      local x, y = pos(m)
      if m.safe % 6 < 4 then
        if scared > 0 then glow(x, y, 26, YELLOW, 0.5) circ(x, y, 10 + clock // 4 % 3, YELLOW) end
        spr(RABBIT[m.i][m.move > 0.5 and 2 or 1], x - 6, y - 7, m.dir == 3 and 1 or 0)
      end
    end
  end
  for _, g in ipairs(ghosts) do robot(g, pos(g)) end
  if pop then text(pop.s, pop.x, pop.y - 6, CYAN, 1, 1) end
  cam()
  parts()
  hud(22)
  if mode == 3 then text(men[1].score, 8, 5, P1) text(men[2].score, W - 8, 5, P2, 1, 2) else text(score, 8, 5, WHITE) end
  ctext(tr'Tuin ' .. stage, 5, SILVER)
  for i = 1, lives do spr(RABBIT[1][1], 146 + i * 13, 5) end
  for i, m in ipairs(men) do local x = mode == 3 and (i == 1 and 70 or 380) or 330 + i * 60 rectf(x, 9, 50, 4, DARK) rectf(x, 9, m.energy / 2, 4, i == 1 and P1 or P2) end
  if wait > 0 then ctext(tr'Klaar?', 170, YELLOW, 2, BLACK) end
end
