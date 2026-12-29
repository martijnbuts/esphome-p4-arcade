-- titel: Juwelen
-- titel.en: Jewels
-- tekst: Wissel edelstenen, maak kettingreacties en haal elk level het doel.
-- tekst.en: Swap gems, make chain reactions and reach the goal of every level.
-- icoon: ..jjj... .jlljj.. .jjjjj.. ..jjj.9. ...j.999 rr...999 rrr...9. rr......
-- kleur: 29
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Op de tijd'] = 'Against the clock',
  ['Zet je vakje op een steen, houd A vast en duw een kant op. Of sleep met je vinger.'] = 'Put your square on a gem, hold A and push. Or drag with your finger.',
  ['Vier op een rij geeft een bom, vijf een regenboogsteen, een hoek een kruissteen.'] = 'Four in a row makes a bomb, five a rainbow gem, a corner a cross gem.',
  ['Duel: kettingreacties gooien stenen op slot bij de ander.'] = 'Duel: chain reactions lock gems on the other side.',
  ['Opnieuw!'] = 'Shuffle!',
  ['Geen beurten meer'] = 'No more moves',
  ['Tijd!'] = 'Time!',
  ['Doel'] = 'Goal',
  ['Beurten'] = 'Moves',
  ['Tijd'] = 'Time',
}}

info = {
  modes = {tr'1 speler', tr'2 spelers duel', tr'Op de tijd'}, players = {1, 2, 1}, touch = true,
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 1,
  help = {tr'Zet je vakje op een steen, houd A vast en duw een kant op. Of sleep met je vinger.',
    tr'Vier op een rij geeft een bom, vijf een regenboogsteen, een hoek een kruissteen.',
    tr'Duel: kettingreacties gooien stenen op slot bij de ander.'}}
local N, S = 8, 32
local COLORS = {RED, LIME, SKY, YELLOW, PINK, ORANGE, WHITE}
local boards, mode, level, clock, stage, goal, moves, limit, back
local gems = {}
local function shape(k, x, y, r, special)
  local c = COLORS[k] or WHITE
  local d, l = mixc(c, BLACK, 0.4), mixc(c, WHITE, 0.55)
  if k == 1 then circf(x, y, r, d) circf(x, y - 1, r - 1, c) circf(x - r * 0.35, y - r * 0.4, r * 0.3, l)
  elseif k == 2 then rectf(x - r * 0.85, y - r * 0.85, r * 1.7, r * 1.7, d) rectf(x - r * 0.85 + 1, y - r * 0.85, r * 1.7 - 2, r * 1.7 - 3, c) rectf(x - r * 0.5, y - r * 0.55, r, r * 0.8, l)
  elseif k == 3 then tri(x, y - r, x - r, y, x + r, y, c) tri(x, y + r, x - r, y, x + r, y, d) tri(x, y - r * 0.6, x - r * 0.5, y, x + r * 0.5, y, l)
  elseif k == 4 then tri(x, y - r, x - r, y + r * 0.8, x + r, y + r * 0.8, d) tri(x, y - r + 2, x - r + 3, y + r * 0.65, x + r - 3, y + r * 0.65, c) tri(x, y - r * 0.4, x - r * 0.4, y + r * 0.35, x + r * 0.4, y + r * 0.35, l)
  elseif k == 5 then circf(x - r * 0.42, y - r * 0.3, r * 0.55, c) circf(x + r * 0.42, y - r * 0.3, r * 0.55, c) tri(x - r * 0.95, y - r * 0.05, x + r * 0.95, y - r * 0.05, x, y + r, c) circf(x - r * 0.45, y - r * 0.4, r * 0.2, l)
  elseif k == 6 then tri(x - r * 0.5, y - r * 0.9, x + r * 0.5, y - r * 0.9, x + r, y, d) tri(x - r * 0.5, y - r * 0.9, x - r, y, x + r, y, c) tri(x - r, y, x + r, y, x - r * 0.5, y + r * 0.9, c) tri(x + r, y, x + r * 0.5, y + r * 0.9, x - r * 0.5, y + r * 0.9, d) circf(x, y, r * 0.4, l)
  elseif k == 7 then for a = 0, 4 do local q = a * TAU / 5 - PI / 2 tri(x + math.cos(q) * r, y + math.sin(q) * r, x + math.cos(q + 2.2) * r * 0.5, y + math.sin(q + 2.2) * r * 0.5, x + math.cos(q - 2.2) * r * 0.5, y + math.sin(q - 2.2) * r * 0.5, c) end circf(x, y, r * 0.3, SILVER) end
