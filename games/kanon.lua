-- titel: Kanonnen
-- titel.en: Cannons
-- tekst: Om de beurt richten en schieten in bergen die echt stuk gaan.
-- tekst.en: Take turns to aim and fire in mountains that really break.
-- icoon: ......55 .....55. ....11.. ...11... .l111... l11111.. .11111.. aaaaaaaa
-- kleur: 30
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Links en rechts = richten, omhoog en omlaag = kracht, A = vuur.'] = 'Left and right = aim, up and down = power, A = fire.',
  ['X of Y = ander wapen, B vasthouden met links of rechts = rijden (kost brandstof).'] = 'X or Y = other weapon, hold B with left or right = drive (uses fuel).',
  ['Let op de wind! Wie de ander uitschakelt wint de ronde. Eerste met 3 rondes wint.'] = 'Mind the wind! Knock out the other to win the round. First to win 3 rounds.',
  ['Granaat'] = 'Grenade',
  ['Zware bom'] = 'Heavy bomb',
  ['Splinter'] = 'Cluster',
  ['Graver'] = 'Digger',
  ['Zandberg'] = 'Sand pile',
  ['Rondes '] = 'Rounds ',
  ['Ronde voor links'] = 'Round for the left',
  ['Ronde voor rechts'] = 'Round for the right',
  ['Allebei stuk!'] = 'Both broken!',
  ['Blauw '] = 'Blue ',
  ['Links '] = 'Left ',
  ['Rechts'] = 'Right',
  ['Hoek '] = 'Angle ',
  ['Kracht '] = 'Power ',
}}

