-- titel: Torenwacht
-- titel.en: Tower Watch
-- tekst: Bouw torens langs het pad en hou 20 golven monsters tegen.
-- tekst.en: Build towers along the path and hold off 20 waves of monsters.
-- icoon: l.ll.l.. llllll.. .llll... .l00l... .llll... .llll..r lllllrrr llllll.r
-- kleur: 11
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Beweeg je vakje met de stick. A = bouwen of verbeteren, B = verkopen.'] = 'Move your square with the stick. A = build or upgrade, B = sell.',
  ['X of Y kiest een andere toren. L of R stuurt de volgende golf meteen, voor extra geld.'] = 'X or Y picks another tower. L or R sends the next wave now, for extra money.',
  ['Met aanraken: kies onderaan een toren en tik op een vak.'] = 'With touch: pick a tower at the bottom and tap a square.',
  ['Boog'] = 'Bow',
  ['Snel en goedkoop'] = 'Fast and cheap',
  ['Kanon'] = 'Cannon',
  ['Raakt een groep'] = 'Hits a group',
  ['IJs'] = 'Ice',
  ['Maakt ze langzaam'] = 'Slows them down',
  ['Bliksem'] = 'Bolt',
  ['Springt over op 3'] = 'Jumps to 3',
  ['Ver'] = 'Far',
  ['Heel ver, heel hard'] = 'Very far, very hard',
  ['Ze zijn erdoor!'] = 'They got through!',
  ['Golf '] = 'Wave ',
  ['Alles verdedigd!'] = 'All waves stopped!',
  [' van 20'] = ' of 20',
  ['Verkoop'] = 'Sell',
  ['Golf!'] = 'Wave!',
  [' niveau '] = ' level ',
  ['A: beter '] = 'A: upgrade ',
  ['Hoogste niveau'] = 'Highest level',
  ['. L/R: volgende golf'] = '. L/R: next wave',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers samen'}, players = {1, 2}, touch = true,
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 1,
  help = {tr'Beweeg je vakje met de stick. A = bouwen of verbeteren, B = verkopen.',
    tr'X of Y kiest een andere toren. L of R stuurt de volgende golf meteen, voor extra geld.',
    tr'Met aanraken: kies onderaan een toren en tik op een vak.'}}
local T, MW, MH, OY = 20, 25, 12, 22
local KINDS = {
  {name = tr'Boog', cost = 50, range = 62, rate = 24, dmg = 9, color = LIME, text = tr'Snel en goedkoop'},
  {name = tr'Kanon', cost = 90, range = 58, rate = 62, dmg = 24, splash = 26, color = GREY, text = tr'Raakt een groep'},
  {name = tr'IJs', cost = 70, range = 50, rate = 40, dmg = 4, slow = 90, splash = 22, color = CYAN, text = tr'Maakt ze langzaam'},
  {name = tr'Bliksem', cost = 130, range = 72, rate = 46, dmg = 15, chain = 3, color = PURPLE, text = tr'Springt over op 3'},
  {name = tr'Ver', cost = 160, range = 150, rate = 95, dmg = 70, color = RED, text = tr'Heel ver, heel hard'}}
local FOES = {
  {hp = 26, v = 0.62, gold = 5, color = GREEN, r = 5}, {hp = 18, v = 1.15, gold = 5, color = YELLOW, r = 4}, {hp = 85, v = 0.42, gold = 10, color = RUST, r = 7},
  {hp = 45, v = 0.7, gold = 8, color = PINK, r = 5, fly = true}, {hp = 700, v = 0.3, gold = 90, color = PURPLE, r = 11}}
local PATHS = {
  {{0, 2}, {6, 2}, {6, 8}, {12, 8}, {12, 3}, {19, 3}, {19, 9}, {24, 9}},
  {{0, 9}, {4, 9}, {4, 2}, {10, 2}, {10, 9}, {16, 9}, {16, 4}, {21, 4}, {21, 10}, {24, 10}},
  {{0, 5}, {20, 5}, {20, 1}, {3, 1}, {3, 10}, {24, 10}}}
