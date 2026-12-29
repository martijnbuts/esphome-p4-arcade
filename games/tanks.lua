-- titel: Tankslag
-- titel.en: Tank Battle
-- tekst: Verdedig je basis tegen golven tanks, of vecht samen in de doolhof.
-- tekst.en: Defend your base against waves of tanks, or fight in the maze.
-- icoon: ...88... ...88... c..88..c cccccccc ccc88ccc cc8888cc cccccccc c......c
-- kleur: 12
-- spelers: 1 of 2 spelers
translations = {en = {
  ['  K'] = '  P',
  ['Rijden met de stick of pijltjes, A = schieten, B = mijn leggen (3 per veld).'] = 'Drive with the stick or arrows, A = shoot, B = lay a mine (3 per field).',
  ['Bescherm de zendmast onderaan. Stenen muren gaan stuk, stalen alleen met kracht 3.'] = 'Protect the mast at the bottom. Brick walls break, steel only with power 3.',
  ['Kisten: ster = sterker, hart = leven, klok = vijanden staan stil, schop = stalen basis.'] = 'Crates: star = stronger, heart = life, clock = enemies freeze, shovel = steel base.',
  ['Basis verloren'] = 'Base lost',
  ['Veld '] = 'Field ',
  ['Alle velden verdedigd!'] = 'All fields defended!',
  ['Blauw '] = 'Blue ',
  ['Oranje '] = 'Orange ',
  ['Eerste met 5'] = 'First to 5',
  ['Mijnen '] = 'Mines ',
  ['   nog '] = '   to go: ',
  ['Vijanden staan stil'] = 'Enemies are frozen',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers samen', tr'2 tegen elkaar'}, players = {1, 2, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 1,
  help = {tr'Rijden met de stick of pijltjes, A = schieten, B = mijn leggen (3 per veld).',
    tr'Bescherm de zendmast onderaan. Stenen muren gaan stuk, stalen alleen met kracht 3.',
    tr'Kisten: ster = sterker, hart = leven, klok = vijanden staan stil, schop = stalen basis.'}}
local C, MW, MH, OX, OY = 10, 48, 27, 16, 26
local BRICK, STEEL, WATER, BUSH, BASE = 1, 2, 3, 4, 5
local grid, tanks, shells, boxes, mines, base, stage, queue, clock, score, mode, level, frozen, wait, wins, over_
local DX, DY = {1, 0, -1, 0}, {0, 1, 0, -1}
local TANK = {}
for i, c in ipairs({SKY, ORANGE, SILVER, RED, GOLD}) do
  TANK[i] = {}
  for f = 1, 2 do
    local tr = f == 1 and {'1n', 'n1'} or {'n1', '1n'}
    local rows = {'........aa........'}
    rows = {}
    local body = {'.......aa.......', '.......aa.......', '.......aa.......', '...aaaaaaaaaa...', '...aaaaaaaaaa...', '...aabbbbbbaa...', '...aabb77bbaa...',
      '...aabb77bbaa...', '...aabbbbbbaa...', '...aaaaaaaaaa...', '...aaaaaaaaaa...', '...aa.aaaa.aa...', '................', '................'}
    for y, r in ipairs(body) do
      local t = y >= 3 and y <= 13 and tr[y % 2 + 1] or '..'
      rows[y] = r:sub(1, 1) .. t .. r:sub(4, 13) .. t .. r:sub(16)
    end
    TANK[i][f] = sprite(table.concat(rows, ' '), {[10] = c, [11] = mixc(c, BLACK, 0.35), [7] = mixc(c, WHITE, 0.5)})
  end
end
local MAPS = {
  {'..11..11..11..11..11..11', '..11..11..22..11..11..11', '..11..11......11..11..11', '......1111..1111........', '22..11..........11....22', '....1111..44..1111......', '..11..11..44..11..11..11', '..11..11......11..11..11', '..11..111111111..11...11'},
  {'....22......1....22.....', '.44.1..11...1..11.1.444.', '.44.1..11......11.1.444.', '....1111..33333..111....', '11........33333.......11', '..4444.11......11.4444..', '..4444.1..1111..1.4444..', '.......1...22...1.......', '..111......11......111..'},
  {'..1..1..1..11..1..1..1..', '..1..1..1..22..1..1..1..', '..33333333....33333333..', '....11....1111....11....', '222.11.44......44.11.222', '....11.44.1111.44.11....', '..33333333....33333333..', '..1..1..........1..1....', '..1..1..111111..1..1....'},
  {'444444............444444', '4422224..111111..4222244', '44....4..1....1..4....44', '...11....1.22.1....11...', '...11..............11...', '.1111113333..33331111111', '......1..........1......', '..44..1..11..11..1..44..', '..44.....11..11.....44..'}}
local TILES = {}
do
  local function tile(rows) return sprite(rows) end
  TILES[BRICK] = tile('4444434444 4444434444 4444434444 4444434444 3333333333 3444444443 3444444443 3444444443 3444444443 3333333333')
  TILES[STEEL] = tile('oooooooooo oooooooooo oommmmmmoo oomllllmoo oomllllmoo oomllllmoo oomllllmoo oommmmmmoo oooooooooo oooooooooo')
  TILES[WATER] = tile('gggggggggg gggggggggg ggjjjggggg gggggggggg gggggggggg gggggggggg gggggiiigg gggggggggg gggggggggg gggggggggg')
end
local LEAF = {[BUSH] = sprite('aa99aaaaaa a999aaabba a999aabbba aa99aaabba aaaaaaaaaa aabbaaa99a abbbaa999a aabbaa999a aaaaaaa99a aaaaaaaaaa')}
local function build()
  grid = map(MW, MH)
  shells, boxes, mines, tanks, frozen, over_ = {}, {}, {}, {}, 0, nil
  local m = MAPS[(stage - 1) % #MAPS + 1]
  for y, row in ipairs(m) do for x = 1, #row do
    local v = tonumber(row:sub(x, x)) or 0
    for i = 0, 1 do for j = 0, 1 do mset(grid, (x - 1) * 2 + i, 3 + (y - 1) * 2 + j, v) end end
  end end
  if mode < 3 then
    for x = 21, 26 do for y = 23, 26 do mset(grid, x, y, (x < 23 or x > 24 or y < 25) and BRICK or BASE) end end
    base = {x = 23, y = 25, alive = true}
  else base = nil for y = 23, 26 do for x = 0, MW - 1 do mset(grid, x, y, 0) end end end
  queue = mode < 3 and 8 + stage * 2 + level * 2 + (mode == 2 and 4 or 0) or 0
  wait = 80
end
local function new_tank(kind, x, y, dir)
  local t = {kind = kind, x = x, y = y, dir = dir, heat = 0, hp = 1, speed = 0.8, power = 1, born = 60}
  tanks[#tanks + 1] = t
  return t
end
local function hero(i, keep)
  local t = new_tank(i, i == 1 and (mode == 3 and 0 or 17 * C) or (mode == 3 and (MW - 2) * C or 29 * C), mode == 3 and (i == 1 and 25 * C or 0) or 25 * C, i == 1 and 4 or mode == 3 and 2 or 4)
  t.player, t.speed, t.hp, t.born = i, 1.15, mode == 3 and 3 or 1, 120
  t.power, t.lives, t.mines = keep and keep.power or 1, keep and keep.lives or 3, 3
  return t
end
local heroes
function init(m, l)
  mode, level, stage, score, clock, wins = m, l, 1, 0, 0, {0, 0}
  build()
  heroes = {hero(1)}
  if m > 1 then heroes[2] = hero(2) end
  music(125, 'C3 . C3 C3 E3 . G3 . A3 . G3 E3 D3 . . .', 'C2 . . . G1 . . . F1 . . . G1 . . .')
end
-- Is het vak van een tank (20 bij 20) hier vrij?
local function clear(t, x, y)
  if x < 0 or y < 0 or x > (MW - 2) * C or y > (MH - 2) * C then return false end
  for cy = math.floor(y / C), math.floor((y + 19) / C) do for cx = math.floor(x / C), math.floor((x + 19) / C) do
    local c = mget(grid, cx, cy)
    if c == BRICK or c == STEEL or c == WATER or c == BASE then return false end
  end end
  for _, o in ipairs(tanks) do
    if o ~= t and math.abs(o.x - x) < 19 and math.abs(o.y - y) < 19 and not (math.abs(o.x - t.x) < 19 and math.abs(o.y - t.y) < 19) then return false end
  end
  return true
end
local function drive(t, d)
  if d ~= t.dir then
    t.dir = d
    -- Netjes op het rooster, anders past hij nergens tussen
    if d % 2 == 0 then t.x = math.floor(t.x / C + 0.5) * C else t.y = math.floor(t.y / C + 0.5) * C end
  end
  local x, y = t.x + DX[d] * t.speed, t.y + DY[d] * t.speed
  if clear(t, x, y) then t.x, t.y = x, y t.roll = (t.roll or 0) + 1 return true end
end
local function fire(t)
  if t.heat > 0 then return end
  t.heat = t.player and (t.power >= 2 and 18 or 28) or 70 - level * 10
  shells[#shells + 1] = {x = t.x + 10 + DX[t.dir] * 10, y = t.y + 10 + DY[t.dir] * 10, dir = t.dir, by = t, v = t.player and (t.power >= 2 and 5 or 4) or 2.6 + level * 0.4, steel = t.power >= 3}
  sfx(3, 900, 300, 90, t.player and 0.4 or 0.2)
end
local function blow(x, y, n)
  burst(OX + x, OY + y, n, ORANGE, 3, 35) burst(OX + x, OY + y, n // 2, YELLOW, 2, 25) burst(OX + x, OY + y, n // 2, GREY, 1.5, 45)
end
local function hit_tank(t, s)
  if t.born > 0 and t.player then sfx(1, 900, 900, 40, 0.3) return end
  t.hp = t.hp - 1
  if t.hp > 0 then sfx(1, 500, 300, 60, 0.4) t.lit = 6 return end
  t.dead = true
  blow(t.x + 10, t.y + 10, 30)
  sfx(3, 600, 40, 500, 0.7)
  if t.player then t.lives = t.lives - 1
  elseif s and s.by.player then
    score = score + 100 * (t.kind - 2)
    if t.gift or rnd() < 0.1 then boxes[#boxes + 1] = {x = rndi(2, MW - 4) * C, y = rndi(3, MH - 6) * C, k = rndi(1, 4), t = 900} end
  end
end
local function shell_step(s)
  for _ = 1, 2 do
    s.x, s.y = s.x + DX[s.dir] * s.v / 2, s.y + DY[s.dir] * s.v / 2
    if s.x < 0 or s.y < 0 or s.x >= MW * C or s.y >= MH * C then return true end
    for _, t in ipairs(tanks) do
      if t ~= s.by and not t.dead and s.x > t.x and s.x < t.x + 20 and s.y > t.y and s.y < t.y + 20 then
        if mode == 3 or (t.player == nil) ~= (s.by.player == nil) then hit_tank(t, s) return true end
      end
    end
    local cx, cy = math.floor(s.x / C), math.floor(s.y / C)
    local side = s.dir % 2 == 0
    local hit_
    for k = -1, 0 do
      local x, y = side and math.floor((s.x + 5) / C) + k or cx, side and cy or math.floor((s.y + 5) / C) + k
      local c = mget(grid, x, y)
      if c == BRICK or (c == STEEL and s.steel) then mset(grid, x, y, 0) hit_ = true burst(OX + x * C + 5, OY + y * C + 5, 4, c == BRICK and RUST or SILVER, 1.5, 20)
      elseif c == STEEL then hit_ = true sfx(1, 1200, 1000, 30, 0.2)
      elseif c == BASE and base.alive then base.alive = false blow(240, 260, 60) sfx(3, 500, 30, 900, 0.8) hit_ = true end
    end
    if hit_ then sfx(3, 500, 200, 40, 0.2) return true end
  end
end
local function think(t)
  t.wait = (t.wait or 0) - 1
  if t.wait <= 0 or not t.moved then
    t.wait = rndi(30, 120)
    local d
    local goal = rnd() < 0.55 and base and {x = 230, y = 250} or heroes[rndi(1, #heroes)]
    if rnd() < 0.35 + level * 0.12 and goal then
      local x, y = goal.x - t.x, goal.y - t.y
      d = math.abs(x) > math.abs(y) and (x > 0 and 1 or 3) or (y > 0 and 2 or 4)
      if not clear(t, t.x + DX[d] * 2, t.y + DY[d] * 2) and t.moved == false then d = rndi(1, 4) end
    else d = rndi(1, 4) end
    t.go = d
  end
  t.moved = drive(t, t.go) or false
  -- Schiet als er iets te raken valt
  local x, y = t.x + 10, t.y + 10
  local see = rnd() < 0.012
  for _, h in ipairs(heroes) do
    if not h.dead and h.lives > 0 then
      if t.dir % 2 == 1 and math.abs(h.y - t.y) < 12 and sgn(h.x - t.x) == DX[t.dir] then see = see or rnd() < 0.06 * level end
      if t.dir % 2 == 0 and math.abs(h.x - t.x) < 12 and sgn(h.y - t.y) == DY[t.dir] then see = see or rnd() < 0.06 * level end
    end
  end
  if not t.moved and rnd() < 0.05 then see = true end
  if see then fire(t) end
end
function update()
  clock = clock + 1
  if wait > 0 then wait = wait - 1 return end
  if frozen > 0 then frozen = frozen - 1 end
  local foes = 0
  for _, t in ipairs(tanks) do
    t.heat = t.heat - 1
    t.born = math.max(0, t.born - 1)
    if t.player then
      local x, y = stick(t.player)
      local d
      if math.abs(x) > math.abs(y) then d = x > 0.35 and 1 or x < -0.35 and 3 else d = y > 0.35 and 2 or y < -0.35 and 4 end
      if d then drive(t, d) if clock % 8 == 0 then sfx(2, 60, 55, 60, 0.08) end end
      if btn(A, t.player) then fire(t) end
      if btnp(B, t.player) and t.mines > 0 then t.mines = t.mines - 1 mines[#mines + 1] = {x = t.x + 10, y = t.y + 10, by = t, t = 60} sfx(1, 300, 200, 80, 0.4) end
      each(boxes, function(b)
        if math.abs(b.x - t.x) < 18 and math.abs(b.y - t.y) < 18 then
          sfx(1, 500, 1500, 200, 0.5) score = score + 200
          if b.k == 1 then t.power = math.min(3, t.power + 1) elseif b.k == 2 then if mode == 3 then t.hp = t.hp + 1 else t.lives = t.lives + 1 end
          elseif b.k == 3 then frozen = 420
          elseif base then for xx = 21, 26 do for yy = 23, 26 do if mget(grid, xx, yy) ~= BASE then mset(grid, xx, yy, STEEL) end end end else t.mines = 3 end
          return true
        end
      end)
    else
      foes = foes + 1
      if t.born == 0 and frozen == 0 then think(t) end
    end
    if t.lit then t.lit = t.lit - 1 if t.lit <= 0 then t.lit = nil end end
  end
  each(shells, shell_step)
  for i = #shells, 1, -1 do for j = i - 1, 1, -1 do
    local a, b = shells[i], shells[j]
    if a and b and a.by ~= b.by and math.abs(a.x - b.x) < 6 and math.abs(a.y - b.y) < 6 then table.remove(shells, i) table.remove(shells, j) burst(OX + a.x, OY + a.y, 6, WHITE, 1, 15) break end
  end end
  each(mines, function(m)
    m.t = m.t - 1
    if m.t > 0 then return end
    for _, t in ipairs(tanks) do
      if t ~= m.by and (mode == 3 or not t.player) and math.abs(t.x + 10 - m.x) < 14 and math.abs(t.y + 10 - m.y) < 14 then t.hp = 1 t.born = 0 hit_tank(t, {by = m.by}) blow(m.x, m.y, 20) return true end
    end
  end)
  each(boxes, function(b) b.t = b.t - 1 return b.t <= 0 end)
  each(tanks, function(t) return t.dead end)
  if mode == 3 then
    if clock % 700 == 0 and #boxes < 3 then boxes[#boxes + 1] = {x = rndi(4, MW - 6) * C, y = rndi(3, MH - 4) * C, k = pick({1, 2, 4}), t = 900} end
    local a, b = heroes[1], heroes[2]
    if (a.dead or b.dead) then
      over_ = (over_ or 90) - 1
      if over_ == 0 then
        if not (a.dead and b.dead) then local w = a.dead and 2 or 1 wins[w] = wins[w] + 1 end
        if wins[1] >= 5 or wins[2] >= 5 then finish(wins[1] >= 5 and tr'Blauw wint!' or tr'Oranje wint!', nil, wins[1] .. ' - ' .. wins[2]) return end
        stage = stage + 1 build() heroes = {hero(1), hero(2)}
      end
    end
    return
  end
  for i, h in ipairs(heroes) do if h.dead and h.lives > 0 then heroes[i] = hero(i, {power = 1, lives = h.lives}) end end
  if queue > 0 and foes < 3 + level + (mode == 2 and 1 or 0) and clock % (90 - level * 15) == 0 then
    local x = pick({0, 23 * C, (MW - 2) * C})
    local ok = true
    for _, t in ipairs(tanks) do if math.abs(t.x - x) < 24 and t.y < 24 then ok = false end end
    if ok then
      queue = queue - 1
      local k = math.min(5, 3 + rndi(0, math.min(2, stage // 2)))
      local t = new_tank(k, x, 0, 2)
      t.speed, t.hp, t.gift = ({0.6, 1, 0.5})[k - 2] + level * 0.08, ({1, 1, 3})[k - 2], queue % 4 == 0
    end
  end
  local any = false
  for _, h in ipairs(heroes) do if h.lives > 0 then any = true end end
  if not base.alive or not any then
    over_ = (over_ or 70) - 1
    if over_ <= 0 then finish(base.alive and tr'Verslagen' or tr'Basis verloren', score, tr'Veld ' .. stage) end
  elseif queue == 0 and foes == 0 then
    over_ = (over_ or 80) - 1
    if over_ <= 0 then
      score = score + 500 stage = stage + 1
      if stage > 12 then finish(tr'Alle velden verdedigd!', score) return end
      build()
      for i, h in ipairs(heroes) do if h.lives > 0 then heroes[i] = hero(i, h) end end
    end
  end
end
-- De tegels: getekend in plaats van uit punten, zodat stenen en staal diepte hebben
local ready
local function make_tiles()
  ready = true
  cls(BLACK)
  for y = 0, 1 do for x = -1, 1 do
    local px, py, k = x * 5 + y * 2.5 + 0.25, y * 5 + 0.25, (x + y * 2) % 3 * 0.08
    box(px, py, 4.5, 4.5, mixc(RUST, WHITE, k + 0.18), 0.5) box(px, py + 1, 4.5, 3.5, mixc(RUST, BLACK, 0.12 - k), 0.5)
  end end
  TILES[BRICK] = grab(0, 0, C, C)
  cls(SLATE) box(0, 0, C, C, SILVER, 2) box(0.5, 1, C - 1, C - 1.5, GREY, 2) grad(2, 2, C - 4, C - 4, ICE, MAUVE) rectf(2, 2, C - 4, 0.5, WHITE)
  TILES[STEEL] = grab(0, 0, C, C)
  cls(OCEAN) glow(3, 3, 7, SKY, 0.5) rectf(1, 3, 4, 0.5, CYAN, 0.7) rectf(5, 7, 4, 0.5, CYAN, 0.6)
  TILES[WATER] = grab(0, 0, C, C)
  cls(CLEAR)
  for i = 0, 5 do local x, y = 5 + math.cos(i * 1.05) * 3, 5 + math.sin(i * 1.05) * 3 circf(x + 0.5, y + 0.7, 2.6, mixc(GREEN, BLACK, 0.5)) circf(x, y, 2.4, i % 2 == 0 and GREEN or mixc(GREEN, TEAL, 0.5)) circf(x - 0.7, y - 0.7, 0.8, LIME, 0.8) end
  ball(5, 5, 2.4, GREEN)
  LEAF[BUSH] = grab(0, 0, C, C, true)
end
function draw()
  if not ready then make_tiles() end
  cls(DARK)
  cam(-OX, -OY)
  grad(0, 0, MW * C, MH * C, mixc(MUD, BLACK, 0.45), mixc(MUD, BLACK, 0.65))
  mdraw(grid, TILES, 0, 0, C)
  if base then
    if base.alive then box(231, 251, 18, 18, NAVY, 3) line(240, 255, 235, 267, SILVER, 2) line(240, 255, 245, 267, SILVER, 2) line(237, 262, 243, 262, SILVER) glow(240, 255, 24, CYAN, 0.45) circ(240, 255, 2 + clock % 60 / 12, CYAN, 1 - clock % 60 / 70) circf(240, 255, 2, RED)
    else rectf(231, 262, 18, 6, GREY) line(233, 252, 246, 266, DARK, 3) end
  end
  for _, m in ipairs(mines) do circf(m.x, m.y, 4, m.t > 0 and GREY or m.by.player == 1 and P1 or P2) circf(m.x, m.y, 1, clock % 30 < 15 and RED or BLACK) end
  for _, b in ipairs(boxes) do if b.t > 200 or b.t % 12 < 7 then
    glow(b.x + 10, b.y + 10, 24, WHITE, 0.4) box(b.x + 1, b.y + 1, 18, 18, ({GOLD, RED, OCEAN, GREEN})[b.k], 4)
    if b.k == 1 then text('*', b.x + 10, b.y + 3, WHITE, 2, 1) elseif b.k == 2 then circf(b.x + 7, b.y + 8, 3, WHITE) circf(b.x + 13, b.y + 8, 3, WHITE) tri(b.x + 4, b.y + 9, b.x + 16, b.y + 9, b.x + 10, b.y + 16, WHITE)
    elseif b.k == 3 then circ(b.x + 10, b.y + 10, 6, WHITE) line(b.x + 10, b.y + 10, b.x + 10, b.y + 6, WHITE) line(b.x + 10, b.y + 10, b.x + 13, b.y + 10, WHITE)
    else line(b.x + 5, b.y + 15, b.x + 14, b.y + 6, WHITE, 2) end
  end end
  for _, t in ipairs(tanks) do
    if t.born == 0 or t.born % 8 < 5 then
      glow(t.x + 12, t.y + 13, 17, BLACK, 0.9)
      sprr(TANK[t.kind][(t.roll or 0) // 4 % 2 + 1], t.x + 10, t.y + 10, (t.dir) * PI / 2, 1.25, t.lit and WHITE or t.gift and clock % 20 < 6 and WHITE or nil)
      if t.player and t.born > 0 then circf(t.x + 10, t.y + 10, 13, CYAN, 0.2) circ(t.x + 10, t.y + 10, 13, WHITE) end
      if mode == 3 then for k = 1, t.hp do rectf(t.x + k * 5, t.y - 4, 4, 2, GREEN) end end
    end
  end
  for _, s in ipairs(shells) do orb(s.x, s.y, s.steel and 3 or 2, s.by.player and CYAN or CORAL, 12) end
  mdraw(grid, LEAF, 0, 0, C)
  cam()
  parts()
  hud(24)
  if mode == 3 then
    text(tr'Blauw ' .. wins[1], 10, 6, P1) text(tr'Oranje ' .. wins[2], W - 10, 6, P2, 1, 2) ctext(tr'Eerste met 5', 6, SILVER)
    text(tr'Mijnen ' .. heroes[1].mines, 100, 6, SILVER) text(tr'Mijnen ' .. heroes[2].mines, W - 100, 6, SILVER, 1, 2)
  else
    text(score, 10, 6, WHITE) ctext(tr'Veld ' .. stage .. tr'   nog ' .. queue, 6, SILVER)
    for i, h in ipairs(heroes) do text('x' .. math.max(0, h.lives) .. tr'  K' .. h.power .. '  M' .. h.mines, i == 1 and 80 or W - 10, 6, i == 1 and P1 or P2, 1, i == 1 and 0 or 2) end
  end
  if wait > 0 then ctext(mode == 3 and tr'Ronde ' .. stage or tr'Veld ' .. stage, 130, WHITE, 4, BLACK) end
  if frozen > 0 then ctext(tr'Vijanden staan stil', 30, CYAN) end
end
