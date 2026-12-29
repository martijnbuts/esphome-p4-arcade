-- titel: Stenenbreker
-- titel.en: Brick Breaker
-- tekst: Breek alle stenen. Vang krachten: meer ballen, lasers, een breed bat en meer.
-- tekst.en: Break all bricks. Catch powers: more balls, lasers, a wide bat and more.
-- icoon: rr55889a rr55889a ........ ...l.... .....l.. ........ ..iiii.. ........
-- kleur: 16
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Beweeg het bat met de stick of pijltjes. A schiet de bal weg en vuurt de laser af.'] = 'Move the bat with the stick or arrows. A launches the ball and fires the laser.',
  ['Grijze stenen moet je vaker raken, gouden stenen gaan niet stuk.'] = 'Grey bricks need more hits, golden bricks do not break.',
  ['Met z\'n tweeën: ieder een eigen bat, samen de levens. Er zijn 12 velden.'] = 'With two: a bat each, shared lives. There are 12 fields.',
  ['Alle velden klaar!'] = 'All fields done!',
  ['Veld '] = 'Field ',
  ['A: schiet de bal weg'] = 'A: launch the ball',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers samen'}, players = {1, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 1,
  help = {tr'Beweeg het bat met de stick of pijltjes. A schiet de bal weg en vuurt de laser af.',
    tr'Grijze stenen moet je vaker raken, gouden stenen gaan niet stuk.',
    tr'Met z\'n tweeën: ieder een eigen bat, samen de levens. Er zijn 12 velden.'}}
local LEVELS = {
  'rrrrrrrrrrrrrr 55555555555555 88888888888888 aaaaaaaaaaaaaa iiiiiiiiiiiiii',
  '......rr...... .....r55r..... ....r5885r.... ...r58aa85r... ..r58aiia85r.. .r58ai##ia85r.',
  'i.i.i.i.i.i.i. .q.q.q.q.q.q.q i.i.i.i.i.i.i. .q.q.q.q.q.q.q a.a.a.a.a.a.a. .8.8.8.8.8.8.8',
  '##############  rrrrrr..rrrrrr 5....5..5....5 5.88.5..5.88.5 5....5..5....5 555555..555555',
  '..t........t.. ...t......t... ..tttttttttt.. .tt.tttttt.tt. tttttttttttttt t.tttttttttt.t t.t........t.t ...ttt..ttt...',
  'Grrrr....rrrrG .5555....5555. ..888....888.. ...aa....aa... ....i....i.... .....####.....',
  'jjjjjjjjjjjjjj j............j j.8888888888.j j.8........8.j j.8.rr..rr.8.j j.8........8.j j.8888888888.j jj..........jj',
  'G.G.G.G.G.G.G. rrrrrrrrrrrrrr .G.G.G.G.G.G.G 55555555555555 G.G.G.G.G.G.G. 88888888888888',
  '.....llll..... ...llllllll... ..ll0llll0ll.. ..llllllllll.. ..ll.llll.ll.. ...ll....ll... .....llll..... #............#',
  '#a#a#a#a#a#a#a a#a#a#a#a#a#a# ............... iiiiiiiiiiiiii .............. qqqqqqqqqqqqqq',
  'rG5G8GaGiGqGtG rG5G8GaGiGqGtG .............. ##.########.## .............. t.t.t.t.t.t.t. .t.t.t.t.t.t.t',
  '######..###### #rrrr....rrrr# #r55r.GG.r55r# #r58r.GG.r58r# #r55r.GG.r55r# #rrrr....rrrr# ######..######'}
local BWD, BHT, TOP = 34, 14, 34
local bricks, bats, balls, drops, shots, stage, lives, score, level, clock, shake, count, wait
local KINDS = {{'B', LIME}, {'3', CYAN}, {'L', CORAL}, {'T', SKY}, {'+', PINK}, {'V', ORANGE}, {'S', PURPLE}}

