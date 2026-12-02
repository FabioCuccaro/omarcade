-- =========================================================
-- Stato: PLAY di CRATES
-- Riceve in params:
--   mode    = "play" | "demo" (il computer segue la soluzione più corta)
--   level   = 1..#Levels
--   preview = solo per gli screenshot ("play" | "pause" | "gameover")
--
-- Le regole stanno in logic.lua; qui ci sono input, suoni e disegno.
--   Tastiera: frecce/WASD passo (tenute giù ripetono), U/Z/BACKSPACE
--   UNDO, Y REDO, R RESET, P pausa, N livello dopo (se sbloccato).
--   Dito o mouse: tocco su una casella = ci cammina (strada più
--   corta), tocco su una cassa vicina = la spinge, swipe = un passo.
--   Pillole in alto: UNDO, REDO, RESET, PAUSE.
-- Ogni passo va nella storia (core/history.lua): UNDO illimitato.
-- =========================================================

local Registry     = require("games.crates.registry")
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
local S            = require("games.crates.settings")
local Logic        = require("games.crates.logic")
local Levels       = require("games.crates.levels")
local Scores       = require("games.crates.scores")
local Draw         = require("games.crates.draw")

local M = {}

M.portrait = true

local W, H = 880, 360
local SIDE_H_TALL = 190

local mode, levelIdx, lv, g, hist
local cell, BX, BY, BOARD_RECT
local phase, phaseTime      -- "play" | "won"
local paused, isRecord, saving
local face                  -- dove guarda il giocatore
local anim                  -- { from, to, boxFrom, boxTo, t }
local walk                  -- caselle ancora da camminare (tocco)
local demoSteps, demoT
local held, heldT           -- tasto freccia tenuto giù
local swipe
local bumpT

local function layout() return Arrange.layout(BOARD_RECT, S.SIDE_W, Screen.portrait and SIDE_H_TALL or nil) end

local function cellXY(i)
  local x, y = Logic.xy(lv, i)
  return BX + (x - 1) * cell, BY + (y - 1) * cell
end

-- ---------------------------------------------------------
local function loadLevel(n)
  levelIdx = n
  lv = Logic.parse(Levels[n].rows)
  cell = math.min(S.MAX_CELL, math.floor(S.AREA_W / lv.w), math.floor(S.AREA_H / lv.h))
  local bw, bh = lv.w * cell, lv.h * cell
  BX, BY = math.floor((W - bw) / 2), math.floor((H - bh) / 2)
  BOARD_RECT = { x = BX, y = BY, w = bw, h = bh }
  g = Logic.new(lv)
  hist = History.new(g.s, Logic.copyState)
  phase, phaseTime = "play", 0
  paused, isRecord = false, false
  face, anim, walk = "down", nil, nil
  demoSteps, demoT = nil, 0
  bumpT = 0
  saving = mode == "play"
  print(string.format("Crates: livello %d (%s, %s)", n, Levels[n].name, mode))
end

local function finish()
  phase, phaseTime = "won", 0
  walk = nil
  if mode == "play" and saving then
    saving = false
    isRecord = Scores.submit(levelIdx, g.s.moves)
  end
  Sfx.play("cr_won")
  if isRecord then Sfx.play("cr_record") end
  print(string.format("Crates: livello %d finito in %d passi (par %d)", levelIdx, g.s.moves, Levels[levelIdx].par))
end

-- LA mossa, usata da tastiera, dito e demo
local function step(dir)
  if phase ~= "play" or paused then return false end
  local before = g.s.p
  local res, from, to = Logic.step(g, dir)
  face = dir
  if not res then
    bumpT = 0.12
    Sfx.play("cr_bump")
    walk = nil
    return false
  end
  anim = { from = before, to = g.s.p, boxFrom = from, boxTo = to, t = 0 }
  hist:push(g.s)
  if res == "push" then
    Sfx.play(lv.goal[to] and "cr_goal" or "cr_push")
  else
    Sfx.play("cr_step", 0.9 + love.math.random() * 0.2)
  end
  if Logic.solved(g) then finish() end
  return true
end

local function restore(s, sound)
  if not s then Sfx.play("nope") return end
  g.s = s
  anim, walk = nil, nil
  phase = Logic.solved(g) and "won" or "play"
  Sfx.play(sound)
end

local function undo()
  if mode == "demo" or paused then return end
  restore(hist:undo(), "cr_undo")
