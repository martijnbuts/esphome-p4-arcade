-- titel: Zolderbal
-- titel.en: Attic Football
-- tekst: Voetbal van bovenaf, vier tegen vier, met passes, slidings en keepers.
-- tekst.en: Football from above, four against four, with passes, tackles and keepers.
-- icoon: ..llll.. .ll11ll. ll1111ll l1l11l1l 11llll11 l1llll1l .llllll. ..llll..
-- kleur: 10
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Lopen met de stick. A vasthouden en loslaten = schot, langer is harder.'] = 'Run with the stick. Hold and release A = shot, longer is harder.',
  ['B = pass naar een medespeler. Zonder bal: A = sliding, B = andere speler.'] = 'B = pass to a team mate. Without the ball: A = tackle, B = other player.',
  ['Twee helften van anderhalve minuut. Gelijk? Dan geldt: wie scoort wint.'] = 'Two halves of a minute and a half. A draw? Then the next goal wins.',
  ['Rust: wisselen van kant'] = 'Half time: change sides',
  ['Wie scoort wint!'] = 'Next goal wins!',
  ['Jullie'] = 'You two',
  ['Jij'] = 'You',
  ['Verlenging'] = 'Extra time',
  ['Helft '] = 'Half ',
}}

info = {
  modes = {tr'1 tegen het scherm', tr'2 samen', tr'2 tegen elkaar'}, players = {1, 2, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 1,
  help = {tr'Lopen met de stick. A vasthouden en loslaten = schot, langer is harder.',
    tr'B = pass naar een medespeler. Zonder bal: A = sliding, B = andere speler.',
    tr'Twee helften van anderhalve minuut. Gelijk? Dan geldt: wie scoort wint.'}}
local L, T, R, B_ = 22, 34, 490, 288
local GT, GB = 128, 194
local men, ball, score, clock, half, left, mode, level, wait, ctrl, message, message_t, golden, back
local function man(team, slot, hx, hy, keeper)
  return {team = team, slot = slot, hx = hx, hy = hy, x = hx, y = hy, vx = 0, vy = 0, dir = team == 1 and 0 or PI, keeper = keeper, slide = 0, down = 0, run = 0, cool = 0}
end
local function dirof(team) return (team == 1) == (half == 1) and 1 or -1 end
local function kickoff(team)
  for _, m in ipairs(men) do
    local s = dirof(m.team)
    m.x, m.y, m.vx, m.vy, m.slide, m.down, m.power = s == 1 and m.hx or W - m.hx, m.hy, 0, 0, 0, 0, nil
    m.dir = s == 1 and 0 or PI
  end
  ball = {x = 256, y = 161, vx = 0, vy = 0, z = 0, vz = 0}
  for _, m in ipairs(men) do if m.team == team and m.slot == 4 then m.x, m.y = 256 - dirof(team) * 12, 161 end end
  wait = 60
end
function init(m, l)
  goal_wait = nil
  mode, level, clock, half, left, score, golden, message_t = m, l, 0, 1, 5400, {0, 0}, nil, 0
  men = {}
  for t = 1, 2 do
    men[#men + 1] = man(t, 1, 34, 161, true) men[#men + 1] = man(t, 2, 130, 100) men[#men + 1] = man(t, 3, 130, 222) men[#men + 1] = man(t, 4, 215, 161)
  end
  ctrl = {men[4]}
  if m == 2 then ctrl[2] = men[2] elseif m == 3 then ctrl[2] = men[8] end
  kickoff(1)
  music()
  sfx(1, 1800, 1800, 300, 0.4)
end
local function kick(m, a, v, up)
  ball.owner = nil
  ball.x, ball.y = m.x + math.cos(m.dir) * 9, m.y + math.sin(m.dir) * 9
  ball.vx, ball.vy, ball.vz = math.cos(a) * v, math.sin(a) * v, up or 0
  ball.last, m.cool = m, 18
  sfx(3, 500, 150, 60, 0.3 + v * 0.05)
end
local function say(s, t) message, message_t = s, t or 90 end
local function best_pass(m, a)
  local best_, bv
  for _, o in ipairs(men) do
    if o.team == m.team and o ~= m and o.down == 0 then
      local d = dist(o.x, o.y, m.x, m.y)
      local off = math.abs(turn(a, math.atan(o.y - m.y, o.x - m.x)))
      local v = off * 90 + math.abs(d - 100) * 0.25
      for _, e in ipairs(men) do
        if e.team ~= m.team then
          local t = clamp(((e.x - m.x) * (o.x - m.x) + (e.y - m.y) * (o.y - m.y)) / (d * d + 1), 0, 1)
          if dist(e.x, e.y, m.x + (o.x - m.x) * t, m.y + (o.y - m.y) * t) < 16 then v = v + 60 end
        end
      end
      if o.keeper then v = v + 60 end
      if not bv or v < bv then best_, bv = o, v end
    end
  end
  return best_
end
local function pass(m, a)
  local o = best_pass(m, a)
  if not o then return end
  local d = dist(o.x, o.y, m.x, m.y)
  local tx, ty = o.x + o.vx * d / 5, o.y + o.vy * d / 5
  kick(m, math.atan(ty - m.y, tx - m.x), clamp(1.6 + d * 0.022, 2.4, 6.5))
  o.expect = 60
  for i, c in ipairs(ctrl) do if c == m and not o.keeper and not (ctrl[3 - i] == o) then ctrl[i] = o end end
end
local function switch(i)
  local me, best_, bd = ctrl[i], nil, 1e9
  for _, m in ipairs(men) do
    if m.team == me.team and not m.keeper and m ~= ctrl[3 - i] and m ~= me then
      local d = dist(m.x, m.y, ball.x + ball.vx * 10, ball.y + ball.vy * 10)
      if d < bd then best_, bd = m, d end
    end
  end
  if best_ then ctrl[i] = best_ end
end
local function move(m, x, y, v)
  local d = math.sqrt(x * x + y * y)
  if d > 1 then x, y = x / d, y / d end
  if d > 0.15 then m.dir = m.dir + turn(m.dir, math.atan(y, x)) * 0.35 m.run = m.run + v * d end
  m.vx, m.vy = lerp(m.vx, x * v, 0.2), lerp(m.vy, y * v, 0.2)
end
local function run_to(m, x, y, v) local dx, dy = x - m.x, y - m.y local d = math.sqrt(dx * dx + dy * dy) if d < 3 then move(m, 0, 0, v) else move(m, dx / math.max(d, 12), dy / math.max(d, 12), v) end end
local function think(m)
  local s = dirof(m.team)
  local v = (m.team == 2 and mode < 3) and ({1.25, 1.5, 1.72})[level] or 1.5
  local owner = ball.owner
  if m.keeper then
    local gx = s == 1 and L + 9 or R - 9
    if owner == m then
      m.hold = (m.hold or 40) - 1
      move(m, s, 0, 0.6)
      if m.hold <= 0 then m.hold = nil pass(m, s == 1 and 0 or PI) end
      return
    end
    local near = dist(ball.x, ball.y, m.x, m.y)
    local ty = clamp(ball.y + ball.vy * 8, GT + 6, GB - 6)
    if near < 45 and not owner then run_to(m, ball.x, ball.y, 2) else run_to(m, gx + s * clamp(40 - math.abs(ball.x - gx) * 0.1, 0, 30), lerp(161, ty, 0.8), 1.7) end
    return
  end
  if owner == m then
    local gx = s == 1 and R or L
    local d = dist(m.x, m.y, gx, 161)
    local ax, ay = s, clamp((161 - m.y) / 90, -0.6, 0.6)
    local press = 1e9
    for _, e in ipairs(men) do if e.team ~= m.team and e.down == 0 then
      local ed = dist(e.x, e.y, m.x, m.y)
      if ed < press then press = ed end
      if ed < 40 and (e.x - m.x) * s > -5 then ay = ay + (m.y >= e.y and 0.9 or -0.9) end
    end end
    move(m, ax, ay, v * 0.92)
    if d < 135 + level * 12 and rnd() < 0.05 then
      local ty = rnd() < 0.5 and GT + 8 or GB - 8
      kick(m, math.atan(ty + rnd(34 - level * 9) - 17 + level * 4 - m.y, gx - m.x), 5 + level * 0.5 + rnd(1), rnd(1.4))
    elseif press < 24 and rnd() < 0.04 + level * 0.02 then pass(m, m.dir) end
    return
  end
  -- Eén gaat naar de bal, de rest houdt zijn plek
  local first, fd = nil, 1e9
  for _, o in ipairs(men) do
    if o.team == m.team and not o.keeper and o.down == 0 then
      local d = dist(o.x, o.y, ball.x + ball.vx * 12, ball.y + ball.vy * 12) - ((o.expect or 0) > 0 and 50 or 0)
      if d < fd then first, fd = o, d end
    end
  end
  local mine = owner and owner.team == m.team
  if first == m and not mine then
    run_to(m, ball.x + ball.vx * 10, ball.y + ball.vy * 10, v)
    if owner and dist(m.x, m.y, ball.x, ball.y) < 24 and rnd() < 0.008 * level and m.slide == 0 then m.slide = 20 end
  else
    local bx = (ball.x - 256) * s
    local hx = m.slot == 4 and 70 or -50
    local tx = 256 + s * clamp(bx * 0.75 + hx + (mine and 45 or -25), -200, 195)
    local ty = 161 + (m.slot == 2 and -66 or m.slot == 3 and 66 or math.sin(clock * 0.02 + m.team) * 40) + (ball.y - 161) * 0.35
    run_to(m, tx, clamp(ty, T + 10, B_ - 10), v * 0.95)
  end
end
local function steer(m, i)
  local x, y = stick(i)
  local v = ball.owner == m and 1.6 or 1.78
  move(m, x, y, m.power and v * 0.75 or v)
  if ball.owner == m then
    if btnp(A, i) then m.power = 0 end
    if m.power then
      m.power = math.min(45, m.power + 1)
      if not btn(A, i) or m.power >= 45 then
        local a = m.dir
        -- Een beetje hulp richting het doel
        local gx = dirof(m.team) == 1 and R or L
        local to = math.atan(clamp(m.y + math.tan(a) * 0 + (161 - m.y), GT + 8, GB - 8) - m.y, gx - m.x)
        if math.abs(turn(a, to)) < 0.7 then a = a + turn(a, to) * 0.45 + y * 0.12 end
        kick(m, a, 3.6 + m.power * 0.085, m.power * 0.045)
        m.power = nil
      end
    elseif btnp(B, i) then pass(m, m.dir) end
  else
    m.power = nil
    if btnp(A, i) and m.slide == 0 then m.slide = 20 sfx(3, 200, 100, 120, 0.25) end
    if btnp(B, i) then switch(i) end
  end
end
local function goal(side)
  local team = dirof(1) == side and 1 or 2
  score[team] = score[team] + 1
  say('GOAL!', 130)
  sfx(0, 500, 1000, 500, 0.4) sfx(3, 3000, 2000, 1200, 0.3)
  for i = 1, 4 do burst(ball.x, 161 + rnd(60) - 30, 20, pick({YELLOW, WHITE, team == 1 and P1 or P2}), 4, 60, 0.05) end
  if golden then finish(mode == 2 and (team == 1 and tr'Gewonnen!' or tr'Verloren') or (team == 1 and tr'Blauw wint!' or tr'Oranje wint!'), nil, score[1] .. ' - ' .. score[2]) return end
  goal_wait = 110
  next_ = 3 - team
end
function update()
  clock = clock + 1
  message_t = math.max(0, message_t - 1)
  if goal_wait then
    goal_wait = goal_wait - 1
    ball.x, ball.y, ball.vx, ball.vy = ball.x + ball.vx, ball.y + ball.vy, ball.vx * 0.8, ball.vy * 0.8
    if goal_wait <= 0 then goal_wait = nil kickoff(next_) end
    return
  end
  if wait > 0 then wait = wait - 1 if wait == 0 then sfx(1, 1800, 1800, 200, 0.4) end return end
  if not golden then left = left - 1 end
  if left <= 0 and not golden then
    sfx(1, 1800, 1700, 500, 0.4)
    if half == 1 then half, left = 2, 5400 say(tr'Rust: wisselen van kant', 140) kickoff(2) return end
    if score[1] == score[2] then golden = true say(tr'Wie scoort wint!', 140) kickoff(1) return end
    local w = score[1] > score[2]
    finish(mode < 3 and (w and tr'Gewonnen!' or tr'Verloren') or (w and tr'Blauw wint!' or tr'Oranje wint!'),
      mode < 3 and w and (score[1] - score[2]) * 100 * level + score[1] * 10 or nil, score[1] .. ' - ' .. score[2])
    return
  end
  for _, m in ipairs(men) do
    m.cool = math.max(0, m.cool - 1)
    if m.expect then m.expect = m.expect - 1 if m.expect <= 0 then m.expect = nil end end
    if m.down > 0 then m.down = m.down - 1 m.vx, m.vy = m.vx * 0.85, m.vy * 0.85
    elseif m.slide > 0 then
      m.slide = m.slide - 1
      m.vx, m.vy = math.cos(m.dir) * 3, math.sin(m.dir) * 3
      if m.slide == 0 then m.down = 16 end
      if ball.owner and ball.owner.team ~= m.team and dist(m.x, m.y, ball.owner.x, ball.owner.y) < 15 and not ball.owner.keeper then
        local o = ball.owner
        o.down, o.power, ball.owner, o.cool = 34, nil, nil, 34
        ball.vx, ball.vy = math.cos(m.dir) * 2.6, math.sin(m.dir) * 2.6
        sfx(3, 300, 100, 120, 0.4)
      end
    else
      local who
      for i, c in ipairs(ctrl) do if c == m then who = i end end
      if who then steer(m, who) else think(m) end
    end
    m.x, m.y = clamp(m.x + m.vx, L - 8, R + 8), clamp(m.y + m.vy, T - 4, B_ + 4)
  end
  for i = 1, #men do for j = i + 1, #men do
    local a, b = men[i], men[j]
    local d = dist(a.x, a.y, b.x, b.y)
    if d < 11 and d > 0.1 and a.slide == 0 and b.slide == 0 then local p = (11 - d) / 2 local nx, ny = (b.x - a.x) / d, (b.y - a.y) / d a.x, a.y, b.x, b.y = a.x - nx * p, a.y - ny * p, b.x + nx * p, b.y + ny * p end
  end end
  local b = ball
  if b.owner then
    local o = b.owner
    b.x, b.y = lerp(b.x, o.x + math.cos(o.dir) * 9, 0.6), lerp(b.y, o.y + math.sin(o.dir) * 9 + 3, 0.6)
    b.vx, b.vy, b.z, b.vz = o.vx, o.vy, 0, 0
    for _, m in ipairs(men) do
      if m.team ~= o.team and m.cool == 0 and m.down == 0 and not o.keeper and dist(m.x, m.y, b.x, b.y) < 9 and rnd() < 0.09 then
        b.owner = m o.cool, o.power = 28, nil sfx(3, 400, 200, 50, 0.25)
        for i, c in ipairs(ctrl) do if c.team == m.team and not m.keeper and ctrl[3 - i] ~= m then ctrl[i] = m break end end
        break
      end
    end
  else
    b.x, b.y, b.z, b.vz = b.x + b.vx, b.y + b.vy, b.z + b.vz, b.vz - 0.09
    if b.z <= 0 then b.z = 0 b.vz = b.vz < -0.5 and -b.vz * 0.5 or 0 end
    local f = b.z > 0 and 0.994 or 0.979
    b.vx, b.vy = b.vx * f, b.vy * f
    local near, nd = nil, 11
    for _, m in ipairs(men) do
      local reach = m.keeper and 13 or 10
      local d = dist(m.x, m.y, b.x, b.y)
      if m.cool == 0 and m.down == 0 and d < reach and d < nd + (m.keeper and 2 or 0) and b.z < (m.keeper and 16 or 9) then near, nd = m, d end
    end
    if near then
      local v = dist(0, 0, b.vx, b.vy)
      if near.keeper and v > 4.4 and rnd() < 0.28 + v * 0.03 then
        b.vx, b.vy, near.cool = -b.vx * 0.4, b.vy * 0.6 + rnd(3) - 1.5, 14 sfx(3, 700, 300, 80, 0.4)
      else
        b.owner = near
        if near.keeper then near.hold = 45 end
        for i, c in ipairs(ctrl) do if c.team == near.team and not near.keeper and ctrl[3 - i] ~= near and ctrl[i] ~= near and (mode ~= 2 or dist(c.x, c.y, near.x, near.y) < 1e9) then
          if mode ~= 2 or i == (dist(ctrl[1].x, ctrl[1].y, near.x, near.y) < dist(ctrl[2].x, ctrl[2].y, near.x, near.y) and 1 or 2) then ctrl[i] = near end
        end end
      end
    end
  end
  local inside = b.y > GT and b.y < GB and b.z < 22
  if b.x < L - 3 and inside then goal(-1) return elseif b.x > R + 3 and inside then goal(1) return end
  if (b.x < L or b.x > R) and not inside then b.x = clamp(b.x, L, R) b.vx = -b.vx * 0.6 b.owner = nil sfx(1, 200, 150, 40, 0.2) end
  if b.y < T then b.y = T b.vy = math.abs(b.vy) * 0.7 elseif b.y > B_ then b.y = B_ b.vy = -math.abs(b.vy) * 0.7 end
end
local function field()
  cls(GREEN)
  for i = 0, 12 do rectf(L + i * 36, T, 36, B_ - T, i % 2 == 0 and GREEN or mixc(GREEN, TEAL, 0.25)) end
  for i = 1, 500 do local x, y = i * 83 % W, 24 + i * 47 % 276 rectf(x, y, 0.5, 1.5, i % 2 == 0 and LIME or BLACK, 0.16) end
  glow(256, 160, 280, LIME, 0.18)
  rect(L, T, R - L, B_ - T, WHITE, 2) rectf(255, T, 2, B_ - T, WHITE) circ(256, 161, 36, WHITE) circf(256, 161, 3, WHITE)
  rect(L, 98, 60, 126, WHITE, 2) rect(R - 60, 98, 60, 126, WHITE, 2)
  for _, x in ipairs({L - 16, R}) do rectf(x, GT, 16, GB - GT, DARK) for i = 0, 3 do rectf(x + i * 4, GT, 1, GB - GT, SILVER) end for i = 0, 11 do rectf(x, GT + i * 6, 16, 1, SILVER) end end
  rectf(L - 2, GT - 3, 6, 6, WHITE) rectf(L - 2, GB - 3, 6, 6, WHITE) rectf(R - 4, GT - 3, 6, 6, WHITE) rectf(R - 4, GB - 3, 6, 6, WHITE)
  back = grab()
end
local SKINS = {SKIN, TAN, RUST, SKIN}
function draw()
  if not back then field() end
  spr(back, 0, 0)
  circf(ball.x + 1 + ball.z * 0.4, ball.y + 2, 3, BLACK, 0.3)
  table.sort(men, function(a, b) return a.y < b.y end)
  for _, m in ipairs(men) do
    local c = m.keeper and (m.team == 1 and TEAL or PLUM) or m.team == 1 and P1 or P2
    local cx, cy = math.cos(m.dir), math.sin(m.dir)
    circf(m.x + 2, m.y + 5, 6, BLACK, 0.28)
    if m.down > 0 or m.slide > 0 then
      line(m.x - cx * 7, m.y - cy * 7, m.x + cx * 5, m.y + cy * 5, c, 7) circf(m.x - cx * 9, m.y - cy * 9, 4, SKINS[m.slot])
    else
      local w = math.sin(m.run * 0.22) * 4
      line(m.x - cy * 3, m.y + cx * 3 + 4, m.x - cy * 3 + cx * w, m.y + cx * 3 + cy * w + 6, WHITE, 3)
      line(m.x + cy * 3, m.y - cx * 3 + 4, m.x + cy * 3 - cx * w, m.y - cx * 3 - cy * w + 6, WHITE, 3)
      box(m.x - 6, m.y - 5, 12, 11, c, 4) box(m.x - 5, m.y + 2, 10, 3, BLACK, 1, 0.18) circf(m.x + cx * 1.5, m.y - 6 + cy * 1.5, 4, SKINS[m.slot]) circf(m.x - cx, m.y - 8 - cy, 3, BROWN)
    end
    for i, p in ipairs(ctrl) do if p == m then
      tri(m.x - 4, m.y - 18, m.x + 4, m.y - 18, m.x, m.y - 13, i == 1 and mode ~= 3 and YELLOW or i == 1 and WHITE or i == 2 and mode == 2 and CYAN or WHITE)
      if m.power then rectf(m.x - 12, m.y + 12, 24, 4, BLACK) rectf(m.x - 12, m.y + 12, m.power * 24 / 45, 4, m.power > 35 and RED or YELLOW) end
    end end
  end
  _G.ball(ball.x, ball.y - ball.z, 4, WHITE) circf(ball.x + math.cos(ball.x * 0.4) * 1.5, ball.y - ball.z + math.sin(ball.y * 0.4) * 1.5, 1, BLACK)
  parts()
  hud(24)
  text(mode == 3 and tr'Blauw' or mode == 2 and tr'Jullie' or tr'Jij', 180, 6, P1, 1, 2) text(mode == 3 and tr'Oranje' or tr'Scherm', 332, 6, P2)
  ctext(score[1] .. ' - ' .. score[2], 1, WHITE, 2)
  local s = math.max(0, left) // 60
  text(golden and tr'Verlenging' or string.format('%d:%02d', s // 60, s % 60), W - 10, 6, WHITE, 1, 2) text(tr'Helft ' .. half, 10, 6, SILVER)
  if message_t > 0 then ctext(message, 110, YELLOW, message == 'GOAL!' and 5 or 2, BLACK) end
end
