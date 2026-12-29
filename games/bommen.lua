-- titel: Bommenmeester
-- titel.en: Bomb Master
-- tekst: Blaas de kratten op, zoek krachten en versla monsters of elkaar.
-- tekst.en: Blow up the crates, find powers and beat monsters or each other.
-- icoon: .....88. ....5..8 ...11... ..1111.. .11l111. .111111. .111111. ..1111..
-- kleur: 5
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Duel met 4'] = 'Duel with 4',
  ['A legt een bom. B trapt een bom weg als je de laars hebt.'] = 'A drops a bomb. B kicks a bomb away if you have the boot.',
  ['Samen: versla alle monsters en zoek de deur onder een krat. Er zijn 10 velden.'] = 'Together: beat all monsters and find the door under a crate. There are 10 fields.',
  ['Duel: twee spelers en twee robots, wie blijft over? Eerste met 3 rondes wint.'] = 'Duel: two players and two robots, who is left? First to win 3 rounds.',
  ['Meester van de bommen!'] = 'Master of bombs!',
  ['Veld '] = 'Field ',
  ['Groen wint!'] = 'Green wins!',
  ['Roze wint!'] = 'Pink wins!',
  ['Het veld krimpt!'] = 'The field is shrinking!',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers samen', tr'Duel met 4'}, players = {1, 2, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 1,
  help = {tr'A legt een bom. B trapt een bom weg als je de laars hebt.',
    tr'Samen: versla alle monsters en zoek de deur onder een krat. Er zijn 10 velden.',
    tr'Duel: twee spelers en twee robots, wie blijft over? Eerste met 3 rondes wint.'}}
local T, MW, MH, OX, OY = 20, 25, 13, 6, 32
local grid, men, foes, bombs, fires, items, stage, score, lives, clock, mode, level, door, wait, done, round
local DX, DY = {1, 0, -1, 0}, {0, 1, 0, -1}
local MAN = sprite('...6666... ..666666.. ..676676.. ..677776.. ...7777... ..aaaaaa.. .7aaaaaa7. .7aaaaaa7. ..aaaaaa.. ..ff..ff.. ..ff..ff.. .11....11.', {[10] = SKY})
local LOOKS = {}
for i, c in ipairs({SKY, ORANGE, LIME, PINK}) do
  LOOKS[i] = {}
  for f = 1, 2 do
    LOOKS[i][f] = sprite('...6666... ..666666.. ..676676.. ..677776.. ...7777... ..aaaaaa.. .7aaaaaa7. .7aaaaaa7. ..aaaaaa.. ' ..
      (f == 1 and '..ff..ff.. ..ff..ff.. .11....11.' or '..fff.ff.. .ff....ff. .11.....11'):sub(1, 32), {[10] = c})
  end
end
local GHOST = sprite('...qqqq... ..qqqqqq.. .qqqqqqqq. .qllqqllq. .ql1qql1q. .qqqqqqqq. .qqqqqqqq. .qqq22qqq. .qqqqqqqq. .q.qq.qq.q')
local SLIME = sprite('.......... .......... ...aaaa... ..aaaaaa.. .aa9aaaaa. .allaalla. aal1aal1aa aaaaaaaaaa aaaaaaaaaa .aaaaaaaa.')
local EYE = sprite('...rrrr... ..rrrrrr.. .rrllllrr. .rlllllllr rrll11llrr rrll11llrr .rlllllllr .rrllllrr. ..rrrrrr.. .r.r..r.r.')
local FOES = {{SLIME, 0.45, 100}, {GHOST, 0.6, 200, wall = true}, {EYE, 0.85, 300, hunt = true}}
local ITEMS = {{'B', BLUE}, {'V', RED}, {'S', LIME}, {'L', GOLD}, {'H', PINK}, {'*', PURPLE}}
local TILES = {}
-- Tekent een tegel één keer en onthoudt hem als plaatje
local function make_tiles()
  for v = 0, 4 do
    cls(TEAL)
    if v == 1 then rectf(0, 0, T, T, DARK) box(0, 0, T, T - 3, mixc(GREY, WHITE, 0.35), 3) box(0.5, 1, T - 1, T - 4.5, GREY, 3) box(3, 2, T - 6, 2, WHITE, 1, 0.3)
    else
      rectf(0, 0, T, T, v % 2 == 0 and GREEN or mixc(GREEN, TEAL, 0.35))
      if v == 2 then box(1, 2, T - 1, T - 1, BLACK, 2, 0.35) box(1, 1, T - 2, T - 2, BROWN, 2) for i = 0, 2 do rectf(3, 3 + i * 5, T - 6, 4, mixc(RUST, ORANGE, 0.1 + i % 2 * 0.12)) end line(4, 4, T - 5, T - 5, BROWN, 2) rectf(2, 1.5, T - 4, 1, WHITE, 0.25) end
    end
    TILES[v] = grab(0, 0, T, T)
  end
  cls(TEAL)
  for y = 0, MH - 1 do for x = 0, MW - 1 do spr(TILES[(x + y) % 2 == 0 and 0 or 3], OX + x * T, OY + y * T) end end
  floor_ = grab()
  TILES[0] = nil
