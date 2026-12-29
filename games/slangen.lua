-- titel: Slangenarena
-- titel.en: Snake Arena
-- tekst: Eet, groei en sluit de andere slangen in. Pak ook de krachten!
-- tekst.en: Eat, grow and trap the other snakes. Grab the powers too!
-- icoon: ..aaaa.. .aa..aa. .aa..... ..aaaa.. .....aa. .aa..aa. .aaaa8a8 .....aaa
-- kleur: 11
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Stuur met de stick of pijltjes. A = sprint, dat kost lengte.'] = 'Steer with the stick or arrows. A = sprint, which costs length.',
  ['Raak geen muur, andere slang of jezelf. Elke 12 hapjes is er een nieuwe arena.'] = 'Do not hit a wall, a snake or yourself. A new arena after every 12 bites.',
  ['Blauw = traag, paars = door muren en slangen heen, geel = 3 keer punten.'] = 'Blue = slow, purple = through walls and snakes, yellow = triple points.',
  [' wint!'] = ' wins!',
  ['Stand: '] = 'Score: ',
  ['Eerste met 500 punten'] = 'First to 500 points',
  ['   nog '] = '   to go: ',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers samen', tr'2 tegen elkaar'}, players = {1, 2, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 2,
  help = {tr'Stuur met de stick of pijltjes. A = sprint, dat kost lengte.',
    tr'Raak geen muur, andere slang of jezelf. Elke 12 hapjes is er een nieuwe arena.',
    tr'Blauw = traag, paars = door muren en slangen heen, geel = 3 keer punten.'}}
local C, CW, CH, OY = 10, 50, 27, 26
local grid, snakes, food, power, stage, eaten, score, hits, clock, vs, level, note
local DX, DY = {1, 0, -1, 0}, {0, 1, 0, -1}
local COL = {SKY, ORANGE, LIME, PINK, CYAN}
local names = {tr'Blauw', tr'Oranje'}

local function free()
  for _ = 1, 400 do
    local x, y = rndi(1, CW - 2), rndi(1, CH - 2)
    if mget(grid, x, y) == 0 and mget(grid, x + 1, y) == 0 and mget(grid, x - 1, y) == 0 then return x, y end
  end
  return 1, 1
