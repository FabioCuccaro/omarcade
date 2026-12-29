-- =========================================================
-- Stato: PLAY di Codebreaker
-- Riceve in params:
--   mode    = "play" | "demo" (il computer gioca da solo, piano)
--   level   = 1..3 (S.LEVELS: EASY, NORMAL, HARD)
--   preview = solo per gli screenshot ("play" | "pause" | "gameover" | "lost")
--
-- Le regole stanno in logic.lua; qui ci sono input, suoni e disegno.
--   Tastiera: 1-6 mettono un simbolo, ←/→ spostano il cursore,
--   ↑/↓ cambiano il simbolo al cursore, BACKSPACE cancella,
--   INVIO conferma. Dito o mouse: il tastierino sotto la griglia
--   (1-6, DEL, OK); un tocco su un posto della riga lo sceglie.
-- La griglia (tentativi + tastierino) è il "board" di core/arrange.lua:
-- si ingrandisce, e in verticale va in alto con le colonne sotto.
-- =========================================================

local Registry     = require("games.codebreaker.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Platform     = require("core.platform")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local Arrange      = require("core.arrange")
local Pause        = require("core.pause")
local S            = require("games.codebreaker.settings")
local Logic        = require("games.codebreaker.logic")
local Scores       = require("games.codebreaker.scores")
local Pegs         = require("games.codebreaker.pegs")

local M = {}

M.portrait = true

local W, H = 880, 360
local BW, BH = 300, 344
local BX, BY = (W - BW) / 2, 8
local BOARD_RECT = { x = BX, y = BY, w = BW, h = BH }
-- Telefono girato: la griglia si ingrandisce e il tastierino passa a
-- destra, con tasti grandi sotto il pollice
local WIDE_RECT = { x = BX, y = BY, w = BW, h = 10 * S.ROW_H + 16 }
local function isWide() return Platform.mobile and not Screen.portrait end
local SIDE_W = BX - 20
local SIDE_H_TALL = 200

local ROW_Y = BY + 8                 -- prima riga dei tentativi
local SLOT = 28                      -- passo tra due pioli
local KEY_Y = BY + 8 + 10 * S.ROW_H + 12

local mode, levelIdx, level
local g
local phase, phaseTime     -- "input" | "reveal" | "over"
local revealRow, revealT, revealDone
local paused
local isRecord, saving
local demoPlan, demoT
local shakeT

local function rng() return love.math.random() end
local function layout()
  return Arrange.layout(isWide() and WIDE_RECT or BOARD_RECT, isWide() and 260 or SIDE_W, Screen.portrait and SIDE_H_TALL or nil)
end

-- Dove stanno i pezzi (coordinate del display)
local function pegsX0()
  local span = level.pegs * SLOT + 54   -- pioli + segnalini
  return BX + 26 + (BW - 26 - span) / 2 + SLOT / 2
end
local function slotPos(row, i)
  return pegsX0() + (i - 1) * SLOT, ROW_Y + (row - 1) * S.ROW_H + S.ROW_H / 2
end

local KEYS = { 1, 2, 3, 4, 5, 6, "DEL", "OK" }
local function keyRect(k)
  if isWide() then            -- tre file di due pioli, sotto DEL e OK
    local w, h, step = 116, 78, 88
    return W - 252 + (k - 1) % 2 * 126, 6 + math.floor((k - 1) / 2) * step, w, h
  end
  local gap = 6
  local total = #KEYS * S.KEY_W + (#KEYS - 1) * gap
  local x = BX + (BW - total) / 2 + (k - 1) * (S.KEY_W + gap)
  return x, KEY_Y, S.KEY_W, S.KEY_H
end

-- ---------------------------------------------------------
local function newGame()
  g = Logic.new(level, rng)
  phase, phaseTime = "input", 0
  paused, isRecord = false, false
  demoPlan, demoT, shakeT = nil, 0, 0
  print("Codebreaker: nuova partita (" .. mode .. ", " .. level.id .. ")")
end

local function finish(res)
  phase, phaseTime = "over", 0
  if mode == "play" and saving then
    saving = false
    isRecord = Scores.submit(level.id, res == "won", #g.rows)
  end
  Sfx.play(res == "won" and "cb_won" or "cb_lost")
  if isRecord then Sfx.play("cb_record") end
  print(string.format("Codebreaker: %s in %d tentativi", res, #g.rows))
end

local function put(symbol)
  if phase ~= "input" or paused then return end
  if Logic.put(g, symbol) then Sfx.play("cb_key" .. symbol) end
end

local function delete()
  if phase ~= "input" or paused then return end
  if Logic.delete(g) then Sfx.play("cb_del") end
end

local pendingResult
local function submit()
  if phase ~= "input" or paused then return end
  local res, why = Logic.submit(g)
  if res == "invalid" then
    Ui.toast(why, 1.6)
    Sfx.play("cb_bad")
    shakeT = 0.3
    return
  end
  if res == "ignored" then return end
  Sfx.play("select")
  phase, revealRow, revealT, revealDone = "reveal", #g.rows, 0, 0
  pendingResult = res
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

local function leaveScore()
  -- una partita lasciata a metà conta come persa (se hai già provato)
  if mode == "play" and saving and #g.rows > 0 and phase ~= "over" then
    saving = false
    Scores.submit(level.id, false, #g.rows)
  end
end

local function pauseAction(a)
  if a == "resume" then
    togglePause()
  elseif a == "restart" then
    Sfx.play("select")
    leaveScore()
    saving = mode == "play"
    newGame()
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

-- Solo per gli screenshot: partite sempre uguali
local function makePreview(kind)
  local secret = { 3, 1, 4, 4 }
  g = Logic.new(level, rng, secret)
  local tries = { { 1, 2, 3, 4 }, { 2, 1, 5, 4 }, { 6, 1, 3, 4 }, { 3, 1, 6, 4 } }
  if kind == "lost" then
    tries = { { 1, 1, 2, 2 }, { 3, 3, 4, 4 }, { 5, 5, 6, 6 }, { 3, 4, 1, 2 }, { 4, 3, 3, 1 },
              { 3, 5, 1, 4 }, { 3, 2, 1, 4 }, { 1, 3, 4, 4 }, { 3, 4, 4, 1 }, { 4, 1, 3, 4 } }
  elseif kind == "gameover" then
    tries[#tries + 1] = secret
  end
  for _, t in ipairs(tries) do
    for i, s in ipairs(t) do g.current[i] = s end
    local res = Logic.submit(g)
    if res == "won" or res == "lost" then phase, phaseTime = "over", 10 end
  end
  if kind == "play" or kind == "pause" then
    g.current = { 3, 1 }
    g.cursor = 3
  end
  saving = false
  if kind == "pause" then paused = true; Pause.open() end
end

-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  levelIdx = (mode == "demo") and S.DEMO_LEVEL or (params.level or S.DEFAULT_LEVEL)
  level = S.LEVELS[levelIdx]
  saving = mode == "play"
  print("Entered state: codebreaker play (" .. mode .. ", " .. level.name .. ")")
  newGame()
  if params.preview then makePreview(params.preview) end
end

function M.leave()
  if g then leaveScore() end
end

local function demoUpdate(dt)
  if phase ~= "input" then return end
  if not demoPlan then demoPlan = Logic.demoGuess(g, rng); demoT = 0 end
  demoT = demoT + dt
  local filled = 0
  for i = 1, level.pegs do if g.current[i] then filled = filled + 1 end end
  if filled < level.pegs then
    if demoT >= S.DEMO_STEP then
      demoT = 0
      put(demoPlan[g.cursor])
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

  if phase == "reveal" then
    -- i segnalini si accendono uno alla volta, ognuno col suo suono
    revealT = revealT + dt
    local row = g.rows[revealRow]
    local n = math.floor(revealT / S.REVEAL)
    while revealDone < math.min(n, level.pegs) do
      revealDone = revealDone + 1
      if revealDone <= row.exact then Sfx.play("cb_exact")
      elseif revealDone <= row.exact + row.near then Sfx.play("cb_near")
      end
    end
    if revealT >= S.REVEAL * (level.pegs + 1.5) then
      if row.exact + row.near == 0 then Sfx.play("cb_none") end
      if pendingResult == "won" or pendingResult == "lost" then
        finish(pendingResult)
      else
        phase, phaseTime = "input", 0
      end
    end
  elseif phase == "over" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame() end
  elseif mode == "demo" then
    demoUpdate(dt)
  end
end

-- =========================================================
-- Disegno
-- =========================================================

local function marksOf(row, upto)
  local list = {}
  for k = 1, level.pegs do
    if upto and k > upto then list[k] = nil
    elseif k <= row.exact then list[k] = "exact"
    elseif k <= row.exact + row.near then list[k] = "near"
    else list[k] = false end
  end
  return list
end

local function drawMarks(list, x, cy)
  -- in due righe: 2+2 (4 pioli) o 3+2 (5 pioli)
  local perRow = math.ceil(level.pegs / 2)
  for k = 1, level.pegs do
    local col, r = (k - 1) % perRow, math.floor((k - 1) / perRow)
    Pegs.mark(list[k] or nil, x + col * 11, cy - 5 + r * 10, 3.8)
  end
end

-- Il tastierino: 1-6, DEL, OK
local function drawKeys()
  for k, key in ipairs(KEYS) do
    local x, y, w, h = keyRect(k)
    local enabled = phase == "input" and mode ~= "demo"
    love.graphics.setColor(Ui.C.white)
    love.graphics.rectangle("fill", x, y, w, h, 4)
    love.graphics.setColor(Ui.C.line)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 4)
    if type(key) == "number" then
      Pegs.draw(key, x + w / 2, y + h / 2, isWide() and 46 or 22, enabled and 1 or 0.45)
    else
      local ok = key == "OK"
      local ready = ok and Logic.valid(g)
      if ready and enabled then
        love.graphics.setColor(Ui.C.accent)
        love.graphics.rectangle("fill", x, y, w, h, 4)
      end
      Ui.text(key, x, y + h / 2 - (isWide() and 10 or 7), (ready and enabled) and Ui.C.white or Ui.C.ink,
        isWide() and Fonts.bold or Fonts.tiny, "center", w)
    end
  end
end

local function drawOver()
  local a = math.min(1, phaseTime / 0.4)
  local y0 = ROW_Y + 2 * S.ROW_H
  love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.95 * a))
  love.graphics.rectangle("fill", BX, y0, BW, 150, 6)
  Dot.drawCentered(g.won and "CRACKED" or "LOCKED", BX + BW / 2, y0 + 14, 4,
    Ui.alpha((g.won and Ui.C.accent) or Ui.C.ink, a))
  for i = 1, level.pegs do
    Pegs.draw(g.secret[i], BX + BW / 2 + (i - (level.pegs + 1) / 2) * 30, y0 + 68, 24, a)
  end
  Ui.text(g.won and string.format("IN %d %s", #g.rows, #g.rows == 1 and "TRY" or "TRIES") or "THAT WAS THE CODE",
    BX, y0 + 88, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", BW)
  if isRecord then
    Ui.text("NEW RECORD", BX, y0 + 108, Ui.alpha(Ui.C.accent, a), Fonts.tiny, "center", BW)
  end
  if mode ~= "demo" then
    Ui.text(Platform.touch and "TAP  NEW GAME  ·  BACK  MENU" or "ENTER / TAP  NEW GAME  ·  ESC  MENU",
      BX, y0 + 126, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BW)
  end
end

local function drawBoard()
  local d = S.PEG
  local current = #g.rows + 1
  for r = 1, level.tries do
    local _, cy = slotPos(r, 1)
    local isCur = (r == current) and phase ~= "over"
    if isCur then
      local ox = shakeT > 0 and math.sin(shakeT * 70) * 3 or 0
      love.graphics.setColor(Ui.C.white)
      love.graphics.rectangle("fill", BX + 4 + ox, cy - S.ROW_H / 2 + 1, BW - 8, S.ROW_H - 2, 4)
      love.graphics.setColor(Ui.C.accent)
      love.graphics.rectangle("fill", BX + 4 + ox, cy - S.ROW_H / 2 + 1, 3, S.ROW_H - 2)
    end
    Ui.text(string.format("%02d", r), BX + 8, cy - 7, isCur and Ui.C.ink or Ui.C.mid, Fonts.tiny)
    local row = g.rows[r]
    for i = 1, level.pegs do
      local cx = slotPos(r, i)
      if row then
        Pegs.draw(row.guess[i], cx, cy, d)
      elseif isCur and g.current[i] then
        Pegs.draw(g.current[i], cx, cy, d)
      else
        Pegs.hole(cx, cy, isCur and d or d * 0.6)
      end
      if isCur and i == g.cursor and phase == "input" and (Ui.time % 1 < 0.7 or mode == "demo") then
        love.graphics.setColor(Ui.C.accent)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", cx, cy, d / 2 + 3, 32)
        love.graphics.setLineWidth(1)
      end
    end
    local mx = slotPos(r, level.pegs) + SLOT / 2 + 8
    if row then
      local upto = (phase == "reveal" and r == revealRow) and revealDone or nil
      drawMarks(marksOf(row, upto), mx, cy)
    else
      drawMarks({}, mx, cy)
    end
  end

  if not isWide() then drawKeys() end

  -- Fine partita: un riquadro sopra la griglia
  if phase == "over" then drawOver() end
end

local function drawLeft()
  local cx = isWide() and 130 or SIDE_W / 2
  Ui.text("TRY", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  local n = math.min(level.tries, #g.rows + (phase == "input" and 1 or 0))
  Dot.drawCentered(string.format("%02d", math.max(1, n)), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  Ui.text(string.format("OF %d · %d LEFT", level.tries, level.tries - #g.rows), cx - 100, 74, Ui.C.mid, Fonts.tiny, "center", 200)

  -- La legenda dei segnalini
  Pegs.mark("exact", cx - 74, 112, 4)
  Ui.text("RIGHT PLACE", cx - 64, 105, Ui.C.ink, Fonts.tiny)
  Pegs.mark("near", cx - 74, 132, 4)
  Ui.text("WRONG PLACE", cx - 64, 125, Ui.C.ink, Fonts.tiny)
  Pegs.mark(nil, cx - 74, 152, 4)
  Ui.text("NOT IN THE CODE", cx - 64, 145, Ui.C.mid, Fonts.tiny)

  if not Screen.portrait then
    local help = mode == "demo" and Ui.demoHelp()
      or (Platform.touch and "TAP A KEY TO PLACE IT\nTAP A SLOT TO PICK IT"
      or "1-6 SYMBOL · ←/→ SLOT · ↑/↓ CHANGE\nBACKSPACE DEL · ENTER OK")
    Ui.text(help, cx - 125, H - 46, Ui.C.mid, Fonts.tiny, "center", 250)
  end
end

local function drawRight()
  local cx = W - SIDE_W / 2
  Ui.text("SECRET CODE", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  for i = 1, level.pegs do
    local x = cx + (i - (level.pegs + 1) / 2) * 28
    if phase == "over" then
      Pegs.draw(g.secret[i], x, 50, 22)
    else
      Pegs.hole(x, 50, 22)
      Ui.text("?", x - 11, 43, Ui.C.mid, Fonts.tiny, "center", 22)
    end
  end
  Ui.text(string.format("%s · %d PEGS · %s", level.name, level.pegs, level.repeats and "REPEATS" or "NO REPEATS"),
    cx - 110, 74, Ui.C.mid, Fonts.tiny, "center", 220)

  local st = Scores.stats[level.id]
  Ui.text("CRACKED", cx - 100, 104, Ui.C.mid, Fonts.tiny, "center", 200)
  Ui.text(mode == "demo" and "--" or string.format("%d OF %d", st.won, st.played),
    cx - 100, 122, Ui.C.ink, Fonts.small, "center", 200)
  Ui.text(mode == "demo" and "DEMO · NO RECORDS"
      or (st.best > 0 and string.format("BEST %d TRIES", st.best) or "BEST --"),
    cx - 100, 146, Ui.C.mid, Fonts.tiny, "center", 200)
  if mode == "demo" and phase == "input" then
    Ui.text(string.format("%d CODES STILL POSSIBLE", #Logic.candidatesCache(g)), cx - 110, 168,
      Ui.C.accent, Fonts.tiny, "center", 220)
  end
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or "PLAY", true }, { level.name, false }, { "PAUSE", paused } }
  local status = phase == "over" and (g.won and "CRACKED" or "LOCKED")
    or string.format("TRY %02d OF %02d", math.min(level.tries, #g.rows + 1), level.tries)
  Ui.header("CODEBREAKER", chips, status, phase == "input" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); if isWide() then drawKeys() else drawRight() end; Arrange.pop()
  Arrange.push(lay, "board"); drawBoard(); Arrange.pop()
  love.graphics.pop()
  if paused then Pause.draw(string.format("CODEBREAKER · %s · TRY %02d", level.name, #g.rows + 1)) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "1-6", "SYMBOL" }, { "ENTER", "OK" }, { "BKSP", "DEL" }, { "ESC", "MENU" } }
  end
  local st = Scores.stats[level.id]
  Ui.footer(
    { { #g.rows / level.tries, "ink", "TRY", string.format("%02d", phase == "over" and #g.rows or math.min(level.tries, #g.rows + 1)) },
      { (levelIdx - 1) / (#S.LEVELS - 1), "mid", "LEVEL", level.name:sub(1, 3) },
      { st.played > 0 and st.won / st.played or 0, "white", "WON", string.format("%02d", st.won) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "KEY" }, { "TAP SLOT", "PICK" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera
-- ---------------------------------------------------------
local function restart()
  Sfx.play("select")
  saving = mode == "play"
  newGame()
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and not paused and phase ~= "over" and #g.rows > 0 then togglePause() return end
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if key == "p" then togglePause() return end
  if paused then
    pauseAction(Pause.keypressed(key))
    return
  end
  if phase == "over" then
    if mode ~= "demo" and (key == "return" or key == "kpenter" or key == "space") and phaseTime > S.OVER_TIME then restart() end
    return
  end
  if mode == "demo" then return end

  local n = tonumber(key) or tonumber((key:match("^kp(%d)$")))
  if n and n >= 1 and n <= level.symbols then put(n)
  elseif key == "backspace" or key == "delete" then delete()
  elseif key == "return" or key == "kpenter" or key == "space" then submit()
  elseif key == "left" or key == "a" then g.cursor = (g.cursor - 2) % level.pegs + 1; Sfx.play("move")
  elseif key == "right" or key == "d" then g.cursor = g.cursor % level.pegs + 1; Sfx.play("move")
  elseif (key == "up" or key == "w" or key == "down" or key == "s") and phase == "input" then
    local cur = g.current[g.cursor] or 0
    local step = (key == "up" or key == "w") and 1 or -1
    local s = (cur - 1 + step) % level.symbols + 1
    if cur == 0 and step < 0 then s = level.symbols end
    g.current[g.cursor] = s
    Sfx.play("cb_key" .. s)
  elseif key == "r" then leaveScore(); restart()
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

  local lay = layout()
  local bx, by = Arrange.toBoard(lay, x - L.FIELD_X, y - L.FIELD_Y)
  local tx, ty = bx, by
  if isWide() then
    tx, ty = x - L.FIELD_X - lay.right.x, y - L.FIELD_Y - lay.right.y
  end
  for k, key in ipairs(KEYS) do
    local kx, ky, kw, kh = keyRect(k)
    if tx >= kx - 3 and tx <= kx + kw + 3 and ty >= ky - 4 and ty <= ky + kh + 6 then
      if key == "DEL" then delete() elseif key == "OK" then submit() else put(key) end
      return
    end
  end
  -- un posto della riga corrente: lo sceglie (se è già scelto e pieno, lo svuota)
  local row = #g.rows + 1
  for i = 1, level.pegs do
    local cx, cy = slotPos(row, i)
    if math.abs(bx - cx) <= SLOT / 2 and math.abs(by - cy) <= S.ROW_H / 2 + 2 then
      if g.cursor == i and g.current[i] then g.current[i] = nil; Sfx.play("cb_del")
      else g.cursor = i; Sfx.play("move") end
      return
    end
  end
end

return M
