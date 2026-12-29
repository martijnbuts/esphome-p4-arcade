-- titel: Goudgraver
-- titel.en: Gold Digger
-- tekst: Graaf tunnels, verzamel goud en pas op voor vallende rotsen.
-- tekst.en: Dig tunnels, collect gold and watch out for falling rocks.
-- icoon: ..mmmm.. .moooom. ..4..... ...4..8. ....488. ..888888 .8888888 8888888.
-- kleur: 31
-- spelers: 1 of 2 spelers
translations = {en = {
  ['2 om het meeste goud'] = '2 for the most gold',
  ['Graaf met de stick. Rotsen en goud vallen als er niets onder ligt.'] = 'Dig with the stick. Rocks and gold fall when nothing is below them.',
  ['Duw rotsen opzij. A = dynamiet leggen. B vasthouden = graven zonder te lopen.'] = 'Push rocks aside. A = place dynamite. Hold B = dig without walking.',
  ['Genoeg goud? Dan gaat de uitgang open. Laat rotsen op monsters vallen!'] = 'Enough gold? Then the exit opens. Drop rocks on the monsters!',
  ['De hele mijn leeg!'] = 'The whole mine is empty!',
  ['Mijn '] = 'Mine ',
  [' van '] = ' of ',
  ['De uitgang is open!'] = 'The exit is open!',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers samen', tr'2 om het meeste goud'}, players = {1, 2, 2},
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 1,
  help = {tr'Graaf met de stick. Rotsen en goud vallen als er niets onder ligt.',
    tr'Duw rotsen opzij. A = dynamiet leggen. B vasthouden = graven zonder te lopen.',
    tr'Genoeg goud? Dan gaat de uitgang open. Laat rotsen op monsters vallen!'}}
local T, MW, MH, OY = 16, 40, 24, 22
local AIR, DIRT, WALL, ROCK, GOLDN, STEEL, EXIT, BOX = 0, 1, 2, 3, 4, 5, 6, 7
local world, fall, men, foes, bombs, stage, score, lives, clock, need, got, left, mode, level, camx, camy, wait, tiles, exit_
local DX, DY = {1, 0, -1, 0}, {0, 1, 0, -1}
local function look(c) return {sprite('...8888... ..888888.. .8877778.. ..717717.. ..777777.. ..aaaaaa.. .7aaaaaa7. .7ffffff7. ..ffffff.. ..ff..ff.. ..11..11..', {[10] = c}),
  sprite('...8888... ..888888.. .8877778.. ..717717.. ..777777.. .7aaaaaa.. ..aaaaaa7. ..ffffff7. ..ffffff.. .ff...ff.. .11....11.', {[10] = c})} end
local LOOK = {look(SKY), look(ORANGE)}
local function spawn(m) m.x, m.y, m.px, m.py, m.move, m.safe, m.dead = 2 + (m.i - 1) * 2, 2, 2 + (m.i - 1) * 2, 2, 0, 120, nil end
local function build()
  world = map(MW, MH, DIRT)
  fall, foes, bombs, tiles = {}, {}, {}, nil
  for x = 0, MW - 1 do mset(world, x, 0, STEEL) mset(world, x, MH - 1, STEEL) end
  for y = 0, MH - 1 do mset(world, 0, y, STEEL) mset(world, MW - 1, y, STEEL) end
  local gold = 0
  for y = 1, MH - 2 do for x = 1, MW - 2 do
    local r = rnd()
    if r < 0.12 + stage * 0.006 then mset(world, x, y, ROCK) elseif r < 0.2 then mset(world, x, y, GOLDN) gold = gold + 1 elseif r < 0.26 then mset(world, x, y, AIR) elseif r < 0.27 then mset(world, x, y, BOX) end
  end end
  local kind = stage % 4
  if kind == 2 then for y = 6, MH - 4, 6 do for x = 1, MW - 2 do if mget(world, x, y) ~= GOLDN and x % 13 > 1 then mset(world, x, y, WALL) end end end
  elseif kind == 3 then for x = 9, MW - 6, 11 do for y = 1, MH - 2 do if y % 9 > 1 then mset(world, x, y, WALL) end end end end
  for i = 1, 1 + stage + level + (mode > 1 and 1 or 0) do
    local x, y = rndi(10, MW - 6), rndi(3, MH - 5)
    for a = 0, 3 do for b = 0, 1 do mset(world, x + a, y + b, AIR) end end
    foes[i] = {x = x, y = y, px = x, py = y, move = 0, dir = rndi(1, 4), kind = i % 3 == 0 and stage > 1 and 2 or 1}
  end
  for y = 1, 3 do for x = 1, 6 do mset(world, x, y, y == 3 and DIRT or AIR) end end
  exit_ = {x = MW - 3, y = MH - 3}
  mset(world, exit_.x, exit_.y, STEEL) mset(world, exit_.x, exit_.y - 1, DIRT) mset(world, exit_.x - 1, exit_.y, DIRT)
  gold = 0
  for y = 1, MH - 2 do for x = 1, MW - 2 do if mget(world, x, y) == GOLDN then gold = gold + 1 end end end
  need = math.min(gold - 5, 10 + stage * 3 + level * 4)
  got, left, wait = 0, 60 * (150 - level * 15), 80
  for _, m in ipairs(men) do m.gold = m.gold or 0 spawn(m) end
  camx, camy = 0, 0
end
function init(m, l)
  mode, level, stage, score, lives, clock = m, l, 1, 0, m == 1 and 4 or 6, 0
  -- Met z'n tweeën past de hele mijn op het scherm
  MW, MH = m == 1 and 40 or 32, m == 1 and 24 or 17
  men = {{i = 1, tnt = 3}}
  if m > 1 then men[2] = {i = 2, tnt = 3} end
  build()
  music(112, 'E4 . G4 E4 . D4 C4 . D4 . F4 D4 . C4 A3 .', 'C3 . . G2 . . C3 . D3 . . A2 . . D3 .')
end
local function at(o) if o.move > 0.5 then return o.x, o.y end return o.px, o.py end
local function kill_at(x, y, by)
  each(foes, function(f)
    local fx, fy = at(f)
    if fx == x and fy == y then
      score = score + 200
      burst(x * T + 8 - camx, y * T + 8 + OY - camy, 20, f.kind == 1 and RED or PURPLE, 2.5, 30)
      sfx(3, 700, 100, 250, 0.5)
      for a = -1, 1 do for b = -1, 1 do local c = mget(world, x + a, y + b) if c ~= STEEL and c ~= EXIT and rnd() < 0.7 then mset(world, x + a, y + b, GOLDN) fall[(y + b) * MW + x + a] = nil end end end
      return true
    end
  end)
  for _, m in ipairs(men) do
    local mx, my = at(m)
    if not m.dead and m.safe == 0 and mx == x and my == y then
      m.dead = 90 lives = lives - 1
      burst(x * T + 8 - camx, y * T + 8 + OY - camy, 30, m.i == 1 and P1 or P2, 3, 40)
      sfx(2, 500, 50, 500, 0.5)
    end
  end
end
local function busy(x, y)
  for _, m in ipairs(men) do if not m.dead and ((m.x == x and m.y == y) or (m.px == x and m.py == y and m.move < 1)) then return true end end
  for _, f in ipairs(foes) do if (f.x == x and f.y == y) then return true end end
end
local function rocks()
  -- Van onder naar boven, zodat een stapel samen valt
  for y = MH - 2, 1, -1 do for x = 1, MW - 2 do
    local c = mget(world, x, y)
    if c == ROCK or c == GOLDN then
      local k = y * MW + x
      local below = mget(world, x, y + 1)
      if below == AIR then
        if fall[k] or not busy(x, y + 1) then
          mset(world, x, y, AIR) mset(world, x, y + 1, c)
          fall[k] = nil fall[k + MW] = clock
          if busy(x, y + 1) then kill_at(x, y + 1) end
        end
      else
        if fall[k] then fall[k] = nil sfx(3, c == ROCK and 200 or 900, 80, 60, 0.25) end
        if (below == ROCK or below == GOLDN or below == WALL) and not fall[k + MW] then
          for s = -1, 1, 2 do
            if mget(world, x + s, y) == AIR and mget(world, x + s, y + 1) == AIR and not busy(x + s, y) and not busy(x + s, y + 1) then
              mset(world, x, y, AIR) mset(world, x + s, y, c) fall[k + s] = clock break
            end
          end
        end
      end
    end
  end end
end
local function blast(b)
  sfx(3, 600, 30, 600, 0.8)
  for a = -1, 1 do for c = -1, 1 do
    local x, y = b.x + a, b.y + c
    local k = mget(world, x, y)
    if k ~= STEEL and k ~= EXIT and k ~= GOLDN then mset(world, x, y, AIR) end
    burst(x * T + 8 - camx, y * T + 8 + OY - camy, 5, pick({ORANGE, YELLOW, GREY}), 2, 30)
    kill_at(x, y)
  end end
end
local function enter(m, x, y, only)
  local c = mget(world, x, y)
  if c == AIR or c == EXIT and not only then return true end
  if c == DIRT then mset(world, x, y, AIR) sfx(3, 1200, 900, 25, 0.12) return true end
  if c == GOLDN then
    mset(world, x, y, AIR) fall[y * MW + x] = nil
    got, m.gold, score = got + 1, m.gold + 1, score + 25
    sfx(1, 900, 1500, 80, 0.35) burst(x * T + 8 - camx, y * T + 8 + OY - camy, 6, YELLOW, 1.5, 18)
    if got == need then mset(world, exit_.x, exit_.y, EXIT) sfx(0, 500, 1500, 500, 0.4) open_t = 120 end
    return true
  end
  if c == BOX then mset(world, x, y, AIR) m.tnt = m.tnt + 2 score = score + 50 sfx(0, 500, 1000, 120, 0.4) return true end
  if c == ROCK and y == m.y and mget(world, 2 * x - m.x, y) == AIR and not busy(2 * x - m.x, y) then
    m.push = (m.push or 0) + 1
    if m.push > 9 then m.push = 0 mset(world, 2 * x - m.x, y, ROCK) mset(world, x, y, AIR) sfx(3, 150, 100, 80, 0.3) return true end
    return false
  end
end
function update()
  clock = clock + 1
  if wait > 0 then wait = wait - 1 return end
  if open_t then open_t = open_t - 1 if open_t <= 0 then open_t = nil end end
  left = left - 1
  if clock % 7 == 0 then rocks() end
  local alive, sx, sy = 0, 0, 0
  for _, m in ipairs(men) do
    m.safe = math.max(0, m.safe - 1)
    if m.dead then
      m.dead = m.dead - 1
      if m.dead <= 0 and lives > 0 then
        spawn(m)
        for a = 0, 1 do for b = 0, 1 do local c = mget(world, m.x + a, m.y + b) if c ~= STEEL then mset(world, m.x + a, m.y + b, AIR) end end end
      end
    else
      alive = alive + 1
      if m.move < 1 and (m.px ~= m.x or m.py ~= m.y) then
        m.move = m.move + 0.145
        if m.move >= 1 then m.px, m.py, m.move = m.x, m.y, 0 end
      else
        local x, y = stick(m.i)
        local d
        if math.abs(x) > math.abs(y) then d = x > 0.4 and 1 or x < -0.4 and 3 else d = y > 0.4 and 2 or y < -0.4 and 4 end
        if d then
          if d % 2 == 1 then m.left = d == 3 end
          local nx, ny = m.x + DX[d], m.y + DY[d]
          if btn(B, m.i) then if clock % 8 == 0 then enter(m, nx, ny, true) end
          elseif enter(m, nx, ny) then m.x, m.y, m.move = nx, ny, 0.01 m.step = (m.step or 0) + 1 end
        else m.push = 0 end
      end
      if btnp(A, m.i) and m.tnt > 0 then m.tnt = m.tnt - 1 bombs[#bombs + 1] = {x = m.x, y = m.y, t = 110} sfx(1, 300, 200, 80, 0.4) end
      local ax, ay = m.px + (m.x - m.px) * m.move, m.py + (m.y - m.py) * m.move
      sx, sy = sx + ax, sy + ay
      if m.x == exit_.x and m.y == exit_.y and got >= need then
        score = score + left // 6 + 500
        stage = stage + 1
        sfx(0, 400, 1600, 600, 0.5)
        if stage > 12 then
          if mode == 3 then finish(men[1].gold > men[2].gold and tr'Blauw wint!' or tr'Oranje wint!', nil, men[1].gold .. ' - ' .. men[2].gold) else finish(tr'De hele mijn leeg!', score) end
          return
        end
        for _, o in ipairs(men) do o.tnt = math.max(3, o.tnt) end
        build()
        return
      end
    end
  end
  each(bombs, function(b)
    b.t = b.t - 1
    if mget(world, b.x, b.y + 1) == AIR and clock % 7 == 0 then b.y = b.y + 1 end
    if b.t <= 0 then blast(b) return true end
  end)
  for _, f in ipairs(foes) do
    f.move = f.move + 0.045 + level * 0.012 + stage * 0.002
    if f.move >= 1 then
      f.move, f.px, f.py = 0, f.x, f.y
      local d = f.dir
      -- Volgt de linkermuur; de paarse komt achter je aan
      local try = f.kind == 1 and {(d + 2) % 4 + 1, d, d % 4 + 1, (d + 1) % 4 + 1} or shuffle({1, 2, 3, 4})
      if f.kind == 2 then
        local t = men[1].dead and men[2] or men[1]
        if t then table.sort(try, function(a, b) return dist(f.x + DX[a], f.y + DY[a], t.x, t.y) < dist(f.x + DX[b], f.y + DY[b], t.x, t.y) end) end
        if rnd() < 0.3 then try = shuffle({1, 2, 3, 4}) end
      end
      for _, k in ipairs(try) do
        if mget(world, f.x + DX[k], f.y + DY[k]) == AIR then f.dir, f.x, f.y = k, f.x + DX[k], f.y + DY[k] break end
      end
    end
    for _, m in ipairs(men) do
      if not m.dead and m.safe == 0 and math.abs((m.px + (m.x - m.px) * m.move) - (f.px + (f.x - f.px) * f.move)) + math.abs((m.py + (m.y - m.py) * m.move) - (f.py + (f.y - f.py) * f.move)) < 0.7 then local x, y = at(m) kill_at(x, y) end
    end
  end
  if alive > 0 then
    local z = 1
    camx = lerp(camx, clamp(sx / alive * T - 248, 0, MW * T - W), 0.1) camy = lerp(camy, clamp(sy / alive * T - 130, 0, MH * T - (H - OY)), 0.1)
  elseif lives <= 0 then
    if mode == 3 then finish(men[1].gold > men[2].gold and tr'Blauw wint!' or tr'Oranje wint!', nil, men[1].gold .. ' - ' .. men[2].gold) else finish(tr'Einde', score, tr'Mijn ' .. stage) end
    return
  end
  if left <= 0 then left = 0 for _, m in ipairs(men) do if not m.dead then m.safe = 0 local x, y = at(m) kill_at(x, y) end end left = 1800 end
end
local function make_tiles()
  tiles = {}
  local c = ({{RUST, BROWN}, {MUD, OLIVE}, {INDIGO, NAVY}, {PLUM, BROWN}})[(stage - 1) % 4 + 1]
  local function keep(k) tiles[k] = grab(0, 0, T, T) end
  cls(c[1]) for i = 0, 6 do circf(i * 7 % 15, i * 11 % 15, 1 + i % 2, i % 3 == 0 and mixc(c[1], WHITE, 0.14) or mixc(c[1], c[2], 0.55)) end for i = 0, 5 do circf(i * 5 % 15, i * 7 % 15, 0.4, mixc(c[1], BLACK, 0.4)) end keep(DIRT)
  cls(GREY) for y = 0, 3 do rectf(0, y * 4, T, 1, DARK) rectf(y % 2 * 8 + 3, y * 4, 1, 4, DARK) end keep(WALL)
  cls(SLATE) rect(0, 0, T, T, DARK) rectf(1, 1, T - 2, 1, GREY) ball(3.5, 3.5, 1.2, SILVER) ball(11.5, 11.5, 1.2, SILVER) keep(STEEL)
  tiles[ROCK] = sprite('.....oooooo..... ...oommmmooo.... ..ommmmmmmmoo... .omlmmmmmmmmooo. .ommmmmmmmommoo. ommmmmmmmmmmmooo ommmmommmmmmmooo ommmmmmmmmmommoo ommmmmmmmmmmmooo ommommmmmmmmmoop oommmmmmommmoopp .oommmmmmmmmoop. .ooommmmmmoooop. ..ooooommoooopp. ...ooooooooppp.. .....pppppp.....')
  tiles[GOLDN] = sprite('................ ................ ................ ......8888...... .....8ll888..... ....8l8888886... ...8l888888886.. ...88888888866.. ..8888888888866. .888l8888888866. .888888888888666 .88888l888888666 ..8888888888666. ...88886666666.. ................ ................')
  tiles[BOX] = sprite('................ ................ ........55...... .......5........ .......5........ ...rrrrrrrrrr... ...rrrrrrrrrr... ...llllllllll... ...l0l0ll0l0l... ...llllllllll... ...rrrrrrrrrr... ...rrrrrrrrrr... ................ ................ ................ ................')
end
function draw()
  if not tiles then make_tiles() end
  cls(BLACK)
  grad(0, 0, W, H, mixc(BROWN, BLACK, 0.6), mixc(PLUM, BLACK, 0.75))
  local cx, cy = camx, camy
  cam(cx, cy - OY)
  mdraw(world, tiles, 0, 0, T)
  -- Goud glinstert om de beurt
  for y = cy // T, cy // T + 18 do for x = cx // T + (clock // 9 + y * 5) % 7, cx // T + 32, 7 do if mget(world, x, y, 0) == GOLDN then local g = clock % 9 glow(x * T + 5, y * T + 6, 9, WHITE, 0.7 - math.abs(g - 4) * 0.13) end end end
  if got >= need then
    local x, y = exit_.x * T, exit_.y * T
    glow(x + 8, y + 8, 36, LIME, 0.6)
    box(x + 1, y + 1, 14, 15, clock % 30 < 15 and LIME or WHITE, 5) box(x + 3, y + 3, 10, 13, BLACK, 4)
  end
  for _, b in ipairs(bombs) do rectf(b.x * T + 5, b.y * T + 5, 6, 10, RED) rectf(b.x * T + 5, b.y * T + 8, 6, 2, WHITE) orb(b.x * T + 8, b.y * T + 3, 1 + b.t % 3, YELLOW, 16) end
  for _, f in ipairs(foes) do
    local x, y = (f.px + (f.x - f.px) * f.move) * T + 8, (f.py + (f.y - f.py) * f.move) * T + 8
    local s = math.sin(clock * 0.2) * 1.5
    if f.kind == 1 then for k = -1, 1 do line(x, y, x - 8, y + k * 5 + s, RED, 2) line(x, y, x + 8, y + k * 5 - s, RED, 2) end glow(x, y, 18, RED, 0.4) ball(x, y, 5, RED) circf(x - 2, y - 2, 1, WHITE) circf(x + 2, y - 2, 1, WHITE)
    else glow(x, y, 20, PURPLE, 0.45) ball(x, y, 6 + s * 0.5, PURPLE) circf(x - 2, y - 1, 2, YELLOW) circf(x + 3, y - 1, 2, YELLOW) pset(x - 2, y - 1, BLACK) pset(x + 3, y - 1, BLACK) end
  end
  for _, m in ipairs(men) do
    if not m.dead and m.safe % 8 < 5 then
      local x, y = (m.px + (m.x - m.px) * m.move) * T, (m.py + (m.y - m.py) * m.move) * T
      spr(LOOK[m.i][m.move > 0 and (m.step or 0) % 2 + 1 or 1], x + 3, y + 4, m.left and 1 or 0)
    end
  end
  cam()
  parts()
  hud(OY)
  circf(12, 11, 5, GOLD) text(got .. tr' van ' .. need, 22, 5, got >= need and LIME or YELLOW)
  if mode == 3 then text(men[1].gold, 96, 5, P1) text(men[2].gold, 122, 5, P2) else text(score, W - 10, 5, WHITE, 1, 2) end
  ctext(tr'Mijn ' .. stage, 5, SILVER)
  text('x' .. math.max(0, lives), 170, 5, WHITE)
  text(string.format('%d:%02d', left // 3600, left // 60 % 60), 330, 5, left < 900 and clock % 30 < 15 and RED or WHITE)
  for i, m in ipairs(men) do text('TNT ' .. m.tnt, 330 + i * 50 - 8, 5, i == 1 and P1 or P2) end
  if wait > 0 then ctext(tr'Mijn ' .. stage, 110, YELLOW, 4, BLACK) end
  if open_t and open_t % 20 < 14 then ctext(tr'De uitgang is open!', 80, LIME, 2, BLACK) end
end