end
local function add_food() local x, y = free() food[#food + 1] = {x = x, y = y, big = rnd() < 0.15} end
local function spawn(s)
  local x, y = free()
  s.body = {{x, y}} s.len = 4 s.dead = nil s.ghost = 90 s.wait = 0 s.boost = 0
  s.dir = x < CW / 2 and 1 or 3 s.next = s.dir s.queue = nil
end
local function walls()
  local s = (stage - 1) % 6
  for x = 0, CW - 1 do mset(grid, x, 0, 9) mset(grid, x, CH - 1, 9) end
  for y = 0, CH - 1 do mset(grid, 0, y, 9) mset(grid, CW - 1, y, 9) end
  local function box_(x, y, w, h) for i = x, x + w - 1 do for j = y, y + h - 1 do mset(grid, i, j, 9) end end end
  if s == 1 then box_(12, 8, 1, 11) box_(37, 8, 1, 11)
  elseif s == 2 then box_(15, 7, 20, 1) box_(15, 19, 20, 1)
  elseif s == 3 then box_(24, 1, 2, 8) box_(24, 18, 2, 8) box_(8, 13, 10, 1) box_(32, 13, 10, 1)
  elseif s == 4 then for i = 0, 4 do box_(8 + i * 8, 6 + i % 2 * 8, 2, 6) end
  elseif s == 5 then box_(10, 6, 1, 15) box_(39, 6, 1, 15) box_(17, 6, 16, 1) box_(17, 20, 16, 1) end
end
local function new_stage()
  grid = map(CW, CH) food, power = {}, nil
  walls()
  for _, s in ipairs(snakes) do spawn(s) end
  for _ = 1, 3 + #snakes do add_food() end
  eaten = 0 note = 100
end
function init(mode, l)
  level, vs = l, mode == 3
  stage, score, clock = 1, 0, 0
  snakes = {}
  for i = 1, mode == 1 and 1 or 2 do snakes[i] = {player = i, color = COL[i], score = 0, lives = 3} end
  local bots = vs and l - 1 or l
  for i = 1, bots do snakes[#snakes + 1] = {color = COL[2 + i], score = 0, lives = 99, bot = true} end
  new_stage()
  music(150, 'A3 . C4 . E4 . C4 . G3 . B3 . D4 . B3 .', 'A2 A2 . A2 F2 F2 . F2 G2 G2 . G2 E2 E2 . E2')
end
local function blocked(x, y) return mget(grid, x, y) ~= 0 end
local function think(s)
  local h, bestd, best_ = s.body[#s.body], 1e9, s.dir
  local goal
  for _, f in ipairs(food) do
    local d = math.abs(f.x - h[1]) + math.abs(f.y - h[2])
    if not goal or d < goal.d then goal = {x = f.x, y = f.y, d = d} end
  end
  for turn_ = -1, 1 do
    local d = (s.dir - 1 + turn_) % 4 + 1
    local x, y = h[1] + DX[d], h[2] + DY[d]
    if not blocked(x, y) then
      local v = goal and math.abs(goal.x - x) + math.abs(goal.y - y) or 0
      local open = 0
      for k = 1, 4 + level * 2 do if blocked(x + DX[d] * k, y + DY[d] * k) then break end open = k end
      if open < 3 then v = v + 30 end
      if blocked(x + 1, y) then v = v + 2 end
      if blocked(x - 1, y) then v = v + 2 end
      v = v + rnd(5 - level)
      if v < bestd then bestd, best_ = v, d end
    end
  end
  return best_
end
local function die(s)
  for i, b in ipairs(s.body) do
    if mget(grid, b[1], b[2]) ~= 9 then mset(grid, b[1], b[2], 0) end
    if i % 3 == 0 then food[#food + 1] = {x = b[1], y = b[2]} end
    if i % 2 == 0 then burst(b[1] * C + 5, b[2] * C + OY + 5, 3, s.color, 2, 30) end
  end
  s.body = {} s.dead = 80
  sfx(2, 300, 50, 400, 0.5)
  if not s.bot then s.lives = s.lives - 1 end
end
local function step(s)
  local h = s.body[#s.body]
  if s.bot then s.dir = think(s)
  elseif s.queue then s.dir, s.queue = s.queue, nil end
  local x, y = h[1] + DX[s.dir], h[2] + DY[s.dir]
  local cell = mget(grid, x, y)
  if s.ghost > 0 and cell ~= 0 then
    if cell == 9 and (x <= 0 or y <= 0 or x >= CW - 1 or y >= CH - 1) then
      x = x <= 0 and CW - 2 or x >= CW - 1 and 1 or x
      y = y <= 0 and CH - 2 or y >= CH - 1 and 1 or y
    end
  elseif cell ~= 0 then die(s) return end
  s.body[#s.body + 1] = {x, y}
  if mget(grid, x, y) ~= 9 then mset(grid, x, y, 1) end
  while #s.body > s.len do
    local b = table.remove(s.body, 1)
    if mget(grid, b[1], b[2]) ~= 9 then mset(grid, b[1], b[2], 0) end
  end
  for i = #food, 1, -1 do
    local f = food[i]
    if f.x == x and f.y == y then
      table.remove(food, i)
      local n = f.big and 3 or 1
      s.len = s.len + n * 2
      local p = 10 * n * (s.triple and 3 or 1)
      s.score = s.score + p
      if not s.bot then score = score + p eaten = eaten + n sfx(0, 500 + s.len * 8, 900, 60, 0.3) end
      burst(x * C + 5, y * C + OY + 5, 6, f.big and YELLOW or CORAL, 1.5, 20)
      if #food < 3 + #snakes then add_food() end
    end
  end
  if power and power.x == x and power.y == y then
    if power.kind == 1 then for _, o in ipairs(snakes) do if o ~= s then o.slow = 300 end end
    elseif power.kind == 2 then s.ghost = 300 else s.triple = 480 end
    sfx(1, 400, 1600, 250, 0.5) power = nil
  end
end
function update()
  clock = clock + 1
  note = note > 0 and note - 1 or 0
  if note > 60 then return end
  if not power and clock % 500 == 0 then local x, y = free() power = {x = x, y = y, kind = rndi(1, 3), t = 420} end
  if power then power.t = power.t - 1 if power.t == 0 then power = nil end end
  local alive = 0
  for _, s in ipairs(snakes) do
    if s.dead then
      s.dead = s.dead - 1
      if s.dead <= 0 and s.lives > 0 then spawn(s) end
    else
      s.ghost = s.ghost > 0 and s.ghost - 1 or 0
      if s.slow then s.slow = s.slow - 1 if s.slow == 0 then s.slow = nil end end
      if s.triple then s.triple = s.triple - 1 if s.triple == 0 then s.triple = nil end end
      if s.player then
        local x, y = stick(s.player)
        local d
        if math.abs(x) > math.abs(y) then d = x > 0.4 and 1 or x < -0.4 and 3 else d = y > 0.4 and 2 or y < -0.4 and 4 end
        if d and d % 2 ~= s.dir % 2 then s.queue = d end
        s.fast = btn(A, s.player) and s.len > 5
        if s.fast and clock % 30 == 0 then s.len = s.len - 1 end
      end
      s.wait = s.wait - 1
      if s.wait <= 0 then
        s.wait = (s.fast and 3 or (s.bot and 9 - level or 8 - level)) * (s.slow and 2 or 1)
        step(s)
      end
    end
    if s.player and s.lives > 0 then alive = alive + 1 end
  end
  if vs then
    local a, b = snakes[1], snakes[2]
    if a.lives == 0 or b.lives == 0 or a.score >= 500 or b.score >= 500 then
      local w = a.lives == 0 and 2 or b.lives == 0 and 1 or a.score >= b.score and 1 or 2
      finish(names[w] .. tr' wint!', nil, tr'Stand: ' .. a.score .. ' - ' .. b.score)
    end
  elseif alive == 0 then finish(tr'Einde', score, 'Arena ' .. stage)
  elseif eaten >= 12 then stage = stage + 1 score = score + 100 sfx(0, 400, 1600, 400, 0.4) new_stage() end
end
local back, back_of
function draw()
  -- De muren veranderen alleen bij een nieuwe arena
  if back_of ~= grid then
    cls(BLACK)
    grad(0, 0, W, H, mixc(NAVY, TEAL, 0.25), mixc(NAVY, BLACK, 0.4))
    for y = 0, CH - 1 do for x = y % 2, CW - 1, 2 do rectf(6 + x * C, OY + y * C, C, C, WHITE, 0.04) end end
    cam(-6, -OY)
    for y = 0, CH - 1 do for x = 0, CW - 1 do if mget(grid, x, y) == 9 then rectf(x * C + 2, y * C + 3, C, C, BLACK, 0.3) end end end
    for y = 0, CH - 1 do for x = 0, CW - 1 do if mget(grid, x, y) == 9 then
      rectf(x * C, y * C, C, C, OCEAN) box(x * C + 0.5, y * C + 0.5, C - 1, C - 1, mixc(OCEAN, SKY, 0.35), 2) rectf(x * C + 1, y * C + 1, C - 2, 1, SKY)
    end end end
    back, back_of = grab(), grid
  end
  spr(back, 0, 0)
  cam(-6, -OY)
  for _, f in ipairs(food) do
    glow(f.x * C + 5, f.y * C + 5, f.big and 18 or 11, f.big and YELLOW or CORAL, 0.5)
    ball(f.x * C + 5, f.y * C + 5, f.big and 5 or 3.5, f.big and YELLOW or CORAL)
  end
  if power and (power.t > 90 or power.t % 10 < 6) then
    box(power.x * C - 1, power.y * C - 1, 12, 12, ({BLUE, PURPLE, GOLD})[power.kind], 3)
    text(({'z', 'o', '3'})[power.kind], power.x * C + 5, power.y * C - 1, WHITE, 1, 1)
  end
  for _, s in ipairs(snakes) do
    local n = #s.body
    if s.ghost == 0 or clock % 6 < 4 then
      for i, b in ipairs(s.body) do
        local c = i % 4 < 2 and s.color or mixc(s.color, BLACK, 0.25)
        if s.triple and i % 3 == 0 then c = YELLOW end
        local x, y = b[1] * C, b[2] * C
        box(x, y, C, C, mixc(c, BLACK, 0.25), i == n and 5 or 3)
        box(x + 0.5, y + 0.5, C - 1, C - 2.5, c, i == n and 4 or 3)
        box(x + 2, y + 1.5, C - 5, 2, WHITE, 1, 0.3)
      end
      local h = s.body[n]
      if h then
        local ax, ay = DX[s.dir], DY[s.dir]
        for k = -1, 1, 2 do
          local x, y = h[1] * C + 4.5 + ax * 2 + ay * 2.5 * k, h[2] * C + 4.5 + ay * 2 + ax * 2.5 * k
          circf(x, y, 1.5, WHITE) circf(x + ax * 0.7, y + ay * 0.7, 0.6, BLACK)
        end
      end
    end
  end
  cam()
  parts()
  hud(22)
  local a, b = snakes[1], snakes[2]
  text((vs and a.score or score) .. '', 8, 5, a.color, 1)
  for i = 1, a.lives do circf(70 + i * 12, 11, 4, a.color) end
  if b and b.player then
    if vs then text(b.score, W - 8, 5, b.color, 1, 2) end
    for i = 1, b.lives do circf(W - 70 - i * 12, 11, 4, b.color) end
  end
  ctext(vs and tr'Eerste met 500 punten' or 'Arena ' .. stage .. tr'   nog ' .. math.max(0, 12 - eaten), 5, WHITE)
  if note > 0 then ctext('Arena ' .. stage, 120, YELLOW, 4, BLACK) end
end
