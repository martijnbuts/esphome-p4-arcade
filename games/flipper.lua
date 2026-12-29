-- titel: Flipperkast
-- titel.en: Pinball
-- tekst: Flipper door een zolder vol lampen, dozen en muizen. Doe opdrachten en word Zolderbaas.
-- tekst.en: Pinball in an attic full of lamps, boxes and mice. Finish missions and become Attic Boss.
-- icoon: ..aaaa.. .8.ll.8. ..llll.. 5.llll.5 ...ll... r......r .rr..rr. ...rr...
-- kleur: 26
-- spelers: 1 of 2 spelers
translations = {en = {
  ['1 speler'] = '1 player', ['2 om de beurt'] = '2 taking turns',
  ['Links en rechts bedienen de flippers, ook met L en R. A doet de rechter.'] = 'Left and right work the flippers, and so do L and R. A is the right one.',
  ['Hou omlaag of A vast om de bal te lanceren: hoe langer, hoe harder.'] = 'Hold down or A to launch the ball: the longer, the harder.',
  ['Omhoog of Y geeft de kast een duw. Te vaak duwen en hij slaat op tilt!'] = 'Up or Y nudges the table. Push too often and it tilts!',
  ['Aanraken: links en rechts op het scherm zijn de flippers.'] = 'Touch: the left and right of the screen are the flippers.',
  ['Speler '] = 'Player ', ['Bal '] = 'Ball ', ['Opdracht'] = 'Mission', ['Rang'] = 'Rank', ['Bonus'] = 'Bonus',
  ['Laat 15 keer een lamp flitsen'] = 'Flash the lamps 15 times',
  ['Gooi alle dozen om'] = 'Knock over all boxes',
  ['Rol door alle drie de banen bovenaan'] = 'Roll through all three lanes at the top',
  ['Vang de drie muizen rechts'] = 'Catch the three mice on the right',
  ['Schiet de bal in het luik'] = 'Shoot the ball into the hatch',
  ['Laat het windmolentje 12 keer draaien'] = 'Spin the spinner 12 times',
  ['Raak 8 keer een springveer'] = 'Hit the kickers 8 times',
  ['Stofhapper'] = 'Dust Eater', ['Muizenvanger'] = 'Mouse Catcher', ['Dozensjouwer'] = 'Box Carrier',
  ['Lampenist'] = 'Lamp Lighter', ['Luikwachter'] = 'Hatch Guard', ['Uilenvriend'] = 'Friend of Owls',
  ['Nachtwaker'] = 'Night Watch', ['Zolderbaas'] = 'Attic Boss',
  ['Opdracht klaar!'] = 'Mission done!', ['Nieuwe rang: '] = 'New rank: ', ['Bal gered!'] = 'Ball saved!',
  ['TILT!'] = 'TILT!', ['Pas op...'] = 'Careful...', ['Luik open: 3 ballen!'] = 'Hatch open: 3 balls!',
  ['Drie ballen!'] = 'Three balls!', ['Jackpot!'] = 'Jackpot!', ['Luik open: jackpot!'] = 'Hatch open: jackpot!', ['Extra bal!'] = 'Extra ball!', ['Redding aan'] = 'Rescue is on',
  ['Alle banen: bonus x'] = 'All lanes: bonus x', ['Hou A of omlaag vast'] = 'Hold A or down',
  ['Hou het scherm vast'] = 'Hold the screen',
  ['Speler 1 wint!'] = 'Player 1 wins!', ['Speler 2 wint!'] = 'Player 2 wins!', ['Gelijk!'] = 'A draw!',
}}

info = {
  modes = {tr'1 speler', tr'2 om de beurt'}, players = {1, 2}, touch = true,
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 1,
  help = {tr'Links en rechts bedienen de flippers, ook met L en R. A doet de rechter.',
    tr'Hou omlaag of A vast om de bal te lanceren: hoe langer, hoe harder.',
    tr'Omhoog of Y geeft de kast een duw. Te vaak duwen en hij slaat op tilt!',
    tr'Aanraken: links en rechts op het scherm zijn de flippers.'}}

-- De tafel is 232 breed en 300 hoog; TX is de linkerkant op het scherm
local TX, BR, SUB, FAST = 140, 4.5, 8, 9.5
local MISSIONS = {
  {kind = 'lamp', n = 15, text = tr'Laat 15 keer een lamp flitsen'},
  {kind = 'box', n = 1, text = tr'Gooi alle dozen om'},
  {kind = 'lane', n = 1, text = tr'Rol door alle drie de banen bovenaan'},
  {kind = 'mouse', n = 1, text = tr'Vang de drie muizen rechts'},
  {kind = 'hatch', n = 1, text = tr'Schiet de bal in het luik'},
  {kind = 'spin', n = 12, text = tr'Laat het windmolentje 12 keer draaien'},
  {kind = 'sling', n = 8, text = tr'Raak 8 keer een springveer'}}
local RANKS = {tr'Stofhapper', tr'Muizenvanger', tr'Dozensjouwer', tr'Lampenist', tr'Luikwachter', tr'Uilenvriend',
  tr'Nachtwaker', tr'Zolderbaas'}

local segs, flips, lamps, boxes, mice, slings, lanes
local balls, people, cur, level, two, clock, phase, wait, power, gravity
local ready, save, tilt, tilted, push, kickback, hatch, hatch_lit, spin, spin_at, notes, message, message_t, message_c, quiet
local back

