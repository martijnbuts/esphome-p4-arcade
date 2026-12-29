-- titel: Maanlander
-- titel.en: Moon Lander
-- tekst: Land zacht, red astronauten en breng ze terug. Met zwaartekracht!
-- tekst.en: Land softly, rescue astronauts and bring them back. With gravity!
-- icoon: ..mmmm.. .mjjjjm. .mjjjjm. mmmmmmmm .m.55.m. m..88..m m...8..m ........
-- kleur: 23
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Wedstrijd'] = 'Match',
  ['Links en rechts draaien, omhoog of A = motor. Land langzaam en rechtop.'] = 'Left and right turn, up or A = engine. Land slowly and upright.',
  ['Haal de astronauten op en breng ze naar het blauwe platform. Tank bij op groen.'] = 'Pick up the astronauts and bring them to the blue platform. Refuel on green.',
  ['B = remraket, die zet je even stil. Pas op voor rotsen en satellieten!'] = 'B = brake rocket, it stops you for a moment. Watch out for rocks and satellites!',
  [' gered'] = ' rescued',
  ['Iedereen gered!'] = 'Everyone is safe!',
  ['Missie '] = 'Mission ',
  ['BASIS'] = 'BASE',
  ['TANK'] = 'FUEL',
  ['Brandstof'] = 'Fuel',
  ['   gered '] = '   rescued ',
  [' van '] = ' of ',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers samen', tr'Wedstrijd'}, players = {1, 2, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 1,
  help = {tr'Links en rechts draaien, omhoog of A = motor. Land langzaam en rechtop.',
    tr'Haal de astronauten op en breng ze naar het blauwe platform. Tank bij op groen.',
    tr'B = remraket, die zet je even stil. Pas op voor rotsen en satellieten!'}}
