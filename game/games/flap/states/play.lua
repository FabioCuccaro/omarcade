-- =========================================================
-- Stato: PLAY di Flap
-- Riceve in params:
--   mode    = "play" | "demo" (il computer gioca da solo, piano)
--   speed   = 1..3 (S.SPEEDS: SLOW, NORMAL, FAST)
--   preview = solo per gli screenshot ("play" | "pause" | "gameover")
--
-- Le regole stanno in logic.lua; qui ci sono input, suoni e disegno.
-- Un solo comando: SPAZIO / ↑ / Invio, un clic o un tocco ovunque
-- nel display = un battito. P (o la pillola PAUSE) = pausa.
-- Disegno come Breakout: il campo al centro (core/arrange.lua lo
-- ingrandisce, e in verticale lo mette in alto), due colonne ai lati.
-- =========================================================

local Registry     = require("games.flap.registry")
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
local S            = require("games.flap.settings")
local Logic        = require("games.flap.logic")
local Scores       = require("games.flap.scores")

local M = {}

M.portrait = true

local W, H = 880, 360
local FW, FH = S.FIELD_W, S.FIELD_H
local FX, FY = (W - FW) / 2, 8
local FIELD_RECT = { x = FX - 8, y = 0, w = FW + 16, h = H }
local SIDE_W = FX - 30
local SIDE_H_TALL = 190

local mode, speedIdx, speed
local g
local phaseTime            -- secondi dalla fine della partita
local paused
local isRecord, saving
local demoFailAt
local trail                -- dove è passato il punto (puntini che sfumano)
local flash                -- lampo arancione sul punteggio
local streakNote           -- porte di fila, per la nota che sale
local lastScore            -- l'ultima partita della sessione

local function rng() return love.math.random() end
local function layout() return Arrange.layout(FIELD_RECT, SIDE_W, Screen.portrait and SIDE_H_TALL or nil) end

local function newGame()
  g = Logic.new(speed, rng)
  phaseTime, paused, isRecord = 0, false, false
  trail, flash, streakNote = {}, 0, 0
  demoFailAt = math.random(S.DEMO_FAIL[1], S.DEMO_FAIL[2])
  print("Flap: nuova partita (" .. mode .. ", " .. speed.id .. ")")
end

local function submitScore()
  if mode == "play" and saving and g.phase ~= "ready" then
    saving = false
    return Scores.submit(speed.id, g.score)
  end
  return false
end

local function flap()
  if paused then return end
  if Logic.flap(g) then Sfx.play("f_flap", 1 + love.math.random() * 0.08) end
end

