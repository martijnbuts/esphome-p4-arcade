-- titel: Kerkeravontuur
-- titel.en: Dungeon Quest
-- tekst: Verken tien verdiepingen vol monsters, schatten en een eindbaas.
-- tekst.en: Explore ten floors full of monsters, treasure and a final boss.
-- icoon: .......l ......ll .....ll. .4..ll.. .44ll... ..44.... .4.44... 4....4..
-- kleur: 2
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Z'] = 'S',
  ['Lopen met de stick. A = zwaard, B = pijl of vuurbal, X = drankje, L of R = rollen.'] = 'Walk with the stick. A = sword, B = arrow or fireball, X = potion, L or R = roll.',
  ['Zoek de sleutel, open de trap en daal af. Elke kerker is anders.'] = 'Find the key, open the stairs and go down. Every dungeon is different.',
  ['Goud telt als punten. Bij de smid (hamer) koop je met A een verbetering.'] = 'Gold counts as points. At the smith (hammer) you buy an upgrade with A.',
  ['Scherper zwaard'] = 'Sharper sword',
  ['Sterker harnas'] = 'Stronger armour',
  ['Meer pijlen'] = 'More arrows',
  ['Te weinig goud'] = 'Not enough gold',
  ['Sleutel!'] = 'Key!',
  ['Drankje'] = 'Potion',
  ['Slag +2'] = 'Strike +2',
  ['Leven +10'] = 'Health +10',
  ['Weer op de been'] = 'Back on your feet',
  ['Verdieping '] = 'Floor ',
  ['De kerker is bevrijd!'] = 'The dungeon is free!',
  ['Eerst de baas!'] = 'The boss first!',
  ['Op slot: zoek de sleutel'] = 'Locked: find the key',
  ['Laag '] = 'Floor ',
  ['Kerkerheer'] = 'Dungeon lord',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers samen'}, players = {1, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 1,
  help = {tr'Lopen met de stick. A = zwaard, B = pijl of vuurbal, X = drankje, L of R = rollen.',
    tr'Zoek de sleutel, open de trap en daal af. Elke kerker is anders.',
    tr'Goud telt als punten. Bij de smid (hamer) koop je met A een verbetering.'}}
local T, MW, MH, OY = 20, 52, 36, 22
local FLOOR, WALL, DOOR, STAIRS, VOID, SPIKE = 1, 2, 3, 4, 0, 5
local world, men, foes, shots, things, floor_n, gold, clock, level, mode, camx, camy, wait, tiles, rooms, key, texts, boss, seen, shake, small
local function hero(c, d) local t = {[10] = c, [11] = d} return {
  sprite('....mmmm.... ...mllllm... ...mllllm... ...m7777m... ...717717... ....7777.... ...aaaaaa... ..7aaaaaa7.. ..7abbbba7.. ...aaaaaa... ...33..33... ...11..11...', t),
  sprite('............ ....mmmm.... ...mllllm... ...mllllm... ...m7777m... ...717717... ....7777.... ..7aaaaaa7.. ..7abbbba7.. ...aaaaaa... ..33....33.. ..11....11..', t)} end
local HERO = {hero(SKY, OCEAN), hero(ORANGE, RUST)}
local MON = {
  {name = 'slijm', s = sprite('............ ....aaaa.... ...a99aaa... ..a9aaaaaa.. ..aa1aa1aa.. .aaa1aa1aaa. .aaaaaaaaaa. ..aaaaaaaa..'), hp = 12, v = 0.55, dmg = 6, xp = 5, hop = true},
  {name = 'rat', s = sprite('............ ..4......... .444....2... .404444442.. 6444444444.. ..444444442. ...4.4.4..22 ............'), hp = 8, v = 1.15, dmg = 5, xp = 6},
  {name = 'skelet', s = sprite('....llll.... ...l0ll0l... ...llllll... ....l00l.... .....ll..... ...llllll... ..l..ll..l.. .l..llll..l. .....ll..... ....l..l.... ....l..l.... ...ll..ll...'), hp = 26, v = 0.65, dmg = 9, xp = 12, shoot = 110},
  {name = 'ork', s = sprite('...cccccc... ..cccccccc.. ..c1cccc1c.. ..cccccccc.. ..clccccl... ..33333333.. .c33333333c. .c33333333c. ..33333333.. ...22..22... ...22..22... ..111..111..'), hp = 48, v = 0.7, dmg = 14, xp = 20, charge = true},
  {name = 'geest', s = sprite('....kkkk.... ...kkkkkk... ..kk0kk0kk.. ..kk0kk0kk.. ..kkkkkkkk.. ..kkk00kkk.. ..kkkkkkkk.. ..kkkkkkkk.. ..k.kk.kk.k. ............'), hp = 22, v = 0.8, dmg = 10, xp = 16, ghost = true}}
