-- titel: Zolderrace
-- titel.en: Attic Race
-- tekst: Racen van bovenaf op zes banen, met turbo, olie en een kampioenschap.
-- tekst.en: Top-down racing on six tracks, with turbo, oil and a championship.
-- icoon: ..1rr1.. ..rrrr.. ..riir.. 11rrrr11 11rrrr11 ..rrrr.. 11rllr11 11rrrr11
-- kleur: 27
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Links en rechts sturen. A = gas, B = remmen en achteruit, X of R = turbo.'] = 'Left and right steer. A = throttle, B = brake and reverse, X or R = turbo.',
  ['Pijlen op de weg geven snelheid, olie laat je slippen, gras remt af.'] = 'Arrows on the road give speed, oil makes you slip, grass slows you down.',
  ['Zes banen van 4 rondes. Punten: 10, 7, 4 en 2.'] = 'Six tracks of 4 laps. Points: 10, 7, 4 and 2.',
  ['Rondje zolder'] = 'Attic loop',
  ['Boonbaan'] = 'Bean track',
  ['De acht'] = 'The eight',
  ['Slingerdijk'] = 'Winding dike',
  ['Haarspeld'] = 'Hairpin',
  ['Vuurtoren'] = 'Lighthouse',
  ['Kampioen!'] = 'Champion!',
  ['Uitslag'] = 'Results',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers'}, players = {1, 2},
  levels = {tr'Rustig', tr'Gewoon', tr'Snel'}, level = 1,
  help = {tr'Links en rechts sturen. A = gas, B = remmen en achteruit, X of R = turbo.',
    tr'Pijlen op de weg geven snelheid, olie laat je slippen, gras remt af.',
    tr'Zes banen van 4 rondes. Punten: 10, 7, 4 en 2.'}}
local TRACKS = {
  {tr'Rondje zolder', {90, 70, 256, 48, 420, 70, 465, 150, 420, 240, 256, 262, 90, 240, 46, 150}},
  {tr'Boonbaan', {80, 80, 180, 50, 260, 100, 340, 50, 440, 80, 460, 180, 400, 255, 260, 215, 120, 255, 50, 180}},
  {tr'De acht', {90, 60, 200, 80, 300, 200, 420, 250, 468, 170, 420, 70, 310, 90, 200, 215, 90, 250, 42, 160}},
  {tr'Slingerdijk', {60, 60, 150, 50, 170, 130, 250, 150, 280, 60, 380, 48, 460, 90, 450, 170, 360, 180, 340, 255, 210, 262, 160, 210, 60, 240, 45, 150}},
  {tr'Haarspeld', {60, 50, 440, 50, 468, 85, 430, 118, 170, 112, 135, 145, 170, 178, 430, 175, 468, 215, 430, 255, 70, 258, 42, 215, 42, 95}},
  {tr'Vuurtoren', {70, 120, 110, 50, 200, 60, 230, 130, 300, 120, 330, 50, 430, 55, 466, 130, 420, 190, 455, 250, 350, 262, 280, 205, 190, 262, 80, 250, 45, 190}}}
local THEMES = {{GREEN, LIME}, {MOSS, TAN}, {TEAL, GREEN}, {OLIVE, MOSS}, {MUD, GOLD}, {OCEAN, TEAL}}
local R = 21
local COL = {SKY, ORANGE, LIME, PINK}
local NAMES = {tr'Blauw', tr'Oranje', tr'Groen', tr'Roze'}
local CAR = {}
for i, c in ipairs(COL) do CAR[i] = sprite('...11..11.... .aaaaaaaaaa.. aabbiiaaiib88 aabbiiaaaibaa aabbiiaaaibaa aabbiiaaiib88 .aaaaaaaaaa.. ...11..11....', {[10] = c, [11] = mixc(c, BLACK, 0.4)}) end
local path, road, cars, track, back, clock, mode, level, wait, pads, oil, marks, order, points, over_, LAPS
LAPS = 4
local function spline(p)
  local out, n = {}, #p // 2
  local function at(i) i = (i - 1) % n + 1 return p[i * 2 - 1], p[i * 2] end
  for i = 1, n do
    local ax, ay = at(i - 1) local bx, by = at(i) local cx, cy = at(i + 1) local dx, dy = at(i + 2)
    for s = 0, 15 do
      local t = s / 16
      local t2, t3 = t * t, t * t * t
      out[#out + 1] = {0.5 * (2 * bx + (cx - ax) * t + (2 * ax - 5 * bx + 4 * cx - dx) * t2 + (3 * bx - ax - 3 * cx + dx) * t3),
        0.5 * (2 * by + (cy - ay) * t + (2 * ay - 5 * by + 4 * cy - dy) * t2 + (3 * by - ay - 3 * cy + dy) * t3)}
    end
  end
  return out
