-- titel: Meteorieten
-- titel.en: Meteors
-- tekst: Zweef met je schip, schiet stenen stuk en pas op voor de schotels.
-- tekst.en: Drift with your ship, shoot rocks to pieces and watch out for the saucers.
-- icoon: ..nnn... .nnnnn.. nnn0nnn. nnnnnn.. .nnnn.l. ..nn.lll .....l.l ........
-- kleur: 24
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Links en rechts draaien, omhoog of X = gas geven, A = schieten.'] = 'Left and right turn, up or X = thrust, A = shoot.',
  ['B = schild zolang je energie hebt, omlaag = sprong naar een willekeurige plek.'] = 'B = shield while you have energy, down = jump to a random place.',
  ['Bol met S: schild vol. 3: drie schoten. L: laser die door stenen gaat.'] = 'Orb with S: full shield. 3: triple shot. L: laser that goes through rocks.',
  ['Punten: '] = 'Points: ',
  ['Golf '] = 'Wave ',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers samen', tr'2 tegen elkaar'}, players = {1, 2, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 2,
  help = {tr'Links en rechts draaien, omhoog of X = gas geven, A = schieten.',
    tr'B = schild zolang je energie hebt, omlaag = sprong naar een willekeurige plek.',
    tr'Bol met S: schild vol. 3: drie schoten. L: laser die door stenen gaat.'}}