end
local function solid(x, y) local c = mget(grid, x, y) return c == 1 or c == 2 end
local function bomb_at(x, y) for _, b in ipairs(bombs) do if b.x == x and b.y == y then return b end end end
local function fire_at(x, y) return fires[y * MW + x] end
local function man(i, player)
  local place = ({{1, 1}, {MW - 2, MH - 2}, {MW - 2, 1}, {1, MH - 2}})[i]
  return {i = i, player = player, x = place[1], y = place[2], px = place[1] * T, py = place[2] * T, max = 1, power = 2, speed = 1.3, kick = false,
    alive = true, safe = 120, dir = 1, wins = 0}
end
local function build()
  grid = map(MW, MH) bombs, fires, items, foes, door, done = {}, {}, {}, {}, nil, nil
  local free = {}
  for y = 0, MH - 1 do for x = 0, MW - 1 do
    if x == 0 or y == 0 or x == MW - 1 or y == MH - 1 or (x % 2 == 0 and y % 2 == 0) then mset(grid, x, y, 1)
    else
      local near = (x < 4 and y < 4 and x + y < 5) or (x > MW - 5 and y > MH - 5 and (MW - 1 - x) + (MH - 1 - y) < 5)
        or (mode == 3 and ((x < 4 and MH - 1 - y < 4 and x + MH - 1 - y < 5) or (MW - 1 - x < 4 and y < 4 and MW - 1 - x + y < 5)))
      if not near and rnd() < (mode == 3 and 0.62 or 0.36) then mset(grid, x, y, 2) free[#free + 1] = {x, y} end
    end
  end end
  for i, m in ipairs(men) do
    local n = man(i, m.player)
    m.px, m.py, m.x, m.y, m.alive, m.safe, m.path, m.goal = n.px, n.py, n.x, n.y, m.lives ~= 0, 120, nil, nil
    if mode == 3 then m.max, m.power, m.speed, m.kick = 1, 2, 1.3, false end
  end
  shuffle(free)
  if mode < 3 then
    door = {x = free[1][1], y = free[1][2]}
    for i = 1, 2 + stage + level + (mode == 2 and 2 or 0) do
      local x, y
      repeat x, y = rndi(5, MW - 2), rndi(1, MH - 2) until mget(grid, x, y) == 0 and x + y > 8
      local k = math.min(3, rndi(1, 1 + (stage + 1) // 2))
      foes[#foes + 1] = {kind = FOES[k], px = x * T, py = y * T, x = x, y = y, dir = rndi(1, 4)}
    end
  end
  for i = 2, #free do if rnd() < 0.36 then items[free[i][2] * MW + free[i][1]] = {k = pick({1, 1, 1, 2, 2, 2, 3, 3, 4, mode < 3 and 5 or 2, 6}), hidden = true} end end
  wait, shrink, at_ = 80, 5400, 0
  if mode == 3 then
    spiral = {}
    for r = 1, 5 do
      for x = r, MW - 1 - r do spiral[#spiral + 1] = {x, r} end
      for y = r + 1, MH - 1 - r do spiral[#spiral + 1] = {MW - 1 - r, y} end
      for x = MW - 2 - r, r, -1 do spiral[#spiral + 1] = {x, MH - 1 - r} end
      for y = MH - 2 - r, r + 1, -1 do spiral[#spiral + 1] = {r, y} end
    end
  end
end
function init(m, l)
  mode, level, stage, score, clock, lives, round = m, l, 1, 0, 0, 4, 1
  men = {man(1, 1)}
  if m > 1 then men[2] = man(2, 2) end
  if m == 3 then men[3] = man(3) men[4] = man(4) end
  build()
  music(130, 'C4 . E4 G4 . E4 A4 G4 . F4 . D4 E4 . C4 . F4 . A4 C5 . A4 G4 . E4 . D4 . C4 . . .', 'C3 . G2 . C3 . G2 . D3 . G2 . C3 . G2 . F2 . C3 . F2 . C3 . G2 . D3 . C3 . . .')
end
local function lay(m)
  local n = 0
  for _, b in ipairs(bombs) do if b.owner == m then n = n + 1 end end
  local x, y = (m.px + T / 2) // T, (m.py + T / 2) // T
  x, y = math.floor(x), math.floor(y)
  if n >= m.max or bomb_at(x, y) or solid(x, y) then return end
  bombs[#bombs + 1] = {x = x, y = y, px = x * T, py = y * T, t = 140, power = m.power, owner = m, inside = {[m] = true}}
  for _, o in ipairs(men) do if math.abs(o.px - x * T) < T - 2 and math.abs(o.py - y * T) < T - 2 then bombs[#bombs].inside[o] = true end end
  sfx(1, 200, 120, 80, 0.4)
end
local explode
local function burn(x, y)
  local c = mget(grid, x, y)
  if c == 1 or c == 255 then return true end
  fires[y * MW + x] = 26
  if c == 2 then
    mset(grid, x, y, 0)
    burst(OX + x * T + 10, OY + y * T + 10, 10, TAN, 2.5, 30, 0.1)
    local it = items[y * MW + x]
    if it then it.hidden = nil it.safe = 40 end
    score = score + 5
    return true
  end
  local it = items[y * MW + x]
  if it and not it.safe then items[y * MW + x] = nil end
  local b = bomb_at(x, y)
  if b and not b.boom then b.t = math.min(b.t, 3) end
end
explode = function(b)
  b.boom = true
  burn(b.x, b.y)
  for d = 1, 4 do for k = 1, b.power do if burn(b.x + DX[d] * k, b.y + DY[d] * k) then break end end end
  sfx(3, 900, 60, 450, 0.7)
end
local function open_for(x, y, who)
  if solid(x, y) and not (who.ghost and mget(grid, x, y) == 2) then return false end
  local b = bomb_at(x, y)
  return not b or b.inside[who]
end
-- Loopt in richting d en schuift vanzelf om hoeken
local function walk(m, d, speed)
  if not d then return false end
  m.dir = d
  local gx, gy = math.floor((m.px + T / 2) / T), math.floor((m.py + T / 2) / T)
  local ax, ay = m.px - gx * T, m.py - gy * T
  local horizontal = DX[d] ~= 0
  local off = horizontal and ay or ax
  local along = horizontal and ax * DX[d] or ay * DY[d]
  local nx, ny = gx + DX[d], gy + DY[d]
  if along >= 0 and not open_for(nx, ny, m) then
    if horizontal then m.px = gx * T else m.py = gy * T end
    -- Langs het blok schuiven als de volgende rij vrij is
    if math.abs(off) > 3 then
      local s = sgn(off)
      local cx, cy = horizontal and gx or gx + s, horizontal and gy + s or gy
      if open_for(cx + DX[d], cy + DY[d], m) and open_for(cx, cy, m) then if horizontal then m.py = m.py + s * speed else m.px = m.px + s * speed end end
    end
    return false
  end
  if math.abs(off) > 0.01 then
    local s = math.min(math.abs(off), speed)
    if horizontal then m.py = m.py - sgn(off) * s else m.px = m.px - sgn(off) * s end
    if math.abs(off) > 8 then return true end
  end
  m.px, m.py = m.px + DX[d] * speed, m.py + DY[d] * speed
  return true
end
-- Vakken waar het binnenkort brandt
local function danger()
  local map_ = {}
  for k in pairs(fires) do map_[k] = 1 end
  for _, b in ipairs(bombs) do
    map_[b.y * MW + b.x] = b.t
    for d = 1, 4 do for k = 1, b.power do
      local x, y = b.x + DX[d] * k, b.y + DY[d] * k
      if solid(x, y) then break end
      local key = y * MW + x
      map_[key] = math.min(map_[key] or 999, b.t)
    end end
  end
  return map_
end
local function robot(m, bad)
  local x, y = math.floor((m.px + T / 2) / T), math.floor((m.py + T / 2) / T)
  local centered = math.abs(m.px - x * T) < 1.5 and math.abs(m.py - y * T) < 1.5
  if not centered and m.go then return m.go end
  -- Zoek in de buurt een vak: veilig, met iets te pakken, of om een bom te leggen
  local start = y * MW + x
  local from, list, at = {[start] = 0}, {start}, 1
  local goal
  local flee = bad[start]
  while at <= #list and at < 160 do
    local k = list[at]
    at = at + 1
    local cx, cy = k % MW, k // MW
    if not bad[k] then
      if flee then goal = k break end
      if items[k] and not items[k].hidden then goal = k break end
      if k ~= start or not flee then
        local worth = false
        for d = 1, 4 do
          local ax, ay = cx + DX[d], cy + DY[d]
          if mget(grid, ax, ay) == 2 then worth = true end
          for _, o in ipairs(men) do if o ~= m and o.alive and math.floor((o.px + 10) / T) == ax and math.floor((o.py + 10) / T) == ay then worth = true end end
        end
        if worth and #bombs < 8 then
          if k == start and (m.think or 0) <= 0 then
            -- Alleen leggen als er daarna een uitweg is
            local out = false
            for d = 1, 4 do
              local n = 0
              for s = 1, m.power + 1 do if not open_for(cx + DX[d] * s, cy + DY[d] * s, m) then break end n = s
                for e = 1, 4 do if e % 2 ~= d % 2 and open_for(cx + DX[d] * s + DX[e], cy + DY[d] * s + DY[e], m) then out = true end end
              end
              if n > m.power then out = true end
            end
            if out then lay(m) m.think = ({120, 60, 20})[level] return nil end
          elseif k ~= start then goal = k break end
        end
      end
    end
    for _, d in ipairs({1, 2, 3, 4}) do
      local ax, ay = cx + DX[d], cy + DY[d]
      local n = ay * MW + ax
      if not from[n] and open_for(ax, ay, m) and (flee or not bad[n]) and not fires[n] then from[n] = k list[#list + 1] = n end
    end
  end
  if not goal or goal == start then m.go = nil return nil end
  while from[goal] ~= start do goal = from[goal] end
  local gx, gy = goal % MW, goal // MW
  for d = 1, 4 do if x + DX[d] == gx and y + DY[d] == gy then m.go = d return d end end
end
local function hurt(m)
  if m.safe > 0 then return end
  burst(OX + m.px + 10, OY + m.py + 10, 25, ({SKY, ORANGE, LIME, PINK})[m.i], 3, 40, 0.05)
  sfx(2, 500, 60, 500, 0.5)
  if mode == 3 then m.alive = false return end
  lives = lives - 1
  if lives < 0 then m.alive = false lives = 0 return end
  local n = man(m.i, m.player)
  m.px, m.py, m.safe, m.max, m.power = n.px, n.py, 150, math.max(1, m.max - 1), math.max(2, m.power - 1)
end
function update()
  clock = clock + 1
  if wait > 0 then wait = wait - 1 return end
  local bad = mode == 3 and danger()
  for _, m in ipairs(men) do
    if m.alive then
      m.safe = math.max(0, m.safe - 1)
      m.think = math.max(0, (m.think or 0) - 1)
      local d
      if m.player then
        local x, y = stick(m.player)
        if math.abs(x) > math.abs(y) then d = x > 0.3 and 1 or x < -0.3 and 3 else d = y > 0.3 and 2 or y < -0.3 and 4 end
        d = d or nil
        if btnp(A, m.player) then lay(m) end
        if btnp(B, m.player) and m.kick then
          local bx, by = math.floor((m.px + 10) / T) + DX[m.dir], math.floor((m.py + 10) / T) + DY[m.dir]
          local b = bomb_at(bx, by)
          if b then b.slide = m.dir sfx(1, 300, 600, 80, 0.4) end
        end
      else d = robot(m, bad) end
      m.moving = d and walk(m, d, m.speed)
      local x, y = math.floor((m.px + T / 2) / T), math.floor((m.py + T / 2) / T)
      m.x, m.y = x, y
      local key = y * MW + x
      local it = items[key]
      if it and not it.hidden then
        items[key] = nil
        score = score + 50
        sfx(0, 600, 1200, 120, 0.4)
        if it.k == 1 then m.max = math.min(8, m.max + 1) elseif it.k == 2 then m.power = math.min(9, m.power + 1)
        elseif it.k == 3 then m.speed = math.min(2.4, m.speed + 0.2) elseif it.k == 4 then m.kick = true
        elseif it.k == 5 then lives = lives + 1 else m.safe = 480 end
      end
      if fires[key] and fires[key] < 24 then hurt(m) end
      for _, b in ipairs(bombs) do if b.inside[m] and (math.abs(m.px - b.x * T) > T - 3 or math.abs(m.py - b.y * T) > T - 3) then b.inside[m] = nil end end
    end
  end
  each(bombs, function(b)
    b.t = b.t - 1
    if b.slide then
      local nx, ny = b.x + DX[b.slide], b.y + DY[b.slide]
      if b.px == b.x * T and b.py == b.y * T then
        local stop = solid(nx, ny) or bomb_at(nx, ny)
        for _, m in ipairs(men) do if m.alive and m.x == nx and m.y == ny then stop = true end end
        for _, f in ipairs(foes) do if f.x == nx and f.y == ny then stop = true end end
        if stop then b.slide = nil else b.x, b.y = nx, ny end
      end
      if b.slide then b.px, b.py = b.px + DX[b.slide] * 4, b.py + DY[b.slide] * 4 end
    end
    if b.t <= 0 then explode(b) return true end
  end)
  for k, v in pairs(fires) do fires[k] = v > 1 and v - 1 or nil end
  for _, it in pairs(items) do if it.safe then it.safe = it.safe - 1 if it.safe <= 0 then it.safe = nil end end end
  each(foes, function(f)
    f.ghost = f.kind.wall
    f.x, f.y = math.floor((f.px + 10) / T), math.floor((f.py + 10) / T)
    local speed = f.kind[2] + level * 0.1
    local at = math.abs(f.px - f.x * T) < speed and math.abs(f.py - f.y * T) < speed
    if at and f.last ~= f.y * MW + f.x then
      f.last = f.y * MW + f.x
      f.px, f.py = f.x * T, f.y * T
      local ways = {}
      for d = 1, 4 do if open_for(f.x + DX[d], f.y + DY[d], f) then ways[#ways + 1] = d end end
      if #ways > 0 then
        if f.kind.hunt and rnd() < 0.7 then
          local best_, bd = nil, 1e9
          for _, d in ipairs(ways) do for _, m in ipairs(men) do if m.alive then
            local v = dist(f.x + DX[d], f.y + DY[d], m.x, m.y) if v < bd then best_, bd = d, v end end end end
          f.dir = best_ or pick(ways)
        elseif not open_for(f.x + DX[f.dir], f.y + DY[f.dir], f) or rnd() < 0.25 then f.dir = pick(ways) end
      end
    end
    if not walk(f, f.dir, speed) then f.last = nil f.dir = rndi(1, 4) end
    if fires[f.y * MW + f.x] then
      score = score + f.kind[3]
      burst(OX + f.px + 10, OY + f.py + 10, 20, PURPLE, 3, 40)
      sfx(0, 900, 200, 250, 0.4)
      return true
    end
    for _, m in ipairs(men) do if m.alive and math.abs(m.px - f.px) < 13 and math.abs(m.py - f.py) < 13 then hurt(m) end end
  end)
  if mode < 3 then
    local any
    for _, m in ipairs(men) do
      if m.alive then
        any = true
        if #foes == 0 and mget(grid, door.x, door.y) == 0 and m.x == door.x and m.y == door.y then
          score = score + 500 * stage
          stage = stage + 1
          sfx(0, 400, 1600, 600, 0.5)
          if stage > 10 then finish(tr'Meester van de bommen!', score + lives * 500) else build() end
          return
        end
      end
    end
    if not any then finish(tr'Einde', score, tr'Veld ' .. stage) end
  else
    -- Na anderhalve minuut wordt het veld steeds kleiner
    shrink = shrink - 1
    if shrink == 200 then sfx(0, 300, 900, 600, 0.5) end
    if shrink <= 0 and shrink % 14 == 0 and at_ < #spiral - 8 then
      at_ = at_ + 1
      local x, y = spiral[at_][1], spiral[at_][2]
      mset(grid, x, y, 1) items[y * MW + x] = nil
      sfx(3, 300, 100, 50, 0.3)
      for _, m in ipairs(men) do if m.alive and m.x == x and m.y == y then m.safe = 0 hurt(m) end end
    end
    local left, last = 0, nil
    for _, m in ipairs(men) do if m.alive then left = left + 1 last = m end end
    if left <= 1 then
      done = (done or 90) - 1
      if done == 0 then
        if last then
          last.wins = last.wins + 1
          if last.wins >= 3 then finish(({tr'Blauw wint!', tr'Oranje wint!', tr'Groen wint!', tr'Roze wint!'})[last.i]) return end
        end
        round = round + 1
        build()
      end
    end
  end
end
function draw()
  if not floor_ then make_tiles() end
  cls(TEAL)
  spr(floor_, 0, 0)
  cam(-OX, -OY)
  mdraw(grid, TILES, 0, 0, T)
  if door and mget(grid, door.x, door.y) ~= 2 then
    local px, py = door.x * T, door.y * T
    box(px + 3, py + 1, 14, 19, #foes == 0 and (clock % 30 < 15 and YELLOW or WHITE) or DARK, 6) circf(px + 13, py + 11, 1, BLACK)
  end
  for key, it in pairs(items) do
    if not it.hidden then
      local px, py = key % MW * T, key // MW * T
      glow(px + 10, py + 10, 20, WHITE, 0.35) box(px + 2, py + 2 + math.floor(math.sin(clock * 0.1) * 1.5), 16, 16, ITEMS[it.k][2], 4) text(ITEMS[it.k][1], px + 10, py + 4, WHITE, 1, 1)
    end
  end
  for key, f in pairs(fires) do
    local px, py = key % MW * T, key // MW * T
    local r = f > 13 and 10 or math.max(3, f * 0.75) glow(px + 10, py + 10, r * 2.4, ORANGE, 0.45) circf(px + 10, py + 10, r, RED) circf(px + 10, py + 10, r * 0.75, ORANGE) circf(px + 10, py + 10, r * 0.45, YELLOW)
  end
  for _, b in ipairs(bombs) do
    local r = 8 + math.sin(b.t * (b.t < 40 and 0.8 or 0.2))
    circf(b.px + 11, b.py + 15, r, BLACK, 0.3) ball(b.px + 10, b.py + 11, r, INDIGO) line(b.px + 13, b.py + 4, b.px + 16, b.py + 1, TAN, 2)
    orb(b.px + 17, b.py + 1, b.t % 6 < 3 and 2 or 1.4, ORANGE, 13)
  end
  for _, f in ipairs(foes) do spr(f.kind[1], f.px + 5, f.py + 5 + math.floor(math.sin(clock * 0.2 + f.px) * 1.5), DX[f.dir] < 0 and 1 or 0) end
  for _, m in ipairs(men) do
    if m.alive and (m.safe == 0 or clock % 6 < 4) then
      circf(m.px + 10, m.py + 18, 5, BLACK, 0.3)
      spr(LOOKS[m.i][m.moving and clock // 6 % 2 + 1 or 1], m.px + 5, m.py + 4, DX[m.dir] < 0 and 1 or 0)
      if m.safe > 150 then circ(m.px + 10, m.py + 10, 11, WHITE) end
    end
  end
  cam(0, 0)
  parts()
  hud(28)
  if mode == 3 then
    for i, m in ipairs(men) do
      local x = 10 + (i - 1) * 126
      spr(LOOKS[i][1], x, 8) text(m.wins, x + 16, 8, m.alive and WHITE or GREY)
      text('B' .. m.max .. ' V' .. m.power .. (m.kick and ' L' or ''), x + 34, 8, SILVER)
    end
  else
    text(tr'Punten ' .. score, 8, 9, WHITE)
    ctext(tr'Veld ' .. stage .. '   monsters ' .. #foes, 9, SILVER)
    spr(LOOKS[1][1], W - 60, 8) text('x' .. lives, W - 44, 9, WHITE)
    text('B' .. men[1].max .. ' V' .. men[1].power .. (men[1].kick and ' L' or ''), 110, 9, SKY)
    if men[2] then text('B' .. men[2].max .. ' V' .. men[2].power .. (men[2].kick and ' L' or ''), 380, 9, ORANGE) end
  end
  if mode == 3 and shrink < 200 and shrink > -60 and clock % 20 < 12 then ctext(tr'Het veld krimpt!', 140, YELLOW, 2, BLACK) end
  if wait > 0 then ctext(mode == 3 and tr'Ronde ' .. round or tr'Veld ' .. stage, 130, WHITE, 4, BLACK) end
end