-- ── De tafel ──
local function seg(x1, y1, x2, y2, r, e, more)
  local s = more or {}
  s.x1, s.y1, s.dx, s.dy, s.r, s.e = x1 + TX, y1, x2 - x1, y2 - y1, r or 2, e or 0.45
  s.len = math.max(0.001, s.dx * s.dx + s.dy * s.dy)
  local m = s.r + BR + 1
  s.left, s.right = math.min(x1, x2) + TX - m, math.max(x1, x2) + TX + m
  s.top, s.bottom = math.min(y1, y2) - m, math.max(y1, y2) + m
  segs[#segs + 1] = s
  return s
end
local function chain(r, e, ...)
  local p = {...}
  for i = 1, #p - 3, 2 do seg(p[i], p[i + 1], p[i + 2], p[i + 3], r, e) end
end
local function build()
  segs = {}
  -- Buitenkant met een ronde bovenkant
  local px, py
  for i = 0, 28 do
    local a = math.pi + i * math.pi / 28
    local x, y = 117 + 111 * math.cos(a), 125 + 111 * math.sin(a)
    if px then seg(px, py, x, y, 2, 0.3) end
    px, py = x, y
  end
  seg(6, 125, 6, 312, 2, 0.4)
  seg(228, 125, 228, 296, 2, 0.4)
  seg(208, 110, 208, 312, 2, 0.4)
  seg(208, 291, 228, 291, 1, 0.1)
  -- Alleen de bal die nog gelanceerd wordt mag hierlangs
  seg(208, 110, 227, 97, 1.5, 0.4, {gate = true})
  -- Banen naar de flippers
  chain(2, 0.3, 24, 204, 24, 240, 68, 260)
  chain(2, 0.3, 192, 204, 192, 240, 148, 260)
  -- Springveren
  slings = {}
  for i, m in ipairs({1, -1}) do
    local function x(v) return m == 1 and v or 216 - v end
    local s = {lit = 0, m = m}
    slings[i] = s
    seg(x(40), 199, x(40), 228, 2, 0.4)
    seg(x(40), 228, x(61), 239, 2, 0.4)
    seg(x(42), 197, x(62), 238, 2.5, 0.5, {sling = s})
  end
  -- Banen bovenaan
  lanes = {}
  for i = 0, 3 do seg(78 + i * 20, 42, 78 + i * 20, 54, 2.5, 0.4) end
  for i = 1, 3 do lanes[i] = {x = TX + 68 + i * 20, y = 48, on = false} end
  -- Baan met het windmolentje
  seg(29, 92, 29, 120, 2.5, 0.4)
  lamps = {}
  for i, l in ipairs({{84, 92, YELLOW}, {134, 92, CORAL}, {109, 129, SKY}}) do
    lamps[i] = {x = TX + l[1], y = l[2], color = l[3], lit = 0}
    seg(l[1], l[2], l[1], l[2], 12, 0.6, {lamp = lamps[i]})
  end
  boxes, mice = {}, {}
  for i = 1, 3 do
    boxes[i] = {x = TX + 9, y = 121 + i * 18, down = false}
    boxes[i].seg = seg(11, 114 + i * 18, 11, 128 + i * 18, 2, 0.4, {box = boxes[i]})
    mice[i] = {x = TX + 204, y = 116 + i * 18, on = false, lit = 0}
    seg(204, 110 + i * 18, 204, 122 + i * 18, 2, 0.6, {mouse = mice[i]})
  end
  -- Paaltjes naast het luik
  seg(163, 62, 163, 62, 4, 0.7)
  seg(190, 112, 190, 112, 4, 0.7)
  hatch = {x = TX + 180, y = 88, ball = nil, wait = 0}
  flips = {{x = TX + 72, y = 262, m = 1, a = 0.42, w = 0}, {x = TX + 144, y = 262, m = -1, a = 0.42, w = 0}}
end

-- ── Verloop ──
local function say(s, c, t) message, message_t, message_c = s, t or 110, c or YELLOW end
local function note(x, y, s, c) notes[#notes + 1] = {x = x, y = y, s = s, c = c or WHITE, t = 45} if #notes > 8 then table.remove(notes, 1) end end
local function points(n, x, y, c)
  local p = people[cur]
  local old = p.score
  p.score = p.score + n
  if x then note(x, y, n, c) end
  if old < p.goal and p.score >= p.goal then
    p.goal = p.goal * 4
    p.extra = p.extra + 1
    say(tr'Extra bal!', LIME)
    sfx(4, 500, 1500, 500, 0.5)
  end
end
local function new_mission(p)
  local old = p.mission
  repeat p.mission = rndi(1, #MISSIONS) until p.mission ~= old
  p.left = MISSIONS[p.mission].n
end
local function event(kind, x, y)
  local p = people[cur]
  p.bonus = p.bonus + 50
  if MISSIONS[p.mission].kind ~= kind then return end
  p.left = p.left - 1
  if p.left > 0 then return end
  points(5000 + 2500 * p.rank)
  burst(x, y, 40, YELLOW, 3, 50, 0.03)
  for i, f in ipairs({523, 659, 784, 1047, 1319}) do sfx(1, f, f, 70 + 60 * i, 0.3) end
  if p.rank < #RANKS then
    p.rank = p.rank + 1
    say(tr'Nieuwe rang: ' .. RANKS[p.rank], LIME, 170)
  else
    points(25000)
    say(tr'Opdracht klaar!', LIME)
  end
  new_mission(p)
end
local function in_lane() return {x = TX + 218, y = 284, vx = 0, vy = 0, lane = true, trail = {}, still = 0} end
local function reset_table()
  for _, b in ipairs(boxes) do b.down = false end
  for _, m in ipairs(mice) do m.on = false end
  for _, l in ipairs(lanes) do l.on = false end
  hatch.ball, hatch_lit = nil, false
end
local function start_ball()
  local p = people[cur]
  balls = {in_lane()}
  p.mult, p.bonus = 1, 0
  -- Pas laden na loslaten: wie met A begint houdt die knop nog vast
  ready = false
  phase, power, save, tilt, tilted, kickback = 'play', 0, 0, 0, false, level == 1
  spin = 0
  reset_table()
end
function init(m, l)
  build()
  two, level, cur, clock = m == 2, l, 1, 0
  gravity = ({0.052, 0.062, 0.075})[l]
  people = {}
  for i = 1, m do
    people[i] = {score = 0, balls = l == 1 and 5 or 3, rank = 1, mult = 1, bonus = 0, extra = 0, goal = 100000, turn = 1}
    new_mission(people[i])
  end
  notes, message, message_t, spin, spin_at, push, wait, quiet = {}, nil, 0, 0, 0, 0, 0, 0
  start_ball()
  music(112, 'A4 . C5 E5 . D5 C5 . A4 . B4 C5 . B4 G4 . F4 . A4 C5 . B4 A4 . E5 . D5 B4 . G#4 E4 .',
    'A2 . E3 . A2 . E3 . G2 . D3 . G2 . D3 . F2 . C3 . F2 . C3 . E2 . B2 . E2 . B2 .')
end

local function ball_gone(b)
  sfx(2, 260, 60, 400, 0.4)
  if save > 0 and not tilted then
    say(tr'Bal gered!', CYAN)
    local b = in_lane()
    b.saved = true
    balls[#balls + 1] = b
    save = 0
    return
  end
  if #balls > 0 or hatch.ball then return end
  -- Laatste bal: bonus tellen
  phase, wait = 'bonus', 110
  local p = people[cur]
  p.last = tilted and 0 or p.bonus * p.mult
end
local function next_turn()
  local p = people[cur]
  p.score = p.score + p.last
  if p.extra > 0 then
    p.extra = p.extra - 1
  else
    p.balls, p.turn = p.balls - 1, p.turn + 1
    if two then
      cur = 3 - cur
      if people[cur].balls <= 0 then cur = 3 - cur end
    end
  end
  if people[cur].balls <= 0 then
    if two then
      local a, b = people[1].score, people[2].score
      finish(a == b and tr'Gelijk!' or a > b and tr'Speler 1 wint!' or tr'Speler 2 wint!', math.max(a, b), a .. '  -  ' .. b)
    else
      finish(tr'Einde', p.score, RANKS[p.rank])
    end
    return
  end
  start_ball()
  if two then say(tr'Speler ' .. cur, cur == 1 and P1 or P2) end
end

-- ── Botsingen ──
local function touched(b, s, hard, nx, ny)
  if s.lamp then
    local l = s.lamp
    b.vx, b.vy = b.vx + nx * 3.4, b.vy + ny * 3.4
    l.lit = 14
    points(100 * people[cur].rank, l.x, l.y - 16, l.color)
    sfx(0, 500 + rndi(0, 3) * 120, 900, 60, 0.3)
    burst(b.x - nx * 4, b.y - ny * 4, 5, l.color, 1.6, 22)
    event('lamp', l.x, l.y)
  elseif s.sling then
    if hard < 0.7 then return end
    b.vx, b.vy = b.vx + nx * 3.1, b.vy + ny * 3.1
    s.sling.lit = 10
    points(20)
    sfx(0, 260, 420, 50, 0.3)
    event('sling', b.x, b.y)
  elseif s.box then
    if hard < 0.5 then return end
    s.box.down = true
    points(500, s.box.x + 22, s.box.y - 6, TAN)
    sfx(3, 500, 120, 120, 0.4)
    burst(s.box.x + 6, s.box.y, 9, TAN, 1.8, 28, 0.05)
    if boxes[1].down and boxes[2].down and boxes[3].down then
      hatch_lit = true
      boxes.wait = 90
      points(3000)
      say(#balls > 1 and tr'Luik open: jackpot!' or tr'Luik open: 3 ballen!', ORANGE)
      event('box', s.box.x, s.box.y)
    end
  elseif s.mouse then
    if hard < 0.5 then return end
    local m = s.mouse
    m.lit = 14
    points(m.on and 100 or 500, m.x - 22, m.y - 6, SILVER)
    sfx(1, 1300, 1900, 70, 0.3)
    m.on = true
    if mice[1].on and mice[2].on and mice[3].on then
      for _, o in ipairs(mice) do o.on = false o.lit = 30 end
      kickback = true
      points(3000)
      say(tr'Redding aan', CYAN)
      event('mouse', m.x, m.y)
    end
  elseif hard > 2.2 and quiet <= 0 then
    quiet = 5
    sfx(3, 900, 500, 18, math.min(0.25, hard * 0.04))
  end
end
local function collide(b, s)
  if s.gate and b.lane or s.box and s.box.down then return end
  local px, py = b.x - s.x1, b.y - s.y1
  local t = (px * s.dx + py * s.dy) / s.len
  if t < 0 then t = 0 elseif t > 1 then t = 1 end
  local nx, ny = px - t * s.dx, py - t * s.dy
  local d, reach = nx * nx + ny * ny, BR + s.r
  if d >= reach * reach then return end
  d = math.sqrt(d)
  if d < 0.001 then nx, ny, d = 0, -1, 1 else nx, ny = nx / d, ny / d end
  b.x, b.y = b.x + nx * (reach - d), b.y + ny * (reach - d)
  local v = b.vx * nx + b.vy * ny
  if v >= 0 then return end
  local e = v > -0.4 and 0 or s.e
  b.vx, b.vy = b.vx - (1 + e) * v * nx, b.vy - (1 + e) * v * ny
  touched(b, s, -v, nx, ny)
end
local FL = 29
local function collide_flipper(b, f)
  local c, s = math.cos(f.a) * f.m, math.sin(f.a)
  local px, py = b.x - f.x, b.y - f.y
  local t = clamp(px * c + py * s, 0, FL)
  local nx, ny = px - t * c, py - t * s
  local d, reach = nx * nx + ny * ny, BR + 5 - 2 * t / FL
  if d >= reach * reach then return end
  d = math.max(0.001, math.sqrt(d))
  nx, ny = nx / d, ny / d
  b.x, b.y = b.x + nx * (reach - d), b.y + ny * (reach - d)
  -- Snelheid van de flipper op het raakpunt; w is de draaiing per beeld
  local fx, fy = -s * t * f.w * f.m, math.cos(f.a) * t * f.w
  local v = (b.vx - fx) * nx + (b.vy - fy) * ny
  if v >= 0 then return end
  local e = v > -0.5 and 0 or 0.3
  b.vx, b.vy = b.vx - (1 + e) * v * nx, b.vy - (1 + e) * v * ny
end
local near = {}
local function move_ball(b, n)
  b.vy = b.vy + gravity / SUB
  b.x, b.y = b.x + b.vx / SUB, b.y + b.vy / SUB
  for i = 1, n do collide(b, near[i]) end
  if b.y > 215 and not b.lane then collide_flipper(b, flips[1]) collide_flipper(b, flips[2]) end
end
local function limit(b)
  local v = b.vx * b.vx + b.vy * b.vy
  if v > FAST * FAST then v = FAST / math.sqrt(v) b.vx, b.vy = b.vx * v, b.vy * v end
end

-- ── Bediening ──
local function control()
  if touch_mode() then
    local x, y, down, new = touch()
    local ok = down and not (x > 480 and y < 32)
    return ok and x < 256, ok and x >= 256, ok, false, new and ok
  end
  local p = cur
  return btn(LEFT, p) or btn(L, p) or btn(B, p), btn(RIGHT, p) or btn(R, p) or btn(A, p), btn(DOWN, p) or btn(A, p),
    btnp(UP, p) or btnp(Y, p), btnp(LEFT, p) or btnp(RIGHT, p) or btnp(L, p) or btnp(R, p)
end

function update()
  clock = clock + 1
  quiet = quiet - 1
  if message_t > 0 then message_t = message_t - 1 end
  for i = #notes, 1, -1 do local n = notes[i] n.y = n.y - 0.4 n.t = n.t - 1 if n.t <= 0 then table.remove(notes, i) end end
  for _, l in ipairs(lamps) do l.lit = math.max(0, l.lit - 1) end
  for _, s in ipairs(slings) do s.lit = math.max(0, s.lit - 1) end
  for _, m in ipairs(mice) do m.lit = math.max(0, m.lit - 1) end
  if boxes.wait then boxes.wait = boxes.wait - 1 if boxes.wait <= 0 then boxes.wait = nil for _, b in ipairs(boxes) do b.down = false end end end
  if phase == 'bonus' then
    wait = wait - 1
    if wait > 30 and wait % 8 == 0 and people[cur].last > 0 then sfx(1, 1200 - wait * 6, 1300 - wait * 6, 40, 0.2) end
    if wait <= 0 then next_turn() end
    return
  end
  local left, right, launch, nudge, shift = control()
  if save > 0 then save = save - 1 end
  tilt = math.max(0, tilt - 0.008)

  -- Lanceren
  local waiting
  for _, b in ipairs(balls) do if b.lane and b.y > 278 and math.abs(b.vy) < 0.3 then waiting = b end end
  if waiting then
    if not launch and power == 0 then
      ready = true
    elseif launch and ready then
      power = math.min(1, power + 1 / 55)
    elseif not launch then
      waiting.vy = -(4.6 + power * 4.6)
      power = 0
      -- Een geredde bal krijgt niet nog een keer redding
      if not waiting.saved then save = math.max(save, ({900, 600, 300})[level]) end
      sfx(3, 300, 1500, 180, 0.4)
    end
  else
    power = 0
  end

  if nudge and not waiting and not tilted then
    tilt = tilt + 1
    push = 8
    sfx(3, 160, 80, 90, 0.5)
    for _, b in ipairs(balls) do b.vx, b.vy = b.vx + rnd(1.6) - 0.8, b.vy - 0.9 end
    if tilt > 3 then
      tilted = true
      say(tr'TILT!', RED, 200)
      sfx(2, 400, 50, 900, 0.6)
    elseif tilt > 2 then
      say(tr'Pas op...', ORANGE, 60)
    end
  end
  if push > 0 then push = push - 1 end
  -- Een flipper schuift de lichtjes van de banen door
  if shift and not tilted and not waiting then
    if left then lanes[1].on, lanes[2].on, lanes[3].on = lanes[2].on, lanes[3].on, lanes[1].on
    elseif right then lanes[1].on, lanes[2].on, lanes[3].on = lanes[3].on, lanes[1].on, lanes[2].on end
  end

  -- Welke muren zijn dichtbij: alleen die elke tussenstap bekijken
  local groups = {}
  for i, b in ipairs(balls) do
    limit(b)
    local g, reach = {}, 6 + math.abs(b.vx) + math.abs(b.vy)
    for _, s in ipairs(segs) do
      if b.x > s.left - reach and b.x < s.right + reach and b.y > s.top - reach and b.y < s.bottom + reach then g[#g + 1] = s end
    end
    groups[i] = g
    b.from_y = b.y
  end
  for i, f in ipairs(flips) do
    local up = not tilted and (i == 1 and left or i == 2 and right) and not (waiting and #balls == 1)
    if up and not f.up then sfx(3, 420, 260, 35, 0.3) end
    f.up = up
  end
  for _ = 1, SUB do
    for _, f in ipairs(flips) do
      local to, speed = f.up and -0.52 or 0.42, f.up and 0.21 or 0.13
      local a = f.a < to and math.min(to, f.a + speed / SUB) or math.max(to, f.a - speed / SUB)
      f.w = (a - f.a) * SUB
      f.a = a
    end
    for i, b in ipairs(balls) do near = groups[i] move_ball(b, #near) end
    for i = 1, #balls - 1 do
      for j = i + 1, #balls do
        local a, b = balls[i], balls[j]
        local dx, dy = b.x - a.x, b.y - a.y
        local d = dx * dx + dy * dy
        if d < 4 * BR * BR and d > 0.001 then
          d = math.sqrt(d)
          dx, dy = dx / d, dy / d
          local o = BR - d / 2
          a.x, a.y, b.x, b.y = a.x - dx * o, a.y - dy * o, b.x + dx * o, b.y + dy * o
          local v = (b.vx - a.vx) * dx + (b.vy - a.vy) * dy
          if v < 0 then v = v * 0.95 a.vx, a.vy, b.vx, b.vy = a.vx + v * dx, a.vy + v * dy, b.vx - v * dx, b.vy - v * dy end
        end
      end
    end
  end

  for i = #balls, 1, -1 do
    local b = balls[i]
    local tr_ = b.trail
    tr_[#tr_ + 1] = b.x tr_[#tr_ + 1] = b.y
    if #tr_ > 12 then table.remove(tr_, 1) table.remove(tr_, 1) end
    if b.lane and b.x < TX + 200 then b.lane = false end
    for _, l in ipairs(lanes) do
      if math.abs(b.x - l.x) < 8 and (b.y - l.y) * (b.from_y - l.y) <= 0 and b.from_y ~= b.y then
        points(l.on and 100 or 1000, l.x, l.y + 8, LIME)
        sfx(4, 900, 1200, 80, 0.3)
        l.on = true
        if lanes[1].on and lanes[2].on and lanes[3].on then
          for _, o in ipairs(lanes) do o.on = false end
          local p = people[cur]
          p.mult = math.min(5, p.mult + 1)
          points(2000)
          say(tr'Alle banen: bonus x' .. p.mult, LIME)
          event('lane', l.x, l.y)
        end
      end
    end
    -- Windmolentje
    if b.x < TX + 28 and (b.y - 106) * (b.from_y - 106) <= 0 and b.from_y ~= b.y then spin = math.min(0.9, math.abs(b.vy) * 0.13) end
    -- Luik
    if not hatch.ball and hatch.wait <= 0 and not b.lane and dist(b.x, b.y, hatch.x, hatch.y) < 7 and b.vx * b.vx + b.vy * b.vy < 49 then
      hatch.ball, hatch.wait = b, 70
      table.remove(balls, i)
      points(2500, hatch.x, hatch.y - 14, ORANGE)
      sfx(4, 700, 200, 350, 0.5)
      event('hatch', hatch.x, hatch.y)
    elseif kickback and b.x < TX + 22 and b.y > 236 and b.vy > 0 then
      b.vx, b.vy = 0, -8.2
      kickback = false
      sfx(0, 200, 900, 250, 0.4)
      burst(b.x, b.y, 16, CYAN, 2, 35)
      say(tr'Bal gered!', CYAN)
    elseif b.y > 308 then
      table.remove(balls, i)
      ball_gone(b)
    else
      -- Ligt een bal ergens stil, dan geeft de kast zelf een zetje
      if math.abs(b.vx) + math.abs(b.vy) < 0.12 and not b.lane and not (flips[1].up or flips[2].up) then b.still = b.still + 1 else b.still = 0 end
      if b.still > 150 then b.vx, b.vy, b.still = rnd(3) - 1.5, -2.5, 0 end
    end
  end
  if hatch.wait > 0 then
    hatch.wait = hatch.wait - 1
    if hatch.ball and hatch.wait <= 25 then
      local b = hatch.ball
      hatch.ball, hatch.wait = nil, 40
      b.x, b.y, b.vx, b.vy, b.trail, b.still = hatch.x - 4, hatch.y + 8, -1.6 - rnd(1.2), 2.2, {}, 0
      balls[#balls + 1] = b
      burst(hatch.x, hatch.y, 14, ORANGE, 2, 30)
      sfx(0, 300, 800, 120, 0.3)
      if hatch_lit and #balls > 1 then
        hatch_lit = false
        points(15000, hatch.x, hatch.y - 24, YELLOW)
        say(tr'Jackpot!', YELLOW)
        for i, f in ipairs({659, 784, 988, 1319}) do sfx(1, f, f, 60 + 50 * i, 0.3) end
      elseif hatch_lit then
        hatch_lit = false
        for k = 1, 2 do balls[#balls + 1] = {x = hatch.x - 6 - k * 10, y = hatch.y + 6, vx = -1 - k, vy = 1.5, trail = {}, still = 0} end
        save = math.max(save, 480)
        say(tr'Drie ballen!', ORANGE, 150)
      end
    end
  end
  if spin > 0.02 then
    local old = spin_at
    spin_at = spin_at + spin
    spin = spin * 0.978
    if math.floor(old / 3.1416) ~= math.floor(spin_at / 3.1416) then points(50) sfx(1, 700, 760, 20, 0.2) event('spin', TX + 17, 106) end
  end
end

-- ── Tekenen ──
local function wall(x1, y1, x2, y2, w, c)
  if x1 ~= x2 or y1 ~= y2 then line(x1, y1, x2, y2, c, w) end
  circf(x1, y1, w / 2, c) circf(x2, y2, w / 2, c)
end
local function make_back()
  local wood, deep = mixc(BROWN, NAVY, 0.55), mixc(NAVY, BLACK, 0.45)
  cls(deep)
  -- Zijpanelen van hout
  for _, x in ipairs({0, 372}) do
    grad(x, 0, 140, H, mixc(BROWN, PLUM, 0.4), mixc(BROWN, BLACK, 0.65))
    for i = 0, 6 do rectf(x + i * 20, 0, 1, H, BLACK, 0.35) rectf(x + i * 20 + 1, 0, 0.5, H, TAN, 0.12) end
  end
  glow(70, 40, 120, ORANGE, 0.16) glow(442, 40, 120, ORANGE, 0.16)
  -- Speelveld: planken in het maanlicht
  rectf(TX, 0, 232, H, BLACK)
  grad(TX + 4, 0, 226, H, mixc(INDIGO, BLACK, 0.35), mixc(PLUM, BLACK, 0.45))
  for i = 0, 11 do
    rectf(TX + 4 + i * 19, 0, 0.5, H, BLACK, 0.5)
    for k = 0, 2 do rectf(TX + 5 + i * 19, (i * 71 + k * 113) % 300, 18, 0.5, BLACK, 0.4) end
  end
  -- Rond raam met de maan
  local mx, my = TX + 108, 186
  glow(mx, my, 95, SKY, 0.4)
  circf(mx, my, 31, mixc(BROWN, BLACK, 0.3)) circf(mx, my, 28, mixc(NAVY, OCEAN, 0.5))
  for i = 1, 14 do circf(mx - 24 + i * 37 % 48, my - 18 + i * 23 % 38, i % 3 == 0 and 0.8 or 0.4, WHITE, 0.7) end
  circf(mx + 5, my - 3, 13, ICE) circf(mx + 1, my - 7, 2.5, SILVER, 0.6) circf(mx + 9, my + 1, 3.5, SILVER, 0.5) circf(mx + 2, my + 4, 1.8, SILVER, 0.5)
  rectf(mx - 28, my - 1, 56, 2, mixc(BROWN, BLACK, 0.3)) rectf(mx - 1, my - 28, 2, 56, mixc(BROWN, BLACK, 0.3))
  -- Balken en spinnenweb
  local web = mixc(SILVER, INDIGO, 0.45)
  for i = 0, 4 do line(TX + 40, 52, TX + 40 + 26 * math.cos(0.5 + i * 0.5), 52 + 26 * math.sin(0.5 + i * 0.5), web, 1, 0.4) end
  for r = 8, 24, 8 do for i = 0, 3 do
    local a, b = 0.5 + i * 0.5, 1 + i * 0.5
    line(TX + 40 + r * math.cos(a), 52 + r * math.sin(a), TX + 40 + r * math.cos(b), 52 + r * math.sin(b), web, 1, 0.4)
  end end
  -- Buitenkant boven de boog
  for y = 0, 125 do
    local w = 111 * 111 - (125 - y) * (125 - y)
    local half = w > 0 and math.sqrt(w) or 0
    rectf(TX, y, 117 - half, 1, wood) rectf(TX + 117 + half, y, 115 - half, 1, wood)
  end
  rectf(TX, 125, 5, 175, wood) rectf(TX + 229, 125, 3, 175, wood)
  rectf(TX + 210, 292, 17, 8, wood)
  -- Vaste lichtjes, uit
  for i = 1, 3 do circf(TX + 68 + i * 20, 66, 3.5, mixc(LIME, BLACK, 0.7)) end
  circf(TX + 15, 222, 4, mixc(CYAN, BLACK, 0.7))
  -- Muren met schaduw en een lichte rand
  for pass = 1, 3 do
    for _, s in ipairs(segs) do
      if not (s.lamp or s.box or s.mouse or s.sling or s.gate) then
        local x, y = s.x1, s.y1
        if pass == 1 then wall(x + 2, y + 3, x + s.dx + 2, y + s.dy + 3, s.r * 2 + 1, BLACK)
        elseif pass == 2 then wall(x, y, x + s.dx, y + s.dy, s.r * 2 + 1, mixc(TAN, BROWN, 0.35))
        else line(x - 0.5, y - 0.5, x + s.dx - 0.5, y + s.dy - 0.5, SKIN, 1, 0.75) end
      end
    end
  end
  for _, s in ipairs(slings) do
    local function x(v) return TX + (s.m == 1 and v or 216 - v) end
    tri(x(42), 201, x(42), 227, x(60), 237, mixc(RUST, BLACK, 0.2))
  end
  -- Luik
  circf(hatch.x + 1, hatch.y + 2, 11, BLACK, 0.5) circf(hatch.x, hatch.y, 10, mixc(TAN, BROWN, 0.4)) circf(hatch.x, hatch.y, 7.5, BLACK)
  back = grab()
end
local function flipper(f)
  local c, s = math.cos(f.a) * f.m, math.sin(f.a)
  local function shape(ox, oy, grow, col)
    local x1, y1, x2, y2 = f.x + ox, f.y + oy, f.x + c * FL + ox, f.y + s * FL + oy
    local a, b = 5 + grow, 3 + grow
    circf(x1, y1, a, col) circf(x2, y2, b, col)
    tri(x1 - s * a, y1 + c * a, x1 + s * a, y1 - c * a, x2 - s * b, y2 + c * b, col)
    tri(x1 + s * a, y1 - c * a, x2 - s * b, y2 + c * b, x2 + s * b, y2 - c * b, col)
  end
  shape(2, 3, 0, BLACK)
  shape(0, 0, 0, tilted and GREY or CORAL)
  shape(0, 0, -1.6, tilted and SILVER or WHITE)
  circf(f.x, f.y, 2, tilted and GREY or RED)
end
local function lamp(l)
  local on = l.lit > 0
  if on then glow(l.x, l.y, 34, l.color, 0.6) end
  circf(l.x + 2, l.y + 3, 12, BLACK, 0.45)
  circf(l.x, l.y, 12, mixc(l.color, BLACK, 0.5)) circf(l.x, l.y, 10.5, WHITE)
  ball(l.x, l.y, 8.5, on and mixc(l.color, WHITE, 0.5) or l.color)
  -- Gloeidraad
  line(l.x - 3, l.y + 2, l.x - 1.5, l.y - 2, BROWN, 1) line(l.x - 1.5, l.y - 2, l.x, l.y + 1, BROWN, 1)
  line(l.x, l.y + 1, l.x + 1.5, l.y - 2, BROWN, 1) line(l.x + 1.5, l.y - 2, l.x + 3, l.y + 2, BROWN, 1)
end
local function number(n)
  local dot = lang() == 'nl' and '.' or ','
  return (tostring(n):reverse():gsub('(%d%d%d)', '%1' .. dot):reverse():gsub('^[.,]', ''))
end
-- Een uil die de bal in de gaten houdt
local function owl(x, y)
  local b = balls[1]
  local dx, dy = 0, 0
  if b then local d = math.max(1, dist(x, y, b.x, b.y)) dx, dy = (b.x - x) / d * 2.6, (b.y - y) / d * 2.6 end
  local dark = mixc(BROWN, BLACK, 0.25)
  rectf(x - 34, y + 25, 68, 4, mixc(TAN, BROWN, 0.5))
  tri(x - 19, y - 24, x - 4, y - 15, x - 19, y - 6, dark) tri(x + 19, y - 24, x + 4, y - 15, x + 19, y - 6, dark)
  box(x - 20, y - 18, 40, 44, dark, 17)
  box(x - 12, y + 1, 24, 23, TAN, 11)
  for k = 0, 2 do for q = 0, 2 - k % 2 do circf(x - 6 + q * 6 + k % 2 * 3, y + 7 + k * 5, 1.4, BROWN, 0.6) end end
  local shut = clock % 240 < 7
  for m = -1, 1, 2 do
    circf(x + m * 8.5, y - 6, 9, mixc(TAN, BROWN, 0.3))
    if shut then rectf(x + m * 8.5 - 6, y - 6.5, 12, 1.5, BLACK)
    else circf(x + m * 8.5, y - 6, 7, YELLOW) circf(x + m * 8.5 + dx, y - 6 + dy, 3.4, BLACK) circf(x + m * 8.5 + dx - 1, y - 7.2 + dy, 1, WHITE) end
    for k = -1, 1 do circf(x + m * 8 + k * 2.6, y + 26, 1.7, ORANGE) end
  end
  tri(x - 3, y - 2, x + 3, y - 2, x, y + 5, ORANGE)
end
local function panels()
  local p = people[cur]
  text(lang() == 'nl' and 'Flipperkast' or 'Pinball', 70, 8, YELLOW, 1, 1, BLACK)
  for i, q in ipairs(people) do
    local y = 26 + (i - 1) * 58
    local on = i == cur
    box(8, y, 124, 52, BLACK, 6, on and 0.65 or 0.4)
    if on then box(8, y, 3, 52, i == 1 and P1 or P2, 1) end
    if two then text(tr'Speler ' .. i, 18, y + 4, i == 1 and P1 or P2) end
    text(number(q.score), 126, y + 19, on and WHITE or GREY, 2, 2)
  end
  local y = two and 146 or 88
  box(8, y, 124, 46, BLACK, 6, 0.5)
  text(tr'Bal ' .. p.turn, 18, y + 5, SILVER)
  for i = 1, math.min(6, p.balls + p.extra) do ball(20 + (i - 1) * 13, y + 32, 4.5, i > p.balls and LIME or ICE) end
  text('x' .. p.mult, 126, y + 5, p.mult > 1 and LIME or GREY, 1, 2)
  if message_t > 0 then
    box(8, 236, 124, 54, BLACK, 6, 0.7)
    local lines = wrap(message, 112)
    for i, l in ipairs(lines) do text(l, 70, 263 - #lines * 7 + (i - 1) * 14, message_c, 1, 1) end
  elseif phase == 'play' and balls[1] and balls[1].lane and #balls == 1 then
    box(8, 236, 124, 54, BLACK, 6, 0.5)
    for i, l in ipairs(wrap(touch_mode() and tr'Hou het scherm vast' or tr'Hou A of omlaag vast', 112)) do text(l, 70, 240 + i * 14, SILVER, 1, 1) end
  else
    owl(70, 258)
  end
  -- Rangen
  box(380, 34, 124, 146, BLACK, 6, 0.5)
  text(tr'Rang', 390, 38, SILVER)
  for i, r in ipairs(RANKS) do
    local ry = 52 + (#RANKS - i) * 15
    circf(393, ry + 7, 3, i <= p.rank and LIME or GREY)
    text(r, 402, ry, i == p.rank and WHITE or i < p.rank and LIME or GREY)
  end
  local m = MISSIONS[p.mission]
  box(380, 188, 124, 102, BLACK, 6, 0.65)
  text(tr'Opdracht', 390, 193, ORANGE)
  for i, l in ipairs(wrap(m.text, 108)) do text(l, 390, 195 + i * 14, WHITE) end
  if m.n > 1 then
    box(390, 276, 104, 6, SLATE, 3)
    if p.left < m.n then box(390, 276, math.max(6, 104 * (m.n - p.left) / m.n), 6, ORANGE, 3) end
  end
end

function draw()
  if not back then make_back() end
  spr(back, 0, 0)
  if push > 0 then cam(push % 4 < 2 and 1.5 or -1.5, push % 3 - 1) end
  local p = people[cur]
  local kind, blink = MISSIONS[p.mission].kind, clock % 30 < 15
  -- Lichtjes
  for _, l in ipairs(lanes) do
    if l.on or kind == 'lane' and blink then circf(l.x, 66, 3.5, l.on and LIME or MOSS) if l.on then glow(l.x, 66, 11, LIME, 0.5) end end
  end
  if kickback then circf(TX + 15, 222, 4, CYAN) glow(TX + 15, 222, 13, CYAN, 0.5) end
  if hatch_lit or kind == 'hatch' then
    if blink then circ(hatch.x, hatch.y, 11, ORANGE) glow(hatch.x, hatch.y, 24, ORANGE, 0.5) end
  end
  if hatch.ball then ball(hatch.x, hatch.y, 3.5, SILVER) end
  -- Dozen
  for _, b in ipairs(boxes) do
    if b.down then
      rectf(b.x - 1, b.y - 7, 2, 14, mixc(BROWN, BLACK, 0.3))
    else
      box(b.x - 2, b.y - 6, 9, 15, BLACK, 1, 0.4)
      box(b.x - 3, b.y - 7.5, 8, 15, kind == 'box' and blink and SKIN or TAN, 1)
      rectf(b.x - 3, b.y - 1, 8, 2, RUST) rectf(b.x + 4, b.y - 7, 1, 14, BROWN)
    end
  end
  -- Muizen
  for _, m in ipairs(mice) do
    local c = m.lit > 0 and WHITE or m.on and LIME or kind == 'mouse' and blink and WHITE or SILVER
    if m.lit > 0 or m.on then glow(m.x - 2, m.y, 13, m.on and LIME or WHITE, 0.4) end
    circf(m.x - 1, m.y - 4, 2.6, mixc(c, BLACK, 0.3)) circf(m.x - 1, m.y + 4, 2.6, mixc(c, BLACK, 0.3))
    box(m.x - 5, m.y - 4.5, 8, 9, c, 4)
    circf(m.x - 3.5, m.y - 1.8, 0.8, BLACK) circf(m.x - 3.5, m.y + 1.8, 0.8, BLACK) circf(m.x - 5.5, m.y, 1, PINK)
  end
  -- Springveren
  for _, s in ipairs(slings) do
    local x1, x2 = TX + (s.m == 1 and 42 or 174), TX + (s.m == 1 and 62 or 154)
    local o = s.lit > 5 and 3 * s.m or 0
    if s.lit > 0 then glow((x1 + x2) / 2, 218, 24, ORANGE, 0.5) end
    local xm, ym = (x1 + x2) / 2 + o, 217.5 - math.abs(o) / 2
    line(x1, 197, xm, ym, s.lit > 0 and YELLOW or ORANGE, 4) line(xm, ym, x2, 238, s.lit > 0 and YELLOW or ORANGE, 4)
    circf(x1, 197, 3.5, SILVER) circf(x2, 238, 3.5, SILVER)
  end
  for _, l in ipairs(lamps) do lamp(l) end
  -- Windmolentje
  local h = 6 * math.abs(math.cos(spin_at))
  line(TX + 8, 106, TX + 27, 106, SILVER, 1)
  box(TX + 11, 106 - h, 13, math.max(1.5, h * 2), kind == 'spin' and blink and YELLOW or RED, 1)
  if h > 2 then rectf(TX + 16, 106 - h + 1, 3, h * 2 - 2, WHITE) end
  line(TX + 208, 110, TX + 227, 97, SILVER, 2)
  -- Lanceerveer
  local px = TX + 218
  local py = 290 + power * 7
  rectf(px - 1.5, py, 3, 12, SILVER) rectf(px - 5, py, 10, 2.5, CORAL)
  if power > 0 then
    rectf(TX + 224, 288 - 60 * power, 3, 60 * power, power > 0.8 and RED or power > 0.45 and ORANGE or LIME)
  end
  for _, b in ipairs(balls) do
    local n = #b.trail
    for i = 1, n - 1, 2 do circf(b.trail[i], b.trail[i + 1], BR * (0.35 + 0.5 * i / n), SKY, 0.05 + 0.18 * i / n) end
    circf(b.x + 2, b.y + 3, BR, BLACK, 0.45)
    ball(b.x, b.y, BR, SILVER)
    circf(b.x - 1.4, b.y - 1.6, 1.1, WHITE, 0.9)
  end
  flipper(flips[1]) flipper(flips[2])
  if save > 0 and (save > 120 or clock % 16 < 8) then glow(TX + 108, 286, 16, CYAN, 0.5) circf(TX + 108, 286, 4, CYAN) circf(TX + 107, 285, 1.3, WHITE) end
  parts()
  for _, n in ipairs(notes) do text(n.s, n.x, n.y - 6, n.c, 1, 1, BLACK) end
  cam()
  panels()
  if phase == 'bonus' then
    box(TX + 38, 130, 140, 54, BLACK, 8, 0.8)
    text(tilted and tr'TILT!' or tr'Bonus', TX + 108, 136, tilted and RED or SILVER, 1, 1)
    text(number(p.last), TX + 108, 154, YELLOW, 2, 1)
  end
end
