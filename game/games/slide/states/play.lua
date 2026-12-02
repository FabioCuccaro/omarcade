-- =========================================================
-- Stato: PLAY di SLIDE
-- Riceve in params:
--   mode    = "play" | "demo" (mescola poco e risolve con IDA*)
--   size    = 1..#S.SIZES (3x3, 4x4, 5x5)
--   preview = solo per gli screenshot ("play" | "pause" | "gameover")
--
--   Tastiera: frecce/WASD fanno scivolare nel buco la tessera vicina
--   (↑ = sale quella sotto), U/Z/BACKSPACE UNDO, Y REDO, R RESET
--   (torna al mescolamento iniziale), N nuova partita, P pausa.
--   Dito o mouse: tocco su una tessera della riga o colonna del
--   buco (scivolano anche quelle in mezzo), oppure swipe.
-- Ogni mossa va nella storia (core/history.lua): UNDO illimitato.
-- Il tempo parte alla prima mossa e non si ferma con UNDO.
-- =========================================================

local Registry     = require("games.slide.registry")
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
local S            = require("games.slide.settings")
local Logic        = require("games.slide.logic")
local Scores       = require("games.slide.scores")

local M = {}

M.portrait = true

local W, H = 880, 360
local SIDE_H_TALL = 190

local mode, sizeIdx, size, n, cell, BX, BY, BOARD_RECT
local g, hist
local phase, phaseTime, clock, started
local paused, isRecord, saving
local anim                  -- { [valore] = { from, to, t } }
local swipe
local demoPlan, demoT, demoRewind, demoBack

local function rng() return love.math.random() end
local function layout() return Arrange.layout(BOARD_RECT, S.SIDE_W, Screen.portrait and SIDE_H_TALL or nil) end

local function cellXY(i)
  return BX + (i - 1) % n * cell, BY + math.floor((i - 1) / n) * cell
end

local function fmtClock(t)
  return string.format("%d:%04.1f", math.floor(t / 60), t % 60)
end

