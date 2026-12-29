-- =========================================================
-- Stato: PLAY di WORDS
-- Riceve in params:
--   mode    = "play" | "demo" (il computer gioca da solo, piano)
--   level   = 1..3 (S.LEVELS: EASY, NORMAL, HARD)
--   preview = solo per gli screenshot ("play" | "pause" | "gameover" | "lost")
--
-- Le regole stanno in logic.lua; qui ci sono input, suoni e disegno.
--   Tastiera: A-Z scrivono, BACKSPACE cancella, INVIO conferma,
--   TAB pausa (P è una lettera!), ESC menu (la partita resta salvata).
--   Dito o mouse: la tastiera a schermo sotto le caselle.
-- Caselle + tastiera sono il "board" di core/arrange.lua: si
-- ingrandiscono, e in verticale vanno in alto con le colonne sotto.
-- =========================================================

local Registry     = require("games.words.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Platform     = require("core.platform")
local PhoneMenu    = require("core.phonemenu")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local Arrange      = require("core.arrange")
local Pause        = require("core.pause")
local S            = require("games.words.settings")
local Logic        = require("games.words.logic")
local Scores       = require("games.words.scores")
local Tiles        = require("games.words.tiles")

local M = {}

M.portrait = true

local W, H = 880, 360
local SIDE_W = (W - 310) / 2 - 20
local SIDE_H_TALL = 210

-- Dove stanno la griglia e la tastiera (coordinate della tela 880x360):
--   PC                griglia al centro, tastiera sotto, colonne ai lati
--   telefono dritto   lo stesso, con i tasti più alti
--   telefono girato   griglia a sinistra e tastiera grande a destra,
--                     sotto i pollici (le colonne diventano una riga)
local function board(x, y, w, h) return { x = x, y = y, w = w, h = h } end
local BW, BX, BY = 310, (W - 310) / 2, 8
local PC   = { rect = board(BX, BY, BW, 344), grid = board(BX, BY, BW, 240), cell = 40,
               keys = board(BX, BY + 246, BW, 98), keyW = S.KEY_W, wideW = S.WIDE_W, gap = S.KEY_GAP }
local TALL = { rect = board(BX, BY, BW, 376), grid = board(BX, BY, BW, 240), cell = 40,
               keys = board(BX, BY + 246, BW, 130), keyW = 28, wideW = 42, gap = 3 }
local WIDE = { rect = board(0, 0, W, 360), grid = board(0, 0, 284, 360), cell = 56,
               keys = board(290, 104, 586, 252), keyW = 53, wideW = 82, gap = 6 }
local geo = PC
local function isWide() return geo == WIDE end

local mode, levelIdx, level
local g
local phase, phaseTime     -- "input" | "reveal" | "over"
local revealT, revealDone, pendingResult
local paused
local isRecord, saving
local demoPlan, demoT
local shakeT, popT
local pressedKey, pressedT

local function rng() return love.math.random() end
local placeKeys
local function layout()
  local want = not Platform.mobile and PC or Screen.portrait and TALL or WIDE
  if want ~= geo then geo = want; placeKeys() end
  return Arrange.layout(geo.rect, isWide() and 0 or SIDE_W, Screen.portrait and SIDE_H_TALL or nil)
end

-- Caselle: il passo dipende da quante righe ci sono (7 a EASY)
local function step() return math.min(geo.cell, math.floor((geo.grid.h - 6) / level.tries)) end
local function tilePos(row, i)
  local st, q = step(), geo.grid
  local x0 = q.x + (q.w - (S.LETTERS * st - 4)) / 2
  local y0 = q.y + (q.h + 2 - level.tries * st) / 2
  return x0 + (i - 1) * st, y0 + (row - 1) * st, st - 4
end

-- La tastiera: una lista di tasti { label, letter, x, y, w, h }
local KEYS = {}
placeKeys = function()
  KEYS = {}
  local q, gap = geo.keys, geo.gap
  local keyH = (q.h - 2 * gap) / 3
  for r, line in ipairs(S.KEY_ROWS) do
    local widths, total = {}, 0
    for c = 1, #line do
      local ch = line:sub(c, c)
      widths[c] = (ch == "<" or ch == ">") and geo.wideW or geo.keyW
      total = total + widths[c] + (c > 1 and gap or 0)
    end
    local x = q.x + (q.w - total) / 2
    local y = q.y + (r - 1) * (keyH + gap)
    for c = 1, #line do
      local ch = line:sub(c, c)
      local label = ch == "<" and "ENTER" or (ch == ">" and "DEL" or ch)
      KEYS[#KEYS + 1] = { label = label, letter = #label == 1 and ch:lower() or nil,
        x = x, y = y, w = widths[c], h = keyH }
      x = x + widths[c] + gap
    end
  end
end
placeKeys()

-- ---------------------------------------------------------
local function keep()
  if mode == "play" and saving and not g.over then
    Scores.keep(level.id, #g.rows > 0 and Logic.encode(g) or nil)
  end
end

local function newGame(resume)
  g = resume and Logic.decode(level, Scores.current[level.id]) or nil
  if not g then g = Logic.new(level, rng) end
  phase, phaseTime = "input", 0
  paused, isRecord = false, false
  demoPlan, demoT, shakeT, popT = nil, 0, 0, 0
  print("Words: nuova partita (" .. mode .. ", " .. level.id .. (resume and #g.rows > 0 and ", ripresa" or "") .. ")")
end

local function finish(res)
  phase, phaseTime = "over", 0
  if mode == "play" and saving then
    saving = false
    isRecord = Scores.submit(level.id, res == "won", #g.rows)
  end
  Sfx.play(res == "won" and "w_won" or "w_lost")
  if isRecord then Sfx.play("w_record") end
  print(string.format("Words: %s in %d tentativi", res, #g.rows))
end

local function noteFor(letter)
  local pos = ("qwertyuiopasdfghjklzxcvbnm"):find(letter) or 1
  local n = S.SCALE[(pos - 1) % #S.SCALE + 1]
  return 2 ^ (n / 12)
end

local function put(letter)
  if phase ~= "input" or paused then return end
  if Logic.type(g, letter) then Sfx.play("w_key", noteFor(letter)); popT = 0.12 end
end

local function delete()
  if phase ~= "input" or paused then return end
  if Logic.delete(g) then Sfx.play("w_del") end
end

local function submit()
  if phase ~= "input" or paused then return end
  local res, why = Logic.submit(g)
  if res == "invalid" then
    Ui.toast(why, 1.6)
    Sfx.play("w_bad")
    shakeT = 0.3
    return
  end
  if res == "ignored" then return end
  phase, revealT, revealDone = "reveal", 0, 0
  pendingResult = res
  keep()
end

-- ---------------------------------------------------------
-- Pausa (core/pause.lua): RESUME / RESTART / MENU
-- ---------------------------------------------------------
local function togglePause()
  if phase == "over" then return end
  paused = not paused
  if paused then Pause.open() end
  Sfx.play("select", paused and 0.7 or 1)
end

local function restart()
  Sfx.play("select")
  -- ricominciare a metà vuol dire arrendersi: la parola conta persa
  if mode == "play" and saving and #g.rows > 0 and not g.over then
    Scores.submit(level.id, false, #g.rows)
  end
  saving = mode == "play"
  Scores.keep(level.id, nil)
  newGame(false)
end

local function pauseAction(a)
  if a == "resume" then
    togglePause()
  elseif a == "restart" then
    restart()
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

-- Solo per gli screenshot: partite sempre uguali
local function makePreview(kind)
  saving = false
  g = Logic.new(level, rng, "stone")
  local tries = { "crane", "shout", "stoke" }
  if kind == "gameover" then tries[#tries + 1] = "stone" end
  if kind == "lost" then tries = { "crane", "pilot", "stoke", "store", "stove", "stole" } end
  for _, w in ipairs(tries) do
    g.current = w
    local res = Logic.submit(g)
    if res == "won" or res == "lost" then phase, phaseTime = "over", 10 end
  end
  if kind == "play" or kind == "pause" then g.current = "sto" end
  if kind == "pause" then paused = true; Pause.open() end
end

-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  levelIdx = (mode == "demo") and S.DEMO_LEVEL or (params.level or S.DEFAULT_LEVEL)
  level = S.LEVELS[levelIdx]
  saving = mode == "play"
  pressedKey, pressedT = nil, 0
  print("Entered state: words play (" .. mode .. ", " .. level.name .. ")")
  newGame(mode == "play" and not params.preview)
  if params.preview then makePreview(params.preview) end
end

function M.leave()
  -- la partita a metà resta salvata: PLAY la riprende
  if g then keep() end
end

local function demoUpdate(dt)
  if phase ~= "input" then return end
  if not demoPlan then demoPlan = Logic.demoGuess(g, rng); demoT = 0 end
  demoT = demoT + dt
  if #g.current < S.LETTERS then
    if demoT >= S.DEMO_KEY then
      demoT = 0
      local c = demoPlan:sub(#g.current + 1, #g.current + 1)
      pressedKey, pressedT = c, 0.12
      put(c)
    end
  elseif demoT >= S.DEMO_THINK then
    demoPlan = nil
    submit()
  end
end

function M.update(dt)
  if paused then return end
  phaseTime = phaseTime + dt
  shakeT = math.max(0, shakeT - dt)
  popT = math.max(0, popT - dt)
  pressedT = math.max(0, pressedT - dt)

  if phase == "reveal" then
    -- le caselle si girano una alla volta, ognuna col suo suono
    revealT = revealT + dt
    local row = g.rows[#g.rows]
    local n = math.floor(revealT / S.FLIP + 0.5)
    while revealDone < math.min(n, S.LETTERS) do
      revealDone = revealDone + 1
      Sfx.play("w_" .. row.marks[revealDone])
    end
    if revealT >= S.FLIP * (S.LETTERS + 1) then
      if pendingResult == "won" or pendingResult == "lost" then
        finish(pendingResult)
      else
        phase, phaseTime = "input", 0
      end
    end
  elseif phase == "over" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame(false) end
  elseif mode == "demo" then
    demoUpdate(dt)
  end
end

-- =========================================================
-- Disegno
-- =========================================================

local function drawBoard()
  local current = #g.rows + 1
  for r = 1, level.tries do
    local row = g.rows[r]
    local ox = (r == current and shakeT > 0) and math.sin(shakeT * 70) * 4 or 0
    for i = 1, S.LETTERS do
      local x, y, s = tilePos(r, i)
      if row then
        local mark, squash = row.marks[i], 1
        if phase == "reveal" and r == #g.rows then
          local t = revealT - (i - 1) * S.FLIP
          if t < 0 then mark = nil
          elseif t < S.FLIP then
            local k = t / S.FLIP
            squash = math.abs(1 - 2 * k)
            if k < 0.5 then mark = nil end
          end
        end
        Tiles.tile(row.word:sub(i, i), mark, x, y, s, squash, 1, Ui.C.mid)
      elseif r == current and phase ~= "over" then
        local letter = g.current:sub(i, i)
        local grow = (i == #g.current and popT > 0) and popT / 0.12 * 3 or 0
        Tiles.tile(letter, nil, x + ox - grow, y - grow, s + 2 * grow, 1, 1,
          letter ~= "" and Ui.C.mid or (i == #g.current + 1 and phase == "input" and Ui.C.accent or nil))
      else
        Tiles.tile(nil, nil, x, y, s, 1, 0.55)
      end
    end
  end

  -- La tastiera, colorata con quello che si sa di ogni lettera
  local states = Logic.keyStates(g, phase == "reveal" and #g.rows - 1 or nil)
  local enabled = phase == "input" and mode ~= "demo"
  for _, k in ipairs(KEYS) do
    local mark = k.letter and states[k.letter] or nil
    local a = (enabled or mode == "demo") and 1 or 0.6
    local pressed = pressedT > 0 and pressedKey == (k.letter or k.label)
    if k.label == "ENTER" and #g.current == S.LETTERS and enabled then mark = "exact" end
    Tiles.key(k.label, mark, k.x, k.y, k.w, k.h, a, pressed)
  end

  -- Fine partita: un riquadro al posto della tastiera (le righe restano)
  if phase == "over" then
    local a = math.min(1, phaseTime / 0.4)
    local BX, BW, y0 = geo.keys.x, geo.keys.w, geo.keys.y - 4
    love.graphics.setColor(Ui.alpha(Ui.C.panel, a))
    love.graphics.rectangle("fill", BX, y0, BW, geo.keys.h + 6, 6)
    Ui.text(g.won and "FOUND IT" or "THE WORD WAS", BX, y0 + 4, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BW)
    Dot.drawCentered(g.secret:upper(), BX + BW / 2, y0 + 20, 4, Ui.alpha(g.won and Ui.C.accent or Ui.C.ink, a))
    Ui.text((g.won and string.format("IN %d %s", #g.rows, #g.rows == 1 and "TRY" or "TRIES") or "NO TRIES LEFT")
      .. (isRecord and "  ·  NEW BEST STREAK" or ""),
      BX, y0 + 54, Ui.alpha(isRecord and Ui.C.accent or Ui.C.ink, a), Fonts.small, "center", BW)
    if mode ~= "demo" then
      Ui.text(Platform.touch and "TAP  NEW WORD  ·  BACK  MENU" or "ENTER / TAP  NEW WORD  ·  ESC  MENU",
        BX, y0 + 80, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BW)
    end
  end
end

-- Telefono girato: tentativi e serie in una riga sopra la tastiera
local function drawTop()
  local st, demo = Scores.stats[level.id], mode == "demo"
  local n = math.min(level.tries, #g.rows + (phase == "input" and 1 or 0))
  local cells = { { "TRY", string.format("%d/%d", math.max(1, n), level.tries) },
                  { "STREAK", demo and "--" or tostring(st.streak) },
                  { "BEST", demo and "--" or tostring(st.best) },
                  { "WON", demo and "--" or string.format("%d/%d", st.won, st.played) } }
  local w = geo.keys.w / #cells
  for i, c in ipairs(cells) do
    local x = geo.keys.x + (i - 1) * w
    Ui.text(c[1], x, 12, Ui.C.mid, Fonts.small, "center", w)
    PhoneMenu.text(c[2], x, 36, 30, Ui.C.ink, { bold = true, align = "center", w = w })
  end
end

local function drawLeft()
  local cx = SIDE_W / 2
  Ui.text("TRY", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  local n = math.min(level.tries, #g.rows + (phase == "input" and 1 or 0))
  Dot.drawCentered(string.format("%02d", math.max(1, n)), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  Ui.text(string.format("OF %d · %d LEFT", level.tries, level.tries - #g.rows), cx - 100, 74, Ui.C.mid, Fonts.tiny, "center", 200)

  -- La legenda dei colori
  local legend = { { "exact", "RIGHT PLACE" }, { "present", "WRONG PLACE" }, { "absent", "NOT IN THE WORD" } }
  for k, it in ipairs(legend) do
    Tiles.tile(nil, it[1], cx - 80, 100 + (k - 1) * 20, 14)
    Ui.text(it[2], cx - 60, 100 + (k - 1) * 20, k == 3 and Ui.C.mid or Ui.C.ink, Fonts.tiny)
  end

  if not Screen.portrait then
    local help = mode == "demo" and "THE COMPUTER IS PLAYING\nTAB PAUSE · ESC MENU"
      or (Platform.touch and "TAP THE KEYS TO TYPE"
      or "A-Z TYPE · ENTER TRY · BKSP DEL\nTAB PAUSE · ESC MENU (SAVED)")
    Ui.text(help, cx - 125, H - 46, Ui.C.mid, Fonts.tiny, "center", 250)
  end
end

local function drawRight()
  local cx = W - SIDE_W / 2
  local st = Scores.stats[level.id]
  Ui.text("STREAK", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  Dot.drawCentered(mode == "demo" and "--" or string.format("%02d", st.streak), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  Ui.text(mode == "demo" and "DEMO · NO RECORDS"
      or string.format("BEST %d · WON %d OF %d", st.best, st.won, st.played),
    cx - 110, 74, Ui.C.mid, Fonts.tiny, "center", 220)

  -- La distribuzione: in quanti tentativi hai vinto
  local maxN = 1
  for k = 1, level.tries do maxN = math.max(maxN, st.dist[k]) end
  for k = 1, level.tries do
    local y = 100 + (k - 1) * 14
    Ui.text(tostring(k), cx - 90, y - 2, Ui.C.mid, Fonts.tiny)
    local w = 8 + 140 * st.dist[k] / maxN
    local last = phase == "over" and g.won and #g.rows == k and mode == "play"
    love.graphics.setColor(last and Ui.C.accent or Ui.C.line)
    love.graphics.rectangle("fill", cx - 76, y, w, 9, 2)
    Ui.text(tostring(st.dist[k]), cx - 70 + w, y - 2, Ui.C.ink, Fonts.tiny)
  end
  if mode == "demo" and phase == "input" and #g.rows > 0 then
    Ui.text(string.format("%d WORDS STILL POSSIBLE", #Logic.candidates(g)), cx - 110, 104 + level.tries * 14,
      Ui.C.accent, Fonts.tiny, "center", 220)
  end
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or "PLAY", true }, { level.name, false }, { "PAUSE", paused } }
  local status = phase == "over" and (g.won and "FOUND" or "MISSED")
    or string.format("TRY %02d OF %02d", math.min(level.tries, #g.rows + 1), level.tries)
  Ui.header("WORDS", chips, status, phase == "input" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  if isWide() then
    Arrange.push(lay, "board"); drawTop(); Arrange.pop()
  else
    Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
    Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  end
  Arrange.push(lay, "board"); drawBoard(); Arrange.pop()
  love.graphics.pop()
  if paused then Pause.draw(string.format("WORDS · %s · TRY %02d", level.name, #g.rows + 1)) end

  local keys
  if mode == "demo" then
    keys = { { "TAB", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "A-Z", "TYPE" }, { "ENTER", "TRY" }, { "BKSP", "DEL" }, { "ESC", "MENU" } }
  end
  local st = Scores.stats[level.id]
  Ui.footer(
    { { #g.rows / level.tries, "ink", "TRY", string.format("%02d", phase == "over" and #g.rows or math.min(level.tries, #g.rows + 1)) },
      { (levelIdx - 1) / (#S.LEVELS - 1), "mid", "LEVEL", level.name:sub(1, 3) },
      { math.min(1, st.streak / 10), "white", "STRK", string.format("%02d", st.streak) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "KEY" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera
-- ---------------------------------------------------------
function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and not paused and phase ~= "over" and #g.rows > 0 then togglePause() return end
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if key == "tab" or key == "pause" then togglePause() return end
  if paused then
    pauseAction(Pause.keypressed(key))
    return
  end
  if phase == "over" then
    if mode ~= "demo" and (key == "return" or key == "kpenter" or key == "space") and phaseTime > S.OVER_TIME then restart() end
    return
  end
  if mode == "demo" then return end

  if key:match("^%l$") then
    pressedKey, pressedT = key, 0.12
    put(key)
  elseif key == "backspace" or key == "delete" then
    pressedKey, pressedT = "DEL", 0.12
    delete()
  elseif key == "return" or key == "kpenter" then
    pressedKey, pressedT = "ENTER", 0.12
    submit()
  end
end

-- ---------------------------------------------------------
-- Mouse e dita
-- ---------------------------------------------------------
function M.mousepressed(x, y, button)
  if button ~= 1 then return end
  if Ui.chipTextAt(x, y) == "PAUSE" then togglePause() return end
  if paused then
    pauseAction(Pause.mousepressed(x, y))
    return
  end
  if phase == "over" then
    if mode ~= "demo" and phaseTime > S.OVER_TIME then restart() end
    return
  end
  if mode == "demo" or phase ~= "input" then return end

  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  for _, k in ipairs(KEYS) do
    if bx >= k.x - 2 and bx <= k.x + k.w + 2 and by >= k.y - 2 and by <= k.y + k.h + 2 then
      pressedKey, pressedT = k.letter or k.label, 0.12
      if k.label == "DEL" then delete() elseif k.label == "ENTER" then submit() else put(k.letter) end
      return
    end
  end
end

return M
