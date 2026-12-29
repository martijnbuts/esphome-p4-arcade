-- titel: Ruimteaanval
-- titel.en: Space Attack
-- tekst: Schiet je door 15 golven met vier eindbazen. Ook samen te spelen.
-- tekst.en: Shoot your way through 15 waves with four bosses. Also for two.
-- icoon: ...ll... ...ll... ..liil.. ..liil.. .iliili. iiliilii i.llll.i ...55...
-- kleur: 15
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Vlieg met de stick of pijltjes. A vasthouden = schieten, B = bom die alles raakt.'] = 'Fly with the stick or arrows. Hold A = shoot, B = bomb that hits everything.',
  ['Capsules: S sterker, W wijd, R raketten, H herstel, B extra bom.'] = 'Capsules: S stronger, W wide, R rockets, H heal, B extra bomb.',
  ['Elke vierde golf komt er een eindbaas.'] = 'Every fourth wave brings a boss.',
  ['Golf '] = 'Wave ',
  ['De ruimte is vrij!'] = 'Space is free!',
  ['Eindbaas!'] = 'Boss!',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers samen'}, players = {1, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 2,
  help = {tr'Vlieg met de stick of pijltjes. A vasthouden = schieten, B = bom die alles raakt.',
    tr'Capsules: S sterker, W wijd, R raketten, H herstel, B extra bom.',
    tr'Elke vierde golf komt er een eindbaas.'}}
local SHIP = {
  sprite('......ll...... ......ll...... .....llll..... .....liil..... .....liil..... ....lliill.... ..m.llllll.m.. ..m.ilmmli.m.. .iiiilmmliiii. iiiiilmmliiiii iiilllmmllliii ii..llllll..ii i...5.55.5...i', {[18] = SKY}),
  sprite('......ll...... ......ll...... .....llll..... .....liil..... .....liil..... ....lliill.... ..m.llllll.m.. ..m.ilmmli.m.. .iiiilmmliiii. iiiiilmmliiiii iiilllmmllliii ii..llllll..ii i...5.55.5...i', {[18] = ORANGE})}
local FOE = {
  sprite('a....bb....a aa..baab..aa .aabaaaabaa. ..aaa88aaa.. ...aaaaaa... ..a.a99a.a.. .a...aa...a. .....aa.....'),
  sprite('....rrrr.... ..rrrrrrrr.. .rrrrrrrrrr. rr88rrrr88rr rrrrrrrrrrrr ..rrr..rrr.. .rr..rr..rr. rr........rr'),
  sprite('q....qq....q qq..qqqq..qq qqqqqttqqqqq .qqqtttTqqq. ..qqqttqqq.. ...qqqqqq... ....qqqq.... .....qq.....'),
  sprite('.....55..... ....5555.... ...558855... 555588885555 .5555555555. ..55.55.55.. ..5..55..5.. .....55.....')}
local BOSS = sprite('........nnnnnnnn........ ......nnnnnnnnnnnn...... ....nnnnooooooooonnnn... ...nnnooo000000ooonnn... ..nnnoo0088888800oonnn.. .nnnnoo0088rr8800oonnnn. nnnnnoo0088rr8800oonnnnn nnnnnoo0088888800oonnnnn nonnnnoo00000000oonnnnon noonnnnoooooooooonnnnoon .noonnnnnnnnnnnnnnnnoon. ..nnn.nnn.nnnn.nnn.nnn.. ..nn...nn..nn..nn...nn.. ...n....n..nn..n....n...')
local ships, foes, shots, enemy, caps, wave, score, clock, level, wait, stars, flash, boss, quota
local function ship(i)
  return {player = i, x = i == 1 and 200 or 312, y = 260, hp = 5, lives = 3, power = 1, bombs = 2, safe = 120, heat = 0}