-- Mescola con mosse a caso (per la demo: poche, così si risolve
-- in fretta e il computer mostra la strada più corta)
local function walkShuffle(steps)
  local s = Logic.new(n, Logic.goal(n))
  local prev
  local back = {}            -- la strada al contrario: dove era il buco
  for _ = 1, steps do
    local opts = {}
    for _, d in ipairs({ "up", "down", "left", "right" }) do
      local c = Logic.tileFor(s, d)
      if c and c ~= prev then opts[#opts + 1] = c end
    end
    prev = Logic.blank(s.s.tiles)
    table.insert(back, 1, prev)
    Logic.slide(s, opts[math.floor(rng() * #opts) + 1])
  end
  if Logic.isSolved(s.s.tiles) then return walkShuffle(steps) end
  return s.s.tiles, back
end

local function newGame(tiles)
  demoBack = nil
  if not tiles then
    if mode == "demo" then tiles, demoBack = walkShuffle(S.DEMO_SCRAMBLE)
    else tiles = Logic.shuffle(n, rng) end
  end
  g = Logic.new(n, tiles)
  hist = History.new(g.s, Logic.copyState)
  phase, phaseTime, clock, started = "play", 0, 0, false
  paused, isRecord = false, false
  anim, swipe = {}, nil
  demoPlan, demoT, demoRewind = nil, -0.8, false
  saving = mode == "play"
  print(string.format("Slide: nuova partita %dx%d (%s)", n, n, mode))
end

local function finish()
  phase, phaseTime = "won", 0
  if mode == "play" and saving then
    saving = false
    isRecord = Scores.finish(n, g.s.moves, math.floor(clock * 10 + 0.5))
  end
  Sfx.play("sl_won")
  if isRecord then Sfx.play("sl_record") end
  print(string.format("Slide: risolto in %d mosse, %.1f s", g.s.moves, clock))
end

-- Segna l'animazione: confronta prima e dopo
local function animate(before)
  local where = {}
  for i, v in ipairs(before) do where[v] = i end
  for i, v in ipairs(g.s.tiles) do
    if v ~= 0 and where[v] ~= i then anim[v] = { from = where[v], to = i, t = 0 } end
  end
end

-- LA mossa: fa scivolare la tessera in i (e quelle in mezzo)
local function slide(i)
  if phase ~= "play" or paused or not i then return false end
  local before = Logic.copyState(g.s).tiles
  local moved = Logic.slide(g, i)
  if moved == 0 then Sfx.play("nope") return false end
  started = true
  animate(before)
  hist:push(g.s)
  -- una tessera arrivata al suo posto suona più alta
  local home = false
  for v in pairs(anim) do if g.s.tiles[v] == v and before[v] ~= v then home = true end end
  Sfx.play(home and "sl_home" or "sl_slide", 0.9 + moved * 0.1)
  if Logic.solved(g) then finish() end
  return true
end

local function restore(s, sound)
  if not s then Sfx.play("nope") return end
  local before = g.s.tiles
  g.s = s
  anim = {}
  animate(before)
  phase = Logic.solved(g) and "won" or "play"
  Sfx.play(sound)
end

local function undo() if mode ~= "demo" and not paused then restore(hist:undo(), "sl_undo") end end
local function redo() if mode ~= "demo" and not paused then restore(hist:redo(), "sl_redo") end end
local function reset()
  if mode == "demo" or paused or not hist:canUndo() then return end
  restore(hist:reset(), "sl_undo")
  Ui.toast("RESET · UNDO BRINGS IT BACK", 1.6)
end

local function togglePause()
  if phase ~= "play" then return end
  paused = not paused
  if paused then Pause.open() end
  Sfx.play("select", paused and 0.7 or 1)
end

local function toMenu()
  Sfx.play("select", 0.5)
  StateManager.switch(Registry.menu)
end

local function pauseAction(a)
  if a == "resume" then togglePause()
  elseif a == "restart" then paused = false; Sfx.play("select"); newGame()
  elseif a == "menu" then toMenu()
  end
end

-- Solo per gli screenshot: partite sempre uguali
local function makePreview(kind)
  local gen = love.math.newRandomGenerator(15)
  local tiles = Logic.shuffle(n, function() return gen:random() end)
  if kind == "gameover" then
    local t = Logic.goal(n)
    newGame(t)
    g.s.moves, clock = 118, 96.4
    phase, phaseTime = "won", 10
  else
    newGame(tiles)
    -- una partita a metà: le prime righe già in ordine
    local t = { 1, 2, 3, 4, 5, 6, 7, 8, 13, 9, 0, 11, 14, 10, 15, 12 }
    if n == 4 then g.s.tiles = t end
    g.s.moves, clock, started = 63, 48.2, true
    hist:push(g.s)
  end
  saving = false
  if kind == "pause" then paused = true; Pause.open() end
end

-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  sizeIdx = params.size or S.DEFAULT_SIZE
  size = S.SIZES[sizeIdx]
  n, cell = size.n, size.cell
  local bw = n * cell
  BX, BY = (W - bw) / 2, (H - bw) / 2
  BOARD_RECT = { x = BX, y = BY, w = bw, h = bw }
  print("Entered state: slide play (" .. mode .. ", " .. n .. "x" .. n .. ")")
  newGame()
  if params.preview then makePreview(params.preview) end
end

local DIRKEYS = { up = "up", w = "up", down = "down", s = "down", left = "left", a = "left", right = "right", d = "right" }

function M.update(dt)
  for v, a in pairs(anim) do
    a.t = a.t + dt
    if a.t >= S.SLIDE_TIME then anim[v] = nil end
  end
  if paused then return end
  phaseTime = phaseTime + dt
  if phase == "play" and started then clock = clock + dt end

  if mode == "demo" then
    if phase == "won" then
      if phaseTime > S.DEMO_PAUSE then newGame() end
      return
    end
    if not demoPlan then
      -- il risolutore cerca la strada più corta; se ci mette troppo,
      -- la demo riavvolge il mescolamento all'indietro
      demoPlan = Logic.solve(g.s.tiles, n, S.DEMO_NODES)
      if not demoPlan then demoPlan, demoRewind = demoBack or {}, true end
    end
    demoT = demoT + dt
    if demoT >= S.DEMO_STEP and #demoPlan > 0 then
      demoT = 0
      slide(table.remove(demoPlan, 1))
    end
    return
  end

  -- swipe: appena il dito si sposta abbastanza è una mossa
  if swipe then
    if not Screen.down() then
      if not swipe.moved then
        local bx, by = Arrange.toBoard(layout(), swipe.x - L.FIELD_X, swipe.y - L.FIELD_Y)
        local cx, cy = math.floor((bx - BX) / cell), math.floor((by - BY) / cell)
        if cx >= 0 and cx < n and cy >= 0 and cy < n then slide(cy * n + cx + 1) end
      end
      swipe = nil
    else
      local mx, my = Screen.mouse()
      local dx, dy = mx - swipe.x, my - swipe.y
      if math.max(math.abs(dx), math.abs(dy)) >= S.SWIPE_MIN * layout().zoom then
        local dir
        if math.abs(dx) > math.abs(dy) then dir = dx > 0 and "right" or "left"
        else dir = dy > 0 and "down" or "up" end
        swipe.moved = true
        swipe.x, swipe.y = mx, my
        slide(Logic.tileFor(g, dir))
      end
    end
  end
end

-- =========================================================
-- Disegno
-- =========================================================

local function drawTile(v, x, y)
  local p = 3
  local s = cell - 2 * p
  local home = g.s.tiles[v] == v
  love.graphics.setColor(Ui.C.white)
  love.graphics.rectangle("fill", x + p, y + p, s, s, 5)
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("line", x + p + 0.5, y + p + 0.5, s - 1, s - 1, 5)
  local text = tostring(v)
  local th = Dot.height(size.pitch)
  Dot.drawCentered(text, x + cell / 2, y + (cell - th) / 2, size.pitch, Ui.C.ink)
  if home then
    -- al suo posto: il punto arancio nell'angolo
    love.graphics.setColor(Ui.C.accent)
    love.graphics.circle("fill", x + cell - p - 9, y + p + 9, 3.5, 12)
  end
end

local function drawBoard()
  -- il fondo incavato
  love.graphics.setColor(Ui.C.sunken)
  love.graphics.rectangle("fill", BX - 4, BY - 4, n * cell + 8, n * cell + 8, 7)
  for i, v in ipairs(g.s.tiles) do
    if v ~= 0 then
      local x, y = cellXY(i)
      local a = anim[v]
      if a then
        local fx, fy = cellXY(a.from)
        local k = math.min(1, a.t / S.SLIDE_TIME)
        k = 1 - (1 - k) * (1 - k)
        x, y = fx + (x - fx) * k, fy + (y - fy) * k
      end
      drawTile(v, x, y)
    end
  end

  if phase == "won" then
    local a = math.min(1, phaseTime / 0.4)
    local bw, bh = 330, 124
    local x0, y0 = BX + n * cell / 2 - bw / 2, BY + n * cell / 2 - bh / 2
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.95 * a))
    love.graphics.rectangle("fill", x0, y0, bw, bh, 6)
    love.graphics.setColor(Ui.alpha(Ui.C.line, a))
    love.graphics.rectangle("line", x0 + 0.5, y0 + 0.5, bw - 1, bh - 1, 6)
    Dot.drawCentered("SOLVED", x0 + bw / 2, y0 + 12, 4, Ui.alpha(Ui.C.accent, a))
    Ui.text(string.format("%d MOVES · %s", g.s.moves, fmtClock(clock)), x0, y0 + 52, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", bw)
    if isRecord then Ui.text("NEW BEST", x0, y0 + 74, Ui.alpha(Ui.C.accent, a), Fonts.tiny, "center", bw) end
    if mode ~= "demo" then
      Ui.text(Platform.touch and "TAP  NEW GAME  ·  BACK  MENU" or "ENTER  NEW GAME  ·  ESC  MENU",
        x0, y0 + 96, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", bw)
    end
  end
end

local function homeCount()
  local c = 0
  for i, v in ipairs(g.s.tiles) do if v ~= 0 and v == i then c = c + 1 end end
  return c
end

local function drawLeft()
  local cx = S.SIDE_W / 2
  Ui.text("TIME", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  local t = math.floor(clock)
  Dot.drawCentered(string.format("%d:%02d", math.min(99, math.floor(t / 60)), t % 60), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  Ui.text(size.name, cx - 100, 74, Ui.C.ink, Fonts.small, "center", 200)
  local home = homeCount()
  Ui.text(string.format("%d OF %d TILES HOME", home, n * n - 1), cx - 100, 96, Ui.C.mid, Fonts.tiny, "center", 200)
  for i = 1, n * n - 1 do
    love.graphics.setColor(g.s.tiles[i] == i and Ui.C.accent or Ui.C.line)
    local per = n * n - 1
    local w = math.min(8, 200 / per)
    love.graphics.rectangle("fill", cx - per * w / 2 + (i - 1) * w, 118, w - 2, 10, 1)
  end
  if not Screen.portrait then
    local help = mode == "demo" and (demoRewind and "REWINDING THE SHUFFLE" or "THE COMPUTER IS PLAYING\nP PAUSE · ESC MENU")
      or (Platform.touch and "TAP A TILE IN LINE WITH THE GAP\nOR SWIPE IT IN"
      or "ARROWS  SLIDE INTO THE GAP\nU UNDO · Y REDO · R RESET\nCLICK A TILE · N NEW")
    Ui.text(help, cx - 110, H - 64, Ui.C.mid, Fonts.tiny, "center", 220)
  end
end

local function drawRight()
  local cx = W - S.SIDE_W / 2
  Ui.text("MOVES", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  Dot.drawCentered(string.format("%03d", math.min(999, g.s.moves)), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  local k = n .. "x" .. n
  local bm, bt = Scores.best[k .. "-moves"], Scores.best[k .. "-time"]
  Ui.text(mode == "demo" and "DEMO · NO RECORDS"
      or ((bm and ("BEST " .. bm .. " MOVES · " .. fmtClock(bt / 10))) or "BEST --"),
    cx - 110, 74, Ui.C.mid, Fonts.tiny, "center", 220)
  if mode == "demo" and demoPlan and not demoRewind then
    Ui.text(string.format("SHORTEST WAY: %d LEFT", #demoPlan), cx - 110, 92, Ui.C.accent, Fonts.tiny, "center", 220)
  end
  Ui.text("HISTORY", cx - 100, 124, Ui.C.mid, Fonts.tiny, "center", 200)
  local hs, pos = hist:size(), hist:index()
  local bw = 160
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("fill", cx - bw / 2, 144, bw, 4, 2)
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", cx - bw / 2, 144, bw * (hs > 1 and (pos - 1) / (hs - 1) or 0), 4, 2)
  Ui.text(string.format("%d BACK · %d AHEAD", pos - 1, hs - pos), cx - 100, 154, Ui.C.mid, Fonts.tiny, "center", 200)
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or "PLAY", true } }
  if mode ~= "demo" then
    for _, c in ipairs({ "UNDO", "REDO", "RESET" }) do chips[#chips + 1] = { c, false } end
  end
  chips[#chips + 1] = { "PAUSE", paused }
  local status = phase == "won" and "SOLVED" or string.format("%dx%d · %d MOVES", n, n, g.s.moves)
  Ui.header("SLIDE", chips, status, phase == "play" and started and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board"); drawBoard(); Arrange.pop()
  love.graphics.pop()
  if paused then Pause.draw(string.format("SLIDE · %dx%d · %d MOVES", n, n, g.s.moves)) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "ARROWS", "SLIDE" }, { "U", "UNDO" }, { "N", "NEW" }, { "ESC", "MENU" } }
  end
  local home = homeCount()
  Ui.footer(
    { { (sizeIdx - 1) / (#S.SIZES - 1), "ink", "SIZE", n .. "x" .. n },
      { home / (n * n - 1), "mid", "HOME", string.format("%02d", home) },
      { math.min(1, clock / 300), "white", "TIME", string.format("%d:%02d", math.min(99, math.floor(clock / 60)), math.floor(clock) % 60) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "SLIDE" }, { "SWIPE", "SLIDE" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera
-- ---------------------------------------------------------
function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and not paused and phase == "play" and started then togglePause() return end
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
  if key == "n" then Sfx.play("select"); newGame() return end
  if phase == "won" then
    if (key == "return" or key == "kpenter" or key == "space") and phaseTime > S.OVER_TIME then
      Sfx.play("select"); newGame()
    end
    return
  end
  local dir = DIRKEYS[key]
  if dir then
    local i = Logic.tileFor(g, dir)
    if i then slide(i) else Sfx.play("nope") end
  end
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
  if phase == "won" then
    if phaseTime > S.OVER_TIME then Sfx.play("select"); newGame() end
    return
  end
  swipe = { x = x, y = y, moved = false }
end

return M
