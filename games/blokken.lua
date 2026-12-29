-- titel: Blokkentoren
-- titel.en: Block Tower
-- tekst: Vallende blokken met voorraad, combo's en een duel met strafrijen.
-- tekst.en: Falling blocks with a hold slot, combos and a duel with penalty rows.
-- icoon: ....jj.. ....jj.. 88..jj.. 88..jj.. 88rrrraa 88rrrraa q8hh5aa. qqqh55a.
-- kleur: 17
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Links en rechts schuiven, omlaag is sneller, omhoog laat vallen.'] = 'Left and right move, down is faster, up drops the block.',
  ['A en B draaien, X, Y, L of R legt het blok in de voorraad.'] = 'A and B rotate. X, Y, L or R holds the block for later.',
  ['In het duel stuur je strafrijen: 2, 3 of 4 rijen tegelijk en combo\'s tellen het meest.'] = 'In a duel you send penalty rows: 2, 3 or 4 rows at once and combos count most.',
  ['Rij!'] = 'Row!',
  ['Dubbel!'] = 'Double!',
  ['Drie!'] = 'Triple!',
  ['VIER!'] = 'FOUR!',
  ['Vol!'] = 'Full!',
  [' rijen'] = ' rows',
  ['Straks'] = 'Next',
  ['Voorraad'] = 'Hold',
  ['Rijen'] = 'Rows',
  ['Tempo'] = 'Speed',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers duel', tr'1 tegen het scherm'}, players = {1, 2, 1},
  levels = {tr'Rustig', tr'Gewoon', tr'Snel'}, level = 2,
  help = {tr'Links en rechts schuiven, omlaag is sneller, omhoog laat vallen.',
    tr'A en B draaien, X, Y, L of R legt het blok in de voorraad.',
    tr'In het duel stuur je strafrijen: 2, 3 of 4 rijen tegelijk en combo\'s tellen het meest.'}}
local BW, BH, S = 10, 20, 13
local SHAPES = {
  {{0,1},{1,1},{2,1},{3,1}, n = 4}, {{0,0},{0,1},{1,1},{2,1}, n = 3}, {{2,0},{0,1},{1,1},{2,1}, n = 3},
  {{0,0},{1,0},{0,1},{1,1}, n = 2}, {{1,0},{2,0},{0,1},{1,1}, n = 3}, {{1,0},{0,1},{1,1},{2,1}, n = 3},
  {{0,0},{1,0},{1,1},{2,1}, n = 3}}
local COLORS = {CYAN, BLUE, ORANGE, YELLOW, LIME, PURPLE, CORAL, GREY}
local boards, mode, level, clock

local function rotate(cells, n, dir)
  local out = {n = n}
  for i, c in ipairs(cells) do out[i] = dir > 0 and {n - 1 - c[2], c[1]} or {c[2], n - 1 - c[1]} end
  return out
end
local function fits(b, cells, x, y)
  for i = 1, 4 do
    local cx, cy = x + cells[i][1], y + cells[i][2]
    if cx < 0 or cx >= BW or cy >= BH or (cy >= 0 and b.grid[cy * BW + cx] ~= 0) then return false end
  end
  return true
end
local function refill(b)
  while #b.queue < 6 do for _, k in ipairs(shuffle({1, 2, 3, 4, 5, 6, 7})) do b.queue[#b.queue + 1] = k end end
end
local function next_piece(b, kind)
  if not kind then refill(b) kind = table.remove(b.queue, 1) end
  b.kind, b.cells = kind, SHAPES[kind]
  b.x, b.y = kind == 4 and 4 or 3, -1
  b.lock, b.fall, b.plan = 0, 0, nil
  if not fits(b, b.cells, b.x, b.y) and not fits(b, b.cells, b.x, b.y - 1) then b.dead = true sfx(2, 300, 40, 700, 0.5) end
end
local function new_board(player, x)
  local b = {player = player, ox = x, grid = {}, queue = {}, score = 0, lines = 0, combo = 0, garbage = 0, flash = 0, held = nil}
  for i = 0, BW * BH - 1 do b.grid[i] = 0 end
  next_piece(b)
  return b