local BOSS = sprite('..5..........5.. ..55........55.. ..555rrrrrr555.. ...rrrrrrrrrr... ..rrrrrrrrrrrr.. ..rr88rrrr88rr.. ..rr80rrrr08rr.. ..rrrrrrrrrrrr.. ...rrllllllrr... ...rrl0ll0lrr... ..rrrrrrrrrrrr.. .rrr22rrrr22rrr. rrr.222222222rrr rr..rrrrrrrr..rr ....rrr..rrr.... ...rrrr..rrrr...')
local function note(x, y, s, c) texts[#texts + 1] = {x = x, y = y, s = s, c = c or WHITE, t = 45} end
local function carve(x, y, w, h) for i = x, x + w - 1 do for j = y, y + h - 1 do mset(world, i, j, FLOOR) end end end
local function put(kind, x, y, extra) local t = {kind = kind, x = x * T + 10, y = y * T + 10} if extra then for k, v in pairs(extra) do t[k] = v end end things[#things + 1] = t return t end
local function build()
  world, foes, shots, things, texts, rooms, boss, tiles = map(MW, MH, VOID), {}, {}, {}, {}, {}, nil, nil
  seen = map(MW, MH, 0)
  key = false
  local last = floor_n % 5 == 0
  for _ = 1, last and 60 or 160 do
    local w, h = rndi(6, 11), rndi(5, 8)
    local x, y = rndi(1, MW - w - 2), rndi(1, MH - h - 2)
    local ok = #rooms < (last and 4 or 5 + floor_n // 2)
    for _, r in ipairs(rooms) do if x < r.x + r.w + 2 and r.x < x + w + 2 and y < r.y + r.h + 2 and r.y < y + h + 2 then ok = false end end
    if ok then rooms[#rooms + 1] = {x = x, y = y, w = w, h = h, cx = x + w // 2, cy = y + h // 2} carve(x, y, w, h) end
  end
  for i = 2, #rooms do
    local a, b = rooms[i - 1], rooms[i]
    local x, y = a.cx, a.cy
    local first = rnd() < 0.5
    for pass_ = 1, 2 do
      if (pass_ == 1) == first then while x ~= b.cx do x = x + sgn(b.cx - x) carve(x, y, 1, 2) end
      else while y ~= b.cy do y = y + sgn(b.cy - y) carve(x, y, 2, 1) end end
    end
  end
  for y = 0, MH - 1 do for x = 0, MW - 1 do if mget(world, x, y) == VOID then
    for a = -1, 1 do for b = -1, 1 do local c = mget(world, x + a, y + b, 0) if c == FLOOR then mset(world, x, y, WALL) end end end
  end end end
  local s, e = rooms[1], rooms[#rooms]
  for i, m in ipairs(men) do m.x, m.y, m.vx, m.vy = s.cx * T + 2 + i * 14, s.cy * T + 10, 0, 0 m.swing, m.roll, m.hurt = 0, 0, 60 if m.hp <= 0 then m.hp = m.max // 2 end end
  if last then
    local hp = (300 + floor_n * 45) * (0.7 + level * 0.3) * (mode == 2 and 1.5 or 1)
    boss = {x = e.cx * T, y = e.cy * T, hp = hp, full = hp, t = 0, w = 22}
    mset(world, e.cx, e.y, STAIRS)
  else
    mset(world, e.cx, e.cy, STAIRS)
    local k = rooms[math.max(2, #rooms - rndi(1, 2))]
    put('sleutel', k.cx, k.cy)
  end
  local smith = rooms[rndi(1, 2)]
  put('smid', smith.x + 1, smith.y + 1, {cost = 60 + floor_n * 25})
  for i, r in ipairs(rooms) do
    if i > 1 then
      if not (last and i == #rooms) then
        for _ = 1, rndi(1, 2) + (floor_n + level) // 2 + (mode - 1) do
          local k = rndi(1, math.min(#MON, 2 + floor_n // 2))
          local d = MON[k]
          local hard = 1 + floor_n * 0.14 + level * 0.12
          foes[#foes + 1] = {k = k, x = (r.x + 0.5 + rnd(r.w - 1)) * T, y = (r.y + 0.5 + rnd(r.h - 1)) * T, hp = d.hp * hard, full = d.hp * hard, t = rndi(0, 100), vx = 0, vy = 0}
        end
      end
      if rnd() < 0.75 then put('kist', r.x + rndi(1, r.w - 2), r.y + rndi(1, r.h - 2)) end
      for _ = 1, rndi(1, 3) do put('pot', r.x + rndi(0, r.w - 1), r.y + (rnd() < 0.5 and 0 or r.h - 1)) end
      if floor_n > 2 and rnd() < 0.5 then for x = r.x + 2, r.x + r.w - 3 do if x ~= r.cx then mset(world, x, r.y + 1 + (i % 2) * (r.h - 3), SPIKE) end end end
    end
  end
  camx, camy, wait = men[1].x - 256, men[1].y - 130, 80
end
function init(m, l)
  mode, level, floor_n, gold, clock, shake = m, l, 1, 0, 0, 0
  men = {}
  for i = 1, m do men[i] = {i = i, hp = 110 - l * 10, max = 110 - l * 10, mana = 60, dmg = 10, arrows = 1, potions = 2, face = 0, dir = 1, run = 0} end
  build()
  music(84, 'D4 . F4 . E4 D4 C#4 . D4 . A3 . A#3 . A3 .', 'D2 . . . A2 . . . A#2 . . . A2 . . .')
end
local function open_(x, y, ghost) local c = mget(world, x // T, y // T, 0) return c == FLOOR or c == STAIRS or c == SPIKE or c == DOOR or (ghost and c ~= 255) end
local function go(o, vx, vy, r, ghost)
  local moved = true
  if open_(o.x + vx + sgn(vx) * r, o.y - r * 0.6, ghost) and open_(o.x + vx + sgn(vx) * r, o.y + r, ghost) then o.x = o.x + vx else moved = false end
  if open_(o.x - r * 0.8, o.y + vy + (vy > 0 and r or -r * 0.6), ghost) and open_(o.x + r * 0.8, o.y + vy + (vy > 0 and r or -r * 0.6), ghost) then o.y = o.y + vy else moved = false end
  return moved
end
local function sx(x) return x - camx end
local function sy(y) return y - camy + OY end
local function drop(x, y)
  local r = rnd()
  if r < 0.55 then for _ = 1, rndi(1, 3) do things[#things + 1] = {kind = 'goud', x = x + rnd(16) - 8, y = y + rnd(16) - 8} end
  elseif r < 0.68 then things[#things + 1] = {kind = 'hart', x = x, y = y} elseif r < 0.76 then things[#things + 1] = {kind = 'drank', x = x, y = y} end
end
local function slay(f)
  f.dead = true
  burst(sx(f.x), sy(f.y), 22, f.k and ({GREEN, RUST, WHITE, OLIVE, PURPLE})[f.k] or RED, 2.6, 30)
  sfx(3, 500, 80, 200, 0.4)
  gold = gold + (f.k and MON[f.k].xp // 4 or 200)
  drop(f.x, f.y)
end
local function strike(f, n, fromx, fromy)
  if f.dead then return end
  local crit = rnd() < 0.12
  n = math.floor(n * (0.85 + rnd(0.3)) * (crit and 2 or 1))
  f.hp, f.lit = f.hp - n, 6
  local d = dist(f.x, f.y, fromx, fromy) + 0.1
  if f.k then f.vx, f.vy = (f.x - fromx) / d * 3.4, (f.y - fromy) / d * 3.4 end
  note(f.x, f.y - 14, n, crit and YELLOW or WHITE)
  sfx(1, crit and 900 or 500, 200, 70, 0.4)
  if f.hp <= 0 then if f.k then slay(f) end end
end
local function hurt(m, n)
  if m.hurt > 0 or m.roll > 0 or m.hp <= 0 then return end
  n = math.max(1, math.floor(n * (0.7 + level * 0.2) * (1 + floor_n * 0.06)))
  m.hp, m.hurt = m.hp - n, 45
  shake = 8
  note(m.x, m.y - 16, '-' .. n, RED)
  sfx(2, 300, 100, 150, 0.5)
  if m.hp <= 0 then m.hp = 0 m.down_t = 600 burst(sx(m.x), sy(m.y), 40, m.i == 1 and P1 or P2, 3, 50) sfx(2, 500, 40, 700, 0.5) end
end
local function nearest(x, y) local b, bd for _, m in ipairs(men) do if m.hp > 0 then local d = dist(m.x, m.y, x, y) if not bd or d < bd then b, bd = m, d end end end return b, bd or 1e9 end
local function play_hero(m)
  m.hurt, m.swing, m.cool = math.max(0, m.hurt - 1), math.max(0, m.swing - 1), math.max(0, (m.cool or 0) - 1)
  m.mana = math.min(100, m.mana + 0.09)
  local x, y = stick(m.i)
  local go_ = math.abs(x) + math.abs(y) > 0.25
  if m.roll > 0 then
    m.roll = m.roll - 1
    go(m, math.cos(m.face) * 4.2, math.sin(m.face) * 4.2, 6)
  else
    if go_ then m.face = math.atan(y, x) m.run = m.run + 1 if math.abs(x) > 0.2 then m.dir = sgn(x) end end
    local v = m.swing > 6 and 0.7 or 1.75
    go(m, x * v, y * v, 6)
    if (btnp(L, m.i) or btnp(R, m.i)) and m.cool == 0 then m.roll, m.cool = 11, 34 sfx(3, 300, 500, 100, 0.3) end
  end
  if btnp(A, m.i) and m.swing == 0 then
    local shop
    for _, t in ipairs(things) do if t.kind == 'smid' and dist(t.x, t.y, m.x, m.y) < 24 then shop = t end end
    if shop then
      if gold >= shop.cost then
        gold = gold - shop.cost shop.cost = math.floor(shop.cost * 1.6)
        local k = rndi(1, 3)
        if k == 1 then m.dmg = m.dmg + 4 note(m.x, m.y - 20, tr'Scherper zwaard', YELLOW) elseif k == 2 then m.max = m.max + 25 m.hp = m.max note(m.x, m.y - 20, tr'Sterker harnas', YELLOW) else m.arrows = m.arrows + 1 note(m.x, m.y - 20, tr'Meer pijlen', YELLOW) end
        sfx(0, 500, 1500, 300, 0.4)
      else note(m.x, m.y - 20, tr'Te weinig goud', RED) sfx(2, 150, 100, 100, 0.3) end
    else
      m.swing, m.hitset = 15, {}
      sfx(3, 1800, 700, 90, 0.35)
    end
  end
  if m.swing > 3 then
    local ax, ay = m.x + math.cos(m.face) * 15, m.y + math.sin(m.face) * 15
    for _, f in ipairs(foes) do if not m.hitset[f] and dist(f.x, f.y, ax, ay) < 19 then m.hitset[f] = true strike(f, m.dmg, m.x, m.y) end end
    if boss and not m.hitset[boss] and dist(boss.x, boss.y, ax, ay) < 36 then m.hitset[boss] = true strike(boss, m.dmg, m.x, m.y) end
    each(things, function(t) if t.kind == 'pot' and dist(t.x, t.y, ax, ay) < 18 then burst(sx(t.x), sy(t.y), 10, RUST, 2, 20, 0.05) sfx(3, 900, 400, 80, 0.3) drop(t.x, t.y) return true end end)
  end
  if btnp(B, m.i) and m.mana >= 14 then
    m.mana = m.mana - 14
    for k = 1, m.arrows do
      local a = m.face + (k - (m.arrows + 1) / 2) * 0.2
      shots[#shots + 1] = {x = m.x, y = m.y - 2, vx = math.cos(a) * 5, vy = math.sin(a) * 5, by = m, t = 70, n = m.dmg * 0.9}
    end
    sfx(2, 900, 400, 120, 0.25)
  end
  if btnp(X, m.i) and m.potions > 0 and m.hp < m.max then m.potions = m.potions - 1 m.hp = math.min(m.max, m.hp + 50) note(m.x, m.y - 16, '+50', LIME) burst(sx(m.x), sy(m.y), 16, RED, 1.5, 30, -0.03) sfx(1, 400, 1000, 250, 0.4) end
  if mget(world, m.x // T, (m.y + 5) // T) == SPIKE and clock % 120 > 60 then hurt(m, 10) end
  each(things, function(t)
    if dist(t.x, t.y, m.x, m.y) < 15 then
      if t.kind == 'goud' then gold = gold + rndi(3, 6) + floor_n sfx(1, 1100, 1500, 50, 0.25) return true
      elseif t.kind == 'hart' then if m.hp < m.max then m.hp = math.min(m.max, m.hp + 20) note(m.x, m.y - 16, '+20', LIME) sfx(1, 600, 1000, 100, 0.4) return true end
      elseif t.kind == 'drank' then m.potions = m.potions + 1 sfx(1, 600, 1000, 100, 0.4) return true
      elseif t.kind == 'sleutel' then key = true note(m.x, m.y - 18, tr'Sleutel!', YELLOW) sfx(0, 600, 1400, 300, 0.4) return true
      elseif t.kind == 'kist' and not t.open then
        t.open = true
        burst(sx(t.x), sy(t.y), 20, YELLOW, 2, 30, 0.05) sfx(0, 400, 1200, 250, 0.4)
        local r = rnd()
        if r < 0.45 then for _ = 1, 6 do things[#things + 1] = {kind = 'goud', x = t.x + rnd(36) - 18, y = t.y + 12 + rnd(12)} end
        elseif r < 0.7 then m.potions = m.potions + 1 note(t.x, t.y - 14, tr'Drankje', LIME) elseif r < 0.86 then m.dmg = m.dmg + 2 note(t.x, t.y - 14, tr'Slag +2', YELLOW) else m.max = m.max + 10 m.hp = m.hp + 10 note(t.x, t.y - 14, tr'Leven +10', LIME) end
      end
    end
  end)
end
function update()
  clock = clock + 1
  if wait > 0 then wait = wait - 1 if wait > 40 then return end end
  local alive, ax, ay = 0, 0, 0
  for _, m in ipairs(men) do if m.hp > 0 then play_hero(m) alive = alive + 1 ax, ay = ax + m.x, ay + m.y end end
  for _, m in ipairs(men) do
    if m.hp <= 0 and alive > 0 then
      -- De ander kan helpen door even naast je te staan
      local o = men[3 - m.i]
      if o and dist(o.x, o.y, m.x, m.y) < 18 then m.help = (m.help or 0) + 1 if m.help > 100 then m.hp, m.help, m.hurt = m.max // 2, 0, 90 note(m.x, m.y - 16, tr'Weer op de been', LIME) sfx(1, 400, 1200, 300, 0.4) end else m.help = 0 end
    end
  end
  if alive == 0 then finish(tr'Verslagen', gold + (floor_n - 1) * 250, tr'Verdieping ' .. floor_n) return end
  if alive == 2 then
    -- Bij elkaar blijven: allebei in beeld
    local a, b = men[1], men[2]
    if math.abs(a.x - b.x) > 440 or math.abs(a.y - b.y) > 230 then local f = a.run < b.run and a or b local o = f == a and b or a f.x, f.y = o.x, o.y burst(sx(f.x), sy(f.y), 16, CYAN, 2, 20) end
  end
  camx = lerp(camx, clamp(ax / alive - 256, 0, MW * T - W), 0.1) camy = lerp(camy, clamp(ay / alive - 130, 0, MH * T - (H - OY)), 0.1)
  for _, m in ipairs(men) do
    if m.hp > 0 and mget(world, m.x // T, (m.y + 4) // T) == STAIRS then
      if (key or floor_n % 5 == 0) and not boss then
        floor_n = floor_n + 1
        sfx(0, 600, 200, 500, 0.4)
        if floor_n > 10 then finish(tr'De kerker is bevrijd!', gold + 5000) return end
        build() return
      elseif clock % 60 == 0 then note(m.x, m.y - 20, boss and tr'Eerst de baas!' or tr'Op slot: zoek de sleutel', ORANGE) end
    end
  end
  for y = -5, 5 do for x = -7, 7 do for _, m in ipairs(men) do if clock % 6 == m.i and x * x + y * y < 50 then mset(seen, m.x // T + x, m.y // T + y, 1) end end end end
  each(foes, function(f)
    if f.dead then return true end
    local d = MON[f.k]
    f.t = f.t + 1
    if f.lit then f.lit = f.lit - 1 if f.lit <= 0 then f.lit = nil end end
    if math.abs(f.vx) + math.abs(f.vy) > 0.2 then go(f, f.vx, f.vy, 6, d.ghost) f.vx, f.vy = f.vx * 0.8, f.vy * 0.8 end
    local m, dd = nearest(f.x, f.y)
    if m and dd < 190 then
      f.awake = true
      local vx, vy = (m.x - f.x) / dd, (m.y - f.y) / dd
      local v = d.v
      if d.hop then v = f.t % 50 < 22 and d.v * 2 or 0 end
      if d.charge and f.t % 170 > 130 then v = f.t % 170 > 145 and 2.7 or 0 if f.t % 170 == 146 then f.cx, f.cy = vx, vy end if v > 0 and f.cx then vx, vy = f.cx, f.cy end end
      if d.shoot then
        if dd < 90 then vx, vy = -vx * 0.6, -vy * 0.6 elseif dd < 130 then v = 0 end
        if f.t % d.shoot == 0 then shots[#shots + 1] = {x = f.x, y = f.y, vx = (m.x - f.x) / dd * 2.6, vy = (m.y - f.y) / dd * 2.6, t = 120, foe = true, n = d.dmg} sfx(2, 500, 300, 80, 0.2) end
      end
      if not go(f, vx * v, vy * v, 6, d.ghost) and f.t % 30 < 15 then go(f, vy * v, -vx * v, 6, d.ghost) end
      f.dir = vx < 0 and 1 or 0
      if dd < 13 then hurt(m, d.dmg) end
    elseif f.t % 90 < 30 then local a = (f.t // 90 + f.k) * 2.4 go(f, math.cos(a) * 0.4, math.sin(a) * 0.4, 6) end
  end)
  -- Monsters duwen elkaar opzij
  for i = 1, #foes do local a, b = foes[i], foes[i % #foes + 1] if a ~= b then local d = dist(a.x, a.y, b.x, b.y) if d < 13 and d > 0.1 then go(a, (a.x - b.x) / d * 0.6, (a.y - b.y) / d * 0.6, 6) end end end
  if boss then
    local b = boss
    b.t = b.t + 1
    if b.lit then b.lit = b.lit - 1 if b.lit <= 0 then b.lit = nil end end
    local m, dd = nearest(b.x, b.y)
    if m and dd < 260 then
      local r = b.t % 420
      if r < 180 then go(b, (m.x - b.x) / dd * 0.85, (m.y - b.y) / dd * 0.85, 14)
      elseif r < 280 then if r % 24 == 0 then for k = 0, 9 do local a = k * TAU / 10 + b.t shots[#shots + 1] = {x = b.x, y = b.y, vx = math.cos(a) * 2, vy = math.sin(a) * 2, t = 140, foe = true, n = 11, big = true} end sfx(2, 300, 150, 150, 0.4) end
      elseif r < 310 then b.cx, b.cy = (m.x - b.x) / dd, (m.y - b.y) / dd
      elseif r < 360 then go(b, b.cx * 3.6, b.cy * 3.6, 14) burst(sx(b.x), sy(b.y + 14), 1, GREY, 1, 20)
      elseif r == 361 and #foes < 5 then for k = 1, 2 do foes[#foes + 1] = {k = 1, x = b.x + k * 10, y = b.y + 20, hp = 16, full = 16, t = 0, vx = rnd(4) - 2, vy = 2} end end
      if dd < 26 then hurt(m, 16) end
    end
    if b.hp <= 0 then for _ = 1, 5 do burst(sx(b.x) + rnd(30) - 15, sy(b.y) + rnd(30) - 15, 25, pick({RED, ORANGE, YELLOW}), 3, 60) end slay(b) for _ = 1, 14 do things[#things + 1] = {kind = 'goud', x = b.x + rnd(60) - 30, y = b.y + rnd(40) - 20} end boss = nil key = true shake = 25 sfx(3, 400, 30, 1200, 0.8) end
  end
  each(shots, function(s)
    s.x, s.y, s.t = s.x + s.vx, s.y + s.vy, s.t - 1
    if s.t <= 0 or not open_(s.x, s.y) then burst(sx(s.x), sy(s.y), 4, s.foe and RED or CYAN, 1, 12) return true end
    if s.foe then for _, m in ipairs(men) do if m.hp > 0 and dist(m.x, m.y, s.x, s.y) < 9 and m.roll == 0 then hurt(m, s.n) return true end end
    else
      for _, f in ipairs(foes) do if not f.dead and dist(f.x, f.y, s.x, s.y) < 11 then strike(f, s.n, s.x - s.vx * 4, s.y - s.vy * 4) return true end end
      if boss and dist(boss.x, boss.y, s.x, s.y) < 24 then strike(boss, s.n, s.x, s.y) return true end
    end
  end)
  each(texts, function(t) t.t, t.y = t.t - 1, t.y - 0.5 return t.t <= 0 end)
end
local function make_tiles()
  tiles = {}
  local c = ({{SLATE, DARK, MAUVE}, {MUD, BROWN, GOLD}, {INDIGO, NAVY, SKY}, {PLUM, NAVY, CORAL}, {OLIVE, SLATE, LIME}})[(floor_n - 1) % 5 + 1]
  local function keep(k) tiles[k] = grab(0, 0, T, T) end
  local fl = mixc(c[1], BLACK, 0.35)
  local function floor() cls(fl) rect(0, 0, T, T, mixc(fl, BLACK, 0.25)) for i = 0, 4 do pset(3 + i * 7 % 15, 4 + i * 5 % 13, mixc(fl, WHITE, 0.12)) end end
  floor() keep(FLOOR)
  cls(BLACK) for y = 0, 3 do for x = -1, 2 do local k = (x * 3 + y * 5) % 4 * 0.05 box(x * 10 + y % 2 * 5 + 0.5, y * 5 + 0.5, 9, 4, mixc(c[2], WHITE, k + 0.12), 1) box(x * 10 + y % 2 * 5 + 0.5, y * 5 + 1.5, 9, 3, mixc(c[2], WHITE, k), 1) end end grad(0, 0, T, 6, mixc(c[2], c[3], 0.6), mixc(c[2], c[3], 0.25)) rectf(0, 6, T, 1, BLACK, 0.6) keep(WALL)
  floor() for i = 0, 4 do rectf(2 + i * 2, 2 + i * 3, 16 - i * 4, 3, mixc(SILVER, BLACK, i * 0.2)) end keep(STAIRS)
  floor() for y = 0, 1 do for x = 0, 1 do circf(5 + x * 9, 6 + y * 8, 2, BLACK) end end keep(SPIKE)
end
function draw()
  if not tiles then make_tiles() small = nil end
  -- Het kaartje tekenen kost veel tijd en verandert langzaam
  if not boss and (not small or clock % 30 == 0) then
    cls(CLEAR)
    for y = 0, MH - 1 do for x = 0, MW - 1 do if mget(seen, x, y) == 1 then local c = mget(world, x, y) if c ~= VOID and c ~= WALL then pset(x, y, c == STAIRS and YELLOW or GREY) end end end end
    small = grab(0, 0, MW, MH, true)
  end
  cls(BLACK)
  -- Hier en niet in update: ook achter het eindscherm moet het schudden ophouden
  shake = math.max(0, shake - 1)
  local cx, cy = math.floor(camx) + (shake > 0 and rndi(-2, 2) or 0), math.floor(camy) + (shake > 0 and rndi(-2, 2) or 0)
  cam(cx, cy - OY)
  mdraw(world, tiles, 0, 0, T)
  if clock % 120 > 55 then
    for y = cy // T, cy // T + 14 do for x = cx // T, cx // T + 26 do if mget(world, x, y, 0) == SPIKE then local u = clock % 120 > 60 and 7 or 3 for a = 0, 1 do for b = 0, 1 do tri(x * T + 3 + a * 9, y * T + 8 + b * 8, x * T + 8 + a * 9, y * T + 8 + b * 8, x * T + 5 + a * 9, y * T + 8 + b * 8 - u, SILVER) end end end end end
  end
  for _, m in ipairs(men) do if m.hp > 0 then glow(m.x, m.y, 74 + math.sin(clock * 0.13) * 2, ORANGE, 0.26) end end
  for _, t in ipairs(things) do
    local x, y = t.x, t.y
    if t.kind == 'goud' or t.kind == 'sleutel' then glow(x, y, 13, YELLOW, 0.45) elseif t.kind == 'hart' or t.kind == 'drank' then glow(x, y, 14, CORAL, 0.4) elseif t.kind == 'smid' then glow(x, y, 30, ORANGE, 0.4) end
    if t.kind == 'goud' then ball(x, y, 3.5, GOLD)
    elseif t.kind == 'hart' then circf(x - 2, y - 1, 3, RED) circf(x + 3, y - 1, 3, RED) tri(x - 5, y, x + 6, y, x, y + 6, RED)
    elseif t.kind == 'drank' then rectf(x - 1, y - 6, 3, 4, SILVER) ball(x, y + 1, 4.5, CORAL)
    elseif t.kind == 'sleutel' then local b = math.sin(clock * 0.1) * 2 circ(x - 4, y + b, 4, YELLOW) circ(x - 4, y + b, 3, YELLOW) rectf(x, y - 1 + b, 9, 2, YELLOW) rectf(x + 5, y + b, 2, 4, YELLOW)
    elseif t.kind == 'pot' then box(x - 6, y - 5, 12, 12, RUST, 4) rectf(x - 4, y - 7, 8, 3, TAN)
    elseif t.kind == 'kist' then box(x - 8, y - 6, 17, 13, BROWN, 3) if t.open then rectf(x - 6, y - 4, 13, 4, BLACK) else rectf(x - 8, y - 1, 17, 2, GOLD) rectf(x - 1, y - 2, 3, 4, YELLOW) end
    elseif t.kind == 'smid' then rectf(x - 8, y + 1, 17, 5, SILVER) rectf(x - 3, y + 6, 7, 4, GREY) line(x, y - 2, x + 7, y - 10, TAN, 2) rectf(x + 3, y - 14, 9, 5, GREY) text(t.cost, x, y + 11, gold >= t.cost and YELLOW or GREY, 1, 1) end
  end
  for _, f in ipairs(foes) do
    local h = MON[f.k].hop and f.awake and f.t % 50 < 22 and math.sin(f.t % 50 / 22 * PI) * 8 or 0
    circf(f.x, f.y + 7, 5, BLACK, 0.45)
    if not MON[f.k].ghost or clock % 3 > 0 then spr(MON[f.k].s, f.x - 6, f.y - 6 - h, f.dir or 0, 1, f.lit and WHITE or (MON[f.k].charge and f.t % 170 > 130 and f.t % 170 < 146 and f.t % 6 < 3 and RED) or nil) end
    if f.hp < f.full then rectf(f.x - 7, f.y - 11, 14, 2, BLACK) rectf(f.x - 7, f.y - 11, math.max(0, 14 * f.hp / f.full), 2, RED) end
  end
  if boss then glow(boss.x, boss.y, 70, RED, 0.35) circf(boss.x, boss.y + 24, 18, BLACK, 0.45) spr(BOSS, boss.x - 24, boss.y - 24, 0, 3, boss.lit and WHITE or nil) end
  for _, m in ipairs(men) do
    if m.hp > 0 then
      circf(m.x, m.y + 7, 5, BLACK, 0.45)
      if m.roll > 0 then sprr(HERO[m.i][1], m.x, m.y, m.roll * 0.57 * m.dir)
      elseif m.hurt % 6 < 4 then spr(HERO[m.i][m.run // 8 % 2 + 1], m.x - 6, m.y - 7, m.dir < 0 and 1 or 0) end
      if m.swing > 0 then
        local a = m.face + (m.swing - 8) * -0.17 * m.dir
        local c, s = math.cos(a), math.sin(a) line(m.x + c * 8, m.y + s * 8, m.x + c * 21, m.y + s * 21, WHITE, 2) line(m.x + c * 5, m.y + s * 5, m.x + c * 9, m.y + s * 9, GOLD, 3)
        if m.swing > 4 then for k = 1, 3 do local b = a + k * 0.17 * m.dir line(m.x + math.cos(b) * 11, m.y + math.sin(b) * 11, m.x + math.cos(b) * 21, m.y + math.sin(b) * 21, ICE, 3, 0.5 - k * 0.13) end end
      end
    else line(m.x - 6, m.y + 4, m.x + 6, m.y + 4, m.i == 1 and P1 or P2, 5) circf(m.x - 8, m.y + 3, 4, SILVER) if (m.help or 0) > 0 then rectf(m.x - 10, m.y - 8, 20 * m.help / 100, 3, LIME) end end
  end
  for _, s in ipairs(shots) do if s.foe then orb(s.x, s.y, s.big and 4 or 3, RED) else line(s.x, s.y, s.x - s.vx * 1.6, s.y - s.vy * 1.6, TAN, 2) circf(s.x, s.y, 1, WHITE) end end
  for _, t in ipairs(texts) do text(t.s, t.x, t.y, t.c, 1, 1, BLACK) end
  cam()
  parts()
  hud(OY)
  for i, m in ipairs(men) do
    local x = i == 1 and 6 or 330
    rectf(x, 4, 90, 7, DARK) rectf(x, 4, 90 * m.hp / m.max, 7, m.hp < m.max * 0.3 and RED or i == 1 and P1 or P2) text(m.hp, x + 45, 2, WHITE, 1, 1, BLACK)
    rectf(x, 14, 90, 3, DARK) rectf(x, 14, 0.9 * m.mana, 3, CYAN)
    circf(x + 100, 12, 4, CORAL) text(m.potions, x + 108, 5, WHITE) text(tr'Z' .. m.dmg, x + 124, 5, SILVER)
  end
  circf(204, 11, 4, GOLD) text(gold, 212, 5, YELLOW) text(tr'Laag ' .. floor_n, 256, 5, WHITE)
  if key then circ(306, 9, 3, YELLOW) rectf(309, 8, 8, 2, YELLOW) end
  if boss then local m, d = nearest(boss.x, boss.y) if d < 280 then rectf(106, 284, 300, 8, BLACK) rectf(107, 285, 298 * math.max(0, boss.hp) / boss.full, 6, RED) ctext(tr'Kerkerheer', 270, WHITE, 1, BLACK) end end
  -- Kaartje rechtsonder
  if not boss then
    spr(small, W - MW - 6, H - MH - 4)
    for _, m in ipairs(men) do rectf(W - MW - 7 + m.x // T, H - MH - 5 + m.y // T, 2, 2, m.i == 1 and P1 or P2) end
  end
  if wait > 0 then ctext(tr'Verdieping ' .. floor_n, 110, WHITE, 3, BLACK) end
end
