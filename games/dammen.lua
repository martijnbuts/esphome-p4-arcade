-- titel: Dammen
-- titel.en: Draughts
-- tekst: Het Nederlandse bord van 10 bij 10, tegen het scherm of tegen elkaar.
-- tekst.en: International draughts on a 10 by 10 board, against the screen or each other.
-- icoon: ........ ..7777.. .777777. .777777. .666666. .222222. ..2222.. ........
-- kleur: 4
-- spelers: 1 of 2 spelers
translations = {en = {
  ['Kies een steen met A en daarna het vak waar hij heen gaat, of tik op het bord.'] = 'Pick a piece with A and then the square it goes to, or tap the board.',
  ['Slaan is verplicht, en je moet de meeste stenen slaan die kan.'] = 'Capturing is compulsory, and you must take as many pieces as you can.',
  ['Een dam mag schuin zo ver als hij wil. B = steen loslaten, X = zet terug.'] = 'A king moves diagonally as far as it likes. B = let go, X = take back a move.',
  ['Remise'] = 'Draw',
  ['25 zetten zonder slaan'] = '25 moves without a capture',
  ['Wit wint!'] = 'White wins!',
  ['Zwart wint!'] = 'Black wins!',
  ['Slaan is verplicht'] = 'You must capture',
  ['Je moet er '] = 'You must take ',
  [' slaan'] = ' ',
  ['Dam!'] = 'King!',
  ['Wit'] = 'White',
  ['Zwart'] = 'Black',
  ['Jij (wit)'] = 'You (white)',
  ['Denkt na'] = 'Thinking',
  ['Zet terug'] = 'Undo',
  ['X: zet terug'] = 'X: undo',
}}

info = {
  modes = {tr'1 tegen het scherm', tr'2 spelers'}, players = {1, 2}, touch = true,
  levels = {tr'Makkelijk', tr'Gewoon', tr'Moeilijk'}, level = 1,
  help = {tr'Kies een steen met A en daarna het vak waar hij heen gaat, of tik op het bord.',
    tr'Slaan is verplicht, en je moet de meeste stenen slaan die kan.',
    tr'Een dam mag schuin zo ver als hij wil. B = steen loslaten, X = zet terug.'}}