local function handle(events)
  for _, e in ipairs(events) do
    if e == "score" then
      local n = S.SCORE_NOTES[streakNote % #S.SCORE_NOTES + 1]
      streakNote = streakNote + 1
      Sfx.play("f_score", 2 ^ (n / 12))
      flash = 0.25
    elseif e == "hit" then
      Sfx.play("f_hit")
      Platform.buzz(0.1)
    elseif e == "ground" then
      Sfx.play("f_ground")
      phaseTime = 0
      lastScore = g.score
      isRecord = submitScore()
      if isRecord then Sfx.play("f_record") end
      print(string.format("Flap: fine, porte %d", g.score))
    end
  end
end

-- ---------------------------------------------------------
-- Pausa (core/pause.lua): RESUME / RESTART / MENU
-- ---------------------------------------------------------
local function togglePause()
  if g.phase == "over" then return end
  paused = not paused
  if paused then Pause.open() end
  Sfx.play("select", paused and 0.7 or 1)
end

local function pauseAction(a)
  if a == "resume" then
    togglePause()
  elseif a == "restart" then
    Sfx.play("select")
    submitScore()
    saving = true
    newGame()
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

-- Solo per gli screenshot: una partita sempre uguale, giocata dalla demo
local function makePreview(kind)
  local gen = love.math.newRandomGenerator(5)
  local function r() return gen:random() end
  g = Logic.new(speed, r)
  Logic.flap(g)
  local frames = kind == "gameover" and 60 * 60 or 60 * 9 + 50
  for f = 1, frames do
    local aim = (kind == "gameover" and g.score >= 7) and speed.gap * 0.9 or 0
    if Logic.demoWants(g, aim) then Logic.flap(g) end
    Logic.update(g, 1 / 60, r)
    if g.phase == "play" and f % 4 == 0 then
      table.insert(trail, 1, { x = S.BIRD_X, y = g.y, s = g.scroll })
    end
    if g.phase == "over" then break end
  end
  saving = false
  if kind == "gameover" then phaseTime = 10; lastScore = g.score end
  if kind == "pause" then paused = true; Pause.open() end
end

-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  speedIdx = (mode == "demo") and S.DEMO_SPEED or (params.speed or S.DEFAULT_SPEED)
  speed = S.SPEEDS[speedIdx]
  saving = mode == "play"
  print("Entered state: flap play (" .. mode .. ", " .. speed.name .. ")")
  newGame()
  if params.preview then makePreview(params.preview) end
end

function M.leave()
  if g and g.phase ~= "over" then submitScore() end
end

function M.update(dt)
  if paused then return end
  phaseTime = phaseTime + dt
  flash = math.max(0, flash - dt)

  if g.phase == "over" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame() end
    return
  end

  if mode == "demo" then
    if g.phase == "ready" and g.time > 1.0 then flap() end
    -- a una certa porta la demo sbaglia apposta, così si vede la fine
    local aim = g.score >= demoFailAt and speed.gap * 0.9 or 0
    if g.phase == "play" and Logic.demoWants(g, aim) then flap() end
  end

  handle(Logic.update(g, dt, rng))

  -- La scia: un puntino ogni 4 passi, che scorre via con il mondo
  if g.phase == "play" then
    g.trailClock = (g.trailClock or 0) + 1
    if g.trailClock % 4 == 0 then
      table.insert(trail, 1, { x = S.BIRD_X, y = g.y, s = g.scroll })
      if #trail > 14 then trail[#trail] = nil end
    end
  end
end

-- =========================================================
-- Disegno
-- =========================================================

local function drawField()
  local Game = require("games.flap")
  love.graphics.push()
  love.graphics.translate(FX, FY)

  love.graphics.setColor(Ui.C.white)
  love.graphics.rectangle("fill", 0, 0, FW, FH)

  -- Sfondo: una fila di punti lontani che scorre piano (parallasse)
  love.graphics.setColor(Ui.C.line)
  local off = (g.scroll * 0.3) % 24
  for x = -off, FW, 24 do
    for k = 0, 2 do
      local dx = x + k * 8
      if dx >= 1 and dx <= FW - 3 then love.graphics.rectangle("fill", dx, FH - S.GROUND - 34 + k * 10, 2, 2) end
    end
  end

  -- La scia del punto
  for k, p in ipairs(trail) do
    local x = p.x - (g.scroll - p.s)
    if x > 0 then
      love.graphics.setColor(Ui.alpha(Ui.C.mid, 0.5 * (1 - k / (#trail + 1))))
      love.graphics.rectangle("fill", x - 1.5, p.y - 1.5, 3, 3)
    end
  end

  -- Le porte (tagliate ai bordi del campo)
  local half = speed.gap / 2
  local floorY = FH - S.GROUND
  for _, gate in ipairs(g.gates) do
    local x0 = math.max(0, gate.x)
    local x1 = math.min(FW, gate.x + S.GATE_W)
    if x1 > x0 then
      love.graphics.setScissor()
      local sx, sy = love.graphics.transformPoint(0, 0)
      local ex, ey = love.graphics.transformPoint(FW, FH)
      love.graphics.setScissor(sx, sy, ex - sx, ey - sy)
      Game.drawPillar(gate.x, 0, S.GATE_W, gate.y - half, false)
      Game.drawPillar(gate.x, gate.y + half, S.GATE_W, floorY - (gate.y + half), true)
      love.graphics.setScissor()
    end
  end

  -- La terra: una striscia tratteggiata che scorre
  love.graphics.setColor(Ui.C.sunken)
  love.graphics.rectangle("fill", 0, floorY, FW, S.GROUND)
  love.graphics.setColor(Ui.C.mid)
  love.graphics.rectangle("fill", 0, floorY, FW, 1)
  local goff = g.scroll % 12
  for x = -goff, FW - 4, 12 do love.graphics.rectangle("fill", math.max(0, x), floorY + 7, 6, 2) end

  -- Il punto (in caduta ruota in giù)
  local tilt = math.max(-0.5, math.min(1.2, g.vy / 500))
  if g.phase == "ready" then tilt = 0 end
  Game.drawBird(S.BIRD_X, g.y, S.BIRD_R, tilt)

  -- Il punteggio, grande, in alto nel campo
  if g.phase ~= "ready" then
    Dot.drawCentered(tostring(g.score), FW / 2, 18, 5, flash > 0 and Ui.C.accent or Ui.C.ink)
  end

  love.graphics.setColor(Ui.C.mid)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", -0.5, -0.5, FW + 1, FH + 1)

  -- Scritte al centro
  if g.phase == "ready" then
    Dot.drawCentered("READY", FW / 2, 70, 4, Ui.C.ink, Ui.C.ghost)
    local hint = mode == "demo" and "DEMO" or (Platform.touch and "TAP TO FLAP" or "SPACE / CLICK TO FLAP")
    Ui.text(hint, 0, 112, Ui.C.mid, Fonts.tiny, "center", FW)
  elseif g.phase == "over" then
    local a = math.min(1, phaseTime / 0.4)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.94 * a))
    love.graphics.rectangle("fill", 0, 104, FW, 136)
    Dot.drawCentered("GAME OVER", FW / 2, 116, 4, Ui.alpha(Ui.C.ink, a))
    Ui.text(string.format("GATES %02d", g.score), 0, 158, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", FW)
    if mode ~= "demo" then
      Ui.text(isRecord and "NEW RECORD" or string.format("BEST %02d", Scores.best[speed.id]),
        0, 182, Ui.alpha(isRecord and Ui.C.accent or Ui.C.mid, a), Fonts.tiny, "center", FW)
      Ui.text(Platform.touch and "TAP  NEW GAME  ·  BACK  MENU" or "ENTER / TAP  NEW GAME  ·  ESC  MENU",
        0, 210, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", FW)
    end
  end

  love.graphics.pop()
end

local function drawLeft()
  local cx = SIDE_W / 2
  Ui.text("GATES", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  Dot.drawCentered(string.format("%02d", g.score), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  local best = Scores.best[speed.id]
  Ui.text(mode == "demo" and "DEMO · NO RECORDS"
      or (g.score > best and "BEATING IT!" or string.format("BEST %02d", best)),
    cx - 100, 74, g.score > best and mode ~= "demo" and Ui.C.accent or Ui.C.mid, Fonts.tiny, "center", 200)

  -- Altimetro: dieci tacche, quella accesa segue il punto
  Ui.text("HEIGHT", cx - 100, 104, Ui.C.mid, Fonts.tiny, "center", 200)
  local h = 1 - g.y / (FH - S.GROUND)
  local lit = math.max(1, math.min(10, math.ceil(h * 10)))
  for k = 1, 10 do
    love.graphics.setColor(k == lit and Ui.C.accent or (k < lit and Ui.C.ink or Ui.C.line))
    love.graphics.rectangle("fill", cx - 70 + (k - 1) * 14 + 2, 124, 10, 10, 2)
  end

  if not Screen.portrait then
    local help = mode == "demo" and "THE COMPUTER IS PLAYING\nP PAUSE · ESC MENU"
      or (Platform.touch and "TAP ANYWHERE TO FLAP" or "SPACE / ↑ / CLICK  FLAP\nP PAUSE · ESC MENU")
    Ui.text(help, cx - 115, H - 46, Ui.C.mid, Fonts.tiny, "center", 230)
  end
end

local function drawRight()
  local cx = W - SIDE_W / 2
  Ui.text("SPEED", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  Ui.text(speed.name, cx - 100, 36, Ui.C.ink, Fonts.small, "center", 200)
  Ui.text(string.format("GAP %d PX · %d PX/S", speed.gap, math.floor(Logic.scrollSpeed(g) + 0.5)),
    cx - 110, 60, Ui.C.mid, Fonts.tiny, "center", 220)

  Ui.text("GAMES", cx - 100, 104, Ui.C.mid, Fonts.tiny, "center", 200)
  Ui.text(mode == "demo" and "--" or string.format("%d AT %s", Scores.played[speed.id], speed.name),
    cx - 100, 122, Ui.C.ink, Fonts.small, "center", 200)
  if lastScore and mode ~= "demo" then
    Ui.text(string.format("LAST %02d", lastScore), cx - 100, 146, Ui.C.mid, Fonts.tiny, "center", 200)
  end
  if isRecord then
    local w = Fonts.width(Fonts.tiny, "NEW RECORD") + 16
    Ui.chip("NEW RECORD", cx - w / 2, 168, true)
  end
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or "PLAY", true }, { speed.name, false }, { "PAUSE", paused } }
  local status = g.phase == "over" and "GAME OVER"
    or string.format("GATES %02d · BEST %02d", g.score, Scores.best[speed.id])
  Ui.header("FLAP", chips, status, g.phase == "play" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board"); drawField(); Arrange.pop()
  love.graphics.pop()
  if paused then Pause.draw(string.format("FLAP · %s · GATES %02d", speed.name, g.score)) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "SPACE", "FLAP" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
  end
  Ui.footer(
    { { math.min(1, g.score / 50), "ink", "GATES", string.format("%02d", g.score) },
      { (speedIdx - 1) / (#S.SPEEDS - 1), "mid", "SPEED", speed.name:sub(1, 3) },
      { math.min(1, Scores.best[speed.id] / 50), "white", "BEST", string.format("%02d", Scores.best[speed.id]) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "FLAP" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera e tocchi
-- ---------------------------------------------------------
local FLAP_KEYS = { space = true, up = true, w = true, ["return"] = true, kpenter = true, x = true }

local function restart()
  Sfx.play("select")
  saving = mode == "play"
  newGame()
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    -- Telefono: "indietro" a metà partita prima mette in pausa
    if Platform.touch and mode ~= "demo" and not paused and g.phase == "play" then togglePause() return end
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if key == "p" then togglePause() return end
  if paused then
    pauseAction(Pause.keypressed(key))
    return
  end
  if g.phase == "over" then
    if mode ~= "demo" and FLAP_KEYS[key] and phaseTime > S.OVER_TIME then restart() end
    return
  end
  if mode == "demo" then return end
  if key == "r" then submitScore(); restart() return end
  if FLAP_KEYS[key] then flap() end
end

function M.mousepressed(x, y, button)
  if button ~= 1 then return end
  if Ui.chipTextAt(x, y) == "PAUSE" then togglePause() return end
  if paused then
    pauseAction(Pause.mousepressed(x, y))
    return
  end
  local _, fy = Screen.field()
  if y < fy - 4 then return end             -- la barra in alto non fa volare
  if g.phase == "over" then
    if mode ~= "demo" and phaseTime > S.OVER_TIME then restart() end
    return
  end
  if mode ~= "demo" then flap() end
end

return M
