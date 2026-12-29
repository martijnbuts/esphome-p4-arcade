-- titel: Lichtlijnen
-- titel.en: Light Lines
-- tekst: Rijd met je lichtmotor en sluit de anderen in. Wie het laatst rijdt wint.
-- tekst.en: Ride your light cycle and trap the others. The last one riding wins.
-- icoon: iiiiii.. .....i.. .....i.. .5...i.. .5...i.. .5...iil .55555.. .....l..
-- kleur: 15
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Sturen met de stick of pijltjes. Raak geen lijn en geen muur.'] = 'Steer with the stick or arrows. Do not touch a line or a wall.',
  ['A = turbo zolang je balk vol is. B = spring over één lijn, drie keer per ronde.'] = 'A = turbo while your bar lasts. B = jump over one line, three times a round.',
  ['Wie als laatste over is krijgt een punt. Eerste met 5 punten wint.'] = 'The last one left gets a point. First to 5 points wins.',
  [' wint!'] = ' wins!',
  [' wint'] = ' wins',
  ['Na '] = 'After ',
  [' rondes'] = ' rounds',
  ['Rijden!'] = 'Ride!',
  ['Gelijk'] = 'A draw',
}}

info = {
  modes = {tr'1 tegen het scherm', tr'2 spelers samen', tr'2 tegen elkaar'}, players = {1, 2, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 2,
  help = {tr'Sturen met de stick of pijltjes. Raak geen lijn en geen muur.',
    tr'A = turbo zolang je balk vol is. B = spring over één lijn, drie keer per ronde.',
    tr'Wie als laatste over is krijgt een punt. Eerste met 5 punten wint.'}}
local C, CW, CH, OY = 4, 126, 68, 24
local grid, bikes, clock, wait, round, level, mode, walls, over_
local DX, DY = {1, 0, -1, 0}, {0, 1, 0, -1}
local function spawn()
  grid = map(CW, CH)
  walls = {}
  local function wall(x, y, w, h) walls[#walls + 1] = {x, y, w, h} for i = x, x + w - 1 do for j = y, y + h - 1 do mset(grid, i, j, 9) end end end
  wall(0, 0, CW, 1) wall(0, CH - 1, CW, 1) wall(0, 0, 1, CH) wall(CW - 1, 0, 1, CH)
  local k = round % 5
  if k == 2 then wall(55, 26, 16, 16) elseif k == 3 then wall(30, 15, 2, 38) wall(94, 15, 2, 38)
  elseif k == 4 then for i = 0, 3 do wall(26 + i * 24, 20 + i % 2 * 24, 5, 5) end
  elseif k == 0 then wall(20, 33, 34, 2) wall(72, 33, 34, 2) end
  local places = {{12, 34, 1}, {113, 34, 3}, {63, 10, 2}, {63, 57, 4}}
  for i, b in ipairs(bikes) do
    b.x, b.y, b.dir = places[i][1], places[i][2], places[i][3]
    b.queue, b.alive, b.turbo, b.jumps, b.trail, b.jump = {}, true, 100, 3, {}, 0
    mset(grid, b.x, b.y, i)
  end
  wait, over_ = 100, nil
end
function init(m, l)
  mode, level, clock, round = m, l, 0, 1
  bikes = {{player = 1, color = SKY, dark = OCEAN, name = tr'Blauw', wins = 0}}
  if m > 1 then bikes[2] = {player = 2, color = ORANGE, dark = RUST, name = tr'Oranje', wins = 0} end
  local extra = {{color = LIME, dark = TEAL, name = tr'Groen'}, {color = PINK, dark = PURPLE, name = tr'Roze'}, {color = ORANGE, dark = RUST, name = tr'Oranje'}}
  for i = 1, m == 1 and 3 or m == 2 and 2 or 0 do extra[i].wins = 0 bikes[#bikes + 1] = extra[i] end
  spawn()
  music(160, 'A4 . A4 C5 . A4 E5 . D5 . C5 . B4 . G4 .', 'A2 A2 A2 A2 A2 A2 A2 A2 F2 F2 F2 F2 G2 G2 G2 G2')
end
-- Hoeveel ruimte is er vanaf hier? Telt vrije vakken, tot een grens
local function room(sx, sy, limit)
  local seen, list, n = {[sy * CW + sx] = true}, {sx, sy}, 1
  local at = 1
  while at < #list and n < limit do
    local x, y = list[at], list[at + 1]
    at = at + 2
    for d = 1, 4 do
      local nx, ny = x + DX[d], y + DY[d]
      local k = ny * CW + nx
      if not seen[k] and mget(grid, nx, ny) == 0 then seen[k] = true n = n + 1 list[#list + 1] = nx list[#list + 1] = ny end
    end
  end
  return n
end
local function think(b)
  local best_v, best_d = -1, b.dir
  local target
  for _, o in ipairs(bikes) do if o.alive and o.player and (not target or dist(o.x, o.y, b.x, b.y) < dist(target.x, target.y, b.x, b.y)) then target = o end end
  local ahead = 0
  for k = 1, 12 do if mget(grid, b.x + DX[b.dir] * k, b.y + DY[b.dir] * k) ~= 0 then break end ahead = k end
  -- Rechtuit is meestal goed: alleen goed nadenken als er iets in de weg zit, of af en toe
  if ahead > 4 + level * 2 and rnd() > 0.02 * level then return b.dir end
  for t = -1, 1 do
    local d = (b.dir - 1 + t) % 4 + 1
    local x, y = b.x + DX[d], b.y + DY[d]
    if mget(grid, x, y) == 0 then
      local v = room(x, y, 40 * level * level) * 10
      local free = 0
      for k = 1, 20 do if mget(grid, x + DX[d] * k, y + DY[d] * k) ~= 0 then break end free = k end
      v = v + free * 2 + (t == 0 and 6 or 0) + rnd(12)
      if target and level > 1 then
        local tx, ty = target.x + DX[target.dir] * 8, target.y + DY[target.dir] * 8
        v = v + math.max(0, 40 - dist(x, y, tx, ty)) * 0.4
      end
      if v > best_v then best_v, best_d = v, d end
    end
  end
  return best_d
end
local function crash(b)
  b.alive = false
  burst(b.x * C + 6, b.y * C + OY + 2, 40, b.color, 4, 50)
  burst(b.x * C + 6, b.y * C + OY + 2, 15, WHITE, 2, 30)
  sfx(3, 3000, 200, 500, 0.7)
end
local function step(b, i)
  if not b.player then b.dir = think(b)
  elseif #b.queue > 0 then local d = table.remove(b.queue, 1) if d % 2 ~= b.dir % 2 then b.dir = d end end
  local x, y = b.x + DX[b.dir], b.y + DY[b.dir]
  if b.jump > 0 then
    b.jump = b.jump - 1
    if x < 1 or y < 1 or x > CW - 2 or y > CH - 2 then crash(b) return end
    b.x, b.y = x, y
    if b.jump == 0 and mget(grid, x, y) ~= 0 then crash(b) end
    return
  end
  if mget(grid, x, y) ~= 0 then
    if not b.player and b.jumps > 0 and level > 1 and mget(grid, x, y) ~= 9 then b.jumps = b.jumps - 1 b.jump = 4 sfx(1, 300, 900, 120, 0.3) return end
    crash(b) return
  end
  b.x, b.y = x, y
  mset(grid, x, y, i)
end
function update()
  clock = clock + 1
  if wait > 0 then
    wait = wait - 1
    if wait == 60 or wait == 30 then sfx(0, 400, 400, 80, 0.4) elseif wait == 1 then sfx(0, 800, 800, 200, 0.4) end
    return
  end
  if over_ then
    over_ = over_ - 1
    if over_ <= 0 then
      for _, b in ipairs(bikes) do
        if b.wins >= 5 then
          if mode == 3 then finish(b.name .. tr' wint!', nil, bikes[1].wins .. ' - ' .. bikes[2].wins)
          else finish(b.player and tr'Gewonnen!' or b.name .. tr' wint', b.player and math.max(10, 1000 * level - round * 50) or nil, tr'Na ' .. round .. tr' rondes') end
          return
        end
      end
      round = round + 1
      spawn()
    end
    return
  end
  local left, last = 0, nil
  for i, b in ipairs(bikes) do
    if b.alive then
      local fast
      if b.player then
        local x, y = stick(b.player)
        local d
        if math.abs(x) > math.abs(y) then d = x > 0.4 and 1 or x < -0.4 and 3 else d = y > 0.4 and 2 or y < -0.4 and 4 end
        local newest = b.queue[#b.queue] or b.dir
        if d and d ~= newest and d % 2 ~= newest % 2 and #b.queue < 2 then b.queue[#b.queue + 1] = d end
        fast = btn(A, b.player) and b.turbo > 0
        if btnp(B, b.player) and b.jumps > 0 and b.jump == 0 then b.jumps = b.jumps - 1 b.jump = 4 sfx(1, 300, 900, 120, 0.4) end
      else fast = b.turbo > 60 and level == 3 and clock % 300 < 60 end
      b.turbo = clamp(b.turbo + (fast and -1.2 or 0.15), 0, 100)
      if clock % (fast and 1 or 2) == 0 then step(b, i) end
    end
    if b.alive then left = left + 1 last = b end
  end
  if left <= 1 then
    if last then last.wins = last.wins + 1 sfx(0, 500, 1200, 300, 0.4) end
    winner = last
    over_ = 90
  end
end
local made, shine, line_ = {}, {}, {}
local function neon(color, soft)
  local key = color * 2 + (soft and 1 or 0)
  if not made[key] then
    cls(CLEAR)
    if soft then box(0, 0, C * 3, C * 3, color, C * 1.4, 0.10) made[key] = grab(0, 0, C * 3, C * 3, true)
    else rectf(0, 0, C, C, mixc(color, WHITE, 0.2)) made[key] = grab(0, 0, C, C) end
  end
  return made[key]
end
function draw()
  for _, b in ipairs(bikes) do neon(b.color, true) neon(b.color, false) neon(b.dark, false) end
  cls(BLACK)
  grad(0, OY, W, H - OY, mixc(NAVY, BLACK, 0.35), mixc(PURPLE, BLACK, 0.85))
  for x = 0, CW, 9 do rectf(4 + x * C, OY, 1, CH * C, NAVY) end
  for y = 0, CH, 9 do rectf(4, OY + y * C, CW * C, 1, NAVY) end
  for _, w in ipairs(walls) do rectf(4 + w[1] * C, OY + w[2] * C, w[3] * C, w[4] * C, GREY) rectf(4 + w[1] * C, OY + w[2] * C, w[3] * C, 1, SILVER) end
  -- Elk vakje van een spoor is een plaatje: eerst de gloed van alles, dan de lijnen zelf
  for i, b in ipairs(bikes) do shine[i] = b.alive and neon(b.color, true) or false line_[i] = neon(b.alive and b.color or b.dark, false) end
  mdraw(grid, shine, 4 - C, OY - C, C)
  mdraw(grid, line_, 4, OY, C)
  for _, b in ipairs(bikes) do
    if b.alive then
      local up = b.jump > 0 and 5 or 0
      glow(6 + b.x * C, OY + 2 + b.y * C - up, 26, b.color, 0.8)
      circf(6 + b.x * C, OY + 2 + b.y * C - up, 5, b.color)
      circf(6 + b.x * C, OY + 2 + b.y * C - up, 3, WHITE)
    end
  end
  parts()
  hud(22)
  for i, b in ipairs(bikes) do
    local x = 8 + (i - 1) * 126
    text(b.name, x, 2, b.alive and b.color or GREY)
    for k = 1, 5 do rectf(x + 44 + k * 9, 5, 7, 7, k <= b.wins and b.color or DARK) end
    if b.player then rectf(x, 16, 60, 3, DARK) rectf(x, 16, b.turbo * 0.6, 3, YELLOW) for k = 1, b.jumps do circf(x + 68 + k * 8, 17, 2, WHITE) end end
  end
  if wait > 0 then ctext(wait > 60 and tr'Ronde ' .. round or wait > 30 and tr'Klaar?' or tr'Rijden!', 130, WHITE, 4, BLACK)
  elseif over_ then ctext(winner and winner.name .. ' krijgt een punt' or tr'Gelijk', 140, winner and winner.color or WHITE, 2, BLACK) end
end