info = {
  modes = {tr'1 tegen het scherm', tr'2 tegen elkaar', tr'2 samen tegen 2'}, players = {1, 2, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 1,
  help = {tr'Links en rechts = richten, omhoog en omlaag = kracht, A = vuur.',
    tr'X of Y = ander wapen, B vasthouden met links of rechts = rijden (kost brandstof).',
    tr'Let op de wind! Wie de ander uitschakelt wint de ronde. Eerste met 3 rondes wint.'}}
local ground, tanks, turn_i, wind, shells, clock, mode, level, wait, phase, round, wins, message, message_t, bangs, sky, aim_t, think_
local WEAPONS = {{tr'Granaat', 22, 34, 99}, {tr'Zware bom', 36, 55, 2}, {tr'Splinter', 14, 20, 2}, {tr'Graver', 20, 30, 2}, {tr'Zandberg', 30, 0, 2}, {'Laser', 8, 45, 1}}
local COL = {SKY, ORANGE, RED, PURPLE}
local SKIES = {{SKY, SKIN}, {INDIGO, ORANGE}, {OCEAN, ICE}, {PLUM, CORAL}, {NAVY, BLUE}}
local function settle(t) local y = H for i = -6, 6 do y = math.min(y, ground[clamp(math.floor(t.x) + i, 0, W - 1)]) end return ground[clamp(math.floor(t.x), 0, W - 1)] end
local function build()
  ground, land = {}, nil
  local a, b, c, d = rnd(TAU), rnd(TAU), rnd(TAU), 30 + rnd(30)
  local hill = rnd() < 0.5
  for x = 0, W - 1 do
    local y = 200 + math.sin(x * 0.011 + a) * d + math.sin(x * 0.03 + b) * 16 + math.sin(x * 0.075 + c) * 4
    if hill then y = y - 70 * math.exp(-((x - 256) / 50) ^ 2) end
    ground[x] = math.floor(clamp(y, 90, 280))
  end
  local places = mode == 3 and {50, 130, 390, 465} or {70, 440}
  for i, t in ipairs(tanks) do
    t.x = places[i] + rnd(30) - 15 t.hp, t.fuel, t.power, t.fall = 100, 100, 50, 0
    t.a = t.team == 1 and -0.9 or -PI + 0.9
    t.ammo = {} for w, k in ipairs(WEAPONS) do t.ammo[w] = k[4] end
    t.weapon = 1
    for k = -9, 9 do local gx = clamp(math.floor(t.x) + k, 0, W - 1) ground[gx] = ground[math.floor(t.x)] end
    t.y = ground[math.floor(t.x)]
  end
  shells, bangs = {}, {}
  wind = (rnd(2) - 1) * 0.035
  phase, wait = 'aim', 40
  sky = SKIES[(round - 1) % #SKIES + 1]
end
function init(m, l)
  mode, level, clock, round, wins, message_t = m, l, 0, 1, {0, 0}, 0
  if m == 3 then tanks = {{team = 1, player = 1}, {team = 1, player = 2}, {team = 2}, {team = 2}} else tanks = {{team = 1, player = 1}, {team = 2, player = m == 2 and 2 or nil}} end
  turn_i = 1
  build()
  music(90, 'D4 . . A3 . . F4 . E4 . . C4 . . . .', 'D2 . . . . . . . C2 . . . A1 . . .')
end
local function say(s) message, message_t = s, 90 end
local function next_turn()
  wind = clamp(wind + (rnd(2) - 1) * 0.014, -0.045, 0.045)
  for _ = 1, #tanks do turn_i = turn_i % #tanks + 1 if tanks[turn_i].hp > 0 then break end end
  -- In een team van twee om en om: 1, 3, 2, 4
  if mode == 3 and not order_ then order_ = {1, 3, 2, 4} at_ = 1 end
  if mode == 3 then for _ = 1, 4 do at_ = at_ % 4 + 1 turn_i = order_[at_] if tanks[turn_i].hp > 0 then break end end end
  local t = tanks[turn_i]
  t.fuel = 100
  if t.ammo[t.weapon] <= 0 then t.weapon = 1 end
  phase, think_, aim_t = 'aim', nil, 0
end
local function crater(x, y, r, add)
  land = nil
  for gx = math.max(0, math.floor(x - r)), math.min(W - 1, math.floor(x + r)) do
    local h = math.sqrt(math.max(0, r * r - (gx - x) ^ 2))
    if add then ground[gx] = math.floor(math.max(70, ground[gx] - h * 1.3))
    elseif ground[gx] < y + h then
      local top = y - h
      ground[gx] = math.floor(math.min(H - 4, ground[gx] < top and ground[gx] + 2 * h or y + h))
    end
  end
end
local function boom(x, y, w)
  local r, n = WEAPONS[w][2], WEAPONS[w][3]
  bangs[#bangs + 1] = {x = x, y = y, r = r, t = 22}
  burst(x, y, 30, w == 5 and TAN or ORANGE, 3.5, 40, 0.08) burst(x, y, 20, w == 5 and GOLD or GREY, 2, 50, 0.04)
  sfx(3, 700, 30, 500 + r * 6, 0.8)
  crater(x, y, r, w == 5)
  for _, t in ipairs(tanks) do
    if t.hp > 0 then
      local d = dist(t.x, t.y - 5, x, y)
      if d < r + 10 and n > 0 then
        local hurt = math.floor(n * clamp(1.25 - d / (r + 10), 0.15, 1))
        t.hp = math.max(0, t.hp - hurt) t.lit = 20 t.note, t.note_t = '-' .. hurt, 60
        if t.hp == 0 then burst(t.x, t.y - 6, 60, t.color or COL[t.i or 1], 4, 70, 0.08) sfx(2, 400, 30, 900, 0.5) end
      end
    end
  end
end
local function fire(t)
  local w = t.weapon
  t.ammo[w] = t.ammo[w] - 1
  local x, y = t.x + math.cos(t.a) * 14, t.y - 9 + math.sin(t.a) * 14
  local v = 1.2 + t.power * 0.068
  if w == 6 then
    -- Laser: recht, door de grond heen
    local lx, ly = x, y
    for _ = 1, 300 do lx, ly = lx + math.cos(t.a) * 2, ly + math.sin(t.a) * 2 for _, o in ipairs(tanks) do if o ~= t and o.hp > 0 and dist(o.x, o.y - 5, lx, ly) < 11 then goto done end end if lx < 0 or lx > W or ly > H or ly < -50 then break end end
    ::done::
    bangs[#bangs + 1] = {x = x, y = y, x2 = lx, y2 = ly, r = 0, t = 26}
    sfx(2, 1800, 200, 500, 0.5) boom(lx, ly, 6) phase = 'wait' wait = 70 return
  end
  shells[1] = {x = x, y = y, vx = math.cos(t.a) * v, vy = math.sin(t.a) * v, w = w, by = t, t = 0}
  phase = 'fly'
  burst(x, y, 10, GREY, 1.5, 20) sfx(3, 400, 80, 250, 0.6)
end
-- Rekent een schot door; geeft de plek waar het neerkomt
local function try(t, a, p)
  local v = 1.2 + p * 0.068
  local x, y, vx, vy = t.x + math.cos(a) * 14, t.y - 9 + math.sin(a) * 14, math.cos(a) * v, math.sin(a) * v
  for _ = 1, 400 do
    vx, vy = vx + wind * 0.5, vy + 0.055
    x, y = x + vx, y + vy
    if x < -20 or x > W + 20 then return x, y end
    local gx = math.floor(x)
    if gx >= 0 and gx < W and y >= ground[gx] then return x, y end
  end
  return x, y
end
local function think(t)
  if not think_ then
    local target
    for _, o in ipairs(tanks) do if o.team ~= t.team and o.hp > 0 and (not target or rnd() < 0.5) then target = o end end
    think_ = {target = target, best = 1e9, n = 0}
  end
  local k = think_
  if k.n < 40 then
    -- Elke stap een paar proefschoten
    for _ = 1, 3 do
      local dir = k.target.x < t.x and -1 or 1
      local a, p = -PI / 2 + dir * (0.25 + rnd(1.1)), 25 + rnd(75)
      if k.a and rnd() < 0.6 then a, p = k.a + rnd(0.16) - 0.08, clamp(k.p + rnd(14) - 7, 10, 100) end
      local x, y = try(t, a, p)
      local d = dist(x, y, k.target.x, k.target.y - 4)
      if math.abs(x - t.x) < 34 then d = d + 200 end
      if d < k.best then k.best, k.a, k.p = d, a, p end
    end
    k.n = k.n + 1
    if k.n == 40 then
      local e = ({0.13, 0.055, 0.015})[level]
      k.a, k.p = k.a + rnd(e * 2) - e, clamp(k.p + (rnd(2) - 1) * e * 60, 8, 100)
      t.weapon = 1
      if rnd() < 0.15 + level * 0.12 then local w = pick({2, 3, 4}) if t.ammo[w] > 0 then t.weapon = w end end
    end
    return
  end
  local da = k.a - t.a
  if math.abs(da) > 0.012 then t.a = t.a + clamp(da, -0.025, 0.025) return end
  local dp = k.p - t.power
  if math.abs(dp) > 0.7 then t.power = t.power + clamp(dp, -0.8, 0.8) return end
  fire(t)
end
function update()
  clock = clock + 1
  message_t = math.max(0, message_t - 1)
  for i, t in ipairs(tanks) do
    t.i = i
    if t.lit then t.lit = t.lit - 1 if t.lit <= 0 then t.lit = nil end end
    if t.note_t then t.note_t = t.note_t - 1 if t.note_t <= 0 then t.note_t = nil end end
    local g = settle(t)
    if t.y < g - 0.5 then t.fall = t.fall + 0.12 t.y = math.min(g, t.y + t.fall)
    else
      if t.fall > 2.4 and t.hp > 0 then local h = math.floor(t.fall * 4) t.hp = math.max(1, t.hp - h) t.note, t.note_t, t.lit = '-' .. h, 60, 15 end
      t.fall, t.y = 0, g
    end
  end
  each(bangs, function(b) b.t = b.t - 1 return b.t <= 0 end)
  if phase == 'aim' then
    if wait > 0 then wait = wait - 1 return end
    local t = tanks[turn_i]
    aim_t = (aim_t or 0) + 1
    if t.player then
      local p = t.player
      local x, y = stick(p)
      if btn(B, p) then
        if math.abs(x) > 0.3 and t.fuel > 0 then
          local nx = clamp(t.x + sgn(x) * 0.7, 10, W - 10)
          if ground[math.floor(nx)] > t.y - 5 then t.x, t.fuel = nx, t.fuel - 0.7 t.y = settle(t) if clock % 6 == 0 then sfx(2, 70, 60, 60, 0.15) end end
        end
      else
        local slow = aim_hold and aim_hold > 25 and 1 or 0.35
        aim_hold = (math.abs(x) > 0.3 or math.abs(y) > 0.3) and (aim_hold or 0) + 1 or 0
        if math.abs(x) > 0.3 then t.a = clamp(t.a + x * 0.022 * slow, -PI - 0.1, 0.1) end
        if math.abs(y) > 0.3 then t.power = clamp(t.power - y * 0.75 * slow, 5, 100) end
      end
      local d = (btnp(X, p) or btnp(R, p)) and 1 or (btnp(Y, p) or btnp(L, p)) and -1 or 0
      if d ~= 0 then repeat t.weapon = (t.weapon - 1 + d) % #WEAPONS + 1 until t.ammo[t.weapon] > 0 sfx(1, 500, 600, 40, 0.3) end
      if btnp(A, p) then fire(t) end
    elseif aim_t > 30 then think(t) end
  elseif phase == 'fly' then
    for i = #shells, 1, -1 do
      local s = shells[i]
      s.t = s.t + 1
      s.vx, s.vy = s.vx + wind * 0.5, s.vy + 0.055
      s.x, s.y = s.x + s.vx, s.y + s.vy
      if s.t % 2 == 0 then burst(s.x, s.y, 1, SILVER, 0.3, 24) end
      local gx = math.floor(s.x)
      local hit_ = gx >= 0 and gx < W and s.y >= ground[gx]
      for _, t in ipairs(tanks) do if t.hp > 0 and (t ~= s.by or s.t > 12) and dist(t.x, t.y - 5, s.x, s.y) < 10 then hit_ = true end end
      if s.w == 3 and not s.child and s.vy > 0.4 then
        table.remove(shells, i)
        for k = -2, 2 do shells[#shells + 1] = {x = s.x, y = s.y, vx = s.vx + k * 0.42, vy = s.vy - 0.6, w = 3, by = s.by, t = 20, child = true} end
        sfx(3, 1200, 500, 100, 0.4)
      elseif hit_ then
        if s.w == 4 and not s.dig then s.dig = 16 end
        if s.dig and s.dig > 0 then s.dig = s.dig - 1 s.vx, s.vy = s.vx * 0.9, math.max(1.2, s.vy * 0.9) crater(s.x, s.y, 7) if s.y > H - 12 then s.dig = 0 end
        else table.remove(shells, i) boom(s.x, s.y, s.w) end
      elseif s.x < -40 or s.x > W + 40 or s.y > H + 10 then table.remove(shells, i) end
    end
    if #shells == 0 then phase, wait = 'wait', 75 end
  else
    wait = wait - 1
    if wait <= 0 then
      local alive = {0, 0}
      for _, t in ipairs(tanks) do if t.hp > 0 then alive[t.team] = alive[t.team] + 1 end end
      if alive[1] == 0 or alive[2] == 0 then
        local w = alive[1] > 0 and 1 or alive[2] > 0 and 2 or nil
        if w then wins[w] = wins[w] + 1 end
        if w and wins[w] >= 3 then
          finish(mode == 2 and (w == 1 and tr'Blauw wint!' or tr'Oranje wint!') or w == 1 and tr'Gewonnen!' or tr'Verloren', mode ~= 2 and w == 1 and level * 300 + tanks[1].hp + (3 - wins[2]) * 100 or nil, tr'Rondes ' .. wins[1] .. ' - ' .. wins[2])
          return
        end
        say(w and (w == 1 and tr'Ronde voor links' or tr'Ronde voor rechts') or tr'Allebei stuk!')
        round = round + 1
        turn_i = round % 2 + 1 if mode == 3 then turn_i = round % 2 == 0 and 3 or 1 end
        build()
      else next_turn() end
    end
  end
end
function draw()
  if not land then
    cls(BLACK)
    grad(0, 0, W, H, sky[1], sky[2])
    glow(400, 60, 120, YELLOW, 0.6) circf(400, 60, 18, mixc(YELLOW, WHITE, 0.45))
    for x = 0, W - 1 do
      local far = 205 + math.sin(x * 0.013 + 1) * 26 + math.sin(x * 0.041) * 9 local near = 228 + math.sin(x * 0.019 + 4) * 20 + math.sin(x * 0.057 + 2) * 6
      rectf(x, far, 1, H - far, mixc(sky[2], INDIGO, 0.3)) rectf(x, near, 1, H - near, mixc(sky[2], INDIGO, 0.5))
    end
    for x = 0, W - 1 do
      local y = ground[x]
      rectf(x, y, 1, 3, LIME) grad(x, y + 3, 1, 7, GREEN, mixc(GREEN, BLACK, 0.4)) grad(x, y + 10, 1, H - y - 10, mixc(RUST, mixc(BROWN, BLACK, 0.5), clamp((y - 100) / 200, 0, 1)), mixc(BROWN, BLACK, 0.5))
    end
    land = grab()
  end
  spr(land, 0, 0)
  for i = 0, 5 do local x = (i * 103 + clock * wind * 12) % (W + 80) - 40 local y = 50 + i * 17 % 40 for q = 0, 1 do local c = q == 0 and mixc(sky[1], WHITE, 0.6) or WHITE local o = 2 - q * 2 circf(x, y + o, 10, c) circf(x + 12, y + 3 + o, 8, c) circf(x - 11, y + 4 + o, 7, c) end end
  for i, t in ipairs(tanks) do
    if t.hp > 0 then
      local c = t.lit and t.lit % 4 < 2 and WHITE or COL[i]
      line(t.x, t.y - 9, t.x + math.cos(t.a) * 14, t.y - 9 + math.sin(t.a) * 14, SLATE, 4)
      ball(t.x, t.y - 8, 6, c) box(t.x - 11, t.y - 7, 23, 7, c, 3) box(t.x - 9, t.y - 6.5, 19, 1.5, WHITE, 0, 0.35) for k = -2, 2 do circf(t.x + k * 4, t.y - 1, 2, BLACK) end
      rectf(t.x - 12, t.y - 26, 24, 4, BLACK) rectf(t.x - 12, t.y - 26, 24 * t.hp / 100, 4, t.hp > 50 and LIME or t.hp > 25 and YELLOW or RED)
    else circf(t.x, t.y - 3, 6, DARK) burst(t.x, t.y - 6, clock % 8 == 0 and 1 or 0, GREY, 0.6, 40, -0.02) end
    if t.note_t then text(t.note, t.x, t.y - 44 + t.note_t // 4, RED, 1, 1, WHITE) end
  end
  for _, s in ipairs(shells) do circf(s.x, s.y, s.w == 2 and 4 or 2, BLACK) if s.y < 24 then tri(s.x - 4, 32, s.x + 4, 32, s.x, 26, WHITE) end end
  for _, b in ipairs(bangs) do
    if b.x2 then beam(b.x, b.y, b.x2, b.y2, CORAL, 1 + b.t // 7)
    else local r = b.r * math.min(1, (24 - b.t) / 7) glow(b.x, b.y, r * 2.2, ORANGE, 0.7) circf(b.x, b.y, r, b.t > 14 and WHITE or b.t > 7 and YELLOW or ORANGE) end
  end
  parts()
  local t = tanks[turn_i]
  hud(22)
  text(mode == 2 and tr'Blauw ' or tr'Links ', 8, 5, P1) for i = 1, 3 do circf(52 + i * 12, 11, 4, i <= wins[1] and P1 or DARK) end
  text(mode == 2 and tr'Oranje' or tr'Rechts', W - 8, 5, mode == 3 and RED or P2, 1, 2) for i = 1, 3 do circf(W - 52 - i * 12, 11, 4, i <= wins[2] and P2 or DARK) end
  ctext('Wind', 0, SILVER)
  rectf(206, 13, 100, 4, DARK) local wx = wind / 0.045 * 50 rectf(256 + math.min(0, wx), 13, math.abs(wx), 4, CYAN) rectf(255, 11, 2, 8, WHITE)
  if phase == 'aim' and t.hp > 0 then
    local bob = math.sin(clock * 0.12) * 2
    tri(t.x - 5, t.y - 38 + bob, t.x + 5, t.y - 38 + bob, t.x, t.y - 31 + bob, WHITE)
    if t.player then
      for k = 1, 6 do local v = 1.2 + t.power * 0.068 local s = k * 4 circf(t.x + math.cos(t.a) * (14 + v * s), t.y - 9 + math.sin(t.a) * (14 + v * s) + 0.0275 * s * s, 1, WHITE) end
      box(96, 268, 320, 28, NAVY, 6)
      text(WEAPONS[t.weapon][1] .. (WEAPONS[t.weapon][4] < 99 and ' x' .. t.ammo[t.weapon] or ''), 106, 276, YELLOW)
      local deg = math.floor(-t.a * 180 / PI + 0.5) if deg > 90 then deg = 180 - deg end
      text(tr'Hoek ' .. deg, 206, 276, WHITE) text(tr'Kracht ' .. math.floor(t.power), 262, 276, WHITE)
      rectf(336, 279, 70, 5, DARK) rectf(336, 279, t.power * 0.7, 5, t.power > 75 and RED or ORANGE) rectf(336, 287, t.fuel * 0.7, 2, LIME)
    end
  end
  if message_t > 0 then ctext(message, 90, WHITE, 2, BLACK) end
end