end

local function redo()
  if mode == "demo" or paused then return end
  restore(hist:redo(), "cr_redo")
end

local function reset()
  if mode == "demo" or paused then return end
  if not hist:canUndo() and g.s.moves == 0 then return end
  restore(hist:reset(), "cr_undo")
  Ui.toast("RESET · UNDO BRINGS IT BACK", 1.6)
end

local function nextLevel()
  if levelIdx < #Levels and (mode == "demo" or levelIdx + 1 <= Scores.highest() + 1) then
    Sfx.play("select")
    loadLevel(levelIdx + 1)
    return true
  end
  return false
end

-- ---------------------------------------------------------
-- Pausa (core/pause.lua): RESUME / RESTART / MENU
-- ---------------------------------------------------------
local function togglePause()
  if phase ~= "play" then return end
  paused = not paused
  if paused then Pause.open() end
  Sfx.play("select", paused and 0.7 or 1)
end

local function toMenu()
  Sfx.play("select", 0.5)
  local Menu = Registry.menu
  StateManager.switch(Menu, { level = mode == "play" and levelIdx or nil })
end

local function pauseAction(a)
  if a == "resume" then togglePause()
  elseif a == "restart" then paused = false; reset()
  elseif a == "menu" then toMenu()
  end
end

-- Solo per gli screenshot: la soluzione giocata a metà (o tutta)
local function makePreview(kind)
  local sol = Levels[levelIdx].solution
  local upto = kind == "gameover" and #sol or math.floor(#sol * 0.55)
  for k = 1, upto do
    local ch = sol:sub(k, k)
    Logic.step(g, Logic.dirOf(ch))
    hist:push(g.s)
    face = Logic.dirOf(ch)
  end
  anim = nil
  saving = false
  if kind == "gameover" then phase, phaseTime = "won", 10 end
  if kind == "pause" then paused = true; Pause.open() end
end

-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  print("Entered state: crates play (" .. mode .. ")")
  loadLevel(params.level or 1)
  if params.preview then makePreview(params.preview) end
  held, swipe = nil, nil
end

local DIRKEYS = { up = "up", w = "up", down = "down", s = "down", left = "left", a = "left", right = "right", d = "right" }