end
local function speed(b)
  local l = level * 2 - 1 + b.lines // 10
  return math.max(2, math.floor(48 * 0.82 ^ (l - 1)))
end
local function add_garbage(b, n)
  local hole = rndi(0, BW - 1)
  for y = 0, BH - 1 - n do for x = 0, BW - 1 do b.grid[y * BW + x] = b.grid[(y + n) * BW + x] end end
  for y = BH - n, BH - 1 do for x = 0, BW - 1 do b.grid[y * BW + x] = x == hole and 0 or 8 end end
  sfx(3, 300, 80, 200, 0.4)
end
local function place(b)
  local above = false
  for i = 1, 4 do
    local cx, cy = b.x + b.cells[i][1], b.y + b.cells[i][2]
    if cy >= 0 then b.grid[cy * BW + cx] = b.kind else above = true end
  end
  if above then b.dead = true sfx(2, 300, 40, 700, 0.5) return end
  local cleared = 0
  for y = 0, BH - 1 do
    local full = true
    for x = 0, BW - 1 do if b.grid[y * BW + x] == 0 then full = false break end end
    if full then
      cleared = cleared + 1
      for x = 0, BW - 1, 2 do burst(b.ox + x * S + 6, 30 + y * S + 6, 2, COLORS[b.grid[y * BW + x]], 3, 30, 0.1) end
      for yy = y, 1, -1 do for x = 0, BW - 1 do b.grid[yy * BW + x] = b.grid[(yy - 1) * BW + x] end end
      for x = 0, BW - 1 do b.grid[x] = 0 end
    end
  end
  b.swapped = false
  if cleared > 0 then
    b.combo = b.combo + 1
    b.lines = b.lines + cleared
    local l = level + b.lines // 10
    b.score = b.score + ({100, 300, 500, 800})[cleared] * l + (b.combo - 1) * 50 * l
    b.note, b.note_t = ({tr'Rij!', tr'Dubbel!', tr'Drie!', tr'VIER!'})[cleared] .. (b.combo > 1 and ' x' .. b.combo or ''), 60
    b.flash = 6
    sfx(0, 400 + cleared * 100, 800 + cleared * 200, 120 + cleared * 60, 0.4)
    local send = ({0, 1, 2, 4})[cleared] + (b.combo > 2 and 1 or 0)
    local cut = math.min(send, b.garbage)
    b.garbage, send = b.garbage - cut, send - cut
    for _, o in ipairs(boards) do if o ~= b then o.garbage = o.garbage + send end end
  else
    b.combo = 0
    if b.garbage > 0 then add_garbage(b, math.min(b.garbage, 6)) b.garbage = math.max(0, b.garbage - 6) end
    sfx(3, 200, 100, 50, 0.3)
  end
  next_piece(b)
end
local function move(b, dx)
  if fits(b, b.cells, b.x + dx, b.y) then b.x = b.x + dx b.lock = 0 sfx(1, 300, 300, 20, 0.2) return true end
end
local function turn_(b, dir)
  local r = rotate(b.cells, b.cells.n, dir)
  for _, k in ipairs({0, -1, 1, -2, 2}) do
    if fits(b, r, b.x + k, b.y) then b.cells, b.x, b.lock = r, b.x + k, 0 sfx(1, 500, 600, 30, 0.2) return true end
  end
  if fits(b, r, b.x, b.y - 1) then b.cells, b.y = r, b.y - 1 return true end
end
local function drop_y(b, cells, x, y) while fits(b, cells, x, y + 1) do y = y + 1 end return y end
local function hold(b)
  if b.swapped then return end
  local k = b.held
  b.held = b.kind
  next_piece(b, k)
  b.swapped = true
  sfx(1, 700, 400, 60, 0.3)