end
local function mark(k, x, y, r, special)
  local c = COLORS[k] or WHITE
  if special == 'bom' then circ(x, y, r + 1, clock % 20 < 10 and WHITE or c) circf(x, y, 4, BLACK) circf(x, y, 2, clock % 20 < 10 and YELLOW or RED)
  elseif special == 'kruis' then rectf(x - r, y - 1, r * 2, 3, WHITE) rectf(x - 1, y - r, 3, r * 2, WHITE)
  elseif special == 'alles' then for i = 1, 6 do local a = clock * 0.06 + i * TAU / 6 circf(x + math.cos(a) * r * 0.6, y + math.sin(a) * r * 0.6, r * 0.35, COLORS[i]) end circf(x, y, 4, WHITE) end
end
local function at(b, x, y) return x >= 0 and x < N and y >= 0 and y < N and b.g[y * N + x] or nil end
local function new_gem(b) return {k = rndi(1, b.kinds), dy = 0} end
local function find(b)
  local hits, list = {}, {}
  for y = 0, N - 1 do for x = 0, N - 1 do
    local g = at(b, x, y)
    if g and g.k > 0 then
      for d = 0, 1 do
        local px = at(b, x - (1 - d), y - d)
        if not (px and px.k == g.k) then
          local n = 1
          while true do local o = at(b, x + n * (1 - d), y + n * d) if o and o.k == g.k then n = n + 1 else break end end
          if n >= 3 then list[#list + 1] = {x = x, y = y, n = n, d = d, k = g.k} for i = 0, n - 1 do local key = (y + i * d) * N + x + i * (1 - d) hits[key] = (hits[key] or 0) + 1 end end
        end
      end
    end
  end end
  return hits, list
end
local function possible(b)
  for y = 0, N - 1 do for x = 0, N - 1 do
    for d = 0, 1 do
      local p, q = y * N + x, (y + d) * N + x + (1 - d)
      if x + (1 - d) < N and y + d < N and not b.g[p].lock and not b.g[q].lock then
        if b.g[p].k == 0 or b.g[q].k == 0 then return {x, y, d} end
        b.g[p], b.g[q] = b.g[q], b.g[p]
        local _, l = find(b)
        b.g[p], b.g[q] = b.g[q], b.g[p]
        if #l > 0 then return {x, y, d} end
      end
    end
  end end
end
local function fill(b)
  repeat
    b.g = {}
    for i = 0, N * N - 1 do b.g[i] = new_gem(b) end
    local tries = 0
    local hits, list = find(b)
    while #list > 0 and tries < 60 do for k in pairs(hits) do b.g[k] = new_gem(b) end hits, list = find(b) tries = tries + 1 end
  until #list == 0 and possible(b)
  for i = 0, N * N - 1 do b.g[i].dy = -260 - (N - i // N) * 6 end
end
local function board(i, x) local b = {i = i, ox = x, oy = 36, cx = 3, cy = 3, score = 0, shown = 0, chain = 0, state = 'fall', idle = 0, kinds = 5 + (level > 1 and 1 or 0) + (level > 2 and mode ~= 2 and 1 or 0)} fill(b) return b end
function init(m, l)
  mode, level, clock, stage = m, l, 0, 1
  boards, back = {}, nil
  if m == 2 then boards[1] = board(1, 0) boards[2] = board(2, 256) else boards[1] = board(1, 128) end
  goal, moves, limit = 1200 + l * 300, 24, m == 1 and nil or 60 * (m == 2 and 150 or 100)
  music(96, 'C5 . E5 . G5 . E5 . A4 . C5 . E5 . . . F4 . A4 . C5 . A4 . G4 . B4 . D5 . . .', 'C3 . . . E3 . . . A2 . . . C3 . . . F2 . . . A2 . . . G2 . . . B2 . . .')
end
local function px(b, x) return b.ox + x * S + S / 2 end
local function py(b, y) return b.oy + y * S + S / 2 end
local function remove(b, key, n)
  local g = b.g[key]
  if not g or g.gone then return end
  local x, y = key % N, key // N
  g.gone = true
  burst(px(b, x), py(b, y), 7, COLORS[g.k] or WHITE, 2.2, 28, 0.06)
  b.score = b.score + 10 * b.chain
  if g.lock then g.lock = nil end
  if g.special == 'bom' then sfx(3, 700, 60, 300, 0.5) for i = -1, 1 do for j = -1, 1 do if at(b, x + i, y + j) then remove(b, (y + j) * N + x + i) end end end
  elseif g.special == 'kruis' then sfx(2, 1500, 300, 250, 0.4) for i = 0, N - 1 do remove(b, y * N + i) remove(b, i * N + x) end
    b.beams = {x = x, y = y, t = 14}
  elseif g.special == 'alles' then local k = n or rndi(1, b.kinds) sfx(4, 400, 1800, 400, 0.4) for i = 0, N * N - 1 do if b.g[i].k == k then remove(b, i) end end end
end
local function swap(b, x, y, dx, dy)
  local x2, y2 = x + dx, y + dy
  if b.state ~= 'idle' or not at(b, x, y) or not at(b, x2, y2) or at(b, x, y).lock or at(b, x2, y2).lock then return end
  b.sw = {x, y, x2, y2, 0}
  b.state = 'swap'
  b.pick = nil
  sfx(1, 500, 700, 60, 0.3)
end
local function step(b)
  b.shown = b.shown + math.ceil((b.score - b.shown) / 8)
  if b.beams then b.beams.t = b.beams.t - 1 if b.beams.t <= 0 then b.beams = nil end end
  if b.note then b.note.t = b.note.t - 1 if b.note.t <= 0 then b.note = nil end end
  if b.state == 'swap' then
    local s = b.sw
    s[5] = s[5] + 1
    if s[5] >= 9 then
      local p, q = s[2] * N + s[1], s[4] * N + s[3]
      b.g[p], b.g[q] = b.g[q], b.g[p]
      local a, c = b.g[p], b.g[q]
      if not s.back and (a.k == 0 or c.k == 0) then
        b.chain = 1
        local star, other = a.k == 0 and p or q, a.k == 0 and c or a
        remove(b, star, other.k > 0 and other.k or rndi(1, b.kinds))
        b.moved = true
        b.state, b.t, b.sw = 'clear', 12, nil
        return
      end
      local _, list = find(b)
      if #list > 0 or s.back then
        if s.back then b.state, b.sw = 'idle', nil else b.at, b.state, b.sw, b.chain, b.moved = q, 'match', nil, 0, true end
      else b.sw = {s[1], s[2], s[3], s[4], 0, back = true} sfx(2, 200, 150, 80, 0.3) end
    end
  elseif b.state == 'match' then
    local hits, list = find(b)
    if #list == 0 then
      if b.chain > 1 then
        b.note = {s = 'x' .. b.chain .. '!', t = 60}
        if mode == 2 then
          local o = boards[3 - b.i]
          for _ = 1, (b.chain - 1) * 2 do local g = o.g[rndi(0, N * N - 1)] if g and g.k > 0 then g.lock = 2 end end
        end
      end
      b.chain = 0
      b.state = 'idle'
      if not possible(b) then fill(b) b.state = 'fall' b.note = {s = tr'Opnieuw!', t = 70} end
      return
    end
    b.chain = b.chain + 1
    sfx(0, 350 + b.chain * 110, 500 + b.chain * 180, 130, 0.35)
    -- Bijzondere stenen: 5 op een rij, een hoek of kruis, 4 op een rij
    local make = {}
    for _, l in ipairs(list) do
      local spot
      for i = 0, l.n - 1 do local key = (l.y + i * l.d) * N + l.x + i * (1 - l.d) if key == b.at then spot = key end if hits[key] > 1 then make[key] = {k = l.k, special = 'kruis'} end end
      spot = spot or (l.y + l.n // 2 * l.d) * N + l.x + l.n // 2 * (1 - l.d)
      if l.n >= 5 then make[spot] = {k = 0, special = 'alles'} elseif l.n == 4 and not make[spot] then make[spot] = {k = l.k, special = 'bom'} end
    end
    for k in pairs(hits) do remove(b, k) end
    for k, g in pairs(make) do if b.g[k].gone then b.g[k] = {k = g.k, special = g.special, dy = 0} sfx(4, 700, 1600, 200, 0.3) end end
    b.at = nil
    b.state, b.t = 'clear', 12
  elseif b.state == 'clear' then
    b.t = b.t - 1
    if b.t <= 0 then
      for x = 0, N - 1 do
        local w = N - 1
        for y = N - 1, 0, -1 do
          local g = b.g[y * N + x]
          if not g.gone then if w ~= y then b.g[w * N + x] = g g.dy = g.dy - (w - y) * S end w = w - 1 end
        end
        local n = w + 1
        for y = w, 0, -1 do local g = new_gem(b) g.dy = -n * S - (w - y) * 3 b.g[y * N + x] = g end
      end
      b.state = 'fall'
    end
  elseif b.state == 'fall' then
    local busy = false
    b.v = (b.v or 0) + 0.55
    for i = 0, N * N - 1 do local g = b.g[i] if g.dy < 0 then g.dy = math.min(0, g.dy + b.v + 1) if g.dy < 0 then busy = true end end end
    if not busy then b.v = 0 b.state = 'match' sfx(3, 250, 150, 40, 0.15) end
  end
  if b.state == 'idle' then b.idle = b.idle + 1 else b.idle = 0 b.hint = nil end
  if b.idle == 420 and level < 3 then b.hint = possible(b) end
end
local function control(b)
  local p = b.i
  if btn(A, p) then
    b.pick = true
    for i, d in ipairs({{LEFT, -1, 0}, {RIGHT, 1, 0}, {UP, 0, -1}, {DOWN, 0, 1}}) do
      if btnp(d[1], p) then local x, y = b.cx, b.cy swap(b, x, y, d[2], d[3]) if b.state == 'swap' then b.cx, b.cy = clamp(x + d[2], 0, N - 1), clamp(y + d[3], 0, N - 1) end b.used = true end
    end
  else
    b.pick = nil
    if btnr(LEFT, p, 13, 5) then b.cx = (b.cx - 1) % N end
    if btnr(RIGHT, p, 13, 5) then b.cx = (b.cx + 1) % N end
    if btnr(UP, p, 13, 5) then b.cy = (b.cy - 1) % N end
    if btnr(DOWN, p, 13, 5) then b.cy = (b.cy + 1) % N end
  end
end
function update()
  clock = clock + 1
  local tx, ty, down, new = touch()
  for _, b in ipairs(boards) do
    control(b)
    local x, y = (tx - b.ox) // S, (ty - b.oy) // S
    if new and at(b, x, y) then b.drag = {x, y, tx, ty} b.cx, b.cy = x, y end
    if b.drag and down then
      local dx, dy = tx - b.drag[3], ty - b.drag[4]
      if math.abs(dx) > 14 or math.abs(dy) > 14 then
        if math.abs(dx) > math.abs(dy) then swap(b, b.drag[1], b.drag[2], sgn(dx), 0) else swap(b, b.drag[1], b.drag[2], 0, sgn(dy)) end
        b.drag = nil
      end
    elseif not down then b.drag = nil end
    step(b)
    if b.moved and b.state == 'idle' then
      b.moved = nil
      for i = 0, N * N - 1 do local g = b.g[i] if g.lock then g.lock = g.lock - 1 if g.lock <= 0 then g.lock = nil end end end
      if mode == 1 then moves = moves - 1 end
    end
  end
  local b = boards[1]
  if mode == 1 then
    if b.state == 'idle' and b.score >= goal then
      stage = stage + 1
      sfx(0, 500, 1600, 500, 0.4)
      b.note = {s = 'Level ' .. stage .. '!', t = 90}
      goal = goal + 1200 + stage * 350 + level * 200
      moves = 22 + math.min(10, stage)
      if stage % 3 == 0 then b.kinds = math.min(7, b.kinds + 1) end
    elseif moves <= 0 and b.state == 'idle' then finish(tr'Geen beurten meer', b.score, 'Level ' .. stage) end
  else
    limit = limit - 1
    if limit <= 0 then
      limit = 0
      if boards[1].state == 'idle' and (not boards[2] or boards[2].state == 'idle') then
        if mode == 2 then local o = boards[2] finish(b.score == o.score and tr'Gelijk!' or b.score > o.score and tr'Blauw wint!' or tr'Oranje wint!', nil, b.score .. ' - ' .. o.score)
        else finish(tr'Tijd!', b.score) end
      end
    elseif limit < 600 and limit % 60 == 0 then sfx(0, 800, 800, 60, 0.3) end
  end
end
function draw()
  if not back then
    for k = 1, 7 do cls(CLEAR) circf(16, 27, 9, BLACK, 0.12) circf(16, 26, 7, BLACK, 0.15) shape(k, 16, 16, 12) gems[k] = grab(0, 0, 32, 32, true) end
    cls(NAVY)
    grad(0, 0, W, H, mixc(PLUM, PURPLE, 0.3), mixc(NAVY, BLACK, 0.35))
    glow(60, 40, 170, PURPLE, 0.5) glow(450, 260, 190, INDIGO, 0.55)
    for i = 1, 24 do glow(i * 113 % W, i * 71 % H, 5 + i % 4 * 3, WHITE, 0.25) end
    for _, b in ipairs(boards) do
      box(b.ox - 5, b.oy - 5, N * S + 9, N * S + 9, WHITE, 8, 0.16) box(b.ox - 3, b.oy - 3, N * S + 5, N * S + 5, mixc(NAVY, BLACK, 0.4), 6)
      for y = 0, N - 1 do for x = 0, N - 1 do local c = (x + y) % 2 == 0 and mixc(INDIGO, NAVY, 0.35) or mixc(INDIGO, NAVY, 0.65) box(b.ox + x * S, b.oy + y * S, S - 1, S - 1, mixc(c, WHITE, 0.12), 4) box(b.ox + x * S, b.oy + y * S + 1, S - 1, S - 2, c, 4) end end
    end
    back = grab()
  end
  spr(back, 0, 0)
  for _, b in ipairs(boards) do
    clip(b.ox, b.oy, N * S, N * S)
    if b.hint and clock % 40 < 24 then rect(b.ox + b.hint[1] * S, b.oy + b.hint[2] * S, S * (2 - b.hint[3]), S * (1 + b.hint[3]), WHITE, 2) end
    for y = 0, N - 1 do for x = 0, N - 1 do
      local g = b.g[y * N + x]
      if not g.gone then
        local gx, gy = px(b, x), py(b, y) + g.dy
        local s = b.sw
        if s then
          local f = s[5] / 9
          if x == s[1] and y == s[2] then gx, gy = gx + (s[3] - s[1]) * S * f, gy + (s[4] - s[2]) * S * f elseif x == s[3] and y == s[4] then gx, gy = gx - (s[3] - s[1]) * S * f, gy - (s[4] - s[2]) * S * f end
        end
        if gy > b.oy - S then
          if gems[g.k] then spr(gems[g.k], gx - 16, gy - 16) else shape(g.k, gx, gy, 12) end
          if g.special then mark(g.k, gx, gy, 12, g.special) end
          if g.lock then rect(gx - 14, gy - 14, 28, 28, SILVER, 2) line(gx - 13, gy - 13, gx + 13, gy + 13, SILVER, 2) line(gx + 13, gy - 13, gx - 13, gy + 13, SILVER, 2) end
        end
      elseif b.t and b.t > 6 then glow(px(b, x), py(b, y), 26, WHITE, 0.8) circ(px(b, x), py(b, y), 18 - b.t, WHITE) end
    end end
    if b.beams then rectf(b.ox, py(b, b.beams.y) - b.beams.t, N * S, b.beams.t * 2, CYAN, 0.35) rectf(px(b, b.beams.x) - b.beams.t, b.oy, b.beams.t * 2, N * S, CYAN, 0.35) rectf(b.ox, py(b, b.beams.y) - b.beams.t / 2, N * S, b.beams.t, WHITE) rectf(px(b, b.beams.x) - b.beams.t / 2, b.oy, b.beams.t, N * S, WHITE) end
    if not touch_mode() then rect(b.ox + b.cx * S - 1, b.oy + b.cy * S - 1, S + 1, S + 1, b.pick and (clock % 10 < 5 and YELLOW or WHITE) or b.i == 1 and P1 or P2, b.pick and 3 or 2) end
    clip()
    if b.note then text(b.note.s, b.ox + 128, 140 + b.note.t // 3, YELLOW, 3, 1, BLACK) end
  end
  parts()
  if mode == 2 then
    text(boards[1].shown, 10, 8, P1, 2) text(boards[2].shown, W - 10, 8, P2, 2, 2)
    local s = limit // 60 ctext(string.format('%d:%02d', s // 60, s % 60), 8, WHITE, 2)
    rectf(255, 34, 2, H, BLACK)
  else
    local b = boards[1]
    box(8, 40, 112, 60, mixc(NAVY, WHITE, 0.25), 8) box(8, 40 + 1, 112, 59, NAVY, 8) text(tr'Punten', 64, 48, SILVER, 1, 1) text(b.shown, 64, 66, WHITE, 2, 1)
    box(392, 40, 112, 60, mixc(NAVY, WHITE, 0.25), 8) box(392, 40 + 1, 112, 59, NAVY, 8)
    if mode == 1 then
      text(tr'Doel', 448, 48, SILVER, 1, 1) text(goal, 448, 66, YELLOW, 2, 1)
      box(392, 108, 112, 60, mixc(NAVY, WHITE, 0.25), 8) box(392, 108 + 1, 112, 59, NAVY, 8) text(tr'Beurten', 448, 116, SILVER, 1, 1) text(moves, 448, 134, moves < 5 and RED or WHITE, 2, 1)
      box(8, 108, 112, 60, mixc(NAVY, WHITE, 0.25), 8) box(8, 108 + 1, 112, 59, NAVY, 8) text('Level', 64, 116, SILVER, 1, 1) text(stage, 64, 134, WHITE, 2, 1)
      rectf(128, 24, 256, 6, DARK) rectf(128, 24, 256 * math.min(1, b.shown / goal), 6, LIME)
    else local s = limit // 60 text(tr'Tijd', 448, 48, SILVER, 1, 1) text(string.format('%d:%02d', s // 60, s % 60), 448, 66, s < 10 and RED or YELLOW, 2, 1) end
  end
end