local board, side, cx, cy, sel, moves, clock, mode, level, anim, thinking, history, last, quiet, dead, note_t, note
local S, OX, OY = 28, 116, 12
-- 0 leeg, 1 wit, 2 zwart, 3 witte dam, 4 zwarte dam. Vakken 0..99, alleen donkere vakken tellen
local function dark(x, y) return (x + y) % 2 == 1 end
local function own(p, s) return p == s or p == s + 2 end
local function foe(p, s) return p ~= 0 and p ~= s and p ~= s + 2 end
local DIR = {{1, 1}, {-1, 1}, {1, -1}, {-1, -1}}
-- Alle slagen vanaf een vak; bewaart alleen de langste
local function captures(b, from, s, out)
  local king = b[from] > 2
  local piece = b[from]
  b[from] = 0
  local taken, path = {}, {from}
  local gone = {}
  local function go(at)
    local more = false
    local x, y = at % 10, at // 10
    for d = 1, 4 do
      local dx, dy = DIR[d][1], DIR[d][2]
      local nx, ny = x + dx, y + dy
      if king then while nx >= 0 and nx < 10 and ny >= 0 and ny < 10 and b[ny * 10 + nx] == 0 do nx, ny = nx + dx, ny + dy end end
      if nx > 0 and nx < 9 and ny > 0 and ny < 9 then
        local hit_ = ny * 10 + nx
        if foe(b[hit_], s) and not gone[hit_] then
          local lx, ly = nx + dx, ny + dy
          while lx >= 0 and lx < 10 and ly >= 0 and ly < 10 and b[ly * 10 + lx] == 0 do
            more = true
            gone[hit_] = true
            taken[#taken + 1] = hit_ path[#path + 1] = ly * 10 + lx
            go(ly * 10 + lx)
            taken[#taken] = nil path[#path] = nil
            gone[hit_] = nil
            if not king then break end
            lx, ly = lx + dx, ly + dy
          end
        end
      end
    end
    if not more and #taken > 0 and #taken >= out.n then
      if #taken > out.n then out.n = #taken for i = #out, 1, -1 do out[i] = nil end end
      local m = {from = from, to = at, take = {}, path = {}}
      for i = 1, #taken do m.take[i] = taken[i] end
      for i = 1, #path do m.path[i] = path[i] end
      out[#out + 1] = m
    end
  end
  go(from)
  b[from] = piece
end
local function all_moves(b, s)
  local out = {n = 0}
  for i = 0, 99 do if own(b[i], s) then captures(b, i, s, out) end end
  if out.n > 0 then return out end
  local fwd = s == 1 and -1 or 1
  for i = 0, 99 do
    local p = b[i]
    if own(p, s) then
      local x, y = i % 10, i // 10
      if p <= 2 then
        for dx = -1, 1, 2 do local nx, ny = x + dx, y + fwd if nx >= 0 and nx < 10 and ny >= 0 and ny < 10 and b[ny * 10 + nx] == 0 then out[#out + 1] = {from = i, to = ny * 10 + nx} end end
      else
        for d = 1, 4 do
          local nx, ny = x + DIR[d][1], y + DIR[d][2]
          while nx >= 0 and nx < 10 and ny >= 0 and ny < 10 and b[ny * 10 + nx] == 0 do out[#out + 1] = {from = i, to = ny * 10 + nx} nx, ny = nx + DIR[d][1], ny + DIR[d][2] end
        end
      end
    end
  end
  return out
end
-- Doet een zet en geeft terug wat nodig is om hem ongedaan te maken
local function play(b, m)
  local undo = {piece = b[m.from], took = {}}
  local p = b[m.from]
  b[m.from] = 0
  if m.take then for i, t in ipairs(m.take) do undo.took[i] = b[t] b[t] = 0 end end
  if p <= 2 and m.to // 10 == (p == 1 and 0 or 9) then p = p + 2 end
  b[m.to] = p
  return undo
end
local function back_(b, m, u) b[m.to] = 0 if m.take then for i, t in ipairs(m.take) do b[t] = u.took[i] end end b[m.from] = u.piece end
local function value(b)
  local v = 0
  for i = 0, 99 do
    local p = b[i]
    if p ~= 0 then
      local x, y = i % 10, i // 10
      local mid = 4 - math.abs(x - 4.5) + 0.5
      if p == 1 then v = v + 100 + (9 - y) * 2 + mid + (y == 9 and 5 or 0) elseif p == 2 then v = v - 100 - y * 2 - mid - (y == 0 and 5 or 0) elseif p == 3 then v = v + 290 + mid else v = v - 290 - mid end
    end
  end
  return v
end
local nodes
local function search(b, s, depth, a, z)
  nodes = nodes + 1
  -- Het beeld moet blijven lopen: na een aantal standen even teruggeven
  if nodes % 60 == 0 then coroutine.yield() end
  local list = all_moves(b, s)
  if #list == 0 then return -10000 - depth end
  if depth <= 0 and list.n == 0 then return s == 1 and value(b) or -value(b) end
  if depth <= -4 then return s == 1 and value(b) or -value(b) end
  for _, m in ipairs(list) do
    local u = play(b, m)
    local v = -search(b, 3 - s, depth - 1, -z, -a)
    back_(b, m, u)
    if v > a then a = v if a >= z then break end end
  end
  return a
end
local function think()
  local copy = {}
  for i = 0, 99 do copy[i] = board[i] end
  local list = shuffle(all_moves(copy, side))
  local best_, bv = list[1], -1e9
  if #list > 1 then
    for depth = 1, ({1, 3, 5})[level] do
      local round_, rv = nil, -1e9
      for _, m in ipairs(list) do
        local u = play(copy, m)
        local v = -search(copy, 3 - side, depth - 1, -1e9, -rv) + (level == 1 and rnd(70) or rnd(4))
        back_(copy, m, u)
        if v > rv then round_, rv = m, v end
        coroutine.yield()
      end
      best_, bv = round_, rv
      if nodes > 26000 then break end
    end
  end
  return best_
end
local function begin_turn()
  moves = all_moves(board, side)
  sel = nil
  if #moves == 0 or quiet >= 50 then
    local w = quiet >= 50 and 0 or 3 - side
    if w == 0 then finish(tr'Remise', nil, tr'25 zetten zonder slaan')
    elseif mode == 1 then local n = 0 for i = 0, 99 do if own(board[i], 1) then n = n + (board[i] > 2 and 3 or 1) end end finish(w == 1 and tr'Gewonnen!' or tr'Verloren', w == 1 and level * 100 + n * 5 or nil)
    else finish(w == 1 and tr'Wit wint!' or tr'Zwart wint!') end
    return
  end
  if moves.n > 0 and (mode == 2 or side == 1) then note, note_t = moves.n == 1 and tr'Slaan is verplicht' or tr'Je moet er ' .. moves.n .. tr' slaan', 110 end
  if mode == 1 and side == 2 then nodes = 0 thinking = coroutine.create(think) think_t = 0 end
end
function init(m, l)
  mode, level, clock, quiet, side, cx, cy, anim, thinking, last, history, note_t, dead = m, l, 0, 0, 1, 4, 5, nil, nil, nil, {}, 0, {0, 0}
  board = {}
  for y = 0, 9 do for x = 0, 9 do board[y * 10 + x] = dark(x, y) and (y < 4 and 2 or y > 5 and 1) or 0 end end
  begin_turn()
  music(70, 'G4 . . B4 . . D5 . . B4 . . C5 . . A4 . . F#4 . . D4 . .', 'G2 . . . . . B2 . . . . . C3 . . . . . D3 . . . . .')
end
local function do_move(m)
  local copy = {} for i = 0, 99 do copy[i] = board[i] end
  history[#history + 1] = {board = copy, side = side, quiet = quiet, dead = {dead[1], dead[2]}}
  if #history > 60 then table.remove(history, 1) end
  anim = {m = m, piece = board[m.from], t = 0, leg = 1, path = m.path or {m.from, m.to}}
  sel = nil
  last = m
end
local function choose(at)
  if own(board[at], side) then
    for _, m in ipairs(moves) do if m.from == at then sel = at sfx(1, 500, 700, 40, 0.3) return end end
    sfx(2, 160, 120, 80, 0.3)
    return
  end
  if sel then for _, m in ipairs(moves) do if m.from == sel and m.to == at then do_move(m) return end end end
  sel = nil
end
function update()
  clock = clock + 1
  note_t = math.max(0, note_t - 1)
  if anim then
    anim.t = anim.t + (anim.m.take and 0.06 or 0.09)
    if anim.t >= 1 then
      anim.t = 0
      if anim.m.take then local t = anim.m.take[anim.leg] burst(OX + (t % 10 + 0.5) * S, OY + (t // 10 + 0.5) * S, 14, own(board[t], 1) and SKIN or BROWN, 2, 30, 0.05) sfx(3, 500, 150, 90, 0.4) anim.gone = anim.gone or {} anim.gone[t] = true
      else sfx(3, 300, 200, 40, 0.3) end
      anim.leg = anim.leg + 1
      if anim.leg >= #anim.path then
        local m, before = anim.m, board[anim.m.from]
        play(board, m)
        if m.take then dead[3 - side] = dead[3 - side] + #m.take quiet = 0 elseif before > 2 then quiet = quiet + 1 else quiet = 0 end
        if board[m.to] > 2 and before <= 2 then sfx(0, 500, 1300, 300, 0.4) note, note_t = tr'Dam!', 70 end
        anim = nil
        side = 3 - side
        begin_turn()
      end
    end
    return
  end
  if thinking then
    think_t = think_t + 1
    local ok_, m = coroutine.resume(thinking)
    if not ok_ then error(m) end
    if coroutine.status(thinking) == 'dead' then if think_t > 25 then thinking = nil do_move(m) else local keep = m thinking = coroutine.create(function() while think_t < 26 do coroutine.yield() end return keep end) end end
    return
  end
  local p = mode == 2 and side or 1
  if btnr(LEFT, p, 13, 5) then cx = math.max(0, cx - 1) end
  if btnr(RIGHT, p, 13, 5) then cx = math.min(9, cx + 1) end
  if btnr(UP, p, 13, 5) then cy = math.max(0, cy - 1) end
  if btnr(DOWN, p, 13, 5) then cy = math.min(9, cy + 1) end
  if btnp(A, p) then choose(cy * 10 + cx) end
  if btnp(B, p) then sel = nil end
  local tx, ty, _, new = touch()
  if (btnp(X, p) or (new and tx < OX - 6 and ty > 246)) and #history > 0 then
    local h
    repeat h = table.remove(history) until not h or mode == 2 or h.side == 1
    if h then board, side, quiet, dead, last = h.board, h.side, h.quiet, h.dead, nil begin_turn() end
    return
  end
  if new and tx >= OX and tx < OX + 10 * S and ty >= OY and ty < OY + 10 * S then cx, cy = (tx - OX) // S, (ty - OY) // S choose(cy * 10 + cx) end
end
local function stone(x, y, p, r)
  local c, d = p % 2 == 1 and SKIN or BROWN, p % 2 == 1 and TAN or BLACK
  circf(x + 1.5, y + 3, r, BLACK, 0.35) circf(x, y + 1.5, r, d) ball(x, y - 1, r, c) circ(x, y - 1, r - 3, d, 0.5) circ(x, y - 1, r - 5.5, d, 0.4)
  if p > 2 then
    circf(x, y - 4.5, r, d) ball(x, y - 7, r, c)
    for k = -1, 1 do tri(x + k * 5 - 3, y - 3, x + k * 5 + 3, y - 3, x + k * 5, y - 12, YELLOW) end rectf(x - 8, y - 5, 17, 3, YELLOW)
  end
end
local back
local stones = {}
function draw()
  if not back then
    for p = 1, 4 do cls(CLEAR) stone(16, 20, p, 11) stones[p] = grab(0, 0, 32, 36, true) end
  cls(MUD)
  grad(0, 0, W, H, mixc(BROWN, BLACK, 0.2), mixc(BROWN, BLACK, 0.7))
  box(OX - 2, OY - 2, 10 * S + 12, 10 * S + 10, BLACK, 6, 0.4) grad(OX - 6, OY - 6, 10 * S + 12, 10 * S + 12, RUST, BROWN) rect(OX - 6, OY - 6, 10 * S + 12, 10 * S + 12, TAN, 1)
  for y = 0, 9 do for x = 0, 9 do local c = dark(x, y) and mixc(MUD, BROWN, 0.5) or SKIN rectf(OX + x * S, OY + y * S, S, S, c) for i = 0, 4 do rectf(OX + x * S, OY + y * S + 1 + i * 6 + (x * 3 + y * 5 + i) % 4, S, 0.5, BLACK, 0.05 + (x + y + i) % 3 * 0.02) end end end
    back = grab()
  end
  spr(back, 0, 0)
  local function mark(i, c) rect(OX + i % 10 * S, OY + i // 10 * S, S, S, c, 2) end
  if last and not anim then mark(last.from, GOLD) mark(last.to, GOLD) end
  local mine = not anim and not thinking and (mode == 2 or side == 1)
  if mine then
    if sel then mark(sel, LIME) for _, m in ipairs(moves) do if m.from == sel then circf(OX + (m.to % 10 + 0.5) * S, OY + (m.to // 10 + 0.5) * S, 5 + math.sin(clock * 0.15) * 1.5, LIME) end end
    elseif clock % 60 < 40 then for _, m in ipairs(moves) do if moves.n > 0 or level == 1 then mark(m.from, moves.n > 0 and ORANGE or mixc(MUD, LIME, 0.5)) end end end
  end
  for i = 0, 99 do
    local p = board[i]
    if p ~= 0 and not (anim and (i == anim.m.from or anim.gone and anim.gone[i])) then spr(stones[p], OX + (i % 10 + 0.5) * S - 16, OY + (i // 10 + 0.5) * S - 20) end
  end
  if anim then
    local a, b = anim.path[anim.leg], anim.path[anim.leg + 1]
    local t = anim.t
    stone(OX + (lerp(a % 10, b % 10, t) + 0.5) * S, OY + (lerp(a // 10, b // 10, t) + 0.5) * S - math.sin(t * PI) * (anim.m.take and 16 or 4), anim.piece, 12)
  end
  if mine and not touch_mode() then rect(OX + cx * S - 1, OY + cy * S - 1, S + 2, S + 2, side == 1 and P1 or P2, 3) end
  parts()
  for s = 1, 2 do
    local x = s == 1 and 10 or 406
    box(x, 12, 96, 70, side == s and NAVY or BLACK, 6)
    if side == s then rect(x, 12, 96, 70, s == 1 and P1 or P2, 1) end
    text(mode == 2 and (s == 1 and tr'Wit' or tr'Zwart') or s == 1 and tr'Jij (wit)' or tr'Scherm', x + 48, 18, WHITE, 1, 1)
    stone(x + 24, 52, s, 11) text('x' .. dead[3 - s], x + 44, 44, WHITE, 2)
  end
  if thinking then text(tr'Denkt na' .. ('.'):rep(clock // 15 % 4), 454, 90, ORANGE, 1, 1) end
  if note_t > 0 then for i, l in ipairs(wrap(note, 96)) do text(l, side == 1 and 58 or 454, 96 + i * 14, YELLOW, 1, 1) end end
  if #history > 0 then box(10, 254, 96, 34, SLATE, 6) text(touch_mode() and tr'Zet terug' or tr'X: zet terug', 58, 265, SILVER, 1, 1) end
end