local towers, foes, shots, fx, gold, lives, wave, queue, clock, mode, level, cursors, path, taken, length, back, timer, score, stage
local function setup_path()
  path, taken, length = {}, {}, 0
  local pts = PATHS[stage]
  for i = 1, #pts - 1 do
    local a, b = pts[i], pts[i + 1]
    local n = math.abs(a[1] - b[1]) + math.abs(a[2] - b[2])
    path[i] = {x = a[1] * T + 10, y = a[2] * T + 10, dx = sgn(b[1] - a[1]), dy = sgn(b[2] - a[2]), n = n * T, at = length}
    length = length + n * T
    for k = 0, n do taken[(a[2] + sgn(b[2] - a[2]) * k) * MW + a[1] + sgn(b[1] - a[1]) * k] = 'pad' end
  end
  back = nil
end
function init(m, l)
  mode, level, clock, wave, stage, score = m, l, 0, 0, l, 0
  towers, foes, shots, fx, queue = {}, {}, {}, {}, {}
  gold, lives, timer = 220 - l * 20 + (m - 1) * 60, 24 - l * 4, 900
  cursors = {{x = 8, y = 5, kind = 1, i = 1}}
  if m == 2 then cursors[2] = {x = 15, y = 6, kind = 1, i = 2} end
  setup_path()
  music(108, 'D4 . F4 . A4 . G4 F4 E4 . G4 . C5 . B4 A4', 'D3 . A2 . D3 . A2 . C3 . G2 . C3 . E3 .')
end
local function tower_at(x, y) local t = taken[y * MW + x] return type(t) == 'table' and t or nil end
local function spot(d)
  for i = #path, 1, -1 do local p = path[i] if d >= p.at then return p.x + p.dx * (d - p.at), p.y + p.dy * (d - p.at) end end
  return path[1].x + d, path[1].y