local G = 0.018
local ships, land_, pads, crew, junk, stage, score, clock, mode, level, wait, saved, target, stars, land_img, lives
local function height(x) local i = clamp(x / 8, 0, 63.99) local a = math.floor(i) return lerp(land_[a], land_[a + 1], i - a) end
local function reset(s)
  s.x, s.y, s.vx, s.vy, s.a, s.fuel, s.crew, s.safe, s.dead, s.down, s.brake = pads[1].x + (s.i == 1 and -14 or 14) * (#ships - 1), pads[1].y - 9, 0, 0, 0, 100, 0, 60, nil, true, 3
end
local function build()
  land_, pads, crew, junk, land_img = {}, {}, {}, {}, nil
  local a, b, c = rnd(TAU), rnd(TAU), rnd(TAU)
  local rough = 24 + math.min(60, stage * 9)
  for i = 0, 64 do land_[i] = clamp(235 + math.sin(i * 0.17 + a) * rough * 0.7 + math.sin(i * 0.41 + b) * rough * 0.5 + math.sin(i * 1.1 + c) * 6, 110, 286) end
  local function pad(i, w, kind) local y = math.floor(land_[i]) for k = -w, w do land_[clamp(i + k, 0, 64)] = y end pads[#pads + 1] = {x = i * 8, y = y, w = w * 8, kind = kind} end
  pad(stage % 2 == 0 and 8 or 56, 4, 'home')
  pad(32, 2, 'fuel')
  target = math.min(8, 2 + stage // 2 + (mode > 1 and 1 or 0))
  for i = 1, target do
    local x
    repeat x = rndi(3, 61) until math.abs(x * 8 - pads[1].x) > 60 and math.abs(x * 8 - pads[2].x) > 36
    local y = math.floor(land_[x])
    for k = -2, 2 do land_[clamp(x + k, 0, 64)] = y end
    crew[i] = {x = x * 8 + rnd(6) - 3, y = y, wave = rnd(100)}
  end
  for i = 1, math.max(0, stage - 2 + level) do if i <= 7 then junk[i] = {x = rnd(W), y = 40 + rnd(90), vx = (rnd() < 0.5 and -1 or 1) * (0.3 + rnd(0.4) + level * 0.12), r = 5 + rnd(6), sat = i % 3 == 0, a = 0} end end
  saved, wait = 0, 90
  for _, s in ipairs(ships) do reset(s) end
end
function init(m, l)
  mode, level, stage, score, clock, lives = m, l, 1, 0, 0, 5 - l + m
  ships = {{i = 1, saved = 0, color = P1}}
  if m > 1 then ships[2] = {i = 2, saved = 0, color = P2} end
  stars = {}
  for i = 1, 90 do stars[i] = {rnd(W), rnd(240), pick({WHITE, SILVER, GREY, DARK})} end
  build()
  music(76, 'E4 . . B4 . . A4 . . . G4 . . E4 . .', 'E2 . . . . . . . C2 . . . . . . .')
end
local function crash(s)
  if s.safe > 0 then return end
  burst(s.x, s.y, 50, s.color, 3, 70, 0.02) burst(s.x, s.y, 30, ORANGE, 2.5, 50, 0.02) burst(s.x, s.y, 15, WHITE, 1.5, 30)
  sfx(3, 700, 30, 900, 0.8)
  for _ = 1, s.crew do local x = rndi(4, 60) * 8 crew[#crew + 1] = {x = x, y = height(x), wave = 0} end
  s.crew, s.dead = 0, 100
  if mode ~= 3 then lives = lives - 1 end
end
function update()
  clock = clock + 1
  if wait > 0 then wait = wait - 1 end
  for _, j in ipairs(junk) do j.x, j.a = j.x + j.vx, j.a + 0.02 if j.x < -20 then j.x = W + 20 elseif j.x > W + 20 then j.x = -20 end end
  for _, s in ipairs(ships) do
    s.safe = math.max(0, s.safe - 1)
    if s.dead then
      s.dead = s.dead - 1
      if s.dead <= 0 and (lives > 0 or mode == 3) then reset(s) end
    else
      local x = stick(s.i)
      local gas = (btn(A, s.i) or btn(UP, s.i)) and s.fuel > 0
      if s.down then
        s.vx, s.vy, s.a = 0, 0, s.a * 0.8
        if gas then s.down = nil s.vy = -0.25 end
      else
        s.a = clamp(s.a + x * 0.045, -1.7, 1.7)
        if math.abs(x) < 0.2 then s.a = s.a * 0.985 end
      end
      s.gas = gas
      if gas then
        s.vx, s.vy = s.vx + math.sin(s.a) * 0.052, s.vy - math.cos(s.a) * 0.052
        s.fuel = s.fuel - 0.045 - level * 0.012
        burst(s.x - math.sin(s.a) * 9, s.y + math.cos(s.a) * 9, 1, clock % 2 == 0 and ORANGE or YELLOW, 1.2, 14, 0.03)
        if clock % 5 == 0 then sfx(3, 260, 200, 60, 0.13) end
      end
      if btnp(B, s.i) and s.brake > 0 and not s.down then s.brake = s.brake - 1 s.vx, s.vy = s.vx * 0.12, s.vy * 0.12 burst(s.x, s.y, 24, CYAN, 2, 20) sfx(4, 900, 200, 200, 0.4) end
      if not s.down then
        s.vy = s.vy + G * (1 + stage * 0.03)
        s.x, s.y = s.x + s.vx, s.y + s.vy
        if s.x < 8 then s.x, s.vx = 8, 0.3 elseif s.x > W - 8 then s.x, s.vx = W - 8, -0.3 end
        if s.y < 28 then s.y, s.vy = 28, 0.1 end
        local ground = math.min(height(s.x - 7), height(s.x + 7))
        if s.y + 8 >= ground then
          local flat = math.abs(height(s.x - 7) - height(s.x + 7)) < 2.5
          local soft = s.vy < 0.85 - level * 0.09 and math.abs(s.vx) < 0.6 and math.abs(s.a) < 0.42
          if flat and soft then
            s.y, s.down, s.fuel_t = ground - 8, true, nil
            burst(s.x, s.y + 8, 8, SILVER, 1, 20) sfx(1, 200, 120, 100, 0.4)
          else
            s.y = ground - 9
            if s.safe == 0 then crash(s) else s.vy = -0.5 end
          end
        end
        for _, j in ipairs(junk) do if dist(j.x, j.y, s.x, s.y) < j.r + 7 then crash(s) break end end
      end
      if s.down and not s.dead then
        each(crew, function(c)
          if s.crew < 3 and math.abs(c.x - s.x) < 60 and math.abs(c.y - s.y - 8) < 6 then
            c.x = c.x + sgn(s.x - c.x) * 0.6 c.run = true
            if math.abs(c.x - s.x) < 4 then s.crew = s.crew + 1 score = score + 100 sfx(0, 600, 1100, 120, 0.4) return true end
          end
        end)
        for _, p in ipairs(pads) do
          if math.abs(p.x - s.x) < p.w + 2 and math.abs(p.y - s.y - 8) < 4 then
            if p.kind == 'fuel' or p.kind == 'home' then s.fuel = math.min(100, s.fuel + 0.35) end
            if p.kind == 'home' and s.crew > 0 and clock % 20 == 0 then
              s.crew, s.saved, saved, score = s.crew - 1, s.saved + 1, saved + 1, score + 250
              burst(p.x, p.y - 6, 12, CYAN, 2, 30) sfx(0, 700, 1500, 180, 0.4)
            end
          end
        end
        if s.fuel <= 0 and not s.dead then s.empty = (s.empty or 0) + 1 if s.empty > 120 then s.empty = nil s.safe = 0 crash(s) end end
      end
    end
  end
  if #ships == 2 and not ships[1].dead and not ships[2].dead and not (ships[1].down and ships[2].down) then
    local a, b = ships[1], ships[2]
    local d = dist(a.x, a.y, b.x, b.y)
    if d < 15 and d > 0.1 then local nx, ny = (b.x - a.x) / d, (b.y - a.y) / d if not a.down then a.vx, a.vy = a.vx - nx * 0.3, a.vy - ny * 0.3 end if not b.down then b.vx, b.vy = b.vx + nx * 0.3, b.vy + ny * 0.3 end sfx(3, 400, 200, 50, 0.3) end
  end
  if saved >= target then
    stage = stage + 1
    score = score + 500 + math.floor(ships[1].fuel) * 3
    sfx(0, 500, 1600, 600, 0.5)
    if mode == 3 and (ships[1].saved >= 12 or ships[2].saved >= 12) then finish(ships[1].saved > ships[2].saved and tr'Blauw wint!' or tr'Oranje wint!', nil, ships[1].saved .. ' - ' .. ships[2].saved .. tr' gered') return end
    if stage > 12 then finish(tr'Iedereen gered!', score) return end
    build()
  elseif lives <= 0 and mode ~= 3 then
    local any = false
    for _, s in ipairs(ships) do if not s.dead then any = true end end
    if not any then finish(tr'Einde', score, tr'Missie ' .. stage) end
  end
end
local function lander(s, x, y, a)
  local c, d = math.cos(a), math.sin(a)
  local function p(u, v) return x + c * u - d * v, y + d * u + c * v end
  local function l(u1, v1, u2, v2, col, w) local ax, ay = p(u1, v1) local bx, by = p(u2, v2) line(ax, ay, bx, by, col, w) end
  l(-4, 3, -8, 8, SILVER, 2) l(4, 3, 8, 8, SILVER, 2) l(-10, 8, -6, 8, SILVER, 2) l(6, 8, 10, 8, SILVER, 2)
  local ax, ay = p(0, -2) ball(ax, ay, 7, s.color)
  local bx, by = p(0, -3) ball(bx, by, 3, OCEAN)
  l(-5, 4, 5, 4, GOLD, 3)
end
function draw()
  if not land_img then
    space(INDIGO, PURPLE)
    glow(90, 74, 60, SKY, 0.5) ball(90, 74, 24, BLUE) circf(81, 68, 9, GREEN, 0.8) circf(100, 84, 7, GREEN, 0.7) circf(96, 62, 4, WHITE, 0.8) circf(76, 82, 3, WHITE, 0.5)
    local th = ({MAUVE, RUST, OCEAN, MOSS})[(stage - 1) % 4 + 1]
    for x = 0, W - 1 do local y = height(x) grad(x, y, 1, 90, th, mixc(th, BLACK, 0.7)) rectf(x, y + 90, 1, H, mixc(th, BLACK, 0.7)) rectf(x, y, 1, 2, mixc(th, WHITE, 0.55)) rectf(x, y + 2, 1, 2, mixc(th, WHITE, 0.2)) end
    for i = 1, 16 do local x = i * 89 % W local y = height(x) + 18 + i * 13 % 40 if y < H then local r = 3 + i % 4 circf(x + 0.7, y + 0.7, r, WHITE, 0.15) circf(x, y, r, BLACK, 0.4) end end
    for _, p in ipairs(pads) do
      rectf(p.x - p.w, p.y - 1, p.w * 2, 4, p.kind == 'home' and BLUE or GREEN)
      for k = -1, 1, 2 do rectf(p.x + k * p.w - 1, p.y - 8, 2, 8, SILVER) end
      text(p.kind == 'home' and tr'BASIS' or tr'TANK', p.x, p.y + 5, WHITE, 1, 1)
    end
    land_img = grab()
  end
  spr(land_img, 0, 0)
  for _, p in ipairs(pads) do for k = -1, 1, 2 do local c = p.kind == 'home' and CYAN or LIME if clock % 40 < 20 then orb(p.x + k * p.w, p.y - 9, 2, c, 14) else circf(p.x + k * p.w, p.y - 9, 2, DARK) end end end
  for _, c in ipairs(crew) do
    local w = c.run and clock // 5 % 2 or 0
    circf(c.x, c.y - 9, 3, WHITE) rectf(c.x - 1, c.y - 10, 3, 2, ORANGE) rectf(c.x - 2, c.y - 6, 5, 4, WHITE) rectf(c.x - 2 - w, c.y - 2, 2, 2, SILVER) rectf(c.x + 1 + w, c.y - 2, 2, 2, SILVER)
    if (clock + c.wave) % 60 < 30 then line(c.x + 2, c.y - 6, c.x + 5, c.y - 10, WHITE) else line(c.x + 2, c.y - 6, c.x + 6, c.y - 6, WHITE) end
    c.run = nil
  end
  for _, j in ipairs(junk) do
    if j.sat then rectf(j.x - 4, j.y - 3, 8, 7, SILVER) rectf(j.x - 14, j.y - 2, 9, 4, BLUE) rectf(j.x + 5, j.y - 2, 9, 4, BLUE) circf(j.x, j.y, 1, RED)
    else ball(j.x, j.y, j.r, MAUVE) circf(j.x + math.cos(j.a) * j.r * 0.4, j.y + math.sin(j.a) * j.r * 0.4, j.r * 0.3, DARK) end
  end
  for _, s in ipairs(ships) do
    if not s.dead then
      if s.safe % 8 < 5 then lander(s, s.x, s.y, s.a) end
      if not s.down then
        local bad = s.vy > 0.85 - level * 0.09 or math.abs(s.vx) > 0.6
        text(string.format('%.1f', math.abs(s.vy) * 10), s.x + 13, s.y - 6, bad and RED or LIME)
      end
      for k = 1, s.crew do circf(s.x - 8 + k * 4, s.y - 14, 2, WHITE) end
    end
  end
  parts()
  hud(20)
  for i, s in ipairs(ships) do
    local x = i == 1 and 8 or 354
    text(tr'Brandstof', x, 4, s.color) rectf(x + 58, 7, 60, 6, DARK) rectf(x + 58, 7, s.fuel * 0.6, 6, s.fuel < 25 and (clock % 20 < 10 and RED or ORANGE) or LIME)
    for k = 1, s.brake do circf(x + 122 + k * 7, 10, 2, CYAN) end
  end
  ctext(tr'Missie ' .. stage .. tr'   gered ' .. saved .. tr' van ' .. target, 4, WHITE)
  if #ships == 1 then text(score, W - 10, 4, WHITE, 1, 2) text('x' .. math.max(0, lives), 420, 4, SILVER)
  elseif mode == 2 then ctext('x' .. math.max(0, lives) .. '    ' .. score, 24, SILVER) else ctext(ships[1].saved .. ' - ' .. ships[2].saved, 24, YELLOW) end
  if wait > 0 then ctext(tr'Missie ' .. stage, 110, WHITE, 3, BLACK) end
end
