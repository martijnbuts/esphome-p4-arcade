-- titel: Kristalgrot
-- titel.en: Crystal Cave
-- tekst: Ren, spring en stamp door 12 grotten en verzamel alle kristallen.
-- tekst.en: Run, jump and stomp through 12 caves and collect all crystals.
-- icoon: ...jj... ..jllj.. .jljjjj. jljjjjjj jjjjjjjg .jjjjgg. ..jjgg.. ...gg...
-- kleur: 26
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Lopen met de stick, A = springen (ook tegen een muur), B = rennen.'] = 'Walk with the stick, A = jump (off walls too), B = run.',
  ['Spring op vijanden om ze te verslaan. Stekels en lava zijn gevaarlijk.'] = 'Jump on enemies to beat them. Spikes and lava are dangerous.',
  ['Met z\'n tweeën: wie ver achter raakt komt in een bel terug. 100 kristallen = leven.'] = 'With two: if you fall behind you come back in a bubble. 100 crystals = a life.',
  ['Grot '] = 'Cave ',
  ['Alle grotten ontdekt!'] = 'All caves explored!',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers samen'}, players = {1, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 1,
  help = {tr'Lopen met de stick, A = springen (ook tegen een muur), B = rennen.',
    tr'Spring op vijanden om ze te verslaan. Stekels en lava zijn gevaarlijk.',
    tr'Met z\'n tweeën: wie ver achter raakt komt in een bel terug. 100 kristallen = leven.'}}
local T, MH = 16, 17
-- Stukken van 16 breed: # grond, = platform (van onderaf door), ^ stekels, o kristal, e wandelaar, f vlieger,
-- ? kist, ~ lava, | ladder, B veer, h hoge grond met rand
local CHUNKS = {
  {'................', '................', '................', '................', '......ooo.......', '.....=====......', '................', '.o............o.', '................', '..?.........?...', '................', '................', '......e.....e...'},
  {'................', '................', '..........ooo...', '.........=====..', '................', '....ooo.........', '...=====........', '................', '.........ooo....', '........=====...', '................', '..e.............', '......^^^.......'},
  {'................', '................', '................', '.......f........', '................', '......oooo......', '................', '......====......', '................', '...##......##...', '...##......##...', '..####....####..', '.######~~######.', gap = '.######~~######.'},
  {'................', '................', '................', '......o..o......', '.....======.....', '.....#....#.....', '.....#.oo.#.....', '.....#.oo.#.....', '.....======.....', '................', '..==........==..', '................', '.....e....e.....'},
  {'................', '................', '.............oo.', '............====', '................', '........oo......', '.......====.....', '................', '...oo...........', '..====..........', '................', '................', '......~~~~~~....', gap = '######~~~~~~####'},
  {'................', '................', '......f.........', '................', '..o..o..o..o....', '................', '..##..##..##....', '................', '................', '................', '................', '................', '..~~~~~~~~~~~~..', gap = '##~~~~~~~~~~~~##', pads = true},
  {'................', '................', '................', '................', '..........oo....', '.........####...', '.........#......', '......####......', '......#.....e...', '...####...####..', '...#......#.....', '####......#.....', '##........#..B..'},
  {'................', '................', '...?....?....?..', '................', '................', '................', '...ooo....ooo...', '..=====..=====..', '................', '................', '................', '.....^....^.....', '..e.....e.......'},
  {'................', '......oooo......', '.....======.....', '................', '................', '..f.............', '................', '.====......====.', '................', '................', '.......B........', '......###.......', '..^^..###..^^...'},
  {'................', '................', '................', '.............f..', '....o...........', '...###....o.....', '...###...###....', '...###...###..o.', '...###...###..##', '...###...###..##', '...###...###..##', '...###...###..##', '^^^###^^^###^^##'}}