end
local function next_wave(early)
  if wave >= 20 then return end
  wave = wave + 1
  if early then gold = gold + math.floor(timer / 25) end
  timer = 1500
  local n = 7 + wave
  local hard = (1 + (wave - 1) * 0.19 + wave * wave * 0.012) * (0.85 + level * 0.18) * (mode == 2 and 1.3 or 1)
  local base = #queue
  for i = 1, n do
    local k = 1
    if wave % 3 == 2 then k = 2 elseif wave % 4 == 3 then k = i % 2 == 0 and 3 or 1 elseif wave % 5 == 4 then k = 4 elseif wave > 6 then k = rndi(1, 4) end
    queue[#queue + 1] = {k = k, hp = hard, wait = k == 2 and 22 or 36}
  end
  if wave % 5 == 0 then queue[#queue + 1] = {k = 5, hp = hard, wait = 60} end
  if base == 0 then spawn_t = 0 end
  sfx(0, 300, 600, 300, 0.4)
end
local function build(c)
  local t = tower_at(c.x, c.y)
  if t then
    local cost = math.floor(KINDS[t.kind].cost * (0.7 + t.level * 0.5))
    if t.level < 4 and gold >= cost then
      gold, t.level, t.spent = gold - cost, t.level + 1, t.spent + cost
      burst(t.x, t.y + OY, 14, YELLOW, 1.5, 25) sfx(1, 500, 1100, 150, 0.4)
    else sfx(2, 150, 120, 80, 0.3) end
  elseif not taken[c.y * MW + c.x] and gold >= KINDS[c.kind].cost then
    gold = gold - KINDS[c.kind].cost
    t = {x = c.x * T + 10, y = c.y * T + 10, cx = c.x, cy = c.y, kind = c.kind, level = 1, heat = 0, a = 0, spent = KINDS[c.kind].cost}
    towers[#towers + 1] = t taken[c.y * MW + c.x] = t
    sfx(3, 400, 150, 100, 0.4)
  else sfx(2, 150, 120, 80, 0.3) end
end
local function sell(c)
  local t = tower_at(c.x, c.y)
  if not t then return end
  gold = gold + math.floor(t.spent * 0.7)
  taken[c.y * MW + c.x] = nil
  for i, o in ipairs(towers) do if o == t then table.remove(towers, i) break end end
  sfx(1, 700, 300, 120, 0.4)
end
local function hurt(f, n, t)
  f.hp, f.lit = f.hp - n, 3
  if KINDS[t.kind].slow then f.slow = KINDS[t.kind].slow + t.level * 20 end
  if f.hp <= 0 and not f.dead then
    f.dead = true
    gold, score = gold + FOES[f.k].gold, score + FOES[f.k].gold * 10
    burst(f.x, f.y + OY, f.k == 5 and 50 or 10, FOES[f.k].color, 2, 25)
    sfx(3, 600, 150, 70, 0.25)
  end
end
local function area(x, y, r, n, t) for _, f in ipairs(foes) do if dist(f.x, f.y, x, y) < r then hurt(f, n, t) end end end
local function power(t) local k = KINDS[t.kind] return k.dmg * (0.4 + t.level * 0.6) * (1 + (t.level - 1) * 0.25), k.range * (0.92 + t.level * 0.08) end
function update()
  clock = clock + 1
  for _, c in ipairs(cursors) do
    if btnr(LEFT, c.i, 14, 4) then c.x = math.max(0, c.x - 1) end
    if btnr(RIGHT, c.i, 14, 4) then c.x = math.min(MW - 1, c.x + 1) end
    if btnr(UP, c.i, 14, 4) then c.y = math.max(0, c.y - 1) end
    if btnr(DOWN, c.i, 14, 4) then c.y = math.min(MH - 1, c.y + 1) end
    if btnp(X, c.i) then c.kind = c.kind % #KINDS + 1 sfx(1, 500, 600, 40, 0.3) end
    if btnp(Y, c.i) then c.kind = (c.kind - 2) % #KINDS + 1 sfx(1, 600, 500, 40, 0.3) end
    if btnp(A, c.i) then build(c) end
    if btnp(B, c.i) then sell(c) end
    if btnp(L, c.i) or btnp(R, c.i) then next_wave(true) end
  end
  local tx, ty, _, new = touch()
  if new then
    local c = cursors[1]
    if ty >= OY + MH * T then
      local k = tx // 74 + 1
      if k <= #KINDS then c.kind = k sfx(1, 500, 600, 40, 0.3) elseif tx > 440 then next_wave(true) else sell(c) end
    elseif ty >= OY and tx < MW * T then
      local x, y = tx // T, (ty - OY) // T
      if c.x == x and c.y == y or not taken[y * MW + x] then c.x, c.y = x, y build(c) else c.x, c.y = x, y end
    end
  end
  timer = timer - 1
  if timer <= 0 or (wave > 0 and #queue == 0 and #foes == 0 and timer > 240) then if timer <= 0 then next_wave() else timer = 240 end end
  if #queue > 0 then
    spawn_t = (spawn_t or 0) - 1
    if spawn_t <= 0 then
      local q = table.remove(queue, 1)
      local k = FOES[q.k]
      foes[#foes + 1] = {k = q.k, hp = k.hp * q.hp, full = k.hp * q.hp, d = 0, x = path[1].x, y = path[1].y, off = rnd(8) - 4}
      spawn_t = q.wait
    end
  end
  each(foes, function(f)
    if f.dead then return true end
    f.d = f.d + FOES[f.k].v * ((f.slow or 0) > 0 and 0.45 or 1)
    if f.slow then f.slow = f.slow - 1 if f.slow <= 0 then f.slow = nil end end
    if f.lit then f.lit = f.lit - 1 if f.lit <= 0 then f.lit = nil end end
    if FOES[f.k].fly then f.x, f.y = path[1].x + f.d, lerp(path[1].y, path[#path].y, clamp(f.d / 480, 0, 1)) + math.sin(f.d * 0.05) * 12 if f.x > MW * T then f.d = length end
    else f.x, f.y = spot(f.d) f.x, f.y = f.x + f.off * 0.6, f.y + f.off end
    if f.d >= length then
      lives = lives - (f.k == 5 and 5 or 1)
      sfx(2, 300, 80, 250, 0.5)
      return true
    end
  end)
  for _, t in ipairs(towers) do
    t.heat = t.heat - 1
    local n, r = power(t)
    if t.heat <= 0 then
      local target
      for _, f in ipairs(foes) do if not f.dead and dist(f.x, f.y, t.x, t.y) < r and (not target or f.d > target.d) then target = f end end
      if target then
        local k = KINDS[t.kind]
        t.heat = k.rate
        t.a = math.atan(target.y - t.y, target.x - t.x)
        if k.chain then
          local from, seen = t, {}
          for _ = 1, k.chain + t.level - 1 do
            if not target then break end
            seen[target] = true
            fx[#fx + 1] = {x1 = from.x, y1 = from.y, x2 = target.x, y2 = target.y, t = 9, c = CYAN}
            hurt(target, n, t)
            from = target target = nil
            for _, f in ipairs(foes) do if not seen[f] and not f.dead and dist(f.x, f.y, from.x, from.y) < 45 then target = f break end end
          end
          sfx(2, 1500, 300, 80, 0.15)
        elseif t.kind == 5 then hurt(target, n, t) fx[#fx + 1] = {x1 = t.x, y1 = t.y, x2 = target.x, y2 = target.y, t = 7, c = CORAL} sfx(3, 1500, 200, 130, 0.3)
        else shots[#shots + 1] = {x = t.x, y = t.y, f = target, t = t, n = n, v = t.kind == 1 and 6 or 4} if t.kind == 2 then sfx(3, 300, 100, 80, 0.25) end end
      end
    end
  end
  each(shots, function(s)
    local dx, dy = s.f.x - s.x, s.f.y - s.y
    local d = math.sqrt(dx * dx + dy * dy)
    if d < s.v + 2 then
      local k = KINDS[s.t.kind]
      if k.splash then area(s.f.x, s.f.y, k.splash, s.n, s.t) burst(s.f.x, s.f.y + OY, 7, k.slow and CYAN or ORANGE, 1.6, 14) else hurt(s.f, s.n, s.t) end
      return true
    end
    s.x, s.y = s.x + dx / d * s.v, s.y + dy / d * s.v
  end)
  each(fx, function(f) f.t = f.t - 1 return f.t <= 0 end)
  if lives <= 0 then lives = 0 finish(tr'Ze zijn erdoor!', score, tr'Golf ' .. wave)
  elseif wave >= 20 and #queue == 0 and #foes == 0 then finish(tr'Alles verdedigd!', score + lives * 100 + gold) end
end
local function field()
  cls(GREEN)
  grad(0, 0, W, H, mixc(GREEN, LIME, 0.25), mixc(GREEN, TEAL, 0.35))
  for i = 1, 14 do glow(i * 151 % W, OY + i * 67 % 240, 60, i % 2 == 0 and LIME or TEAL, 0.25) end
  for i = 1, 300 do rectf(i * 83 % W, OY + i * 47 % (MH * T), 2, 1, i % 2 == 0 and LIME or TEAL) end
  for i = 1, #path do local p = path[i] local x2, y2 = p.x + p.dx * p.n, p.y + p.dy * p.n line(p.x + 1, p.y + OY + 3, x2 + 1, y2 + OY + 3, mixc(GREEN, BLACK, 0.45), 21) end
  for i = 1, #path do local p = path[i] local x2, y2 = p.x + p.dx * p.n, p.y + p.dy * p.n line(p.x, p.y + OY, x2, y2 + OY, BROWN, 19) end
  for i = 1, #path do local p = path[i] local x2, y2 = p.x + p.dx * p.n, p.y + p.dy * p.n line(p.x, p.y + OY, x2, y2 + OY, TAN, 15) end
  for i = 0, length, 13 do local x, y = spot(i) rectf(x + i * 7 % 11 - 5, y + OY + i * 5 % 9 - 4, 2, 1, SKIN) end
  for i = 1, 22 do
    local x, y = i * 7 % MW, i * 5 % MH
    if not taken[y * MW + x] then pset(x * T + 5, y * T + OY + 14, WHITE) pset(x * T + 14, y * T + OY + 5, PINK) end
  end
  local e = path[#path]
  local ex, ey = e.x + e.dx * e.n, e.y + e.dy * e.n + OY
  rectf(ex - 9, ey - 16, 22, 26, SILVER) rectf(ex - 9, ey - 20, 6, 5, SILVER) rectf(ex, ey - 20, 6, 5, SILVER) rectf(ex + 8, ey - 20, 6, 5, SILVER) box(ex - 4, ey - 4, 10, 14, BROWN, 4)
  back = grab()
end
local function draw_tower(t, x, y)
  local k = KINDS[t.kind]
  circf(x + 2, y + 4, 9, BLACK, 0.3) box(x - 8, y - 7, 17, 16, DARK, 4) box(x - 7, y - 7, 15, 13, MAUVE, 4) box(x - 6, y - 6.5, 13, 2, WHITE, 1, 0.35)
  if t.kind == 1 then line(x, y - 2, x + math.cos(t.a) * 9, y - 2 + math.sin(t.a) * 9, BROWN, 3) ball(x, y - 2, 4, k.color)
  elseif t.kind == 2 then line(x, y - 2, x + math.cos(t.a) * 10, y - 2 + math.sin(t.a) * 10, BLACK, 5) ball(x, y - 2, 5, k.color)
  elseif t.kind == 3 then tri(x - 5, y + 2, x + 5, y + 2, x, y - 10, k.color) tri(x - 2, y + 1, x + 2, y + 1, x, y - 6, WHITE)
  elseif t.kind == 4 then rectf(x - 1, y - 9, 3, 11, SILVER) glow(x, y - 10, 13, k.color, 0.5) ball(x, y - 10, 4, clock % 20 < 4 and WHITE or k.color)
  else line(x, y - 3, x + math.cos(t.a) * 13, y - 3 + math.sin(t.a) * 13, SLATE, 3) ball(x, y - 3, 4, k.color) end
  for i = 1, t.level - 1 do rectf(x - 9 + i * 5, y + 7, 3, 3, YELLOW) end
end
function draw()
  if not back then field() end
  spr(back, 0, 0)
  cam(0, -OY)
  for _, c in ipairs(cursors) do
    local x, y = c.x * T, c.y * T
    local t = tower_at(c.x, c.y)
    local _, r = power(t or {kind = c.kind, level = 1})
    local col = c.i == 1 and P1 or P2
    if t or not taken[c.y * MW + c.x] then circf(x + 10, y + 10, r, col, 0.12) circ(x + 10, y + 10, r, col, 0.8) end
    rect(x, y, T, T, taken[c.y * MW + c.x] == 'pad' and RED or col, 2)
  end
  table.sort(towers, function(a, b) return a.y < b.y end)
  for _, t in ipairs(towers) do draw_tower(t, t.x, t.y) end
  for _, f in ipairs(foes) do
    local k = FOES[f.k]
    local bob = math.abs(math.sin(f.d * 0.25)) * 2
    if k.fly then
      circf(f.x, f.y + 12, 4, TEAL) local w = math.sin(clock * 0.5 + f.off) * 5
      tri(f.x, f.y, f.x - 10, f.y - w, f.x - 3, f.y + 3, k.color) tri(f.x, f.y, f.x + 10, f.y - w, f.x + 3, f.y + 3, k.color)
    else circf(f.x + 1, f.y + k.r * 0.7, k.r, BLACK, 0.3) end
    ball(f.x, f.y - bob, k.r, f.lit and WHITE or f.slow and CYAN or k.color)
    circf(f.x - k.r * 0.35, f.y - bob - 1, math.max(1, k.r // 4), WHITE) circf(f.x + k.r * 0.35, f.y - bob - 1, math.max(1, k.r // 4), WHITE)
    pset(f.x - k.r * 0.3, f.y - bob - 1, BLACK) pset(f.x + k.r * 0.4, f.y - bob - 1, BLACK)
    if f.hp < f.full then rectf(f.x - 7, f.y - k.r - 7, 14, 2, BLACK) rectf(f.x - 7, f.y - k.r - 7, 14 * f.hp / f.full, 2, f.hp > f.full / 2 and LIME or RED) end
  end
  for _, s in ipairs(shots) do if s.t.kind ~= 2 then glow(s.x, s.y, 10, WHITE, 0.4) end circf(s.x, s.y, s.t.kind == 1 and 1 or 3, s.t.kind == 3 and WHITE or s.t.kind == 1 and YELLOW or BLACK) end
  for _, f in ipairs(fx) do
    if f.c == CYAN then local x, y = f.x1, f.y1 for i = 1, 4 do local nx, ny = lerp(f.x1, f.x2, i / 4) + (i < 4 and rnd(10) - 5 or 0), lerp(f.y1, f.y2, i / 4) + (i < 4 and rnd(10) - 5 or 0) beam(x, y, nx, ny, CYAN, 1) x, y = nx, ny end
    else line(f.x1, f.y1, f.x2, f.y2, f.t > 4 and WHITE or f.c) end
  end
  cam()
  parts()
  hud(OY)
  circf(12, 11, 5, YELLOW) text(gold, 22, 5, YELLOW) circf(84, 9, 3, RED) circf(89, 9, 3, RED) tri(81, 10, 92, 10, 86, 16, RED) text(lives, 97, 5, WHITE)
  ctext(tr'Golf ' .. wave .. tr' van 20', 5, WHITE) text(score, W - 40, 5, SILVER, 1, 2)
  if wave < 20 then rectf(340, 9, 80, 4, DARK) rectf(340, 9, 80 * (1 - math.min(1, timer / 1500)), 4, ORANGE) end
  grad(0, OY + MH * T, W, 40, mixc(NAVY, WHITE, 0.12), mixc(NAVY, BLACK, 0.35)) rectf(0, OY + MH * T, W, 0.5, SKY, 0.5)
  for i, k in ipairs(KINDS) do
    local x = (i - 1) * 74 + 2
    local on = cursors[1].kind == i or (cursors[2] and cursors[2].kind == i)
    box(x, 264, 72, 34, on and SLATE or BLACK, 5)
    if cursors[1].kind == i then rect(x, 264, 72, 34, P1, 1) end
    if cursors[2] and cursors[2].kind == i then rect(x + 2, 266, 68, 30, P2, 1) end
    draw_tower({kind = i, level = 1, a = -0.6}, x + 13, 282) text(k.name, x + 26, 269, WHITE) text(k.cost, x + 26, 282, gold >= k.cost and YELLOW or RED)
  end
  local t = tower_at(cursors[1].x, cursors[1].y)
  if touch_mode() then
    box(374, 264, 62, 34, PLUM, 5) text(tr'Verkoop', 405, 275, WHITE, 1, 1) box(440, 264, 70, 34, TEAL, 5) text(tr'Golf!', 475, 275, WHITE, 1, 1)
  elseif t then text(KINDS[t.kind].name .. tr' niveau ' .. t.level, 376, 268, WHITE) text(t.level < 4 and tr'A: beter ' .. math.floor(KINDS[t.kind].cost * (0.7 + t.level * 0.5)) or tr'Hoogste niveau', 376, 282, SILVER)
  else for i, l in ipairs(wrap(KINDS[cursors[1].kind].text .. tr'. L/R: volgende golf', 134)) do text(l, 376, 254 + i * 14, SILVER) end end
end
