-- =========================================================
-- Stato: PLAY di LIGHTS
-- Riceve in params:
--   mode    = "play" | "demo" (il computer risolve con Gauss, vedi logic.lua)
--   level   = 1..Logic.LEVELS
--   preview = solo per gli screenshot ("play" | "pause" | "gameover")
--
--   Tastiera: frecce/WASD cursore, INVIO/SPAZIO preme, U/Z/BACKSPACE
--   UNDO, Y REDO, R RESET, H aiuto (accende il bordo di un tasto
--   giusto), P pausa, N livello dopo (se sbloccato).
--   Dito o mouse: tocco su un tasto. Pillole: UNDO, REDO, RESET, HINT, PAUSE.
-- Ogni pressione va nella storia (core/history.lua): UNDO illimitato.
-- =========================================================

local Registry     = require("games.lights.registry")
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
local History      = require("core.history")
local S            = require("games.lights.settings")
local Logic        = require("games.lights.logic")
local Scores       = require("games.lights.scores")

local M = {}

M.portrait = true

local W, H = 880, 360
local N = Logic.SIZE
local BW = N * S.CELL
local BX, BY = (W - BW) / 2, (H - BW) / 2
local BOARD_RECT = { x = BX, y = BY, w = BW, h = BW }
local SIDE_H_TALL = 190

local mode, level, par, g, hist
local phase, phaseTime
local paused, isRecord, saving
local cursor, flips, hint, hints
local demoPlan, demoT

local function layout() return Arrange.layout(BOARD_RECT, S.SIDE_W, Screen.portrait and SIDE_H_TALL or nil) end

local function keyXY(i)
  local x, y = (i - 1) % N, math.floor((i - 1) / N)
  return BX + x * S.CELL + (S.CELL - S.KEY) / 2, BY + y * S.CELL + (S.CELL - S.KEY) / 2
end

-- ---------------------------------------------------------
local function loadLevel(n)
  level = n
  local on
  on, par = Logic.level(n)
  g = Logic.new(on, N)
  hist = History.new(g.s, Logic.copyState)
  phase, phaseTime = "play", 0
  paused, isRecord = false, false
  cursor, flips, hint, hints = 13, {}, nil, 0
  demoPlan, demoT = nil, 0
  saving = mode == "play"
  print(string.format("Lights: livello %d (par %d, %s)", n, par, mode))
end

local function finish()
  phase, phaseTime = "won", 0
  if mode == "play" and saving then
    saving = false
    isRecord = Scores.submit(level, g.s.presses)
  end
  Sfx.play("lt_won")
  if isRecord then Sfx.play("lt_record") end
  print(string.format("Lights: livello %d spento con %d pressioni (par %d)", level, g.s.presses, par))
end

local function press(i)
  if phase ~= "play" or paused then return end
  cursor = i
  Logic.press(g, i)
  hist:push(g.s)
  for _, c in ipairs(Logic.area(N, i)) do flips[c] = S.FLIP_TIME end
  hint = nil
  Sfx.play("lt_key" .. (math.floor((i - 1) / N) + 1))
  if Logic.solved(g) then finish() end
end

local function restore(s, sound)
  if not s then Sfx.play("nope") return end
  for i = 1, N * N do if s.on[i] ~= g.s.on[i] then flips[i] = S.FLIP_TIME end end
  g.s = s
  hint = nil
  phase = Logic.solved(g) and "won" or "play"
  Sfx.play(sound)
end

local function undo() if mode ~= "demo" and not paused then restore(hist:undo(), "lt_undo") end end
local function redo() if mode ~= "demo" and not paused then restore(hist:redo(), "lt_redo") end end
local function reset()
  if mode == "demo" or paused or not hist:canUndo() then return end
  restore(hist:reset(), "lt_undo")
  Ui.toast("RESET · UNDO BRINGS IT BACK", 1.6)
end

