-- =========================================================
-- Stato: PLAY di Invaders
-- Riceve in params:
--   mode    = "play" -> giochi tu
--             "demo" -> il computer gioca da solo
--   speed   = indice in S.SPEEDS (velocità degli alieni)
--   preview = solo per gli screenshot ("play" | "pause" | "gameover" | "clear")
--
-- Comandi:
--   ←/→ (o A/D)              muovono il cannone
--   Spazio / ↑ / W / Invio   sparano (tenuti giù: spara appena può)
--   mouse                    il cannone segue il puntatore, clic = fuoco
--   dito                     il cannone segue il dito (conta solo la x,
--                            così il dito non copre il campo) e spara da solo
--   P o la pillola PAUSE     pausa comune (RESUME / RESTART / MENU)
--
-- Regole e colpi stanno in logic.lua (senza love.*). update() dà gli
-- EVENTI del passo: qui diventano suoni, esplosioni e scosse.
-- Il campo (320x344) lo sposta e lo ingrandisce core/arrange.lua.
-- =========================================================

local Registry     = require("games.invaders.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Platform     = require("core.platform")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Pause        = require("core.pause")
local Dot          = require("core.dotfont")
local Arrange      = require("core.arrange")
local S            = require("games.invaders.settings")
local Logic        = require("games.invaders.logic")
local Sprites      = require("games.invaders.sprites")
local Scores       = require("games.invaders.scores")

local M = {}

M.portrait = true

local W, H = 880, 360
local FW, FH = S.FIELD_W, S.FIELD_H
local FX, FY = (W - FW) / 2, 8
local FIELD_RECT = { x = FX - 8, y = 0, w = FW + 16, h = H }
local SIDE_W = FX - 30
local SIDE_H_TALL = 200

local mode, speed
local g
local phaseTime
local paused
local isRecord, saving
local keysMode
local lastMouse = { x = -1, y = -1 }
local wasDown, clickFire
local booms          -- esplosioni { x, y, t, ufo = punti }
local shake, flash
local toast

local function speedIdx() return mode == "demo" and S.DEMO_SPEED or speed end
local function speedInfo() return S.SPEEDS[speedIdx()] end

local function layout()
  return Arrange.layout(FIELD_RECT, SIDE_W, Screen.portrait and SIDE_H_TALL or nil)
end

local function toField(x, y)
  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  return bx - FX, by - FY
end

local function say(text, t) toast = { text = text, t = t or 1.2 } end

local function newGame()
  g = Logic.newGame(speedIdx())
  phaseTime, paused, isRecord = 0, false, false
  booms, shake, flash, toast = {}, 0, 0, nil
  clickFire = false
  say("WAVE 01", 1.4)
end

-- ---------------------------------------------------------
-- Gli eventi diventano suoni ed effetti
-- ---------------------------------------------------------
local function handle(events)
  for _, e in ipairs(events) do
    local kind = e[1]
    if kind == "step" then
      Sfx.play("i_step" .. e[2])
    elseif kind == "shot" then
      Sfx.play("i_shot")
    elseif kind == "alien" then
      local a = e[2]
      booms[#booms + 1] = { x = a.x, y = a.y, t = 0 }
      Sfx.play("i_alien", 1 + (a.kind - 1) * 0.12)
    elseif kind == "bunker" then
      Sfx.play("i_bunker")
    elseif kind == "cancel" then
      Sfx.play("i_cancel")
    elseif kind == "ufo_on" then
      Sfx.play("i_ufo_on")
    elseif kind == "ufo" then
      booms[#booms + 1] = { x = e[3] - 12, y = S.UFO_Y, t = 0, ufo = e[2] }
      Sfx.play("i_ufo")
    elseif kind == "extra" then
      Sfx.play("i_extra")
      say("EXTRA CANNON", 1.4)
    elseif kind == "hit" then
      Sfx.play("i_hit")
      shake, flash = 0.35, 0.25
      say(g.lives > 0 and (g.lives .. (g.lives == 1 and " CANNON LEFT" or " CANNONS LEFT")) or "", S.HIT_TIME)
    elseif kind == "clear" then
      Sfx.play("i_clear")
    elseif kind == "over" then
      phaseTime = 0
      Sfx.play("lose")
      shake = 0.4
      print(string.format("Invaders finito: %d punti, ondata %d (%s)", g.score, g.wave, e[2]))
      if mode ~= "demo" and saving then
        saving = false
        isRecord = Scores.submit(speedInfo().id, g.score, g.wave)
        if isRecord then Sfx.play("win") end
      end
    end
  end
end

-- ---------------------------------------------------------
-- Pausa comune (core/pause.lua): RESUME / RESTART / MENU.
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
    StateManager.switch(M, { mode = mode, speed = speed })
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

-- Solo per gli screenshot: partite preparate (la demo gioca un po')
local function preparePreview(kind)
  saving = false
  local rng = love.math.newRandomGenerator(7)
  local rnd = function() return rng:random() end
  local frames = kind == "clear" and 60 * 400 or (kind == "gameover" and 60 * 900 or 60 * 14)
  for _ = 1, frames do
    local ev = Logic.update(g, 1 / 60, Logic.demoInput(g, rnd), rnd)
    if kind == "clear" then
      local done = false
      for _, e in ipairs(ev) do if e[1] == "clear" then done = true end end
      if done then
        for _ = 1, 30 do Logic.update(g, 1 / 60, {}, rnd) end
        break
      end
    elseif kind == "gameover" then
      if g.phase == "over" then break end
      if g.wave >= 2 then
        -- niente più demo: il cannone resta fermo e gli alieni vincono
        while g.phase ~= "over" do Logic.update(g, 1 / 60, {}, rnd) end
        break
      end
    end
  end
  if kind == "gameover" then phaseTime = 5 end
  toast = nil
  if kind == "pause" then paused = true; Pause.open() end
end

-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  speed = params.speed or S.DEFAULT_SPEED
  saving = true
  print("Entered state: invaders play (" .. mode .. ", " .. speedInfo().name .. ")")
  lastMouse.x, lastMouse.y = Screen.mouse()
  wasDown, keysMode = Screen.down(), true
  newGame()
  if params.preview then preparePreview(params.preview) end
end

-- L'input di una persona per questo passo
local function humanInput()
  local input = {}
  local dir = 0
  if love.keyboard.isDown("left", "a") then dir = dir - 1 end
  if love.keyboard.isDown("right", "d") then dir = dir + 1 end
  if dir ~= 0 then keysMode = true end
  input.dir = dir
  input.fire = love.keyboard.isDown("space", "up", "w", "return", "kpenter")

  local mx, my = Screen.mouse()
  local down = Screen.down()
  local moved = mx ~= lastMouse.x or my ~= lastMouse.y
  lastMouse.x, lastMouse.y = mx, my
  local fx = toField(mx, my)
  if (down and my > L.FIELD_Y - 12) or (moved and not down and fx > -40 and fx < FW + 40) then
    keysMode = false
  end
  if not keysMode and dir == 0 then input.target = fx end
  -- dito giù nel campo: spara da solo (un colpo alla volta, come sempre)
  if down and my > L.FIELD_Y - 12 and (Platform.touch or not wasDown) then input.fire = true end
  wasDown = down
  if clickFire then input.fire = true; clickFire = false end
  return input
end

function M.update(dt)
  if paused then return end
  phaseTime = phaseTime + dt
  for k = #booms, 1, -1 do
    booms[k].t = booms[k].t + dt
    if booms[k].t > (booms[k].ufo and 1.0 or 0.3) then table.remove(booms, k) end
  end
  shake = math.max(0, shake - dt)
  flash = math.max(0, flash - dt)
  if toast then
    toast.t = toast.t - dt
    if toast.t <= 0 then toast = nil end
  end

  if g.phase == "over" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame() end
    return
  end

  local input = mode == "demo" and Logic.demoInput(g, love.math.random) or humanInput()
  local wasPhase = g.phase
  handle(Logic.update(g, dt, input, love.math.random))
  if wasPhase == "clear" and g.phase == "play" then say(string.format("WAVE %02d", g.wave), 1.4) end
end

-- =========================================================
-- Disegno
-- =========================================================

local function drawField()
  local ox = shake > 0 and math.sin(shake * 90) * 2 or 0
  love.graphics.push()
  love.graphics.translate(FX + ox, FY)

  -- Il campo: il "vetro" del display, con la linea di terra
  love.graphics.setColor(Ui.C.white)
  love.graphics.rectangle("fill", 0, 0, FW, FH)
  love.graphics.setColor(Ui.C.mid)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", -0.5, -0.5, FW + 1, FH + 1)
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("fill", 0, S.PLAYER_Y + S.PLAYER_H + 4, FW, 1)

  -- Protezioni
  love.graphics.setColor(Ui.C.dark)
  for _, b in ipairs(g.bunkers) do
    for r, row in pairs(b.cells) do
      for c, on in pairs(row) do
        if on then love.graphics.rectangle("fill", b.x + (c - 1) * S.CELL, b.y + (r - 1) * S.CELL, S.CELL, S.CELL) end
      end
    end
  end

  -- Alieni (le zampe cambiano a ogni passo)
  for _, a in ipairs(g.aliens) do
    if a.alive then Sprites.draw(Sprites.ALIENS[a.kind][g.frame + 1], a.x, a.y, Ui.C.ink) end
  end
  for _, b in ipairs(booms) do
    if b.ufo then
      Ui.text(tostring(b.ufo), b.x - 10, b.y - 2, Ui.C.accent, Fonts.tiny, "center", 44)
    else
      Sprites.draw(Sprites.BOOM, b.x, b.y, Ui.C.accent, 2, 1 - b.t / 0.3)
    end
  end

  -- La nave misteriosa
  if g.ufo then Sprites.draw(Sprites.UFO, g.ufo.x, S.UFO_Y, Ui.C.accent) end

  -- Colpi: il tuo è una lineetta arancione, quelli alieni zig-zag
  if g.shot then
    love.graphics.setColor(Ui.C.accent)
    love.graphics.rectangle("fill", g.shot.x - 1, g.shot.y, 2, S.SHOT_H)
  end
  love.graphics.setColor(Ui.C.ink)
  for _, b in ipairs(g.bombs) do
    local wig = (math.floor(b.y / 3) % 2 == 0) and 1 or -1
    if b.kind == 2 then
      love.graphics.rectangle("fill", b.x - 1, b.y, 2, S.BOMB_H)
      love.graphics.rectangle("fill", b.x - 2, b.y + (wig > 0 and 1 or 4), 4, 1.5)
    else
      for k = 0, 2 do love.graphics.rectangle("fill", b.x - 1 + ((k % 2 == 0) and wig or -wig), b.y + k * 2.4, 2, 2.4) end
    end
  end

  -- Il cannone (rotto, quando viene colpito)
  local px = g.player.x - S.PLAYER_W / 2
  if g.phase == "hit" then
    local blink = math.floor(g.timer * 10) % 2 == 0
    Sprites.draw(Sprites.WRECK, px, S.PLAYER_Y, blink and Ui.C.accent or Ui.C.ink)
  elseif g.phase ~= "over" or g.lives > 0 then
    Sprites.draw(Sprites.PLAYER, px, S.PLAYER_Y, flash > 0 and Ui.C.accent or Ui.C.ink)
  end

  -- Scritte al centro
  if g.phase == "clear" then
    local a = math.min(1, g.timer / 0.2)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.94 * a))
    love.graphics.rectangle("fill", 0, 140, FW, 80)
    Dot.drawCentered("CLEAR", FW / 2, 152, 4, Ui.alpha(Ui.C.ink, a))
    Ui.text(string.format("WAVE %02d DONE  ·  NEXT ONE STARTS LOWER", g.wave), 0, 194, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", FW)
  elseif g.phase == "over" then
    local a = math.min(1, phaseTime / 0.4)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.94 * a))
    love.graphics.rectangle("fill", 0, 120, FW, 136)
    Dot.drawCentered("GAME OVER", FW / 2, 132, 4, Ui.alpha(Ui.C.ink, a))
    Ui.text(string.format("SCORE %06d  ·  WAVE %02d", g.score, g.wave),
      0, 174, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", FW)
    if mode ~= "demo" then
      local st = Scores.stats[speedInfo().id]
      Ui.text(isRecord and "NEW RECORD" or string.format("BEST %06d", st.best),
        0, 198, Ui.alpha(isRecord and Ui.C.accent or Ui.C.mid, a), Fonts.tiny, "center", FW)
      Ui.text(Platform.touch and "TAP  NEW GAME  ·  BACK  MENU" or "ENTER / TAP  NEW GAME  ·  ESC  MENU",
        0, 226, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", FW)
    end
  elseif toast and toast.text ~= "" then
    local a = math.min(1, toast.t / 0.25)
    Ui.text(toast.text, 0, 236, Ui.alpha(Ui.C.accent, a), Fonts.small, "center", FW)
  end

  love.graphics.pop()
end

-- Colonna sinistra: punti, record, precisione
local function drawLeft()
  local cx = SIDE_W / 2
  Ui.text("SCORE", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  Dot.drawCentered(string.format("%06d", g.score), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  local best = mode == "demo" and 0 or Scores.stats[speedInfo().id].best
  Ui.text(mode == "demo" and "DEMO · NO RECORDS" or string.format("BEST %06d", math.max(best, g.score)),
    cx - 100, 74, Ui.C.mid, Fonts.tiny, "center", 200)

  -- La tabella dei punti
  local y = 102
  for _, it in ipairs({ { 3, 30 }, { 2, 20 }, { 1, 10 } }) do
    Sprites.draw(Sprites.ALIENS[it[1]][1], cx - 50, y, Ui.C.ink)
    Ui.text(string.format("= %d", it[2]), cx - 26, y, Ui.C.ink, Fonts.tiny)
    y = y + 18
  end
  Sprites.draw(Sprites.UFO, cx - 54, y + 1, Ui.C.accent)
  Ui.text("= ???", cx - 26, y, Ui.C.ink, Fonts.tiny)
  local acc = g.shots > 0 and math.floor(100 * g.kills / g.shots + 0.5) or 0
  Ui.text(string.format("HITS %d%%", acc), cx - 100, y + 22, Ui.C.mid, Fonts.tiny, "center", 200)

  if not Screen.portrait then
    local help = mode == "demo" and "THE COMPUTER IS PLAYING\nP PAUSE · ESC MENU"
      or (Platform.touch and "DRAG TO MOVE · HOLD TO FIRE"
      or "←/→ OR MOUSE MOVE\nSPACE FIRE · P PAUSE")
    Ui.text(help, cx - 115, H - 46, Ui.C.mid, Fonts.tiny, "center", 230)
  end
end

-- Colonna destra: ondata, cannoni, alieni rimasti
local function drawRight()
  local cx = W - SIDE_W / 2
  Ui.text("WAVE", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  Dot.drawCentered(string.format("%02d", g.wave), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  Ui.text(string.format("%02d ALIENS LEFT", Logic.alive(g)), cx - 100, 74, Ui.C.mid, Fonts.tiny, "center", 200)

  Ui.text("CANNONS", cx - 100, 104, Ui.C.mid, Fonts.tiny, "center", 200)
  for k = 1, S.MAX_LIVES do
    local x = cx - (S.MAX_LIVES - 1) * 12 + (k - 1) * 24 - 9
    Sprites.draw(Sprites.PLAYER, x, 122, k <= g.lives and Ui.C.ink or Ui.C.line)
  end
  Ui.text(g.extraGiven and "EXTRA CANNON TAKEN" or string.format("EXTRA CANNON AT %d", S.EXTRA_AT),
    cx - 100, 142, Ui.C.mid, Fonts.tiny, "center", 200)

  -- Quanto sono vicini: una barra che si riempie man mano che scendono
  local _, _, maxY = Logic.bounds(g)
  if maxY > -math.huge then
    local k = math.max(0, math.min(1, (maxY - S.TOP) / (S.PLAYER_Y - S.TOP)))
    Ui.text("DISTANCE", cx - 100, 164, Ui.C.mid, Fonts.tiny, "center", 200)
    love.graphics.setColor(Ui.C.line)
    love.graphics.rectangle("fill", cx - 60, 184, 120, 5, 2)
    love.graphics.setColor(k > 0.75 and Ui.C.accent or Ui.C.ink)
    love.graphics.rectangle("fill", cx - 60, 184, 120 * k, 5, 2)
  end
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or "PLAY", true }, { speedInfo().name, false },
                  { "PAUSE", paused } }
  local status = g.phase == "over" and "GAME OVER"
    or string.format("WAVE %02d  ·  %d %s", g.wave, g.lives, g.lives == 1 and "CANNON" or "CANNONS")
  Ui.header("INVADERS", chips, status, g.phase == "play" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board"); drawField(); Arrange.pop()
  love.graphics.pop()
  if paused then Pause.draw(string.format("INVADERS · WAVE %02d", g.wave)) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "←/→", "MOVE" }, { "SPACE", "FIRE" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
  end
  Ui.footer(
    { { math.min(1, (g.wave - 1) / 10), "ink", "WAVE", string.format("%02d", g.wave) },
      { g.lives / S.MAX_LIVES, "mid", "LIVES", string.format("%02d", g.lives) },
      { (speedIdx() - 1) / (#S.SPEEDS - 1), "white", "SPEED", speedInfo().name:sub(1, 3) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "DRAG", "MOVE" }, { "HOLD", "FIRE" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera e tocchi
-- ---------------------------------------------------------
function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and not paused and g.phase ~= "over" then togglePause() return end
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
    if mode ~= "demo" and (key == "return" or key == "kpenter" or key == "space") and phaseTime > S.OVER_TIME then
      Sfx.play("select")
      saving = true
      newGame()
    end
    return
  end
end

function M.mousepressed(x, y, button)
  if button == 1 and Ui.chipTextAt(x, y) == "MENU" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if button == 1 and Ui.chipAt(x, y) == 3 then
    wasDown = true
    togglePause()
    return
  end
  if paused then
    if button == 1 then pauseAction(Pause.mousepressed(x, y)) end
    return
  end
  if g.phase == "over" then
    if button == 1 and mode ~= "demo" and phaseTime > S.OVER_TIME then
      Sfx.play("select")
      saving = true
      newGame()
      wasDown = true
    end
    return
  end
  if button == 1 and mode ~= "demo" then clickFire = true end
end

return M
