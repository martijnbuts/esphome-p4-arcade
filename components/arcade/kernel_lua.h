#pragma once
// Gemaakt met tools/embed.py uit kernel.lua
static const char *const KERNEL_LUA =
    R"KERN(-- Kern van de spelkast: menu, startscherm, pauze, uitslag, records en muziek.
-- Elk spel is een los .lua-bestand met een eigen omgeving; zie games/LEESMIJ.md voor de afspraken.
local G = _G
local floor, min, max, sin = math.floor, math.min, math.max, math.sin
local W, H = 512, 300
G.W, G.H, G.PI, G.TAU = W, H, math.pi, math.pi * 2

-- Kleuren van het palet met een naam
local names = {'BLACK','NAVY','PLUM','BROWN','RUST','ORANGE','TAN','SKIN','YELLOW','LIME','GREEN','TEAL','OLIVE','MUD',
  'SLATE','INDIGO','OCEAN','BLUE','SKY','CYAN','ICE','WHITE','SILVER','MAUVE','GREY','DARK','PURPLE','RED','CORAL','PINK',
  'MOSS','GOLD'}
for i, n in ipairs(names) do G[n] = i - 1 end
G.P1, G.P2 = SKY, ORANGE

function G.clamp(v, a, b) return v < a and a or v > b and b or v end
function G.lerp(a, b, t) return a + (b - a) * t end
function G.sgn(v) return v > 0 and 1 or v < 0 and -1 or 0 end
function G.dist(ax, ay, bx, by) local x, y = ax - bx, ay - by return (x * x + y * y) ^ 0.5 end
-- Raken twee rechthoeken met x, y, w, h elkaar?
function G.hit(a, b) return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h end
function G.pick(list) return list[rndi(1, #list)] end
-- Loopt van achter naar voren, zodat f(item) true mag geven om het item weg te halen
function G.each(list, f)
  for i = #list, 1, -1 do
    if f(list[i], i) then list[i] = list[#list]; list[#list] = nil end
  end
end
function G.shuffle(list)
  for i = #list, 2, -1 do local j = rndi(1, i); list[i], list[j] = list[j], list[i] end
  return list
end
-- Kleinste draai van hoek a naar hoek b
function G.turn(a, b) return (b - a + math.pi) % (2 * math.pi) - math.pi end
local function ctext(s, y, c, scale, shadow) text(s, W / 2, y, c, scale or 1, 1, shadow) end
G.ctext = ctext
-- Balk bovenaan voor de stand
function G.hud(h)
  grad(0, 0, W, h - 1, mixc(NAVY, WHITE, 0.14), mixc(NAVY, BLACK, 0.3))
  rectf(0, h - 1, W, 1, mixc(NAVY, SKY, 0.4))
  rectf(0, h, W, 2, BLACK, 0.3)
end
-- Sterrenhemel met nevels in twee kleuren, als achtergrond voor cls(); blijft als plaatje bewaard
function G.space(a, b)
  cls(BLACK)
  grad(0, 0, W, H, mixc(BLACK, a, 0.16), mixc(BLACK, b, 0.10))
  for i = 1, 9 do
    glow(i * 193 % W, i * 131 % H, 70 + i * 29 % 60, i % 2 == 0 and a or b, 0.2)
  end
  for i = 1, 130 do
    local x, y = (i * 197 + i * i * 13) % W, (i * 89 + i * i * 7) % H
    circf(x, y, i % 9 == 0 and 0.4 or 0, i % 5 == 0 and mixc(WHITE, b, 0.5) or WHITE, 0.25 + i % 4 * 0.2)
    if i % 13 == 0 then glow(x, y, 6, WHITE, 0.5) end
  end
  return grab()
end
-- Lichtstreep of kogel met gloed
function G.beam(x1, y1, x2, y2, c, w)
  line(x1, y1, x2, y2, c, w + 3, 0.3)
  line(x1, y1, x2, y2, c, w)
  line(x1, y1, x2, y2, WHITE, 1, 0.7)
end
function G.orb(x, y, r, c, reach)
  glow(x, y, reach or r * 4, c, 0.6)
  circf(x, y, r, c)
  circf(x, y, r * 0.45, WHITE, 0.85)
end
function G.time_text(steps)
  local t = floor(steps / 6)
  return string.format('%d:%02d.%d', t // 600, t // 10 % 60, t % 10)
end

-- ── Taal ──
-- Teksten staan in het Nederlands in de code; tr() zoekt de vertaling op, eerst bij het spel en dan hier. Een spel geeft
-- zijn vertalingen met translations = {en = {['Einde'] = 'Game over'}}. Zonder vertaling blijft de tekst zoals hij is.
local LANGUAGES = {'nl', 'en'}
local shared = {en = {
  ['1 speler'] = '1 player',
  ['2 spelers'] = '2 players',
  ['2 spelers samen'] = '2 players together',
  ['2 spelers duel'] = '2 player duel',
  ['1 tegen het scherm'] = '1 against the screen',
  ['2 tegen elkaar'] = '2 against each other',
  ['2 samen tegen 2'] = '2 together against 2',
  ['2 samen'] = '2 together',
  ['Makkelijk'] = 'Easy',
  ['Gewoon'] = 'Normal',
  ['Moeilijk'] = 'Hard',
  ['Rustig'] = 'Relaxed',
  ['Snel'] = 'Fast',
  ['Blauw wint!'] = 'Blue wins!',
  ['Oranje wint!'] = 'Orange wins!',
  ['Gewonnen!'] = 'You win!',
  ['Verloren'] = 'You lose',
  ['Verslagen'] = 'Defeated',
  ['Gelijk!'] = 'A draw!',
  ['Einde'] = 'Game over',
  ['Punten'] = 'Points',
  ['Punten '] = 'Points ',
  ['Klaar?'] = 'Ready?',
  ['Ronde '] = 'Round ',
  ['Blauw'] = 'Blue',
  ['Oranje'] = 'Orange',
  ['Groen'] = 'Green',
  ['Roze'] = 'Pink',
  ['Scherm'] = 'Screen',
  ['1 of 2 spelers'] = '1 or 2 players', ['Spellen'] = 'Games', ['Stil'] = 'Muted', ['Geluid'] = 'Sound', ['Terug'] = 'Back',
  ['Geen gamepad: toetsenbord of aanraken'] = 'No gamepad: keyboard or touch',
  ['Geen spellen gevonden'] = 'No games found',
  ['Zet ze in de map "spellen" op de USB-stick of in Home Assistant'] = 'Put them on the USB stick or in Home Assistant',
  ['A of tik: spelen     B: terug     X: taal     Y: geluid'] = 'A or tap: play     B: back     X: language     Y: sound',
  ['     Meer: omlaag'] = '     More: down',
  ['Spelers'] = 'Players', ['Niveau'] = 'Level', ['Record: '] = 'Best: ', ['Nieuw record!'] = 'New record!',
  ['Verder'] = 'Continue', ['Opnieuw'] = 'Restart', ['Stoppen'] = 'Quit', ['Pauze'] = 'Paused',
  ['Geluid: uit'] = 'Sound: off', ['Geluid: aan'] = 'Sound: on', ['A: nog een keer     B: menu'] = 'A: play again     B: menu',
  ['Dit spel is gestopt door een fout'] = 'This game stopped because of an error',
  ['Druk op een knop om terug te gaan'] = 'Press a button to go back', ['Geen spel met de naam '] = 'No game called ',
  ['Home Assistant is niet bereikbaar'] = 'Home Assistant cannot be reached',
  ['Geen spellen in Home Assistant'] = 'No games in Home Assistant',
}}
local language = LANGUAGES[_load('taal')] or _language()
local game                -- het lopende spel: zijn globale variabelen
function G.tr(s)
  local own = game and rawget(game, 'translations')
  own = own and own[language]
  local general = shared[language]
  return own and own[s] or general and general[s] or s
end
function G.lang() return language end

-- ── Geluid ──
local muted = _load('dempen') == 1
local raw_sfx = sfx
function G.sfx(...) if not muted then raw_sfx(...) end end
local song, song_at, song_wait = nil, 0, 0
local semi = {C = -9, D = -7, E = -5, F = -4, G = -2, A = 0, B = 2}
local function parse(line)
  local out = {}
  for t in line:gmatch('%S+') do
    local n, s, o = t:match('^([A-G])(#?)(%d)$')
    out[#out + 1] = n and 440 * 2 ^ ((semi[n] + (s == '#' and 1 or 0)) / 12 + tonumber(o) - 4) or 0
  end
  return out
end
-- music(tempo, 'C4 E4 . G4', 'C2 . . .'): elke noot is een achtste, een punt is stil. Zonder argumenten: stop.
function G.music(bpm, ...)
  song = nil
  if not bpm then return end
  song = {steps = max(4, floor(1800 / bpm))}
  for i, line in ipairs({...}) do song[i] = parse(line) end
  song_at, song_wait = 0, 0
end
local function song_step()
  if not song or muted then return end
  if song_wait > 0 then song_wait = song_wait - 1 return end
  song_wait = song.steps - 1
  for i, notes in ipairs(song) do
    local f = notes[song_at % #notes + 1]
    if f > 0 then raw_sfx(i == 1 and 0 or 1, f, f, song.steps * 17, i == 1 and 0.16 or 0.3) end
  end
  song_at = song_at + 1
end
local function blip() sfx(1, 600, 900, 50, 0.3) end
local function ok() sfx(0, 500, 1000, 90, 0.25) end

-- ── Spellen ──
local carts = {}
local icons = {}
local function read_carts()
  for i = 1, _carts() do
    local name, source = _cart(i)
    -- Per taal, met '' voor een regel zonder taal erbij
    local c = {name = name, index = i, titles = {[''] = name}, texts = {[''] = ''}, color = OCEAN}
    for key, code, value in source:sub(1, 1600):gmatch('%-%- (%a+)%.?(%a*): ([^\r\n]+)') do
      if key == 'titel' or key == 'title' then c.titles[code] = value
      elseif key == 'tekst' or key == 'text' then c.texts[code] = value
      elseif key == 'kleur' or key == 'color' then c.color = tonumber(value) or OCEAN
      elseif key == 'spelers' or key == 'players' then c.who = value
      elseif key == 'start' then c.launch = value
      elseif key == 'icoon' or key == 'icon' then
        local good, s = pcall(sprite, value)
        if good then c.icon = s else log(name .. ': ' .. s) end
      end
    end
    carts[#carts + 1] = c
  end
end
-- Namen in de gekozen taal, en daarop gesorteerd
local function name_carts()
  for _, c in ipairs(carts) do
    c.title = c.titles[language] or c.titles['']
    c.about = c.texts[language] or c.texts['']
  end
  table.sort(carts, function(a, b) return a.title < b.title end)
end

local state = 'menu'
local cur = 1             -- gekozen spel
local cart, info          -- lopend spel
local mode, level, row = 1, 1, 3
local result, wait = nil, 0
local pause_row = 1
local message
local back, back_color
local t = 0

local function key(kind) return cart.name .. '/' .. mode .. '/' .. level .. (kind or '') end
local function next_language()
  local chosen = carts[cur]
  for i, l in ipairs(LANGUAGES) do
    if l == language then
      i = i % #LANGUAGES + 1
      language = LANGUAGES[i]
      _store('taal', i)
      break
    end
  end
  name_carts()
  for i, c in ipairs(carts) do if c == chosen then cur = i end end
end
function G.best(kind) return _load(key(kind)) end

local function fail(text)
  message = tostring(text)
  log(message)
  state, game = 'error', nil
  music()
end
-- Roept een functie van het spel aan; een fout stopt alleen dat spel
local function run(name, ...)
  local f = game and game[name]
  if not f then return end
  local good, err = xpcall(f, _traceback, ...)
  if not good then fail(err) end
end

local function load_game(c)
  if c.launch then _launch(c.launch) return end
  cart = c
  local env = setmetatable({}, {__index = G})
  local _, source = _cart(c.index)
  local chunk, err = load(source, '=' .. c.name, 't', env)
  if not chunk then return fail(err) end
  game = env
  local good, e = xpcall(chunk, _traceback)
  if not good then return fail(e) end
  info = env.info or {}
  info.modes = info.modes or {tr'1 speler'}
  info.levels = info.levels or {tr'Gewoon'}
  mode = clamp(_load(c.name .. '/mode'), 1, #info.modes)
  level = _load(c.name .. '/level')
  if level < 1 or level > #info.levels then level = clamp(info.level or 1, 1, #info.levels) end
  row = 3
  state = 'setup'
end

local function begin_game()
  _parts_clear()
  back, back_color = nil, nil
  hush()
  music()
  cam()
  _store(cart.name .. '/mode', mode)
  _store(cart.name .. '/level', level)
  local who = info.players and info.players[mode] or (mode > 1 and 2 or 1)
  players(who)
  touchpad(not info.touch)
  result, wait = nil, 0
  state = 'play'
  run('init', mode, level)
end

local function to_menu()
  music()
  hush()
  _parts_clear()
  game, cart, info, result = nil, nil, nil, nil
  players(1)
  touchpad(false)
  state = 'menu'
  collectgarbage()
end

-- finish('Gewonnen!', 1200): einde van het spel. Zonder score wordt er niets bewaard.
function G.finish(title, score, detail)
  if result then return end
  result = {title = title, score = score, detail = detail}
  wait = 50
  if score then
    local old = _load(key())
    if info.low then
      if score > 0 and (old == 0 or score < old) then _store(key(), score); result.record = true end
    elseif score > old then _store(key(), score); result.record = true end
    result.best = result.record and score or old
  end
  music()
  if result.record then
    for i, f in ipairs({523, 659, 784, 1047}) do sfx(0, f, f, 90 * i, 0.2) end
  end
end
function G.ended() return result ~= nil end
local function score_text(v) return info.low and time_text(v) or tostring(v) end

-- ── Bediening van de menu's ──
local function anyp(b) return btnp(b, 1) or btnp(b, 2) end
local function anyr(b) return btnr(b, 1) or btnr(b, 2) end
local tx, ty, tdown, tnew
local function tapped(x, y, w, h) return tnew and tx >= x and tx < x + w and ty >= y and ty < y + h end

local COLS, TW, TH, PAGE = 5, 98, 42, 25
local function tile(i)
  local at = i - 1 - (cur - 1) // PAGE * PAGE
  return 7 + at % COLS * (TW + 2), 33 + at // COLS * (TH + 3)
end
local function menu_update()
  if #carts == 0 then
    if anyp(B) or anyp(START) or anyp(A) or tnew then _quit() end
    return
  end
  local old = cur
  if anyr(RIGHT) then cur = cur % #carts + 1 end
  if anyr(LEFT) then cur = (cur - 2) % #carts + 1 end
  if anyr(DOWN) then cur = cur + COLS <= #carts and cur + COLS or (cur - 1) // COLS < (#carts - 1) // COLS and #carts or (cur - 1) % COLS + 1 end
  if anyr(UP) then
    cur = cur - COLS
    if cur < 1 then
      cur = cur + ((#carts - 1) // COLS + 1) * COLS
      if cur > #carts then cur = cur - COLS end
    end
  end
  if cur ~= old then blip() end
  local page = (cur - 1) // PAGE * PAGE
  for i = page + 1, min(page + PAGE, #carts) do
    local x, y = tile(i)
    if tapped(x, y, TW, TH) then cur = i ok() load_game(carts[i]) return end
  end
  if tapped(440, 0, 72, 30) then _quit() return end
  if tapped(370, 0, 66, 30) or anyp(Y) then muted = not muted _store('dempen', muted and 1 or 0) blip() end
  if tapped(322, 0, 46, 30) or anyp(X) then next_language() blip() return end
  if #carts > PAGE and tapped(0, 262, W, 38) then cur = (page + PAGE) % #carts + 1 end
  if anyp(A) then ok() load_game(carts[cur]) elseif anyp(B) or anyp(SELECT) then _quit() end
end

local function wrap(s, width)
  local lines, line = {}, ''
  for word in s:gmatch('%S+') do
    local try = line == '' and word or line .. ' ' .. word
    if textw(try) > width and line ~= '' then lines[#lines + 1] = line line = word else line = try end
  end
  if line ~= '' then lines[#lines + 1] = line end
  return lines
end
G.wrap = wrap

local function backdrop(c)
  cls(NAVY)
  c = c or INDIGO
  if back_color == c then spr(back, 0, 0) return end
  grad(0, 0, W, H, mixc(NAVY, c, 0.4), mixc(NAVY, BLACK, 0.7))
  glow(90, 40, 190, mixc(c, WHITE, 0.15), 0.3)
  glow(430, 270, 170, c, 0.3)
  back, back_color = grab(), c
end
local function button(s, x, y, w, h, on, c)
  local k = on and (c or BLUE) or SLATE
  box(x, y + 1, w, h, BLACK, 6, 0.35)
  box(x, y, w, h, mixc(k, WHITE, 0.18), 6)
  box(x, y + 1, w, h - 1, k, 6)
  text(s, x + w / 2, y + h / 2 - 6, on and WHITE or SILVER, 1, 1)
end

local function menu_draw()
  backdrop()
  text(tr'Spellen', 10, 5, WHITE, 2, 0, BLACK)
  local a, b = gamepads()
  local pads = (a and 1 or 0) + (b and 1 or 0)
  text(pads == 0 and tr'Geen gamepad: toetsenbord of aanraken' or pads == 1 and '1 gamepad' or '2 gamepads', 98, 11, SILVER)
  button(language:upper(), 326, 5, 40, 22, true, OCEAN)
  button(muted and tr'Stil' or tr'Geluid', 374, 5, 58, 22, not muted, TEAL)
  button(tr'Terug', 444, 5, 60, 22, false)
  if #carts == 0 then
    ctext(tr'Geen spellen gevonden', 110, WHITE, 2)
    ctext(tr'Zet ze in de map "spellen" op de USB-stick of in Home Assistant', 150, SILVER)
    return
  end
  local page = (cur - 1) // PAGE * PAGE
  for i = page + 1, min(page + PAGE, #carts) do
    local c = carts[i]
    local x, y = tile(i)
    local on = i == cur
    local k = mixc(c.color, BLACK, on and 0.1 or 0.42)
    if on then
      box(x - 3, y - 3, TW + 6, TH + 6, WHITE, 10, 0.14 + sin(t * 0.08) * 0.06)
      box(x - 1, y - 1, TW + 2, TH + 2, WHITE, 8)
    else box(x + 1, y + 2, TW, TH, BLACK, 7, 0.4) end
)KERN"
    R"KERN(    box(x, y, TW, TH, mixc(k, WHITE, 0.2), 7)
    box(x, y + 1, TW, TH - 1, k, 7)
    clip(x + 3, y + 3, TW - 6, TH - 6)
    glow(x + TW / 2, y + 14, 44, WHITE, on and 0.4 or 0.2)
    clip()
    if c.icon then spr(c.icon, x + TW / 2 - 12, y + 3 + (on and floor(sin(t * 0.1) * 2) or 0), 0, 3) end
    text(c.title, x + TW / 2, y + TH - 14, WHITE, 1, 1, BLACK)
  end
  local c = carts[cur]
  text(c.about, 10, 264, WHITE)
  if _note() ~= '' and t < 600 then text(tr(_note()), W - 10, 264, ORANGE, 1, 2) end
  text(tr(c.who or '1 speler') .. '     ' .. tr'A of tik: spelen     B: terug     X: taal     Y: geluid' .. (#carts > PAGE and tr'     Meer: omlaag' or ''), 10, 281, SILVER)
end

local function change(list, value, d) return (value - 1 + d) % #list + 1 end
local function setup_update()
  if anyr(DOWN) then row = row % 3 + 1 blip() end
  if anyr(UP) then row = (row - 2) % 3 + 1 blip() end
  local d = (anyr(RIGHT) and 1 or 0) - (anyr(LEFT) and 1 or 0)
  if tapped(140, 172, 360, 26) then row = 1 d = tx < 250 and -1 or 1 end
  if tapped(140, 202, 360, 26) then row = 2 d = tx < 250 and -1 or 1 end
  if d ~= 0 then
    if row == 1 then mode = change(info.modes, mode, d) blip() elseif row == 2 then level = change(info.levels, level, d) blip() end
  end
  if tapped(140, 236, 232, 36) or anyp(START) then ok() begin_game() return end
  if anyp(A) then
    ok()
    if row == 3 then begin_game() else row = row + 1 end
    return
  end
  if anyp(B) or anyp(SELECT) or tapped(440, 0, 72, 30) then blip() to_menu() end
end
local function setup_draw()
  backdrop(cart.color)
  if cart.icon then glow(54, 54, 60, WHITE, 0.3) spr(cart.icon, 18, 18 + floor(sin(t * 0.06) * 3), 0, 9) end
  text(cart.title, 106, 16, WHITE, 3, 0, BLACK)
  button(tr'Terug', 444, 5, 60, 22, false)
  local y = 54
  for _, line in ipairs(info.help or {cart.about}) do
    for _, l in ipairs(wrap(line, 390)) do text(l, 106, y, ICE) y = y + 14 end
  end
  local function pickrow(n, label, list, value, py)
    text(label, 60, py + 7, row == n and WHITE or SILVER)
    button('', 140, py, 232, 26, row == n)
    if #list > 1 then text('<', 152, py + 7, WHITE) text('>', 356, py + 7, WHITE) end
    text(list[value], 256, py + 7, WHITE, 1, 1)
  end
  pickrow(1, tr'Spelers', info.modes, mode, 172)
  pickrow(2, tr'Niveau', info.levels, level, 202)
  box(140, 236, 232, 36, mixc(row == 3 and GREEN or TEAL, WHITE, 0.25), 8)
  box(140, 237, 232, 35, row == 3 and GREEN or TEAL, 8)
  text('Start', 256, 243, WHITE, 2, 1, BLACK)
  local b = best()
  if b ~= 0 then text(tr'Record: ' .. score_text(b), 256, 280, YELLOW, 1, 1) end
end

local choices = {'Verder', 'Opnieuw', 'Geluid', 'Stoppen'}
local function pause_update()
  if anyr(DOWN) then pause_row = pause_row % 4 + 1 blip() end
  if anyr(UP) then pause_row = (pause_row - 2) % 4 + 1 blip() end
  local go = anyp(A)
  for i = 1, 4 do if tapped(176, 78 + i * 34, 160, 28) then pause_row = i go = true end end
  if anyp(START) or anyp(SELECT) or anyp(B) then state = 'play' return end
  if not go then return end
  ok()
  if pause_row == 1 then state = 'play'
  elseif pause_row == 2 then begin_game()
  elseif pause_row == 3 then muted = not muted _store('dempen', muted and 1 or 0)
  else to_menu() end
end
local function play_draw()
  cam()
  run('draw')
  cam()
  clip()
end
local function pause_draw()
  play_draw()
  if state ~= 'pause' then return end
  shade(0, 0, W, H, BLACK, 0.6)
  box(154, 66, 204, 192, BLACK, 12, 0.4)
  box(156, 66, 200, 188, mixc(NAVY, SKY, 0.4), 10)
  box(157, 67, 198, 186, NAVY, 9)
  text(tr'Pauze', 256, 76, WHITE, 2, 1)
  for i, c in ipairs(choices) do
    button(i == 3 and (muted and tr'Geluid: uit' or tr'Geluid: aan') or tr(c), 176, 78 + i * 34, 160, 28, i == pause_row)
  end
end

local function result_draw()
  local h = result.detail and 150 or 132
  shade(0, 0, W, H, BLACK, 0.45)
  glow(256, 74 + h / 2, 230, result.record and YELLOW or SKY, 0.35)
  box(96, 74, 320, h, mixc(NAVY, WHITE, 0.6), 12)
  box(97, 75, 318, h - 2, NAVY, 11)
  ctext(result.title, 88, WHITE, textw(result.title) > 145 and 2 or 3, BLACK)
  local y = 128
  if result.detail then ctext(result.detail, y, ICE) y = y + 18 end
  if result.score then
    ctext(score_text(result.score), y - 4, YELLOW, 2)
    ctext(result.record and (t // 15 % 2 == 0 and tr'Nieuw record!' or '') or tr'Record: ' .. score_text(result.best), y + 22, result.record and LIME or SILVER)
  end
  ctext(tr'A: nog een keer     B: menu', 56 + h, SILVER)
end

function _update()
  t = t + 1
  local x, y, d, n = touch()
  tx, ty, tdown, tnew = x, y, d, n
  if state == 'menu' then menu_update()
  elseif state == 'setup' then setup_update()
  elseif state == 'play' then
    if result then
      if wait > 0 then
        wait = wait - 1
        _parts_step()
      else
        if anyp(A) or anyp(START) or (tnew and tx < 256) then ok() begin_game()
        elseif anyp(B) or anyp(SELECT) or tnew then ok() to_menu() end
      end
      return
    end
    if anyp(START) or anyp(SELECT) or (info.touch and tapped(482, 0, 30, 30)) then state = 'pause' pause_row = 1 blip() return end
    _parts_step()
    song_step()
    run('update')
  elseif state == 'pause' then pause_update()
  elseif state == 'error' then
    if anyp(A) or anyp(B) or anyp(START) or tnew then to_menu() end
  end
end

function _draw()
  if state == 'menu' then menu_draw()
  elseif state == 'setup' then setup_draw()
  elseif state == 'play' then
    play_draw()
    if state == 'play' then
      if info.touch and touch_mode() then
        box(484, 2, 26, 26, SLATE, 6) rectf(491, 8, 4, 14, WHITE) rectf(499, 8, 4, 14, WHITE)
      end
      if result and wait < 25 then result_draw() end
    end
  elseif state == 'pause' then pause_draw() end
  if state == 'error' then
    cls(PLUM)
    text(tr'Dit spel is gestopt door een fout', 10, 10, WHITE, 2)
    local y = 44
    for line in message:gmatch('[^\n]+') do
      for _, l in ipairs(wrap(line, 490)) do if y < 270 then text(l, 10, y, ICE) y = y + 13 end end
    end
    text(tr'Druk op een knop om terug te gaan', 10, 284, YELLOW)
  end
end

-- Van buitenaf
function _start(name, m, l)
  for i, c in ipairs(carts) do
    if c.name == name then
      cur = i
      load_game(c)
      if state == 'setup' then
        mode, level = clamp(m, 1, #info.modes), clamp(l, 1, #info.levels)
        begin_game()
      end
      return
    end
  end
  fail(tr'Geen spel met de naam ' .. name)
end
function _set_pause(on) if on and state == 'play' and not result then state = 'pause' pause_row = 1 end end
function _state() return state, message, result and result.title, result and result.score, #carts end
function _cart_info(i) local c = carts[i] if c.launch then return c.name, 0, 0 end load_game(c) local a, b = #info.modes, #info.levels to_menu() return c.name, a, b end

touchpad(false)
read_carts()
name_carts()
)KERN";