end
-- Rekent uit hoe goed een plek is: weinig gaten, laag en vlak
local function judge(b, cells, x, y)
  local g, heights, holes, lines = b.grid, {}, 0, 0
  local mine = {}
  for i = 1, 4 do mine[(y + cells[i][2]) * BW + x + cells[i][1]] = true end
  for cy = 0, BH - 1 do
    local full = true
    for cx = 0, BW - 1 do if g[cy * BW + cx] == 0 and not mine[cy * BW + cx] then full = false break end end
    if full then lines = lines + 1 end
  end
  local sum, bump = 0, 0
  for cx = 0, BW - 1 do
    local h = 0
    for cy = 0, BH - 1 do
      local on = g[cy * BW + cx] ~= 0 or mine[cy * BW + cx]
      if on and h == 0 then h = BH - cy elseif not on and h > 0 then holes = holes + 1 end
    end
    sum = sum + h
    if cx > 0 then bump = bump + math.abs(h - heights[cx - 1]) end
    heights[cx] = h
  end
  return lines * 7.6 - sum * 5.1 / 10 * 1 - holes * 3.6 - bump * 1.8 / 5
end
local function think(b)
  -- Per stap een paar plekken, zo blijft het beeld vloeiend
  if not b.plan then b.plan = {r = 0, x = -2, best = -1e9, cells = b.cells} end
  local p = b.plan
  if p.r < 4 then
    for x = p.x, math.min(p.x + 2, BW - 1) do
      if fits(b, p.cells, x, b.y) then
        local v = judge(b, p.cells, x, drop_y(b, p.cells, x, b.y)) + rnd(({6, 2, 0.1})[level])
        if v > p.best then p.best, p.to_x, p.to_r = v, x, p.r end
      end
    end
    p.x = p.x + 3
    if p.x >= BW then p.x, p.r, p.cells = -2, p.r + 1, rotate(p.cells, p.cells.n, 1) end
    return
  end
  if clock % ({14, 8, 4})[level] ~= 0 then return end
  if (p.to_r or 0) > 0 then turn_(b, 1) p.to_r = p.to_r - 1
  elseif p.to_x and p.to_x ~= b.x then if not move(b, sgn(p.to_x - b.x)) then p.to_x = nil end
  else b.y = drop_y(b, b.cells, b.x, b.y) place(b) end
end
function init(m, l)
  mode, level, clock = m, l, 0
  boards = m == 1 and {new_board(1, 191)} or {new_board(1, 66), new_board(m == 2 and 2 or nil, 316)}
  music(136, 'G4 . D5 . C5 B4 . A4 G4 . B4 . A4 . . . F#4 . A4 . C5 B4 . A4 G4 . E4 . D4 . . .',
    'G2 . D3 . G2 . D3 . E2 . B2 . D3 . D3 . D2 . A2 . D2 . A2 . C3 . G2 . D3 . D2 .')
end
function update()
  clock = clock + 1
  for _, b in ipairs(boards) do
    if b.note_t then b.note_t = b.note_t - 1 if b.note_t == 0 then b.note_t = nil end end
    if b.flash > 0 then b.flash = b.flash - 1 end
    if not b.dead then
      local p, soft = b.player, false
      if p then
        if btnr(LEFT, p, 10, 3) then move(b, -1) end
        if btnr(RIGHT, p, 10, 3) then move(b, 1) end
        if btnp(A, p) then turn_(b, 1) end
        if btnp(B, p) then turn_(b, -1) end
        if btnp(X, p) or btnp(Y, p) or btnp(L, p) or btnp(R, p) then hold(b) end
        soft = btn(DOWN, p)
        if btnp(UP, p) then
          local y = drop_y(b, b.cells, b.x, b.y)
          b.score = b.score + (y - b.y) * 2
          b.y = y
          place(b)
          goto next
        end
      else think(b) if b.dead then goto next end end
      b.fall = b.fall + 1
      if fits(b, b.cells, b.x, b.y + 1) then
        b.lock = 0
        if b.fall >= (soft and math.min(3, speed(b)) or speed(b)) then
          b.y, b.fall = b.y + 1, 0
          if soft then b.score = b.score + 1 end
        end
      else
        b.lock = b.lock + 1
        if b.lock > 30 then place(b) end
      end
    end
    ::next::
  end
  if mode == 1 then
    if boards[1].dead then finish(tr'Vol!', boards[1].score, boards[1].lines .. tr' rijen') end
  elseif boards[1].dead or boards[2].dead then
    local first = boards[2].dead
    if mode == 2 then finish(first and tr'Blauw wint!' or tr'Oranje wint!', nil, boards[1].score .. ' - ' .. boards[2].score)
    else finish(first and tr'Gewonnen!' or tr'Verloren', first and boards[1].score or nil, boards[1].lines .. tr' rijen') end
  end