end
local function start_wave()
  wait, foes, enemy = 80, {}, {}
  quota = 0
  boss = nil
  if wave % 4 == 0 or wave == 15 then
    local hp = (90 + wave * 16) * (0.6 + level * 0.3) * (#ships == 2 and 1.5 or 1)
    boss = {x = 256, y = -40, w = 72, h = 42, hp = hp, full = hp, t = 0, kind = wave // 4}
  else quota = 10 + wave * 2 + level * 2 + (#ships - 1) * 5 end
end
function init(m, l)
  level, wave, score, clock, flash = l, 1, 0, 0, 0
  ships, shots, caps, stars = {ship(1)}, {}, {}, {}
  if m == 2 then ships[2] = ship(2) end
  for i = 1, 60 do stars[i] = {rnd(W), rnd(H), 0.3 + rnd(2.2)} end
  start_wave()
  music(150, 'E4 . E4 G4 . E4 . D4 E4 . G4 B4 . A4 G4 .', 'E2 E2 E2 E2 E2 E2 E2 E2 C2 C2 C2 C2 D2 D2 D2 D2')
end
local function shoot(x, y, vx, vy, big) enemy[#enemy + 1] = {x = x, y = y, vx = vx, vy = vy, r = big and 4 or 2} end
local function aimed(x, y, v)
  local t
  for _, s in ipairs(ships) do if s.lives > 0 and (not t or rnd() < 0.5) then t = s end end
  if not t then return end
  local d = dist(x, y, t.x, t.y) + 0.01
  shoot(x, y, (t.x - x) / d * v, (t.y - y) / d * v)
end
local function spawn_foe()
  local k = rndi(1, math.min(4, 1 + wave // 2))
  local f = {k = k, x = rnd(W - 80) + 40, y = -14, t = 0, hp = ({1, 2, 3, 2})[k] + wave // 5, side = rnd() < 0.5 and -1 or 1, ox = 0}
  f.ox = f.x
  foes[#foes + 1] = f
end
local function boom(x, y, c, n)
  burst(x, y, n or 16, c, 3, 35) burst(x, y, 8, YELLOW, 2, 20)
  sfx(3, 1200, 100, 220, 0.45)
end
local function kill(f)
  boom(f.x, f.y, ({GREEN, RED, PURPLE, ORANGE})[f.k])
  score = score + f.k * 20 + 10
  if rnd() < 0.13 then caps[#caps + 1] = {x = f.x, y = f.y, k = pick({'S', 'S', 'W', 'R', 'H', 'B'})} end
end
local function hurt(s, n)
  if s.safe > 0 or s.lives <= 0 then return end
  s.hp = s.hp - n
  s.safe = 40
  sfx(2, 400, 100, 200, 0.5)
  if s.hp <= 0 then
    s.lives = s.lives - 1
    boom(s.x, s.y, s.player == 1 and P1 or P2, 50)
    s.hp, s.power, s.wide, s.rockets, s.bombs, s.safe = 5, math.max(1, s.power - 1), nil, nil, 2, 180
    s.x, s.y = 256, 270
  end
end
local function damage(x, y, r, n)
  for i = #foes, 1, -1 do
    local f = foes[i]
    if math.abs(f.x - x) < 13 + r and math.abs(f.y - y) < 10 + r then
      f.hp = f.hp - n f.lit = 3
      if f.hp <= 0 then kill(f) foes[i] = foes[#foes] foes[#foes] = nil end
      return true
    end
  end
  if boss and math.abs(boss.x - x) < boss.w / 2 + r and math.abs(boss.y - y) < boss.h / 2 + r then
    boss.hp = boss.hp - n boss.lit = 3 return true
  end
end
function update()
  clock = clock + 1
  flash = math.max(0, flash - 1)
  for _, s in ipairs(stars) do s[2] = s[2] + s[3] if s[2] > H then s[1], s[2] = rnd(W), 0 end end
  if wait > 0 then wait = wait - 1 end
  local alive = false
  for _, s in ipairs(ships) do
    if s.lives > 0 then
      alive = true
      s.safe = math.max(0, s.safe - 1)
      local x, y = stick(s.player)
      s.vx, s.vy = lerp(s.vx or 0, x * 3.4, 0.3), lerp(s.vy or 0, y * 3, 0.3)
      s.x, s.y = clamp(s.x + s.vx, 14, W - 14), clamp(s.y + s.vy, 40, H - 12)
      s.heat = s.heat - 1
      if btn(A, s.player) and s.heat <= 0 then
        s.heat = 9
        local p = s.power
        for i = 1, math.min(p, 3) do shots[#shots + 1] = {x = s.x + (i - (math.min(p, 3) + 1) / 2) * 7, y = s.y - 12, vx = 0, vy = -8, n = 1 + p // 4, c = s.player} end
        if s.wide then for d = -1, 1, 2 do shots[#shots + 1] = {x = s.x, y = s.y - 6, vx = d * 2.4, vy = -7, n = 1, c = s.player} end end
        if s.rockets and clock % 3 == 0 then shots[#shots + 1] = {x = s.x, y = s.y, vx = rnd(4) - 2, vy = -3, n = 3, rocket = true, c = s.player} end
        sfx(2, 1100, 500, 50, 0.13)
      end
      if btnp(B, s.player) and s.bombs > 0 then
        s.bombs = s.bombs - 1
        enemy = {}
        flash = 12
        sfx(3, 600, 30, 900, 0.8)
        for i = #foes, 1, -1 do local f = foes[i] f.hp = f.hp - 6 if f.hp <= 0 then kill(f) table.remove(foes, i) end end
        if boss then boss.hp = boss.hp - 25 end
      end
      each(caps, function(c)
        if dist(c.x, c.y, s.x, s.y) < 18 then
          score = score + 50 sfx(1, 500, 1500, 150, 0.5)
          if c.k == 'S' then s.power = math.min(5, s.power + 1) elseif c.k == 'W' then s.wide = true elseif c.k == 'R' then s.rockets = true
          elseif c.k == 'H' then s.hp = math.min(5, s.hp + 2) else s.bombs = math.min(5, s.bombs + 1) end
          return true
        end
      end)
    end
  end
  if not alive then finish(tr'Verslagen', score, tr'Golf ' .. wave) return end
  each(shots, function(s)
    if s.rocket then
      local t, bd = boss, 1e9
      for _, f in ipairs(foes) do local d = dist(f.x, f.y, s.x, s.y) if d < bd then t, bd = f, d end end
      if t then local d = dist(t.x, t.y, s.x, s.y) + 0.1 s.vx, s.vy = lerp(s.vx, (t.x - s.x) / d * 6, 0.12), lerp(s.vy, (t.y - s.y) / d * 6, 0.12) end
      if clock % 2 == 0 then burst(s.x, s.y, 1, ORANGE, 0.5, 10) end
    end
    s.x, s.y = s.x + s.vx, s.y + s.vy
    if s.y < 20 or s.x < 0 or s.x > W or s.y > H then return true end
    if damage(s.x, s.y, 2, s.n) then burst(s.x, s.y, 2, WHITE, 1.5, 8) return true end
  end)
  if wait == 0 and quota > 0 and clock % math.max(14, 44 - wave * 2) == 0 and #foes < 14 then quota = quota - 1 spawn_foe() end
  local rate = ({0.5, 1, 1.6})[level]
  each(foes, function(f)
    f.t = f.t + 1
    if f.k == 1 then f.y = f.y + 1.1 f.x = f.ox + math.sin(f.t * 0.05) * 40
    elseif f.k == 2 then f.y = f.y + (f.y < 70 and 1.4 or 0.25) f.x = clamp(f.x + f.side * 1.2, 14, W - 14) if f.x < 20 or f.x > W - 20 then f.side = -f.side end
    elseif f.k == 3 then
      local v = f.t > 60 and 3.4 or 0.7
      if f.t == 60 then local s = ships[1].lives > 0 and ships[1] or ships[2] f.dx = s and clamp((s.x - f.x) / 60, -2, 2) or 0 end
      f.y = f.y + v f.x = f.x + (f.dx or 0)
    else f.y = f.y + 0.6 f.x = f.ox + math.sin(f.t * 0.03) * 90 end
    if f.k ~= 3 and rnd() < 0.006 * rate then
      if f.k == 4 then for d = -1, 1 do shoot(f.x, f.y + 8, d * 1.1, 2.1) end else aimed(f.x, f.y + 8, 1.8 + level * 0.3) end
    end
    if f.lit then f.lit = f.lit - 1 if f.lit <= 0 then f.lit = nil end end
    for _, s in ipairs(ships) do if s.lives > 0 and math.abs(s.x - f.x) < 17 and math.abs(s.y - f.y) < 14 and s.safe == 0 then hurt(s, 2) kill(f) return true end end
    if f.y > H + 12 then f.y = -12 f.t = 0 f.dx = nil end
  end)
  if boss then
    local b = boss
    b.t = b.t + 1
    b.y = math.min(70, b.y + 0.8)
    b.x = 256 + math.sin(b.t * 0.012 * (1 + b.kind * 0.15)) * 160
    if b.lit then b.lit = b.lit - 1 if b.lit <= 0 then b.lit = nil end end
    if b.y >= 70 then
      local phase = b.t // 240 % 3
      if phase == 0 and b.t % (34 - level * 5) == 0 then for i = -2, 2 do shoot(b.x + i * 14, b.y + 22, i * 0.55, 2.2) end
      elseif phase == 1 and b.t % 7 == 0 then local a = b.t * 0.16 shoot(b.x, b.y, math.cos(a) * 2.1, math.sin(a) * 2.1) if level > 1 then shoot(b.x, b.y, -math.cos(a) * 2.1, -math.sin(a) * 2.1) end
      elseif phase == 2 and b.t % (26 - level * 4) == 0 then aimed(b.x - 26, b.y + 16, 2.8) aimed(b.x + 26, b.y + 16, 2.8) end
      if b.kind > 1 and b.t % 300 == 0 and #foes < 6 then spawn_foe() end
    end
    if b.hp <= 0 then
      for i = 1, 6 do boom(b.x + rnd(70) - 35, b.y + rnd(40) - 20, PURPLE, 20) end
      flash = 15 score = score + 1000 * b.kind boss = nil enemy = {}
      caps[#caps + 1] = {x = b.x - 20, y = b.y, k = 'S'} caps[#caps + 1] = {x = b.x + 20, y = b.y, k = 'H'}
    end
  elseif wait == 0 and quota == 0 and #foes == 0 then
    score = score + 200 * wave
    wave = wave + 1
    sfx(0, 500, 1500, 300, 0.4)
    if wave > 15 then finish(tr'De ruimte is vrij!', score) return end
    start_wave()
  end
  each(enemy, function(e)
    e.x, e.y = e.x + e.vx, e.y + e.vy
    for _, s in ipairs(ships) do if s.lives > 0 and math.abs(s.x - e.x) < 6 + e.r and math.abs(s.y - e.y) < 7 + e.r then hurt(s, 1) return true end end
    return e.y > H + 5 or e.y < 0 or e.x < -5 or e.x > W + 5
  end)
  each(caps, function(c) c.y = c.y + 0.9 return c.y > H + 10 end)
end
local back
function draw()
  if not back then back = space(PURPLE, OCEAN) end
  spr(back, 0, 0)
  if flash > 0 then rectf(0, 0, W, H, SKY, math.min(0.5, flash * 0.03)) end
  for _, s in ipairs(stars) do rectf(s[1], s[2], 1, s[3] > 1.6 and 3 or 1, s[3] > 1.6 and SILVER or s[3] > 0.9 and GREY or DARK) end
  for _, c in ipairs(caps) do glow(c.x, c.y, 20 + math.sin(clock * 0.15) * 4, WHITE, 0.35) box(c.x - 8, c.y - 8, 16, 16, ({S = RED, W = BLUE, R = ORANGE, H = GREEN, B = PURPLE})[c.k], 5) text(c.k, c.x, c.y - 6, WHITE, 1, 1) end
  for _, f in ipairs(foes) do spr(FOE[f.k], f.x - 12, f.y - 8 + math.floor(math.sin(f.t * 0.2) + 0.5), 0, 2, f.lit and WHITE or nil) end
  if boss then
    glow(boss.x, boss.y, 70, RED, 0.35)
    spr(BOSS, boss.x - 36, boss.y - 21, 0, 3, boss.lit and WHITE or nil)
    rectf(106, 24, 300, 6, DARK) rectf(106, 24, 300 * math.max(0, boss.hp) / boss.full, 6, RED)
  end
  for _, s in ipairs(shots) do if s.rocket then orb(s.x, s.y, 3, ORANGE, 14) else local k = s.c == 1 and CYAN or YELLOW box(s.x - 3, s.y - 7, 5, 14, k, 3, 0.3) box(s.x - 1.5, s.y - 5, 2, 10, k, 1) end end
  for _, e in ipairs(enemy) do glow(e.x, e.y, e.r * 4 + 4, RED, 0.6) circf(e.x, e.y, e.r + 1, CORAL) circf(e.x, e.y, e.r - 1, WHITE) end
  for _, s in ipairs(ships) do
    if s.lives > 0 and s.safe % 6 < 4 then
      local n = 4 + clock % 4
      glow(s.x, s.y + 10, 9 + n, ORANGE, 0.7)
      tri(s.x - 3, s.y + 8, s.x + 3, s.y + 8, s.x, s.y + 9 + n, ORANGE)
      spr(SHIP[s.player], s.x - 7, s.y - 7)
    end
  end
  parts()
  hud(20)
  for i, s in ipairs(ships) do
    local x = i == 1 and 6 or W - 176
    text('x' .. math.max(0, s.lives), x, 4, i == 1 and P1 or P2)
    for k = 1, 5 do rectf(x + 14 + k * 11, 6, 9, 8, k <= s.hp and s.lives > 0 and GREEN or DARK) end
    for k = 1, s.bombs do circf(x + 86 + k * 10, 10, 3, PURPLE) end
    text('S' .. s.power, x + 148, 4, SILVER)
  end
  ctext(score, 4, WHITE)
  if wait > 0 then ctext(boss and tr'Eindbaas!' or tr'Golf ' .. wave, 120, boss and RED or YELLOW, 4, BLACK) end
end