function M.update(dt)
  if anim then
    anim.t = anim.t + dt
    if anim.t >= S.STEP_TIME then anim = nil end
  end
  bumpT = math.max(0, bumpT - dt)
  if paused then return end
  phaseTime = phaseTime + dt

  if mode == "demo" then
    if phase == "won" then
      if phaseTime > S.DEMO_PAUSE then
        loadLevel(levelIdx % #Levels + 1)
      end
      return
    end
    if not demoSteps then demoSteps, demoT = Levels[levelIdx].solution, -0.6 end
    demoT = demoT + dt
    if demoT >= S.DEMO_STEP and #demoSteps > 0 then
      demoT = 0
      local ch = demoSteps:sub(1, 1)
      demoSteps = demoSteps:sub(2)
      step(Logic.dirOf(ch))
    end
    return
  end

  -- camminata col tocco: un passo alla volta
  if walk and #walk > 0 then
    walk.t = (walk.t or 0) + dt
    if walk.t >= S.WALK_STEP then
      walk.t = 0
      local dir = table.remove(walk, 1)
      step(dir)
    end
  end

  -- freccia tenuta giù: ripete
  if held then
    if not love.keyboard.isDown(held.key) then held = nil
    else
      heldT = heldT + dt
      if heldT >= S.REPEAT_DELAY then
        heldT = heldT - S.REPEAT_STEP
        step(held.dir)
      end
    end
  end

  -- swipe: appena il dito si sposta abbastanza, è un passo
  if swipe then
    if not Screen.down() then
      -- dito alzato senza swipe: era un tocco
      if not swipe.moved then
        local tap = swipe
        swipe = nil
        local bx, by = Arrange.toBoard(layout(), tap.x - L.FIELD_X, tap.y - L.FIELD_Y)
        local cx, cy = math.floor((bx - BX) / cell) + 1, math.floor((by - BY) / cell) + 1
        if cx >= 1 and cx <= lv.w and cy >= 1 and cy <= lv.h then
          local target = (cy - 1) * lv.w + cx
          if g.s.boxes[target] then
            -- una cassa accanto: spingila
            for dir in pairs(Logic.DIRS) do
              if Logic.neighbor(lv, g.s.p, dir) == target then step(dir) return end
            end
            Sfx.play("nope")
          else
            local path = Logic.pathTo(g, target)
            if path and #path > 0 then walk = path; walk.t = S.WALK_STEP
            elseif not path then Sfx.play("nope") end
          end
        end
      else
        swipe = nil
      end
    else
      local mx, my = Screen.mouse()
      local dx, dy = mx - swipe.x, my - swipe.y
      local z = layout().zoom
      if math.max(math.abs(dx), math.abs(dy)) >= S.SWIPE_MIN * z then
        swipe.moved = true
        local dir
        if math.abs(dx) > math.abs(dy) then dir = dx > 0 and "right" or "left"
        else dir = dy > 0 and "down" or "up" end
        walk = nil
        step(dir)
        -- dito ancora giù: un altro passo se continua a scorrere
        swipe.x, swipe.y = mx, my
      end
    end
  end
end

-- =========================================================
-- Disegno
-- =========================================================

local function lerp(a, b, k) return a + (b - a) * k end

local function drawBoard()
  local c = cell
  for i = 1, lv.w * lv.h do
    local x, y = cellXY(i)
    if lv.wall[i] then
      -- solo i muri che toccano il dentro (il resto è vuoto)
      local near = false
      for _, dir in ipairs(Logic.ORDER) do
        local n = Logic.neighbor(lv, i, dir)
        if n and lv.inside[n] then near = true end
        local n2 = n and Logic.neighbor(lv, n, dir == "up" and "left" or dir == "down" and "right" or dir == "left" and "down" or "up")
        if n2 and lv.inside[n2] then near = true end
      end
      if near then Draw.wall(x, y, c) end
    elseif lv.inside[i] then
      Draw.floor(x, y, c)
      if lv.goal[i] then Draw.goal(x + c / 2, y + c / 2, c) end
    end
  end

  local k = anim and math.min(1, anim.t / S.STEP_TIME) or 1
  for i in pairs(g.s.boxes) do
    local x, y = cellXY(i)
    if anim and anim.boxTo == i then
      local fx, fy = cellXY(anim.boxFrom)
      x, y = lerp(fx, x, k), lerp(fy, y, k)
    end
    Draw.crate(x, y, c, lv.goal[i])
  end

  local px, py = cellXY(g.s.p)
  if anim then
    local fx, fy = cellXY(anim.from)
    px, py = lerp(fx, px, k), lerp(fy, py, k)
  end
  if bumpT > 0 then
    local d = Logic.DIRS[face]
    px, py = px + d[1] * math.sin(bumpT / 0.12 * math.pi) * c * 0.12, py + d[2] * math.sin(bumpT / 0.12 * math.pi) * c * 0.12
  end
  Draw.player(px + c / 2, py + c / 2, c, face)

  -- la strada del tocco, puntini arancio
  if walk and #walk > 0 then
    local p = g.s.p
    love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.6))
    for _, dir in ipairs(walk) do
      p = Logic.neighbor(lv, p, dir)
      local x, y = cellXY(p)
      love.graphics.circle("fill", x + c / 2, y + c / 2, math.max(2, c * 0.07), 12)
    end
  end

  if phase == "won" then
    local a = math.min(1, phaseTime / 0.4)
    local bw, bh = 330, 124
    local x0, y0 = BX + BOARD_RECT.w / 2 - bw / 2, BY + BOARD_RECT.h / 2 - bh / 2
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.95 * a))
    love.graphics.rectangle("fill", x0, y0, bw, bh, 6)
    love.graphics.setColor(Ui.alpha(Ui.C.line, a))
    love.graphics.rectangle("line", x0 + 0.5, y0 + 0.5, bw - 1, bh - 1, 6)
    Dot.drawCentered("CLEARED", x0 + bw / 2, y0 + 12, 4, Ui.alpha(Ui.C.accent, a))
    local par = Levels[levelIdx].par
    Ui.text(string.format("%d MOVES · PAR %d%s", g.s.moves, par, g.s.moves <= par and " · PERFECT" or ""),
      x0, y0 + 52, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", bw)
    if isRecord then
      Ui.text("NEW BEST", x0, y0 + 74, Ui.alpha(Ui.C.accent, a), Fonts.tiny, "center", bw)
    end
    if mode ~= "demo" then
      local more = levelIdx < #Levels
      Ui.text(Platform.touch and (more and "TAP  NEXT LEVEL  ·  UNDO  REWIND" or "ALL LEVELS CLEARED · TAP  MENU")
        or (more and "ENTER  NEXT  ·  U  UNDO  ·  ESC  MENU" or "ALL LEVELS CLEARED · ENTER  MENU"),
        x0, y0 + 96, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", bw)
    end
  end
end

local function drawLeft()
  local cx = S.SIDE_W / 2
  Ui.text("LEVEL", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  Dot.drawCentered(string.format("%02d", levelIdx), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  Ui.text(Levels[levelIdx].name, cx - 100, 74, Ui.C.ink, Fonts.small, "center", 200)
  Ui.text(string.format("%d CRATES · %d ON TARGET", lv.goals, Logic.onGoal(g)), cx - 100, 96, Ui.C.mid, Fonts.tiny, "center", 200)
  -- un led per cassa: arancio quando è al suo posto
  local n = lv.goals
  local on = Logic.onGoal(g)
  for k = 1, n do
    love.graphics.setColor(k <= on and Ui.C.accent or Ui.C.line)
    love.graphics.circle("fill", cx + (k - (n + 1) / 2) * 16, 124, 5, 16)
  end
  if not Screen.portrait then
    local help = mode == "demo" and "THE COMPUTER IS PLAYING\nP PAUSE · ESC MENU"
      or (Platform.touch and "TAP A FLOOR TILE TO WALK\nTAP A CRATE TO PUSH · SWIPE STEP"
      or "ARROWS / WASD  MOVE\nU UNDO · Y REDO · R RESET\nCLICK A TILE TO WALK")
    Ui.text(help, cx - 100, H - 64, Ui.C.mid, Fonts.tiny, "center", 200)
  end
end

local function drawRight()
  local cx = W - S.SIDE_W / 2
  Ui.text("MOVES", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  Dot.drawCentered(string.format("%03d", math.min(999, g.s.moves)), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  Ui.text(string.format("PUSHES %d · PAR %d", g.s.pushes, Levels[levelIdx].par), cx - 100, 74, Ui.C.mid, Fonts.tiny, "center", 200)
  local best = Scores.best[levelIdx]
  Ui.text(mode == "demo" and "DEMO · NO RECORDS" or (best and ("BEST " .. best) or "BEST --"),
    cx - 100, 96, Ui.C.ink, Fonts.small, "center", 200)
  -- la storia: quanti passi indietro / avanti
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
    chips[#chips + 1] = { "UNDO", false }
    chips[#chips + 1] = { "REDO", false }
    chips[#chips + 1] = { "RESET", false }
  end
  chips[#chips + 1] = { "PAUSE", paused }
  local status = phase == "won" and "CLEARED" or string.format("LEVEL %02d · %d MOVES", levelIdx, g.s.moves)
  Ui.header("CRATES", chips, status, phase == "play" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board"); drawBoard(); Arrange.pop()
  love.graphics.pop()
  if paused then Pause.draw(string.format("CRATES · LEVEL %02d · %d MOVES", levelIdx, g.s.moves)) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "ARROWS", "MOVE" }, { "U", "UNDO" }, { "R", "RESET" }, { "ESC", "MENU" } }
  end
  Ui.footer(
    { { (levelIdx - 1) / (#Levels - 1), "ink", "LVL", string.format("%02d", levelIdx) },
      { lv.goals > 0 and Logic.onGoal(g) / lv.goals or 0, "mid", "GOAL", string.format("%d/%d", Logic.onGoal(g), lv.goals) },
      { math.min(1, g.s.moves / math.max(1, Levels[levelIdx].par * 2)), "white", "MOVE", string.format("%03d", math.min(999, g.s.moves)) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "WALK" }, { "SWIPE", "STEP" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera
-- ---------------------------------------------------------
function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and not paused and phase == "play" and g.s.moves > 0 then togglePause() return end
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
  if phase == "won" then
    if (key == "return" or key == "kpenter" or key == "space") and phaseTime > S.OVER_TIME then
      if not nextLevel() then toMenu() end
    end
    return
  end
  local dir = DIRKEYS[key]
  if dir then
    walk = nil
    step(dir)
    held, heldT = { key = key, dir = dir }, 0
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
    if phaseTime > S.OVER_TIME and not nextLevel() then toMenu() end
    return
  end
  swipe = { x = x, y = y, moved = false }
end

return M