local THEME = {{INDIGO, NAVY, RUST, GREEN}, {TEAL, NAVY, SLATE, CYAN}, {PLUM, BLACK, BROWN, ORANGE}, {OCEAN, INDIGO, GREY, WHITE}}
local world, MW, men, foes, bits, camx, stage, clock, gems, lives, score, level, mode, wait, goal, tiles, boxes, bubble, cols
local function body(c, d) return {
  sprite('...qqqq... ..qqqqqq.. ..q7777q.. ..717717.. ..777777.. ...7777... ..aaaaaa.. .7aaaaaa7. .7aaaaaa7. ..aaaaaa.. ..bb..bb.. ..bb..bb.. .11....11.', {[10] = c, [11] = d, [26] = d}),
  sprite('...qqqq... ..qqqqqq.. ..q7777q.. ..717717.. ..777777.. ...7777... ..aaaaaa7. .7aaaaaa.. 7.aaaaaa.. ..aaaaaa.. ..bbb.bb.. .bb....bb. 11......11', {[10] = c, [11] = d, [26] = d}),
  sprite('...qqqq... ..qqqqqq.. ..q7777q.7 ..717717.7 ..777777a. ...7777aa. .aaaaaaa.. a.aaaaaa.. 7.aaaaaa.. ..aaaaaa.. .bbb..bbb. .b......b. 11......11', {[10] = c, [11] = d, [26] = d})} end