local ships, rocks, shots, foes, caps, wave, score, clock, mode, level, wait
local function ship(i) return {player = i, x = i == 1 and 200 or 312, y = 150, vx = 0, vy = 0, a = -PI / 2, lives = 4, safe = 150, energy = 100, heat = 0, score = 0, color = i == 1 and P1 or P2} end
local function rock(x, y, size, vx, vy)
  local r = {x = x, y = y, size = size, r = ({9, 17, 30})[size], vx = vx, vy = vy, a = rnd(TAU), spin = rnd(0.06) - 0.03, pts = {}}
  local n = 7 + size
  for i = 1, n do r.pts[i] = {i / n * TAU, 0.75 + rnd(0.35)} end
  r.color = pick({GREY, MAUVE, DARK, MUD})
  rocks[#rocks + 1] = r
end
local function start_wave()
  wait = 80
  for _ = 1, 2 + wave + level do
    local e = rnd() < 0.5
    local v, a = 0.5 + wave * 0.05 + level * 0.12, rnd(TAU)
    rock(e and rnd(W) or 0, e and 24 or rnd(H), 3, math.cos(a) * v, math.sin(a) * v)
  end
end
function init(m, l)
  mode, level, wave, score, clock = m, l, 1, 0, 0
  ships, rocks, shots, foes, caps = {ship(1)}, {}, {}, {}, {}
  if m > 1 then ships[2] = ship(2) end
  start_wave()
  music(96, 'E2 . . . F2 . . . E2 . . . D2 . . .', '. . B1 . . . C2 . . . B1 . . . A1 .')
end
local function wrap_(o)
  if o.x < -10 then o.x = W + 10 elseif o.x > W + 10 then o.x = -10 end
  if o.y < 14 then o.y = H + 10 elseif o.y > H + 10 then o.y = 14 end
end
local function split(i, by)
  local r = rocks[i]
  table.remove(rocks, i)
  burst(r.x, r.y, 8 + r.size * 5, r.color, 1.5 + r.size * 0.6, 35)
  sfx(3, 1400 - r.size * 350, 80, 100 + r.size * 90, 0.3 + r.size * 0.1)
  local p = ({100, 50, 20})[r.size]
  score = score + p
  if by then by.score = by.score + p end
  if r.size > 1 then
    for s = -1, 1, 2 do
      local a = math.atan(r.vy, r.vx) + s * (0.5 + rnd(0.6))
      local v = dist(0, 0, r.vx, r.vy) * 1.35 + 0.1
      rock(r.x, r.y, r.size - 1, math.cos(a) * v, math.sin(a) * v)
    end
  end
  if rnd() < 0.06 then caps[#caps + 1] = {x = r.x, y = r.y, k = pick({'S', '3', 'L'}), t = 500} end
end
local function crash(s)
  if s.safe > 0 or s.shield then return false end
  s.lives = s.lives - 1
  burst(s.x, s.y, 50, s.color, 3.5, 60) burst(s.x, s.y, 20, YELLOW, 2, 40)
  sfx(2, 600, 40, 700, 0.6)
  s.x, s.y, s.vx, s.vy, s.a, s.safe, s.triple, s.laser, s.energy = s.player == 1 and 200 or 312, 150, 0, 0, -PI / 2, 180, nil, nil, 100
  return true
end
function update()
  clock = clock + 1
  if wait > 0 then wait = wait - 1 end
  local alive = 0
  for _, s in ipairs(ships) do
    if s.lives > 0 then
      alive = alive + 1
      local p = s.player
      s.safe = math.max(0, s.safe - 1) s.heat = s.heat - 1
      if btn(LEFT, p) then s.a = s.a - 0.075 end
      if btn(RIGHT, p) then s.a = s.a + 0.075 end
      s.gas = btn(UP, p) or btn(X, p) or btn(R, p)
      if s.gas then
        s.vx, s.vy = s.vx + math.cos(s.a) * 0.09, s.vy + math.sin(s.a) * 0.09
        burst(s.x - math.cos(s.a) * 8, s.y - math.sin(s.a) * 8, 1, clock % 2 == 0 and ORANGE or YELLOW, 1, 14)
        if clock % 6 == 0 then sfx(3, 300, 200, 60, 0.12) end
      end
      s.vx, s.vy = s.vx * 0.991, s.vy * 0.991
      s.x, s.y = s.x + s.vx, s.y + s.vy
      wrap_(s)
      s.shield = btn(B, p) and s.energy > 1
      s.energy = clamp(s.energy + (s.shield and -0.8 or 0.08), 0, 100)
      if btnp(DOWN, p) and s.energy > 25 then
        burst(s.x, s.y, 20, CYAN, 2, 25)
        s.energy = s.energy - 25 s.x, s.y, s.vx, s.vy, s.safe = 40 + rnd(W - 80), 50 + rnd(H - 90), 0, 0, 25
        burst(s.x, s.y, 20, CYAN, 2, 25) sfx(4, 300, 1800, 200, 0.4)
      end
      if btn(A, p) and s.heat <= 0 then
        s.heat = s.laser and 20 or 13
        for d = s.triple and -1 or 0, s.triple and 1 or 0 do
          local a = s.a + d * 0.2
          shots[#shots + 1] = {x = s.x + math.cos(a) * 9, y = s.y + math.sin(a) * 9, vx = math.cos(a) * 6 + s.vx * 0.5, vy = math.sin(a) * 6 + s.vy * 0.5, t = 55, by = s, laser = s.laser}
        end
        sfx(2, 1200, 300, 90, 0.2)
      end
      if s.triple then s.triple = s.triple - 1 if s.triple <= 0 then s.triple = nil end end
      if s.laser then s.laser = s.laser - 1 if s.laser <= 0 then s.laser = nil end end
      each(caps, function(c)
        if dist(c.x, c.y, s.x, s.y) < 16 then
          sfx(1, 500, 1500, 150, 0.5)
          if c.k == 'S' then s.energy = 100 elseif c.k == '3' then s.triple = 700 else s.laser = 600 end
          return true
        end
      end)
      for i = #rocks, 1, -1 do
        local r = rocks[i]
        if dist(r.x, r.y, s.x, s.y) < r.r + 6 then
          if s.shield then
            local a = math.atan(s.y - r.y, s.x - r.x)
            s.vx, s.vy = math.cos(a) * 2, math.sin(a) * 2 r.vx, r.vy = r.vx - s.vx * 0.3, r.vy - s.vy * 0.3
            sfx(1, 200, 300, 60, 0.3)
          elseif crash(s) then split(i) end
          break
        end
      end
    end
  end
  each(shots, function(b)
    b.x, b.y, b.t = b.x + b.vx, b.y + b.vy, b.t - 1
    wrap_(b)
    if b.t <= 0 then return true end
    for i = #rocks, 1, -1 do
      if dist(rocks[i].x, rocks[i].y, b.x, b.y) < rocks[i].r + 2 and not b.foe then split(i, b.by) return not b.laser end
    end
    if not b.foe then
      for i = #foes, 1, -1 do
        local f = foes[i]
        if math.abs(f.x - b.x) < 14 and math.abs(f.y - b.y) < 8 then
          table.remove(foes, i) score = score + 500 b.by.score = b.by.score + 500
          burst(f.x, f.y, 40, PURPLE, 3, 50) sfx(3, 900, 50, 500, 0.6)
          caps[#caps + 1] = {x = f.x, y = f.y, k = pick({'S', '3', 'L'}), t = 500}
          return true
        end
      end
    end
    for _, s in ipairs(ships) do
      if s.lives > 0 and dist(s.x, s.y, b.x, b.y) < 8 and (b.foe or (mode == 3 and b.by ~= s and s.safe == 0)) then
        if crash(s) and b.by then b.by.score = b.by.score + 1000 end
        return true
      end
    end
  end)
  for _, r in ipairs(rocks) do r.x, r.y, r.a = r.x + r.vx, r.y + r.vy, r.a + r.spin wrap_(r) end
  each(caps, function(c) c.t = c.t - 1 return c.t <= 0 end)
  if clock % (1500 - level * 300) == 0 then foes[#foes + 1] = {x = -10, y = 40 + rnd(200), vx = 1 + level * 0.3, t = 0} end
  each(foes, function(f)
    f.t = f.t + 1
    f.x, f.y = f.x + f.vx, f.y + math.sin(f.t * 0.04) * 1.2
    if f.t % 12 == 0 then sfx(1, f.t % 24 == 0 and 600 or 800, 700, 60, 0.12) end
    if f.t % (90 - level * 15) == 0 then
      local s = ships[rndi(1, #ships)]
      if s.lives > 0 then
        local a = math.atan(s.y - f.y, s.x - f.x) + (rnd(0.8) - 0.4) / level
        shots[#shots + 1] = {x = f.x, y = f.y, vx = math.cos(a) * 3, vy = math.sin(a) * 3, t = 110, foe = true}
      end
    end
    return f.x > W + 12
  end)
  if mode == 3 then
    if alive < 2 then
      local a, b = ships[1], ships[2]
      finish(a.lives > 0 and tr'Blauw wint!' or tr'Oranje wint!', nil, tr'Punten: ' .. a.score .. ' - ' .. b.score) return
    end
  elseif alive == 0 then finish(tr'Einde', score, tr'Golf ' .. wave) return end
  if #rocks == 0 then wave = wave + 1 score = score + 250 sfx(0, 400, 1200, 300, 0.4) start_wave() end
end
local back
function draw()
  if not back then back = space(INDIGO, TEAL) end
  spr(back, 0, 0)
  for _, r in ipairs(rocks) do
    local p, n = r.pts, #r.pts
    local lx, ly
    for i = 0, n do
      local q = p[i % n + 1]
      local x, y = r.x + math.cos(q[1] + r.a) * r.r * q[2], r.y + math.sin(q[1] + r.a) * r.r * q[2]
      -- Elk vlak zijn eigen licht, van linksboven
      if lx then
        local s = ((lx + x) * 0.5 - r.x + (ly + y) * 0.5 - r.y) / r.r
        tri(r.x, r.y, lx, ly, x, y, s < 0 and mixc(r.color, WHITE, -s * 0.35) or mixc(r.color, BLACK, 0.15 + s * 0.45))
      end
      lx, ly = x, y
    end
    for k = 0, 2 do
      local a, d, q = r.a + k * 2.2, r.r * (0.3 + k * 0.12), r.r * (0.2 - k * 0.04)
      local x, y = r.x + math.cos(a) * d, r.y + math.sin(a) * d
      circf(x, y, q, BLACK, 0.35) circf(x + 0.7, y + 0.7, q * 0.8, WHITE, 0.12)
    end
  end
  for _, c in ipairs(caps) do if c.t > 100 or c.t % 10 < 6 then glow(c.x, c.y, 22, LIME, 0.5) ball(c.x, c.y, 9, TEAL) circ(c.x, c.y, 9, LIME) text(c.k, c.x, c.y - 6, WHITE, 1, 1) end end
  for _, f in ipairs(foes) do glow(f.x, f.y, 28, PURPLE, 0.6) ball(f.x, f.y - 4, 6, CYAN) box(f.x - 13, f.y - 3, 26, 8, PURPLE, 4) box(f.x - 11, f.y - 3, 22, 2, WHITE, 1, 0.35) for k = -1, 1 do circf(f.x + k * 8, f.y + 1, 1, YELLOW) end end
  for _, b in ipairs(shots) do
    if b.foe then orb(b.x, b.y, 2, RED) elseif b.laser then beam(b.x, b.y, b.x - b.vx * 2, b.y - b.vy * 2, CORAL, 2) else orb(b.x, b.y, 1.3, b.by.color, 8) end
  end
  for _, s in ipairs(ships) do
    if s.lives > 0 and s.safe % 8 < 5 then
      local c, d = math.cos(s.a), math.sin(s.a)
      local function p(f, l) return s.x + c * f - d * l, s.y + d * f + c * l end
      local ax, ay = p(11, 0) local bx, by = p(-8, 7) local ex, ey = p(-8, -7) local ix, iy = p(-4, 0)
      tri(ax, ay, bx, by, ix, iy, s.color) tri(ax, ay, ex, ey, ix, iy, mixc(s.color, WHITE, 0.4))
      if s.shield then glow(s.x, s.y, 24, CYAN, 0.45) circ(s.x, s.y, 14, CYAN) circ(s.x, s.y, 15, clock % 4 < 2 and WHITE or CYAN) end
    end
  end
  parts()
  hud(14)
  for i, s in ipairs(ships) do
    local x = i == 1 and 6 or W - 150
    for k = 1, s.lives do tri(x + k * 12, 3, x + k * 12 - 4, 11, x + k * 12 + 4, 11, s.color) end
    rectf(x + 66, 5, 40, 4, DARK) rectf(x + 66, 5, s.energy * 0.4, 4, CYAN)
    if mode == 3 then text(s.score, x + 112, 1, s.color) end
  end
  if mode < 3 then ctext(score, 1, WHITE) end
  if wait > 0 then ctext(tr'Golf ' .. wave, 90, WHITE, 3, BLACK) end
end