local function load_stage()
  bricks, drops, shots, balls, count = {}, {}, {}, {}, 0
  local y = 0
  for r in LEVELS[(stage - 1) % #LEVELS + 1]:gmatch('%S+') do
    for x = 0, math.min(13, #r - 1) do
      local c = r:sub(x + 1, x + 1)
      if c ~= '.' then
        local b = {x = 18 + x * BWD, y = TOP + y * BHT, w = BWD - 2, h = BHT - 2, hits = 1}
        if c == '#' then b.hits = 2 + (stage > 6 and 1 or 0) b.color = GREY
        elseif c == 'G' then b.hits = 999 b.color = GOLD
        else b.color = tonumber(c, 36) or WHITE end
        if b.hits < 99 then count = count + 1 end
        bricks[#bricks + 1] = b
      end
    end
    y = y + 1
  end
  wait = 70
end
local function serve()
  local b = bats[rndi(1, #bats)]
  balls[1] = {x = b.x, y = b.y - 6, vx = 0, vy = 0, stuck = b, off = 0}
end
function init(m, l)
  shield = nil
  level, stage, lives, score, clock, shake = l, 1, 4 - (l == 3 and 1 or 0), 0, 0, 0
  bats = {{player = 1, x = m == 1 and 256 or 160, y = 284, w = 60, color = P1}}
  if m == 2 then bats[2] = {player = 2, x = 350, y = 284, w = 60, color = P2} end
  load_stage() serve()
  music(120, 'C5 E5 G5 E5 F5 A5 G5 . E5 G5 C5 E5 D5 F5 E5 .', 'C3 . C3 . F2 . G2 . C3 . A2 . D3 . G2 .')
end
local function ball_speed() return 2.6 + level * 0.35 + math.min(1.4, stage * 0.12) end
local function hit_brick(b, i, damage)
  b.hits = b.hits - damage
  b.lit = 5
  if b.hits > 900 then sfx(1, 1500, 1300, 40, 0.3) return end
  if b.hits > 0 then sfx(0, 300, 260, 40, 0.3) return end
  bricks[i] = bricks[#bricks] bricks[#bricks] = nil
  count = count - 1
  score = score + 10 * stage
  burst(b.x + 16, b.y + 6, 8, b.color, 2, 30, 0.08)
  sfx(0, 500 + (clock % 5) * 60, 700, 50, 0.3)
  if rnd() < 0.17 then drops[#drops + 1] = {x = b.x + 16, y = b.y, kind = rnd() < 0.08 and 5 or pick({1, 1, 2, 2, 3, 4, 6, 7})} end
end
local function give(bat, k)
  sfx(1, 500, 1500, 200, 0.5)
  score = score + 50
  if k == 1 then bat.wide = 900
  elseif k == 2 then
    local n = #balls
    for i = 1, n do
      if #balls < 24 then
        local o = balls[i]
        for s = -1, 1, 2 do balls[#balls + 1] = {x = o.x, y = o.y, vx = o.vx * 0.8 + s, vy = o.vy ~= 0 and o.vy or -3} end
      end
    end
  elseif k == 3 then bat.laser = 600
  elseif k == 4 then for _, b in ipairs(balls) do b.slow = 400 end
  elseif k == 5 then lives = lives + 1
  elseif k == 6 then for _, b in ipairs(balls) do b.fire = 300 end
  else shield = 700 end
end
function update()
  clock = clock + 1
  if wait > 0 then wait = wait - 1 end
  if shield then shield = shield - 1 if shield <= 0 then shield = nil end end
  for _, b in ipairs(bats) do
    local x = stick(b.player)
    b.v = lerp(b.v or 0, x * 7, 0.4)
    local target = b.wide and 90 or 60 - level * 4
    b.w = lerp(b.w, target, 0.2)
    b.x = clamp(b.x + b.v, 8 + b.w / 2, W - 8 - b.w / 2)
    if b.wide then b.wide = b.wide - 1 if b.wide == 0 then b.wide = nil end end
    if b.laser then
      b.laser = b.laser - 1
      if btn(A, b.player) and clock % 14 == 0 then
        shots[#shots + 1] = {x = b.x - b.w / 2 + 4, y = b.y} shots[#shots + 1] = {x = b.x + b.w / 2 - 4, y = b.y}
        sfx(2, 1200, 400, 80, 0.2)
      end
      if b.laser == 0 then b.laser = nil end
    end
  end
  if #bats == 2 then
    local a, b = bats[1], bats[2]
    local over = (a.w + b.w) / 2 + 2 - math.abs(a.x - b.x)
    if over > 0 then
      local d = a.x < b.x and 1 or -1
      a.x, b.x = clamp(a.x - over / 2 * d, 8 + a.w / 2, W - 8 - a.w / 2), clamp(b.x + over / 2 * d, 8 + b.w / 2, W - 8 - b.w / 2)
    end
  end
  for i = #balls, 1, -1 do
    local b = balls[i]
    if b.stuck then
      local bat = b.stuck
      b.x, b.y = bat.x + b.off, bat.y - 6
      if wait == 0 and (btnp(A, bat.player) or btnp(UP, bat.player)) then
        b.stuck = nil
        b.vx, b.vy = (rnd() - 0.5) * 2 + bat.v * 0.2, -ball_speed()
        sfx(1, 400, 800, 80, 0.4)
      end
    else
      if b.slow then b.slow = b.slow - 1 if b.slow <= 0 then b.slow = nil end end
      if b.fire then b.fire = b.fire - 1 if b.fire <= 0 then b.fire = nil end burst(b.x, b.y, 1, ORANGE, 0.5, 12) end
      local want = ball_speed() * (b.slow and 0.6 or 1)
      local v = math.sqrt(b.vx * b.vx + b.vy * b.vy)
      if v < 0.1 then b.vy = -1 v = 1 end
      b.vx, b.vy = b.vx / v * want, b.vy / v * want
      if math.abs(b.vy) < want * 0.22 then b.vy = (b.vy < 0 and -1 or 1) * want * 0.22 end
      for _ = 1, 2 do
        b.x = b.x + b.vx / 2
        local bounced
        if b.x < 11 then b.x = 11 b.vx = math.abs(b.vx) sfx(1, 250, 250, 20, 0.2) elseif b.x > W - 11 then b.x = W - 11 b.vx = -math.abs(b.vx) sfx(1, 250, 250, 20, 0.2) end
        for j = #bricks, 1, -1 do
          local k = bricks[j]
          if b.x + 3 > k.x and b.x - 3 < k.x + k.w and b.y + 3 > k.y and b.y - 3 < k.y + k.h then
            if not b.fire or k.hits > 900 then b.vx = b.x < k.x + k.w / 2 and -math.abs(b.vx) or math.abs(b.vx) b.x = b.x + b.vx / 2 end
            hit_brick(k, j, b.fire and 9 or 1) bounced = true break
          end
        end
        b.y = b.y + b.vy / 2
        if b.y < 29 then b.y = 29 b.vy = math.abs(b.vy) sfx(1, 250, 250, 20, 0.2) end
        for j = #bricks, 1, -1 do
          local k = bricks[j]
          if not bounced and b.x + 3 > k.x and b.x - 3 < k.x + k.w and b.y + 3 > k.y and b.y - 3 < k.y + k.h then
            if not b.fire or k.hits > 900 then b.vy = b.y < k.y + k.h / 2 and -math.abs(b.vy) or math.abs(b.vy) b.y = b.y + b.vy / 2 end
            hit_brick(k, j, b.fire and 9 or 1) break
          end
        end
      end
      for _, bat in ipairs(bats) do
        if b.vy > 0 and b.y > bat.y - 7 and b.y < bat.y + 6 and math.abs(b.x - bat.x) < bat.w / 2 + 4 then
          local a = (b.x - bat.x) / (bat.w / 2) * 1.05
          b.vx, b.vy = math.sin(a) * want + bat.v * 0.12, -math.cos(a) * want
          b.y = bat.y - 7
          sfx(1, 350, 500, 50, 0.4)
        end
      end
      if shield and b.y > 292 and b.vy > 0 then b.vy = -b.vy b.y = 292 sfx(1, 700, 900, 60, 0.4) end
      if b.y > H + 6 then table.remove(balls, i) end
    end
  end
  each(shots, function(s)
    s.y = s.y - 7
    if s.y < 28 then return true end
    for j = #bricks, 1, -1 do
      local k = bricks[j]
      if s.x > k.x and s.x < k.x + k.w and s.y > k.y and s.y < k.y + k.h then hit_brick(k, j, 1) return true end
    end
  end)
  each(drops, function(d)
    d.y = d.y + 1.6
    for _, bat in ipairs(bats) do
      if d.y > bat.y - 10 and d.y < bat.y + 8 and math.abs(d.x - bat.x) < bat.w / 2 + 8 then give(bat, d.kind) return true end
    end
    return d.y > H
  end)
  if count <= 0 then
    stage = stage + 1
    score = score + 500
    sfx(0, 400, 1600, 500, 0.5)
    if stage > #LEVELS then finish(tr'Alle velden klaar!', score + lives * 1000) return end
    load_stage() serve()
  elseif #balls == 0 then
    lives = lives - 1
    shake = 15
    sfx(2, 300, 60, 500, 0.5)
    if lives <= 0 then finish(tr'Einde', score, tr'Veld ' .. stage) else for _, b in ipairs(bats) do b.wide, b.laser = nil, nil end serve() end
  end
end
local back, back_of
function draw()
  if back_of ~= stage then
    cls(NAVY)
    grad(0, 24, W, H - 24, mixc(({OCEAN, PURPLE, TEAL, PLUM})[stage % 4 + 1], BLACK, 0.5), BLACK)
    glow(W / 2, 40, 260, ({OCEAN, PURPLE, TEAL, PLUM})[stage % 4 + 1], 0.35)
    back, back_of = grab(), stage
  end
  spr(back, 0, 0)
  -- Aftellen in draw: ook achter het eindscherm moet het schudden ophouden
  if shake > 0 then shake = shake - 1 cam(rndi(-3, 3), rndi(-2, 2)) end
  rectf(0, 24, 8, H, SLATE) rectf(W - 8, 24, 8, H, SLATE) rectf(7, 26, 1, H, GREY) rectf(W - 8, 26, 1, H, GREY)
  for _, b in ipairs(bricks) do
    local c = b.color
    if b.lit then b.lit = b.lit - 1 if b.lit <= 0 then b.lit = nil end c = WHITE end
    box(b.x + 1, b.y + 2, b.w, b.h, BLACK, 3, 0.4)
    box(b.x, b.y, b.w, b.h, mixc(c, BLACK, 0.35), 3)
    box(b.x, b.y, b.w, b.h - 1.5, c, 3)
    box(b.x + 2, b.y + 1, b.w - 4, 2.5, WHITE, 1, 0.4)
    if b.hits > 1 and b.hits < 99 then rect(b.x + 3, b.y + 3, b.w - 6, b.h - 6, SILVER) end
  end
  for _, d in ipairs(drops) do glow(d.x, d.y, 22, KINDS[d.kind][2], 0.5) box(d.x - 9, d.y - 7, 18, 14, KINDS[d.kind][2], 6) box(d.x - 6, d.y - 6, 12, 3, WHITE, 1, 0.4) text(KINDS[d.kind][1], d.x, d.y - 6, BLACK, 1, 1) end
  for _, s in ipairs(shots) do box(s.x - 3, s.y - 7, 6, 13, CORAL, 3, 0.35) rectf(s.x - 1, s.y - 5, 2, 9, CORAL) end
  if shield then rectf(8, 296, W - 16, 2, shield < 120 and clock % 10 < 5 and NAVY or PURPLE) end
  for _, b in ipairs(bats) do
    glow(b.x, b.y + 2, b.w * 0.8, b.color, 0.35)
    box(b.x - b.w / 2, b.y - 4, b.w, 10, mixc(b.color, BLACK, 0.35), 5)
    box(b.x - b.w / 2, b.y - 4, b.w, 8.5, b.color, 4)
    box(b.x - b.w / 2 + 5, b.y - 3, b.w - 10, 2, WHITE, 1, 0.7)
    if b.laser then rectf(b.x - b.w / 2 + 2, b.y - 8, 4, 5, CORAL) rectf(b.x + b.w / 2 - 6, b.y - 8, 4, 5, CORAL) end
  end
  for _, b in ipairs(balls) do glow(b.x, b.y, 18, b.fire and ORANGE or SKY, 0.6) ball(b.x, b.y, 4, b.fire and ORANGE or ICE) end
  parts()
  cam()
  hud(24)
  text(tr'Punten ' .. score, 8, 6, WHITE)
  ctext(tr'Veld ' .. stage, 6, SILVER)
  for i = 1, lives do ball(W - i * 13, 11, 4, CORAL) end
  if wait > 0 then ctext(tr'Veld ' .. stage, 180, YELLOW, 3, BLACK) elseif balls[1] and balls[1].stuck then ctext(tr'A: schiet de bal weg', 230, SILVER) end
end