local LOOK = {body(SKY, OCEAN), body(ORANGE, RUST)}
local WALK = sprite('...rrrrrr... ..rrrrrrrr.. .rrllrrllrr. .rl1rrl1rrr. rrrrrrrrrrrr rr11111111rr .rrrrrrrrrr. ..2......2.. .222....222.')
local FLY = {sprite('aa........aa aaa..qq..aaa .aaqqqqqqaa. ...ql1ql1... ...qqqqqq... ....qqqq.... .....qq.....'), sprite('.....qq..... ....qqqq.... aaaqqqqqqaaa aa.ql1ql1.aa a..qqqqqq..a ....qqqq.... .....qq.....')}
local GEM = sprite('..jj.. .jllj. jljjjj jjjjjg .jjgg. ..gg..')
local function build()
  local n = 5 + stage // 2 + level
  MW = (n + 2) * 16
  world, cols = map(MW, MH), {}
  foes, boxes, bits, camx = {}, {}, {}, 0
  for x = 0, MW - 1 do mset(world, x, 15, 1) mset(world, x, 16, 1) end
  local last = 0
  for c = 1, n do
    local k
    repeat k = rndi(1, math.min(#CHUNKS, 4 + stage)) until k ~= last
    last = k
    local ch, ox = CHUNKS[k], c * 16
    for y, row in ipairs(ch) do
      for x = 1, 16 do
        local s, wx, wy = row:sub(x, x), ox + x - 1, y + 1
        if s == '#' then mset(world, wx, wy, 1) if y == 13 then mset(world, wx, wy, 1) end
        elseif s == '=' then mset(world, wx, wy, 2) elseif s == '^' then mset(world, wx, 14, 3) elseif s == 'o' then mset(world, wx, wy, 5)
        elseif s == '?' then mset(world, wx, wy, 6) elseif s == 'B' then mset(world, wx, 14, 7)
        elseif s == '~' then mset(world, wx, 14, 0)
        elseif s == 'e' then foes[#foes + 1] = {x = wx * T, y = wy * T, vx = -0.5 - level * 0.12, w = 14, h = 11, vy = 0}
        elseif s == 'f' and (level > 1 or stage > 2) then foes[#foes + 1] = {x = wx * T, y = wy * T, fly = true, ox = wx * T, oy = wy * T, t = rnd(300), w = 14, h = 10} end
      end
    end
    if ch.gap then for x = 1, 16 do if ch.gap:sub(x, x) == '~' then mset(world, ox + x - 1, 15, 4) mset(world, ox + x - 1, 16, 4) mset(world, ox + x - 1, 14, 0) end end end
  end
  goal = (n + 1) * 16 + 8
  for i, m in ipairs(men) do
    m.x, m.y, m.vx, m.vy, m.safe, m.bubble, m.dead = 40 + i * 20, 200, 0, 0, 90, nil, nil
  end
  tiles, wait = nil, 80
end
local function man(i) return {i = i, w = 10, h = 13, dir = 1, run = 0, power = 0} end
function init(m, l)
  mode, level, stage, clock, gems, lives, score = m, l, 1, 0, 0, 5 - l, 0
  men = {man(1)}
  if m == 2 then men[2] = man(2) lives = lives + 2 end
  build()
  music(126, 'D4 . F4 A4 . G4 F4 . E4 . C4 E4 . D4 . . D4 . F4 A4 . C5 A4 . G4 . A4 F4 . D4 . .',
    'D3 . . . A2 . . . C3 . . . G2 . . . D3 . . . F2 . . . G2 . . . A2 . . .')
end
local function cell(px, py) return mget(world, px / T, py / T, 1) end
local function solid(c) return c == 1 or c == 6 or c == 8 end
local function blocked(m, x, y)
  return solid(cell(x, y)) or solid(cell(x + m.w - 1, y)) or solid(cell(x, y + m.h - 1)) or solid(cell(x + m.w - 1, y + m.h - 1)) or solid(cell(x, y + m.h / 2)) or solid(cell(x + m.w - 1, y + m.h / 2))
end
local function take(x, y)
  mset(world, x, y, 0) cols[x] = nil
  gems, score = gems + 1, score + 10
  burst(x * T + 8 - camx, y * T + 8 + 12, 5, CYAN, 1.5, 18)
  sfx(1, 900 + gems % 8 * 60, 1400, 60, 0.3)
  if gems >= 100 then gems = gems - 100 lives = lives + 1 sfx(0, 500, 1500, 300, 0.4) end
end
local function die(m)
  if m.safe > 0 or m.dead then return end
  if m.power > 0 then m.power = 0 m.safe = 100 sfx(2, 500, 200, 200, 0.4) return end
  lives = lives - 1
  burst(m.x - camx + 5, m.y + 18, 30, m.i == 1 and P1 or P2, 3, 40, 0.1)
  sfx(2, 600, 60, 500, 0.5)
  m.dead = 60
end
local function physics(m, x, jump, held, run)
  local top = run and 3 or 2.05
  m.vx = lerp(m.vx, x * top, m.ground and 0.18 or 0.1)
  if math.abs(x) > 0.2 then m.dir = sgn(x) end
  m.vy = math.min(6, m.vy + ((held and m.vy < 0) and 0.2 or 0.42))
  local nx = m.x + m.vx
  m.wall = nil
  if blocked(m, nx, m.y) then
    if m.ground then m.vx = 0 else m.wall = sgn(m.vx) if m.vy > 1 and math.abs(x) > 0.3 then m.vy = 1 end m.vx = 0 end
  else m.x = clamp(nx, 0, MW * T - m.w) end
  if m.ground then m.coyote = 7 else m.coyote = math.max(0, (m.coyote or 0) - 1) end
  if jump then m.want = 7 else m.want = math.max(0, (m.want or 0) - 1) end
  if m.want > 0 then
    if m.coyote > 0 then m.vy, m.coyote, m.want = -6.1, 0, 0 sfx(1, 300, 700, 110, 0.3)
    elseif m.wall then m.vy, m.vx, m.want = -5.6, -m.wall * 3.4, 0 sfx(1, 350, 750, 110, 0.3) end
  end
  m.ground = false
  local ny = m.y + m.vy
  if m.vy >= 0 then
    local fy = ny + m.h
    local a, b = cell(m.x + 1, fy), cell(m.x + m.w - 2, fy)
    local through = (a == 2 or b == 2) and m.y + m.h <= math.floor(fy / T) * T + 1
    if solid(a) or solid(b) or through then ny = math.floor(fy / T) * T - m.h m.vy = 0 m.ground = true end
    if (a == 7 or b == 7) and m.vy >= 0 then m.vy = -8.6 sfx(1, 300, 1200, 200, 0.4) ny = m.y m.ground = false end
  elseif solid(cell(m.x + 1, ny)) or solid(cell(m.x + m.w - 2, ny)) then
    local cy = math.floor(ny / T)
    for _, px in ipairs({m.x + 1, m.x + m.w - 2}) do
      local cx = math.floor(px / T)
      if mget(world, cx, cy) == 6 then
        mset(world, cx, cy, 8) cols[cx] = nil
        sfx(0, 500, 900, 100, 0.4) score = score + 50
        if rnd() < 0.3 then boxes[#boxes + 1] = {x = cx * T + 3, y = cy * T - 12, w = 10, h = 10, vy = -2, vx = 0.7} else for _ = 1, 5 do gems = gems + 1 end bits[#bits + 1] = {x = cx * T + 8, y = cy * T, t = 40, s = '+5'} end
      end
    end
    ny = (cy + 1) * T m.vy = 0.5
  end
  m.y = ny
end
function update()
  clock = clock + 1
  if wait > 0 then wait = wait - 1 return end
  local active = 0
  local sum, front = 0, 0
  for _, m in ipairs(men) do if not m.dead and not m.bubble then active = active + 1 sum = sum + m.x front = math.max(front, m.x) end end
  for _, m in ipairs(men) do
    m.safe = math.max(0, m.safe - 1)
    if m.dead then
      m.dead = m.dead - 1
      if m.dead <= 0 then
        if lives < 0 then lives = 0 finish(tr'Einde', score, tr'Grot ' .. stage) return end
        m.dead = nil m.vx, m.vy, m.safe = 0, 0, 150
        if active > 0 then m.bubble = 200
        else
          -- Terug naar een veilige plek links
          local x = math.floor(m.x / T)
          while x > 1 and not (solid(mget(world, x, 15)) and mget(world, x, 14) == 0 and mget(world, x, 13) == 0) do x = x - 1 end
          m.x, m.y = x * T + 3, 14 * T - 14
        end
      end
    elseif m.bubble then
      m.bubble = m.bubble - 1
      local o = men[3 - m.i]
      m.x, m.y = lerp(m.x, camx + 200, 0.05), lerp(m.y, 60 + math.sin(clock * 0.05) * 10, 0.05)
      if (m.bubble < 170 and btnp(A, m.i) or m.bubble <= 0) and not blocked(m, m.x, m.y) then m.bubble = nil m.vy = 0 m.safe = 90 sfx(1, 900, 500, 60, 0.4) elseif m.bubble <= 0 then m.bubble = 10 m.x = m.x + 4 end
      if o.dead or o.bubble then m.bubble = nil m.safe = 90 end
    else
      local x = stick(m.i)
      physics(m, x, btnp(A, m.i), btn(A, m.i), btn(B, m.i))
      m.run = m.run + math.abs(m.vx)
      if btn(DOWN, m.i) and m.ground and cell(m.x + 5, m.y + m.h) == 2 then m.y = m.y + 3 m.ground = false end
      for cy = math.floor(m.y / T), math.floor((m.y + m.h - 1) / T) do for cx = math.floor(m.x / T), math.floor((m.x + m.w - 1) / T) do
        local c = mget(world, cx, cy, 0)
        if c == 5 then take(cx, cy) elseif c == 3 and m.y + m.h > cy * T + 7 then die(m) elseif c == 4 then m.safe = 0 m.power = 0 die(m) end
      end end
      if m.y > H then m.safe = 0 m.power = 0 die(m) end
      for i = #foes, 1, -1 do
        local f = foes[i]
        if not m.dead and hit(m, f) then
          if (m.vy > 0.5 or m.y + m.h < f.y + 7) and not m.ground then
            table.remove(foes, i)
            m.vy = btn(A, m.i) and -6 or -4 score = score + 100
            burst(f.x - camx + 7, f.y + 18, 14, f.fly and PURPLE or RED, 2.5, 25, 0.1) sfx(3, 700, 200, 100, 0.5)
          else die(m) end
        end
      end
      each(boxes, function(b) if hit(m, b) then m.power = 1 score = score + 200 sfx(0, 400, 1400, 250, 0.4) return true end end)
      if m.x > goal * T then m.home = true end
      if active > 1 and m.x < camx - 30 then m.bubble = 200 end
    end
  end
  for _, b in ipairs(boxes) do
    b.vy = math.min(5, b.vy + 0.25)
    if solid(cell(b.x + 5, b.y + b.h + b.vy)) or cell(b.x + 5, b.y + b.h + b.vy) == 2 then b.vy = 0 else b.y = b.y + b.vy end
    if solid(cell(b.x + b.vx * 4 + 5, b.y + 5)) then b.vx = -b.vx end
    b.x = b.x + b.vx
  end
  for _, f in ipairs(foes) do
    if math.abs(f.x - camx - 256) < 400 then
      if f.fly then f.t = f.t + 1 f.x, f.y = f.ox + math.sin(f.t * 0.02) * 50, f.oy + math.sin(f.t * 0.05) * 22
      else
        f.vy = math.min(5, f.vy + 0.3)
        local c = cell(f.x + 7, f.y + f.h + f.vy)
        if solid(c) or c == 2 then f.y = math.floor((f.y + f.h + f.vy) / T) * T - f.h f.vy = 0 else f.y = f.y + f.vy end
        local ahead = f.x + (f.vx > 0 and f.w or 0) + f.vx
        local below = cell(ahead, f.y + f.h + 4)
        if solid(cell(ahead, f.y + 5)) or (f.vy == 0 and not solid(below) and below ~= 2) or cell(ahead, f.y + 5) == 3 then f.vx = -f.vx end
        f.x = f.x + f.vx
      end
    end
  end
  each(bits, function(b) b.t = b.t - 1 b.y = b.y - 0.6 return b.t <= 0 end)
  if active > 0 then camx = lerp(camx, clamp(lerp(sum / active, front, 0.6) - 210, 0, MW * T - W), 0.12) end
  local home = false
  for _, m in ipairs(men) do if m.home then home = true end end
  if home then
    for _, m in ipairs(men) do m.home = nil end
    stage, score = stage + 1, score + 1000
    sfx(0, 500, 1600, 500, 0.5)
    if stage > 12 then finish(tr'Alle grotten ontdekt!', score + lives * 500) return end
    build()
  end
end
local function make_tiles()
  local th = THEME[(stage - 1) % #THEME + 1]
  tiles = {}
  local function keep(k) tiles[k] = grab(0, 0, T, T) end
  cls(th[3]) for i = 0, 5 do rectf(i * 7 % 13, i * 5 % 14, 3, 2, mixc(th[3], BLACK, 0.25)) end rectf(0, 0, T, 1, mixc(th[3], WHITE, 0.15)) keep(1)
  cls(GOLD) rect(0, 0, T, T, BROWN) line(2, 2, 13, 13, RUST, 2) line(13, 2, 2, 13, RUST, 2) circf(8, 8, 4, CYAN) circf(7, 7, 1, WHITE) keep(6)
  cls(BROWN) rect(0, 0, T, T, DARK) keep(8)
  local function shape(rows, colors) return sprite(rows, colors) end
  tiles[2] = shape('6666666666666666 6666666666666666 4444444444444444 .33..........33. .3............3.')
  tiles[3] = shape('................ ................ ................ ................ ................ ................ ................ ...l.......l.... ...m.......m.... ..mmm.....mmm... ..mmm.....mmm... .mmmmm...mmmmm.. .mmmom...mmmom.. mmmmoom.mmmmoom. mmmmoommmmmmoomm mmmoooommmmoooom')
  tiles[5] = shape('................ ................ ................ ................ .......jj....... ......jllj...... .....jljjjj..... .....jjjjjg..... ......jjgg...... .......gg....... ................ ................')
  tiles[7] = shape('................ ................ ................ ................ ................ ................ ................ .rrrrrrrrrrrrrr. .rrrrrrrrrrrrrr. ....m......m.... .....m....m..... ......mmmm...... .....m....m..... ....m......m.... .222222222222222 .222222222222222')
end
local back, back_of
function draw()
  if not tiles then make_tiles() end
  local th = THEME[(stage - 1) % #THEME + 1]
  if back_of ~= th then
    cls(BLACK)
    grad(0, 0, W, H, th[1], th[2])
    glow(256, 60, 230, mixc(th[1], WHITE, 0.4), 0.3)
    back, back_of = grab(), th
  end
  spr(back, 0, 0)
  for i = 0, 12 do
    local x = (i * 97 - camx * 0.3) % (W + 120) - 60
    tri(x - 36, 0, x + 36, 0, x, 60 + i * 37 % 60, mixc(th[1], BLACK, 0.3))
    tri(x - 36, 0, x - 6, 0, x, 60 + i * 37 % 60, mixc(th[1], WHITE, 0.07))
    local x2 = (i * 131 - camx * 0.5) % (W + 140) - 70
    tri(x2 - 44, H, x2 + 44, H, x2, 240 - i * 53 % 80, mixc(th[2], BLACK, 0.4))
    tri(x2 - 44, H, x2 - 12, H, x2, 240 - i * 53 % 80, mixc(th[2], WHITE, 0.06))
  end
  local cx = math.floor(camx * 2) / 2
  cam(cx, -13)
  mdraw(world, tiles, 0, 0, T)
  grad(cx, MH * T, W, 16, mixc(th[3], BLACK, 0.45), mixc(th[3], BLACK, 0.8))
  local first = cx // T
  -- Per kolom onthouden welke vakjes een rand of lava hebben; die veranderen niet tijdens een grot
  for x = first, first + 33 do
    if not cols[x] then
      local list = {}
      for y = 0, 16 do local c = mget(world, x, y, 1) if c == 4 or c == 1 and mget(world, x, y - 1, 1) ~= 1 then list[#list + 1] = y end end
      cols[x] = list
    end
    for _, y in ipairs(cols[x]) do
      local c = mget(world, x, y, 1)
      if c == 1 and mget(world, x, y - 1, 1) ~= 1 then grad(x * T, y * T, T, 5, mixc(th[4], WHITE, 0.3), th[4]) for k = 0, 2 do tri(x * T + k * 5, y * T + 5, x * T + 5 + k * 5, y * T + 5, x * T + 2.5 + k * 5, y * T + 7 + (x + k) % 3, th[4]) end
      elseif c == 4 then
        if y == 15 then if x % 3 == 0 then glow(x * T + 8, y * T + 4, 40, ORANGE, 0.35) end for k = 0, 3 do grad(x * T + k * 4, y * T + 3 + math.sin(clock * 0.06 + (x + k / 4) * 1.4) * 1.5, 4, T, YELLOW, RED) end else grad(x * T, y * T, T, T, RED, PLUM) end
        if y == 15 then rectf(x * T + (clock // 6 + x * 5) % 14, y * T + 2 + (clock // 12 + x) % 3, 4, 2, YELLOW) end
      end
    end
  end
  local gx = goal * T
  rectf(gx, 130, 3, 110, SILVER) tri(gx + 3, 132, gx + 3, 156, gx + 30 + math.sin(clock * 0.1) * 3, 144, LIME) circf(gx + 1, 128, 4, YELLOW)
  for _, b in ipairs(boxes) do glow(b.x + 5, b.y + 5, 20, CORAL, 0.5) box(b.x, b.y, 11, 11, RED, 4) circf(b.x + 5, b.y + 4, 2, WHITE) end
  for _, f in ipairs(foes) do if f.fly then spr(FLY[clock // 10 % 2 + 1], f.x + 1, f.y + 1) else spr(WALK, f.x + 1, f.y + 2 + clock // 12 % 2, f.vx > 0 and 1 or 0) end end
  for _, m in ipairs(men) do
    if not m.dead and (m.safe % 6 < 4) then
      local k = not m.ground and 3 or math.abs(m.vx) > 0.3 and m.run // 9 % 2 == 0 and 2 or 1
      if m.power > 0 then glow(m.x + 5, m.y + 6, 26, YELLOW, 0.75) end
      spr(LOOK[m.i][k], m.x, m.y, m.dir < 0 and 1 or 0)
      if m.bubble then circf(m.x + 5, m.y + 6, 13, CYAN, 0.2) circ(m.x + 5, m.y + 6, 13, CYAN) circ(m.x + 5, m.y + 6, 14, WHITE) end
    end
  end
  for _, b in ipairs(bits) do text(b.s, b.x, b.y, YELLOW, 1, 1) end
  cam()
  parts()
  hud(20)
  spr(GEM, 10, 7) text(gems, 22, 5, CYAN) spr(LOOK[1][1], 70, 4) text('x' .. math.max(0, lives), 84, 5, WHITE)
  ctext(tr'Grot ' .. stage, 5, SILVER) text(score, W - 10, 5, WHITE, 1, 2)
  local far = 0 for _, m in ipairs(men) do far = math.max(far, m.x) end
  rectf(330, 9, 90, 3, DARK) rectf(330, 9, 90 * math.min(1, far / (goal * T)), 3, LIME)
  if wait > 0 then ctext(tr'Grot ' .. stage, 110, WHITE, 4, BLACK) end
end
