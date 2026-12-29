-- titel: Strandvolley
-- titel.en: Beach Volley
-- tekst: Spring, smash en win de set. Eén tegen één of samen tegen twee.
-- tekst.en: Jump, smash and win the set. One on one, or together against two.
-- icoon: ....lll. ...lilil ...lllll ....lll. ..a..... .aaa..5. aaaaa555 aaaaa555
-- kleur: 6
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Lopen met de stick, A of omhoog = springen, B in de lucht = smash.'] = 'Walk with the stick, A or up = jump, B in the air = smash.',
  ['Je mag de bal drie keer raken. Eerste met 11 punten wint de set, met 2 verschil.'] = 'You may touch the ball three times. First to 11 points wins the set, by 2.',
  ['Elke set een ander strand: maan, wind en een hoog net. Wie wint er 2 sets?'] = 'Another beach every set: moon, wind and a high net. Who wins 2 sets?',
  ['Strand'] = 'Beach',
  ['Winderig duin'] = 'Windy dune',
  ['Op de maan'] = 'On the moon',
  ['Set voor '] = 'Set for the ',
  ['links'] = 'left',
  ['rechts'] = 'right',
  ['Vier keer geraakt'] = 'Touched four times',
  ['Punt rechts'] = 'Point right',
  ['Punt links'] = 'Point left',
}}