-- Aiuto: un tasto della soluzione più corta da qui (il conteggio
-- degli aiuti si vede a destra; il record conta solo le pressioni)
local function showHint()
  if mode == "demo" or paused or phase ~= "play" then return end
  local sol = Logic.solve(g.s.on, N)
  if not sol or #sol == 0 then return end
  -- il più vicino al cursore
  local best, bd = sol[1], math.huge
  for _, i in ipairs(sol) do
    local d = math.abs((i - 1) % N - (cursor - 1) % N) + math.abs(math.floor((i - 1) / N) - math.floor((cursor - 1) / N))
    if d < bd then best, bd = i, d end
  end
  hint = best
  hints = hints + 1
  Ui.toast(string.format("%d PRESSES LEFT AT BEST", #sol), 1.6)
  Sfx.play("lt_hint")
end

local function nextLevel()
  if level < Logic.LEVELS and (mode == "demo" or level + 1 <= Scores.highest() + 1) then
    Sfx.play("select")
    loadLevel(level + 1)
    return true
  end
  return false
end

local function togglePause()
  if phase ~= "play" then return end
  paused = not paused
  if paused then Pause.open() end
  Sfx.play("select", paused and 0.7 or 1)
end

local function toMenu()
  Sfx.play("select", 0.5)
  StateManager.switch(Registry.menu, { level = mode == "play" and level or nil })
end

local function pauseAction(a)
  if a == "resume" then togglePause()
  elseif a == "restart" then paused = false; reset()
  elseif a == "menu" then toMenu()
  end
end

local function makePreview(kind)
  local sol = Logic.solve(g.s.on, N)
  local upto = kind == "gameover" and #sol or math.floor(#sol / 2)
  for k = 1, upto do Logic.press(g, sol[k]); hist:push(g.s); cursor = sol[k] end
  flips = {}
  saving = false
  if kind == "gameover" then phase, phaseTime = "won", 10 end
  if kind == "pause" then paused = true; Pause.open() end
end

-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  print("Entered state: lights play (" .. mode .. ")")
  loadLevel(params.level or 1)
  if params.preview then makePreview(params.preview) end
end

function M.update(dt)
  for i, t in pairs(flips) do
    t = t - dt
    flips[i] = t > 0 and t or nil
  end
  if paused then return end
  phaseTime = phaseTime + dt

  if mode == "demo" then
    if phase == "won" then
      if phaseTime > S.DEMO_PAUSE then loadLevel(level % Logic.LEVELS + 1) end
      return
    end
    if not demoPlan then demoPlan, demoT = Logic.solve(g.s.on, N), -0.5 end
    demoT = demoT + dt
    local target = demoPlan[1]
    if target and demoT >= S.DEMO_MOVE then
      -- il cursore va verso il tasto, una casella alla volta, poi preme
      local cx, cy = (cursor - 1) % N, math.floor((cursor - 1) / N)
      local tx, ty = (target - 1) % N, math.floor((target - 1) / N)
      if cx ~= tx then cursor = cursor + (tx > cx and 1 or -1); demoT = 0; Sfx.play("move", 0.6)
      elseif cy ~= ty then cursor = cursor + (ty > cy and N or -N); demoT = 0; Sfx.play("move", 0.6)
      elseif demoT >= S.DEMO_PRESS then
        table.remove(demoPlan, 1)
        demoT = 0
        press(target)
      end
    end
  end
end

-- =========================================================
-- Disegno
-- =========================================================

local function drawBoard()
  for i = 1, N * N do
    local x, y = keyXY(i)
    local on = g.s.on[i]
    local f = flips[i] and flips[i] / S.FLIP_TIME or 0      -- 1..0
    local inset = f * 4
    local k = S.KEY - 2 * inset
    -- base del tasto
    love.graphics.setColor(on and Ui.C.accent or Ui.C.white)
    love.graphics.rectangle("fill", x + inset, y + inset, k, k, 5)
    love.graphics.setColor(on and Ui.C.accent or Ui.C.line)
    love.graphics.rectangle("line", x + inset + 0.5, y + inset + 0.5, k - 1, k - 1, 5)
    -- la "lampadina": una griglia di 3x3 punti
    local d = k / 4
    for a = 1, 3 do
      for b = 1, 3 do
        love.graphics.setColor(on and Ui.C.white or Ui.C.ghost)
        if on then love.graphics.setColor(Ui.alpha(Ui.C.white, 0.55)) end
        love.graphics.circle("fill", x + inset + a * d, y + inset + b * d, 2, 8)
      end
    end
    if i == hint then
      love.graphics.setColor(Ui.C.ink)
      love.graphics.setLineWidth(2)
      local p = (Ui.time * 2) % 1 * 3
      love.graphics.rectangle("line", x - 3 - p, y - 3 - p, S.KEY + 6 + 2 * p, S.KEY + 6 + 2 * p, 7)
      love.graphics.setLineWidth(1)
    end
  end
  -- il cursore della tastiera (sul telefono solo nella demo)
  if (not Platform.touch or mode == "demo") and phase == "play" then
    local x, y = keyXY(cursor)
    love.graphics.setColor(Ui.C.ink)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x - 4, y - 4, S.KEY + 8, S.KEY + 8, 7)
    love.graphics.setLineWidth(1)
  end

  if phase == "won" then
    local a = math.min(1, phaseTime / 0.4)
    local bw, bh = 330, 124
    local x0, y0 = BX + BW / 2 - bw / 2, BY + BW / 2 - bh / 2
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.95 * a))
    love.graphics.rectangle("fill", x0, y0, bw, bh, 6)
    love.graphics.setColor(Ui.alpha(Ui.C.line, a))
    love.graphics.rectangle("line", x0 + 0.5, y0 + 0.5, bw - 1, bh - 1, 6)
    Dot.drawCentered("DARK", x0 + bw / 2, y0 + 12, 4, Ui.alpha(Ui.C.accent, a))
    Ui.text(string.format("%d PRESSES · PAR %d%s", g.s.presses, par, g.s.presses <= par and " · PERFECT" or ""),
      x0, y0 + 52, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", bw)
    if isRecord then Ui.text("NEW BEST", x0, y0 + 74, Ui.alpha(Ui.C.accent, a), Fonts.tiny, "center", bw) end
    if mode ~= "demo" then
      local more = level < Logic.LEVELS
      Ui.text(Platform.touch and (more and "TAP  NEXT LEVEL  ·  UNDO  REWIND" or "ALL LEVELS CLEARED · TAP  MENU")
        or (more and "ENTER  NEXT  ·  U  UNDO  ·  ESC  MENU" or "ALL LEVELS CLEARED · ENTER  MENU"),
        x0, y0 + 96, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", bw)
    end
  end
end

local function drawLeft()
  local cx = S.SIDE_W / 2
  Ui.text("LEVEL", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  Dot.drawCentered(string.format("%02d", level), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  Ui.text(string.format("OF %d · PAR %d", Logic.LEVELS, par), cx - 100, 74, Ui.C.mid, Fonts.tiny, "center", 200)
  local lit = Logic.litCount(g.s.on)
  Ui.text("LIGHTS ON", cx - 100, 104, Ui.C.mid, Fonts.tiny, "center", 200)
  Ui.text(string.format("%02d / %d", lit, N * N), cx - 100, 122, Ui.C.ink, Fonts.small, "center", 200)
  -- barra di 25 led
  for i = 1, N * N do
    love.graphics.setColor(i <= lit and Ui.C.accent or Ui.C.line)
    love.graphics.rectangle("fill", cx - 100 + (i - 1) * 8, 146, 6, 10, 1)
  end
  if not Screen.portrait then
    local help = mode == "demo" and "THE COMPUTER IS PLAYING\nP PAUSE · ESC MENU"
      or (Platform.touch and "TAP A KEY TO FLIP IT\nAND ITS FOUR NEIGHBOURS"
      or "ARROWS + ENTER  PRESS\nU UNDO · Y REDO · R RESET\nH HINT · CLICK A KEY")
    Ui.text(help, cx - 110, H - 64, Ui.C.mid, Fonts.tiny, "center", 220)
  end
end

local function drawRight()
  local cx = W - S.SIDE_W / 2
  Ui.text("PRESSES", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  Dot.drawCentered(string.format("%02d", math.min(99, g.s.presses)), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  local best = Scores.best[level]
  Ui.text(mode == "demo" and "DEMO · NO RECORDS" or (best and ("BEST " .. best) or "BEST --"),
    cx - 100, 74, Ui.C.mid, Fonts.tiny, "center", 200)
  if hints > 0 then
    Ui.text(string.format("%d %s USED", hints, hints == 1 and "HINT" or "HINTS"), cx - 100, 92, Ui.C.accent, Fonts.tiny, "center", 200)
  end
  Ui.text("HISTORY", cx - 100, 124, Ui.C.mid, Fonts.tiny, "center", 200)
  local size, pos = hist:size(), hist:index()
  local bw = 160
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("fill", cx - bw / 2, 144, bw, 4, 2)
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", cx - bw / 2, 144, bw * (size > 1 and (pos - 1) / (size - 1) or 0), 4, 2)
  Ui.text(string.format("%d BACK · %d AHEAD", pos - 1, size - pos), cx - 100, 154, Ui.C.mid, Fonts.tiny, "center", 200)
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or "PLAY", true } }
  if mode ~= "demo" then
    for _, c in ipairs({ "UNDO", "REDO", "RESET", "HINT" }) do chips[#chips + 1] = { c, false } end
  end
  chips[#chips + 1] = { "PAUSE", paused }
  local status = phase == "won" and "ALL OFF" or string.format("LEVEL %02d · %d ON", level, Logic.litCount(g.s.on))
  Ui.header("LIGHTS", chips, status, phase == "play" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board"); drawBoard(); Arrange.pop()
  love.graphics.pop()
  if paused then Pause.draw(string.format("LIGHTS · LEVEL %02d · %d PRESSES", level, g.s.presses)) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "ENTER", "PRESS" }, { "U", "UNDO" }, { "H", "HINT" }, { "ESC", "MENU" } }
  end
  local lit = Logic.litCount(g.s.on)
  Ui.footer(
    { { (level - 1) / (Logic.LEVELS - 1), "ink", "LVL", string.format("%02d", level) },
      { lit / (N * N), "mid", "ON", string.format("%02d", lit) },
      { math.min(1, g.s.presses / math.max(1, par * 2)), "white", "PRESS", string.format("%02d", math.min(99, g.s.presses)) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "PRESS" }, { "UNDO", "TOP BAR" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera
-- ---------------------------------------------------------
function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and not paused and phase == "play" and g.s.presses > 0 then togglePause() return end
    toMenu()
    return
  end
  if key == "p" then togglePause() return end
  if paused then
    pauseAction(Pause.keypressed(key))
    return
  end
  if mode == "demo" then return end
  if key == "u" or key == "z" or key == "backspace" then undo() return end
  if key == "y" then redo() return end
  if key == "r" then reset() return end
  if key == "n" then nextLevel() return end
  if key == "h" then showHint() return end
  if phase == "won" then
    if (key == "return" or key == "kpenter" or key == "space") and phaseTime > S.OVER_TIME then
      if not nextLevel() then toMenu() end
    end
    return
  end
  local x, y = (cursor - 1) % N, math.floor((cursor - 1) / N)
  if key == "left" or key == "a" then x = (x - 1) % N
  elseif key == "right" or key == "d" then x = (x + 1) % N
  elseif key == "up" or key == "w" then y = (y - 1) % N
  elseif key == "down" or key == "s" then y = (y + 1) % N
  elseif key == "return" or key == "kpenter" or key == "space" then press(cursor) return
  else return end
  cursor = y * N + x + 1
  Sfx.play("move")
end

-- ---------------------------------------------------------
-- Mouse e dita
-- ---------------------------------------------------------
function M.mousepressed(x, y, button)
  if button ~= 1 then return end
  local chip = Ui.chipTextAt(x, y)
  if chip == "PAUSE" then togglePause() return end
  if paused then
    pauseAction(Pause.mousepressed(x, y))
    return
  end
  if mode == "demo" then return end
  if chip == "UNDO" then undo() return end
  if chip == "REDO" then redo() return end
  if chip == "RESET" then reset() return end
  if chip == "HINT" then showHint() return end
  if phase == "won" then
    if phaseTime > S.OVER_TIME and not nextLevel() then toMenu() end
    return
  end
  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  local cx, cy = math.floor((bx - BX) / S.CELL), math.floor((by - BY) / S.CELL)
  if cx >= 0 and cx < N and cy >= 0 and cy < N then press(cy * N + cx + 1) end
end

return M