end
local function load_track()
  path = spline(TRACKS[track][2])
  road = map(128, 75)
  for _, p in ipairs(path) do
    for y = -6, 6 do for x = -6, 6 do if x * x + y * y < (R / 4) * (R / 4) then mset(road, p[1] / 4 + x, p[2] / 4 + y, 1) end end end
  end
  pads, oil, marks, back = {}, {}, {}, nil
  for i = 1, 3 do
    local k = (#path * i // 3 - 10) % #path + 1
    local p, q = path[k], path[k % #path + 1]
    pads[i] = {x = p[1], y = p[2], a = math.atan(q[2] - p[2], q[1] - p[1])}
    local o = path[(k + #path // 6) % #path + 1]
    oil[i] = {x = o[1] + rnd(16) - 8, y = o[2] + rnd(16) - 8}
  end
  cars = {}
  local p1, p2 = path[1], path[2]
  local a = math.atan(p2[2] - p1[2], p2[1] - p1[1])
  for i = 1, 4 do
    local slot = (i + track - 2) % 4
    local bx, by = -14 - (slot // 2) * 22, slot % 2 == 0 and -8 or 8
    cars[i] = {i = i, player = i <= mode and i or nil, a = a, v = 0, turbo = 100, lap = 0, at = 1, passed = 0, spin = 0,
      x = p1[1] + math.cos(a) * bx - math.sin(a) * by, y = p1[2] + math.sin(a) * bx + math.cos(a) * by, vx = 0, vy = 0, side = rnd(16) - 8,
      skill = ({0.80, 0.90, 0.98})[level] + (i - 2) * 0.03}
  end
  wait, over_, order = 190, nil, {}
end
function init(m, l)
  mode, level, track, clock, points = m, l, 1, 0, {0, 0, 0, 0}
  load_track()
  music(150, 'E4 E4 . E4 G4 . A4 . E4 E4 . E4 D4 . B3 .', 'E2 . E2 E2 . E2 G2 A2 E2 . E2 E2 . E2 D2 B1')
end
local function drive(c, steer, gas, brake, boost)
  local on = mget(road, c.x / 4, c.y / 4) == 1
  local top = (on and 3 or 1.25) + (level - 1) * 0.35
  if c.pad then c.pad = c.pad - 1 top = top + 1.3 if c.pad <= 0 then c.pad = nil end end
  if boost and c.turbo > 0 and gas then c.turbo = c.turbo - 0.8 top = top + 1.1 burst(c.x - math.cos(c.a) * 7, c.y - math.sin(c.a) * 7, 1, YELLOW, 1, 12) else c.turbo = math.min(100, c.turbo + 0.07) end
  if c.spin > 0 then c.spin = c.spin - 1 c.a = c.a + 0.3 gas = false steer = 0 end
  if gas then c.v = c.v + (top - c.v) * 0.028 + 0.02 elseif brake then c.v = c.v - 0.09 else c.v = c.v * 0.985 end
  if c.v > top then c.v = lerp(c.v, top, 0.08) end
  c.v = math.max(-1, c.v)
  local grip = math.min(1, math.abs(c.v) / 1.2)
  c.a = c.a + steer * 0.062 * grip * sgn(c.v + 0.001)
  -- De auto glijdt een beetje door in de bocht
  local hold = on and 0.2 or 0.12
  c.vx, c.vy = lerp(c.vx, math.cos(c.a) * c.v, hold), lerp(c.vy, math.sin(c.a) * c.v, hold)
  c.x, c.y = clamp(c.x + c.vx, 6, W - 6), clamp(c.y + c.vy, 26, H - 6)
  if on and math.abs(steer) > 0.6 and c.v > top * 0.8 and #marks < 260 and clock % 3 == 0 then marks[#marks + 1] = {c.x - math.cos(c.a) * 5, c.y - math.sin(c.a) * 5} end
  if not on and c.v > 0.8 and clock % 4 == 0 then burst(c.x, c.y, 1, THEMES[track][2], 1, 16) end
  -- Voortgang: alleen vooruit langs de baan
  local bestk, bd = nil, 1e9
  for k = -4, 12 do
    local j = (c.at - 1 + k) % #path + 1
    local d = dist(c.x, c.y, path[j][1], path[j][2])
    if d < bd then bd, bestk = d, k end
  end
  if bd < 60 then
    local old = c.passed
    c.passed = c.passed + bestk
    c.at = (c.at - 1 + bestk) % #path + 1
    local lap = math.floor(c.passed / #path)
    if lap > c.lap and c.passed > old then
      c.lap = lap
      if c.player then sfx(0, 700, 1100, 120, 0.4) end
      if lap >= LAPS and not c.done then c.done = #order + 1 order[#order + 1] = c.i end
    end
  elseif clock % 90 == 0 and not c.player then c.x, c.y = path[c.at][1], path[c.at][2] end
end
function update()
  clock = clock + 1
  if wait > 0 then
    wait = wait - 1
    if wait == 120 or wait == 80 or wait == 40 then sfx(0, 440, 440, 120, 0.5) elseif wait == 1 then sfx(0, 880, 880, 350, 0.5) end
    return
  end
  for _, c in ipairs(cars) do
    if c.player and not c.done then
      local x = stick(c.player)
      drive(c, x, btn(A, c.player) or btn(UP, c.player), btn(B, c.player) or btn(DOWN, c.player), btn(X, c.player) or btn(R, c.player))
      if clock % 9 == c.i then sfx(2, 50 + c.v * 28, 52 + c.v * 28, 160, 0.07) end
    else
      local look = 5 + math.floor(c.v * 2)
      local p, q = path[(c.at - 1 + look) % #path + 1], path[(c.at + look + 2) % #path + 1]
      local n = math.atan(q[2] - p[2], q[1] - p[1])
      local tx, ty = p[1] - math.sin(n) * c.side, p[2] + math.cos(n) * c.side
      local d = turn(c.a, math.atan(ty - c.y, tx - c.x))
      -- Wie ver voor ligt rijdt iets rustiger
      local lead = c.passed - cars[1].passed
      local want = c.skill * (lead > 25 and 0.93 or lead < -30 and 1.06 or 1)
      drive(c, clamp(d * 2.6, -1, 1), rnd() < want and math.abs(d) < 1.1, math.abs(d) > 1.3 and c.v > 1.5, math.abs(d) < 0.15 and level > 1 and c.turbo > 60)
      if clock % 200 == c.i then c.side = rnd(18) - 9 end
    end
    for _, p in ipairs(pads) do if dist(c.x, c.y, p.x, p.y) < 14 and not c.pad then c.pad = 45 c.v = c.v + 1 if c.player then sfx(1, 300, 1200, 200, 0.4) end end end
    for _, o in ipairs(oil) do if dist(c.x, c.y, o.x, o.y) < 9 and c.spin == 0 and (c.slip or 0) < clock then c.spin = 24 c.slip = clock + 90 sfx(2, 700, 200, 250, 0.3) end end
  end
  for i = 1, 3 do for j = i + 1, 4 do
    local a, b = cars[i], cars[j]
    local d = dist(a.x, a.y, b.x, b.y)
    if d < 12 and d > 0.1 then
      local nx, ny, push = (b.x - a.x) / d, (b.y - a.y) / d, (12 - d) / 2
      a.x, a.y, b.x, b.y = a.x - nx * push, a.y - ny * push, b.x + nx * push, b.y + ny * push
      local rel = (a.vx - b.vx) * nx + (a.vy - b.vy) * ny
      if rel > 0 then
        a.vx, a.vy, b.vx, b.vy = a.vx - nx * rel * 0.8, a.vy - ny * rel * 0.8, b.vx + nx * rel * 0.8, b.vy + ny * rel * 0.8
        a.v, b.v = a.v * 0.93, b.v * 0.97
        if rel > 0.8 then sfx(3, 500, 200, 60, 0.3) burst(a.x + nx * 6, a.y + ny * 6, 4, YELLOW, 1.5, 12) end
      end
    end
  end end
  local human = true
  for i = 1, mode do if not cars[i].done then human = false end end
  if human then
    over_ = (over_ or 200) - 1
    if over_ == 199 then
      table.sort(cars, function(a, b) return (a.done or 9) < (b.done or 9) or ((a.done or 9) == (b.done or 9) and a.passed > b.passed) end)
      results = {}
      for p, c in ipairs(cars) do results[p] = c.i points[c.i] = points[c.i] + ({10, 7, 4, 2})[p] end
      table.sort(cars, function(a, b) return a.i < b.i end)
    end
    if over_ <= 0 or (over_ < 150 and (btnp(A, 1) or btnp(A, 2))) then
      track = track + 1
      if track > #TRACKS then
        track = #TRACKS
        local w = 1
        for i = 2, 4 do if points[i] > points[w] then w = i end end
        finish(w == 1 and mode == 1 and tr'Kampioen!' or NAMES[w] .. ' is kampioen', points[1] * 10, points[1] .. ' - ' .. points[2] .. ' - ' .. points[3] .. ' - ' .. points[4])
      else load_track() end
    end
  end
end
local function background()
  local th, trees = THEMES[track], {}
  cls(th[1])
  for i = 1, 16 do glow(i * 149 % W, i * 83 % H, 50 + i * 13 % 40, i % 2 == 0 and WHITE or BLACK, 0.13) end
  for i = 1, 700 do local x, y = (i * 83 + i * i * 7) % W, 22 + (i * 47 + i * i * 3) % 278 rectf(x, y, 0.5, 2, i % 2 == 0 and WHITE or BLACK, 0.14) end
  for i = 1, 26 do
    local x, y = i * 197 % W, 30 + i * 113 % 262
    if mget(road, x / 4, y / 4) == 0 and mget(road, x / 4 + 3, y / 4 + 3) == 0 and mget(road, x / 4 - 3, y / 4 - 3) == 0 then trees[#trees + 1] = {x, y} end
  end
  for _, p in ipairs(path) do circf(p[1] + 1.5, p[2] + 2.5, R + 4, mixc(th[1], BLACK, 0.4)) end
  for i, p in ipairs(path) do circf(p[1], p[2], R + 3, i // 3 % 2 == 0 and WHITE or RED) end
  for _, p in ipairs(path) do circf(p[1], p[2], R, mixc(GREY, BLACK, 0.3)) end
  for _, p in ipairs(path) do circf(p[1], p[2], R - 1.5, mixc(GREY, BLACK, 0.12)) end
  for _, p in ipairs(path) do circf(p[1], p[2], R * 0.55, mixc(GREY, BLACK, 0.2)) end
  for i, p in ipairs(path) do for k = 0, 2 do local q = (i * 37 + k * 71) % 100 / 50 - 1 circf(p[1] + q * R * 0.7, p[2] + ((i * 53 + k * 29) % 100 / 50 - 1) * R * 0.6, 0.3, k == 0 and SILVER or BLACK, 0.3) end end
  for i = 1, #path, 6 do local p, q = path[i], path[i % #path + 1] line(p[1], p[2], q[1], q[2], SILVER, 2) end
  local p, q = path[1], path[2]
  local a = math.atan(q[2] - p[2], q[1] - p[1])
  for i = -4, 3 do for j = 0, 1 do
    local s, f = i * 5 + 2, j * 5
    rectf(p[1] - math.sin(a) * s + math.cos(a) * f - 2, p[2] + math.cos(a) * s + math.sin(a) * f - 2, 5, 5, (i + j) % 2 == 0 and WHITE or BLACK)
  end end
  for _, o in ipairs(oil) do circf(o.x, o.y, 7, BLACK, 0.85) circf(o.x + 4, o.y + 3, 4, BLACK, 0.85) glow(o.x - 1, o.y - 2, 6, PURPLE, 0.8) glow(o.x + 3, o.y + 2, 4, CYAN, 0.5) end
  for _, q in ipairs(trees) do
    local x, y = q[1], q[2]
    circf(x + 4, y + 5, 8, BLACK, 0.28)
    for k = 0, 5 do circf(x + math.cos(k * 1.05) * 5, y + math.sin(k * 1.05) * 5, 4, mixc(TEAL, BLACK, 0.25)) end
    for k = 0, 5 do circf(x - 0.7 + math.cos(k * 1.05 + 0.5) * 4, y - 0.7 + math.sin(k * 1.05 + 0.5) * 4, 3.3, TEAL) end
    ball(x - 1, y - 1.5, 4.5, GREEN)
  end
  back = grab()
end
function draw()
  if not back then background() end
  spr(back, 0, 0)
  for _, m in ipairs(marks) do circf(m[1] + 0.5, m[2] + 0.5, 0.8, BLACK, 0.35) end
  for _, p in ipairs(pads) do
    local c, s = math.cos(p.a), math.sin(p.a)
    for k = -1, 1 do
      local x, y = p.x + c * k * 7, p.y + s * k * 7
      local on = (clock // 6 + k) % 3 == 0
      tri(x + c * 6, y + s * 6, x - s * 7, y + c * 7, x + s * 7, y - c * 7, on and YELLOW or ORANGE)
    end
  end
  for _, c in ipairs(cars) do
    glow(c.x + 2, c.y + 3, 12, BLACK, 0.85)
    sprr(CAR[c.i], c.x, c.y, c.a, 1.15)
  end
  parts()
  hud(20)
  local rank = {cars[1], cars[2], cars[3], cars[4]}
  table.sort(rank, function(a, b) return (a.done or 9) * -10000 + a.passed > (b.done or 9) * -10000 + b.passed end)
  for p, c in ipairs(rank) do
    local x = 6 + (p - 1) * 84
    text(p .. '.', x, 4, SILVER) text(NAMES[c.i], x + 14, 4, COL[c.i]) text(math.min(LAPS, c.lap + 1) .. '/' .. LAPS, x + 57, 4, WHITE)
  end
  for i = 1, mode do rectf(W - 62 * i, 7, 56, 6, DARK) rectf(W - 62 * i, 7, cars[mode - i + 1].turbo * 0.56, 6, COL[mode - i + 1]) end
  if wait > 0 then
    ctext(TRACKS[track][1], 90, WHITE, 3, BLACK)
    local n = wait > 120 and 0 or wait > 80 and 1 or wait > 40 and 2 or 3
    box(206, 130, 100, 36, BLACK, 8)
    for i = 1, 3 do circf(196 + i * 30, 148, 11, i <= n and RED or DARK) end
  elseif clock < 0 then ctext('Go!', 120, GREEN, 4) end
  if over_ and results then
    shade(0, 0, W, H, BLACK, 0.5)
    box(136, 70, 240, 150, NAVY, 8)
    ctext(tr'Uitslag', 80, WHITE, 2)
    for p, i in ipairs(results) do text(p .. '.  ' .. NAMES[i], 160, 90 + p * 22, COL[i]) text('+' .. ({10, 7, 4, 2})[p], 270, 90 + p * 22, YELLOW) text(points[i], 350, 90 + p * 22, WHITE, 1, 2) end
  end
end