info = {
  modes = {tr'1 tegen het scherm', tr'2 tegen elkaar', tr'2 samen tegen 2'}, players = {1, 2, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 2,
  help = {tr'Lopen met de stick, A of omhoog = springen, B in de lucht = smash.',
    tr'Je mag de bal drie keer raken. Eerste met 11 punten wint de set, met 2 verschil.',
    tr'Elke set een ander strand: maan, wind en een hoog net. Wie wint er 2 sets?'}}
local FLOOR, NET = 268, 256
local men, ball, score, sets, clock, mode, level, wait, server, touches, side_, place, trail
local PLACES = {
  {name = tr'Strand', g = 0.13, net = 178, sky = {SKY, SKIN}, sand = TAN}, {name = tr'Winderig duin', g = 0.13, net = 178, wind = true, sky = {SILVER, ICE}, sand = GOLD},
  {name = tr'Op de maan', g = 0.075, net = 160, sky = {BLACK, INDIGO}, sand = SILVER}}
local function man(i, team, player, x, color) return {i = i, team = team, player = player, x = x, home = x, y = FLOOR, vx = 0, vy = 0, r = 20, color = color} end
local function serve(team)
  ball = {x = team == 1 and 110 or W - 110, y = 140, vx = 0, vy = 0, spin = 0, wait = true}
  touches, side_, trail = 0, team, {}
  for _, m in ipairs(men) do m.x, m.y, m.vx, m.vy = m.home, FLOOR, 0, 0 end
  wait = 45
end
function init(m, l)
  mode, level, clock, sets, score, server = m, l, 0, {0, 0}, {0, 0}, 1
  place = PLACES[1]
  if m == 3 then men = {man(1, 1, 1, 80, P1), man(2, 1, 2, 180, P2), man(3, 2, nil, 340, RED), man(4, 2, nil, 440, PURPLE)}
  else men = {man(1, 1, 1, 110, P1), man(2, 2, m == 2 and 2 or nil, W - 110, P2)} end
  serve(1)
  music(118, 'G4 . B4 D5 . B4 G4 . A4 . C5 E5 . C5 A4 .', 'G2 . D3 . G2 . D3 . A2 . E3 . D3 . D3 .')
end
local function point(team, why)
  score[team] = score[team] + 1
  message, message_t = why, 70
  sfx(0, team == 1 and 700 or 400, team == 1 and 1100 or 300, 250, 0.4)
  local a, b = score[1], score[2]
  if (a >= 11 or b >= 11) and math.abs(a - b) >= 2 then
    local w = a > b and 1 or 2
    sets[w] = sets[w] + 1
    if sets[w] == 2 then
      local won = w == 1
      finish(mode == 2 and (won and tr'Blauw wint!' or tr'Oranje wint!') or won and tr'Gewonnen!' or tr'Verloren',
        mode ~= 2 and won and level * 100 + (sets[1] - sets[2]) * 50 + math.abs(a - b) or nil, 'Sets ' .. sets[1] .. ' - ' .. sets[2])
      return
    end
    message = tr'Set voor ' .. (w == 1 and tr'links' or tr'rechts') message_t = 120
    score = {0, 0}
    place = PLACES[sets[1] + sets[2] + 1]
  end
  serve(team)
end
-- Waar komt de bal neer, op hoogte y?
local function landing(y)
  local x, by, vx, vy = ball.x, ball.y, ball.vx, ball.vy
  for t = 1, 240 do
    vy = vy + place.g x = x + vx by = by + vy
    if x < 10 then x = 10 vx = -vx elseif x > W - 10 then x = W - 10 vx = -vx end
    if by > y and vy > 0 then return x, t end
  end
  return x, 240
end
local function think(m)
  local jump, smash, go = false, false, 0
  local left, right = m.team == 1 and 20 or NET + 26, m.team == 1 and NET - 26 or W - 20
  local x, t = landing(FLOOR - 40)
  local mine = x > left - 15 and x < right + 15
  -- Met z'n tweeën pakt wie het dichtst staat hem
  if mine then for _, o in ipairs(men) do if o ~= m and o.team == m.team and math.abs(o.x - x) < math.abs(m.x - x) then mine = false end end end
  local target = m.home
  if mine then
    local err = ({26, 12, 4})[level]
    if clock % 40 == 0 or not m.err then m.err = rnd(err * 2) - err end
    target = x + (m.team == 1 and -7 or 7) + m.err
    if ball.wait then
      -- Opslaan: eronder gaan staan en springen
      target = side_ == m.team and ball.x - (m.team == 1 and 9 or -9) or m.home
      if side_ == m.team and wait == 0 and math.abs(target - m.x) < 6 and m.y == FLOOR and rnd() < 0.05 then jump = true end
    end
    local near = math.abs(ball.x - m.x) < 26
    if near and ball.y > 110 and ball.y < 185 and ball.vy > -0.5 and touches >= 1 and m.y == FLOOR and rnd() < 0.12 * level then jump = true end
    if m.y < FLOOR and near then smash = rnd() < 0.15 * level end
  end
  -- Vasthouden tot het hoogste punt, net als een speler: anders komt hij niet hoog genoeg
  if m.y < FLOOR and m.vy < 0 then jump = true end
  if math.abs(target - m.x) > 4 then go = clamp((target - m.x) / 14, -1, 1) * ({0.75, 0.92, 1})[level] end
  return go, jump, smash
end
function update()
  clock = clock + 1
  if message_t then message_t = message_t - 1 if message_t <= 0 then message_t = nil end end
  if wait > 0 then wait = wait - 1 end
  for _, m in ipairs(men) do
    local go, jump, smash
    if m.player then go = stick(m.player) jump = btn(A, m.player) or btn(UP, m.player) smash = btn(B, m.player)
    else go, jump, smash = think(m) end
    m.vx = lerp(m.vx, go * 3.3, 0.3)
    if jump and m.y == FLOOR then m.vy = place.g > 0.1 and -5.6 or -4.5 sfx(1, 220, 440, 90, 0.25) end
    m.vy = m.vy + place.g * (m.vy < 0 and jump and 1.2 or 1.9)
    m.y = m.y + m.vy
    if m.y >= FLOOR then if m.vy > 2 then burst(m.x, FLOOR, 5, place.sand, 1, 15) end m.y, m.vy = FLOOR, 0 end
    local left, right = m.team == 1 and 18 or NET + 24, m.team == 1 and NET - 24 or W - 18
    m.x = clamp(m.x + m.vx, left, right)
    m.smash = smash and m.y < FLOOR - 10
    m.cool = math.max(0, (m.cool or 0) - 1)
  end
  if mode == 3 then for i = 1, 3, 2 do local a, b = men[i], men[i + 1] local d = 34 - math.abs(a.x - b.x) if d > 0 then local s = a.x < b.x and 1 or -1 a.x, b.x = a.x - d / 2 * s, b.x + d / 2 * s end end end
  local b = ball
  if not b.wait then
    b.vy = b.vy + place.g
    if place.wind then b.vx = b.vx + math.sin(clock * 0.008) * 0.012 end
    b.x, b.y, b.spin = b.x + b.vx, b.y + b.vy, b.spin + b.vx * 0.06
  else b.y = 140 + math.sin(clock * 0.08) * 4 end
  trail[#trail + 1] = {b.x, b.y}
  if #trail > 9 then table.remove(trail, 1) end
  if b.x < 10 then b.x, b.vx = 10, math.abs(b.vx) * 0.9 elseif b.x > W - 10 then b.x, b.vx = W - 10, -math.abs(b.vx) * 0.9 end
  local now = b.x < NET and 1 or 2
  if now ~= side_ then side_, touches = now, 0 end
  for _, m in ipairs(men) do
    local dx, dy = b.x - m.x, b.y - (m.y - 24)
    local d = math.sqrt(dx * dx + dy * dy)
    if d < m.r + 10 and m.cool == 0 and wait == 0 then
      m.cool = 12
      b.wait = nil
      touches = touches + 1
      local nx, ny = dx / math.max(d, 0.1), dy / math.max(d, 0.1)
      if ny > -0.2 then ny = -0.2 end
      if m.smash then
        local dir = m.team == 1 and 1 or -1
        b.vx, b.vy = dir * (5.4 + rnd(1)), 1.2 - math.max(0, (place.net - b.y) * 0.004) + (b.y > place.net - 20 and -2.6 or 0)
        sfx(3, 900, 200, 150, 0.6) burst(b.x, b.y, 12, WHITE, 3, 18)
      else
        local up = math.sqrt(2 * place.g * math.max(60, b.y - 60 + rnd(12)))
        b.vx, b.vy = nx * 2.6 + m.vx * 0.55, math.min(-up, ny * 3)
        sfx(1, 420, 560, 70, 0.4)
      end
      b.x, b.y = m.x + nx * (m.r + 11), m.y - 24 + ny * (m.r + 11)
      if touches > 3 then point(3 - m.team, tr'Vier keer geraakt') return end
    end
  end
  -- Het net: een paal met een ronde bovenkant
  if b.y > place.net and math.abs(b.x - NET) < 13 then b.x = b.x < NET and NET - 13 or NET + 13 b.vx = -b.vx * 0.6 sfx(1, 200, 180, 40, 0.3)
  else
    local d = dist(b.x, b.y, NET, place.net)
    if d < 13 then
      local nx, ny = (b.x - NET) / math.max(d, 0.1), (b.y - place.net) / math.max(d, 0.1)
      local v = b.vx * nx + b.vy * ny
      if v < 0 then b.vx, b.vy = (b.vx - 2 * v * nx) * 0.8, (b.vy - 2 * v * ny) * 0.8 end
      b.x, b.y = NET + nx * 13.5, place.net + ny * 13.5
      if math.abs(b.vx) < 0.2 then b.vx = rnd() < 0.5 and 0.5 or -0.5 end
    end
  end
  if b.y > FLOOR - 9 then
    burst(b.x, FLOOR, 16, place.sand, 2, 30, 0.1)
    point(b.x < NET and 2 or 1, b.x < NET and tr'Punt rechts' or tr'Punt links')
  end
end
local back, back_of
function draw()
  if back_of ~= place then
    cls(BLACK)
    grad(0, 0, W, FLOOR, place.sky[1], place.sky[2])
    if place.g >= 0.1 then
      glow(430, 60, 110, YELLOW, 0.55) circf(430, 60, 20, mixc(YELLOW, WHITE, 0.4))
      grad(0, 200, W, FLOOR - 200, mixc(OCEAN, place.sky[2], 0.45), mixc(OCEAN, NAVY, 0.35))
    end
    back, back_of = grab(), place
  end
  spr(back, 0, 0)
  if place.g < 0.1 then for i = 1, 60 do pset(i * 137 % W, i * 61 % 200, WHITE) end glow(420, 70, 60, SKY, 0.4) ball(420, 70, 26, BLUE) circf(412, 64, 9, GREEN, 0.8) circf(430, 80, 6, GREEN, 0.8)
  else
    for i = 0, 26 do local y = 204 + i * i * 0.085 local w = 5 + i box(430 - w / 2 + math.sin(clock * 0.04 + i * 1.7) * (4 + i * 0.5), y, w, 1, YELLOW, 0, 0.45) end
    for i = 0, 11 do rectf((i * 53 + clock * 0.25) % (W + 40) - 20, 208 + i * 5, 12 + i, 0.5, WHITE, 0.35) end
  end
  if place.wind then local v = math.sin(clock * 0.008) for i = 1, 8 do local x = (i * 71 + clock * v * 3) % W line(x, 60 + i * 15, x + v * 22, 60 + i * 15, WHITE) end end
  grad(0, FLOOR, W, H - FLOOR, mixc(place.sand, WHITE, 0.2), mixc(place.sand, BLACK, 0.25))
  for i = 1, 60 do pset(i * 97 % W, FLOOR + 3 + i * 31 % 28, mixc(place.sand, BLACK, 0.25)) end
  rectf(NET - 3, place.net, 6, FLOOR - place.net, WHITE) circf(NET, place.net, 4, RED)
  for y = place.net + 6, FLOOR - 30, 8 do rectf(NET - 3, y, 6, 1, GREY) end
  for _, m in ipairs(men) do
    local squash = m.y < FLOOR and 1 or 0
    box(m.x - 19, FLOOR + 1, 38, 5, BLACK, 3, 0.3)
    circf(m.x, m.y - 24, 20 - squash, m.color) rectf(m.x - 19, m.y - 24, 39, 16, m.color) box(m.x - 21, m.y - 16, 43, 17, m.color, 7) box(m.x - 17, m.y - 6, 35, 6, BLACK, 3, 0.15) glow(m.x - 6, m.y - 33, 10, WHITE, 0.7)
    local d = clamp((ball.x - m.x) * 0.03, -3, 3)
    local e = m.team == 1 and 5 or -5
    for k = -1, 1, 2 do circf(m.x + e + k * 7, m.y - 28, 5, WHITE) circf(m.x + e + k * 7 + d, m.y - 28 + clamp((ball.y - m.y) * 0.02, -2, 2), 2, BLACK) end
    if m.smash then circ(m.x, m.y - 24, 25, WHITE) end
  end
  for i, t in ipairs(trail) do circf(t[1], t[2], i // 2, mixc(place.sky[2], WHITE, i / 10)) end
  local far = clamp((FLOOR - ball.y) / 250, 0, 1) box(ball.x - 11 + far * 5, FLOOR + 4, 22 - far * 10, 4, BLACK, 2, 0.3 - far * 0.15)
  _G.ball(ball.x, ball.y, 10, WHITE)
  for k = 0, 2 do local a = ball.spin + k * TAU / 3 line(ball.x, ball.y, ball.x + math.cos(a) * 9, ball.y + math.sin(a) * 9, SKY) end
  circ(ball.x, ball.y, 10, MAUVE)
  if ball.y < -8 then tri(ball.x - 5, 34, ball.x + 5, 34, ball.x, 26, WHITE) end
  parts()
  for i = 0, 1 do local c = men[i == 0 and 1 or #men].color box(169 + i * 130, 10, 46, 48, BLACK, 9, 0.3) box(168 + i * 130, 8, 46, 48, mixc(c, WHITE, 0.3), 9) box(168 + i * 130, 9, 46, 47, c, 9) end
  text(score[1], 191, 12, WHITE, 3, 1, BLACK) text(score[2], 321, 12, WHITE, 3, 1, BLACK)
  ctext('Set ' .. sets[1] + sets[2] + 1, 8, WHITE) ctext(sets[1] .. ' - ' .. sets[2], 22, WHITE)
  for i = 1, touches do circf((side_ == 1 and 30 or W - 60) + i * 10, 16, 3, YELLOW) end
  if message_t and message then ctext(message, 90, WHITE, 2, BLACK) elseif wait > 0 then ctext(place.name, 90, WHITE, 2, BLACK) end
end