end
local function cell(x, y, k)
  local c = COLORS[k]
  local n = S - 1
  box(x, y, n, n, mixc(c, BLACK, 0.4), 2)
  box(x, y, n, n - 1.5, mixc(c, WHITE, 0.35), 2)
  box(x + 1, y + 1.5, n - 2, n - 3.5, c, 1.5)
  box(x + 2, y + 2, n - 6, 2, WHITE, 1, 0.45)
end
local tiles, back = {}
local function mini(kind, x, y)
  if not kind then return end
  for i = 1, 4 do local c = SHAPES[kind][i] rectf(x + c[1] * 8, y + c[2] * 8, 7, 7, COLORS[kind]) end
end
function draw()
  if not back then
    for k = 1, #COLORS do cls(CLEAR) cell(0, 0, k) tiles[k] = grab(0, 0, S - 1, S - 1, true) end
    cls(NAVY)
    grad(0, 0, W, H, mixc(INDIGO, NAVY, 0.3), mixc(NAVY, BLACK, 0.6))
    glow(90, 60, 200, PURPLE, 0.4) glow(440, 250, 210, OCEAN, 0.45)
    for i = 1, 26 do local x, y, q = i * 97 % W, i * 61 % H, 8 + i * 7 % 16 box(x, y, q, q, WHITE, 3, 0.035) end
    back = grab()
  end
  spr(back, 0, 0)
  for i, b in ipairs(boards) do
    local x0, y0 = b.ox, 30
    local rim = b.flash > 0 and WHITE or i == 1 and P1 or P2
    box(x0 - 8, y0 - 8, BW * S + 15, BH * S + 15, rim, 9, b.flash > 0 and 0.5 or 0.15)
    box(x0 - 3, y0 - 3, BW * S + 5, BH * S + 5, rim, 4)
    grad(x0 - 1, y0 - 1, BW * S + 1, BH * S + 1, mixc(NAVY, BLACK, 0.45), BLACK)
    for x = 1, BW - 1 do rectf(x0 + x * S - 1, y0, 1, BH * S, WHITE, 0.06) end
    for y = 0, BH - 1 do for x = 0, BW - 1 do
      local k = b.grid[y * BW + x]
      if k ~= 0 then spr(tiles[k], x0 + x * S, y0 + y * S) end
    end end
    if not b.dead then
      local gy = drop_y(b, b.cells, b.x, b.y)
      for c = 1, 4 do
        local cx, cy = b.cells[c][1], b.cells[c][2]
        if gy + cy >= 0 then box(x0 + (b.x + cx) * S, y0 + (gy + cy) * S, S - 1, S - 1, COLORS[b.kind], 2, 0.28) end
        if b.y + cy >= 0 then cell(x0 + (b.x + cx) * S, y0 + (b.y + cy) * S, b.kind) end
      end
    else shade(x0, y0, BW * S, BH * S, BLACK, 0.6) end
    if b.garbage > 0 then rectf(x0 - 9, y0 + BH * S - b.garbage * S, 4, b.garbage * S, RED) end
    local side = x0 + BW * S + 8
    text(tr'Straks', side, 32, SILVER)
    for n = 1, 3 do mini(b.queue[n], side, 28 + n * 26) end
    text(tr'Voorraad', x0 - 60, 32, SILVER)
    mini(b.held, x0 - 54, 54)
    text(b.score, x0 + BW * S / 2, 8, WHITE, 1, 1)
    text(tr'Rijen', side, 150, SILVER) text(b.lines, side, 163, WHITE)
    text(tr'Tempo', side, 186, SILVER) text(level + b.lines // 10, side, 199, WHITE)
    if b.note_t then text(b.note, x0 + BW * S / 2, 110 + b.note_t // 2, YELLOW, 2, 1, BLACK) end
    if mode == 3 and i == 2 then text(tr'Scherm', side, 270, ORANGE) end
  end
  parts()
end
