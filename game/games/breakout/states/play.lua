-- =========================================================
-- Stato: PLAY di Breakout
-- Riceve in params:
--   mode    = "play" -> giochi tu
--             "demo" -> il computer gioca da solo, piano
--   speed   = indice in S.SPEEDS (velocità della palla)
--   preview = solo per gli screenshot di prova
--             ("play" | "pause" | "gameover" | "clear")
--
-- Comandi:
--   ←/→ (o A/D)          muovono la racchetta
--   mouse                la racchetta segue il puntatore
--   dito                 trascina la racchetta (anche fuori dal campo:
--                        conta solo la x, così il dito non copre la palla)
--   Spazio / Invio / ↑   lancia la palla (anche: si alza il dito / clic)
--   P o la pillola PAUSE pausa comune (RESUME / RESTART / MENU)
--
-- Concetti chiave:
--   - regole e fisica stanno in logic.lua (senza love.*): qui ci sono
--     input, tempi, suoni e disegno
--   - logic.update() restituisce gli EVENTI del passo ("brick",
--     "paddle", "lost"...): qui diventano suoni ed effetti
--   - il campo è disegnato in coordinate "sue" (320x344) e
--     core/arrange.lua lo sposta e lo ingrandisce (anche in verticale)
-- =========================================================

local Registry     = require("games.breakout.registry")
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
local S            = require("games.breakout.settings")
local Logic        = require("games.breakout.logic")
local Bricks       = require("games.breakout.bricks")
local Scores       = require("games.breakout.scores")

local M = {}

-- Anche in verticale: campo in alto, ingrandito, le due colonne sotto
M.portrait = true

local W, H = 880, 360                 -- il display "di sempre" (core/arrange.lua)
local FW, FH = S.FIELD_W, S.FIELD_H
local FX, FY = (W - FW) / 2, 8        -- angolo del campo sul display
local FIELD_RECT = { x = FX - 8, y = 0, w = FW + 16, h = H }
local SIDE_W = FX - 30
local SIDE_H_TALL = 210               -- in verticale le colonne disegnano solo fin qui

local mode, speed
local g                    -- lo stato di logic.lua
local phaseTime            -- secondi dalla fine (per il game over)
local paused
local isRecord, saving
local launchKey            -- un tasto di lancio premuto in questo frame
local keysMode             -- true: comandano i tasti (il mouse fermo non conta)
local lastMouse = { x = -1, y = -1 }
local wasDown, downInField
local flashes              -- mattoni appena colpiti { x, y, w, h, kind, t }
local trail                -- scia della palla principale
local paddleFlash, shake
local toast                -- scritte brevi sul campo { text, t }

local function speedInfo() return S.SPEEDS[mode == "demo" and S.DEMO_SPEED or speed] end

local function layout()
  return Arrange.layout(FIELD_RECT, SIDE_W, Screen.portrait and SIDE_H_TALL or nil)
end

-- Da un punto della tela alle coordinate del campo
local function toField(x, y)
  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  return bx - FX, by - FY
end

local function newGame()
  g = Logic.newGame(mode == "demo" and S.DEMO_SPEED or speed)
  phaseTime, paused, isRecord = 0, false, false
  flashes, trail, paddleFlash, shake, toast = {}, {}, 0, 0, nil
  launchKey = false
end

local function say(text, t) toast = { text = text, t = t or 1.2 } end

-- ---------------------------------------------------------
-- Gli eventi della fisica diventano suoni ed effetti
-- ---------------------------------------------------------
local POWER_NAMES = { W = "WIDE PADDLE", S = "SLOW BALL", M = "MULTI BALL", L = "EXTRA LIFE" }

local function handle(events)
  local walls = 0
  for _, e in ipairs(events) do
    local kind = e[1]
    if kind == "brick" then
      local b, broken, combo = e[2], e[3], e[4]
      if broken then
        -- la combo sale sulla pentatonica: un gradino per mattone
        local n = S.COMBO_NOTES[math.min(combo, #S.COMBO_NOTES)]
        Sfx.play("b_brick", 2 ^ (n / 12))
        flashes[#flashes + 1] = { x = b.x, y = b.y, w = b.w, h = b.h, kind = b.kind, t = 0 }
        if combo >= 4 and combo % 4 == 0 then say(string.format("COMBO x%d", Logic.multiplier(combo)), 0.9) end
      else
        Sfx.play("b_hard", 1 + math.min(combo, 8) * 0.03)
        flashes[#flashes + 1] = { x = b.x, y = b.y, w = b.w, h = b.h, kind = b.kind, t = 0, hit = true }
      end
    elseif kind == "steel" then
      Sfx.play("b_steel")
    elseif kind == "paddle" then
      Sfx.play("b_paddle")
      paddleFlash = 0.15
    elseif kind == "wall" then
      walls = walls + 1
    elseif kind == "serve" then
      Sfx.play("b_serve")
    elseif kind == "power" then
      Sfx.play("b_power")
      say(POWER_NAMES[e[2]] or e[2], 1.2)
    elseif kind == "lost" then
      Sfx.play("b_lost")
      shake = 0.25
      say("BALL LOST", S.LOST_TIME)
    elseif kind == "clear" then
      Sfx.play("b_clear")
    elseif kind == "over" then
      phaseTime = 0
      Sfx.play("lose")
      shake = 0.3
      local stage = Logic.stageNumber(g)
      print(string.format("Breakout finito: %d punti, livello %d", g.score, stage))
      if mode ~= "demo" and saving then
        isRecord = Scores.submit(speedInfo().id, g.score, stage)
        if isRecord then Sfx.play("win") end
      end
    end
  end
  if walls > 0 then Sfx.play("b_wall") end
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

-- =========================================================
-- Solo per gli screenshot: partite preparate
-- =========================================================
local function preparePreview(kind)
  saving = false
  local rng = love.math.newRandomGenerator(9)
  local rnd = function() return rng:random() end
  -- la demo gioca un po' al posto tuo
  local seconds = kind == "clear" and 400 or (kind == "gameover" and 600 or 9)
  for _ = 1, math.floor(seconds * 60) do
    local ev = Logic.update(g, 1 / 60, Logic.demoInput(g), rnd)
    if kind == "clear" then
      for _, e in ipairs(ev) do if e[1] == "clear" then return end end
    elseif kind == "gameover" then
      if g.phase == "over" then break end
      if g.lives > 1 and g.phase == "serve" and g.stage >= 2 then g.lives = 1 end
    end
  end
  if kind == "gameover" then
    while g.phase ~= "over" do
      -- niente più racchetta: la palla cade
      Logic.update(g, 1 / 60, { target = g.balls[1] and (g.balls[1].x < FW / 2 and FW or 0) or 0, launch = true }, rnd)
    end
    phaseTime = 5
  end
  if kind == "pause" then paused = true; Pause.open() end
  if kind == "play" then
    -- un bonus in caduta, per farlo vedere
    g.powers[#g.powers + 1] = { x = 90, y = 190, kind = "W" }
  end
end

-- =========================================================
-- Callback dello stato
-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  speed = params.speed or S.DEFAULT_SPEED
  saving = true
  print("Entered state: breakout play (" .. mode .. ", " .. speedInfo().name .. ")")
  lastMouse.x, lastMouse.y = Screen.mouse()
  wasDown, downInField, keysMode = Screen.down(), false, true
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

  local mx, my = Screen.mouse()
  local down = Screen.down()
  local moved = mx ~= lastMouse.x or my ~= lastMouse.y
  lastMouse.x, lastMouse.y = mx, my
  local fx, fy = toField(mx, my)
  -- dito o mouse: conta la x, ovunque sotto la barra in alto
  if (down and my > L.FIELD_Y - 12) or (moved and not down and fx > -40 and fx < FW + 40) then
    keysMode = false
  end
  if not keysMode and dir == 0 then input.target = fx end

  -- si alza il dito (o finisce il clic) nel campo: lancia la palla
  if down and not wasDown then downInField = my > L.FIELD_Y - 12 end
  if wasDown and not down and downInField then input.launch = true end
  wasDown = down

  if launchKey then input.launch = true end
  launchKey = false
  return input
end

function M.update(dt)
  if paused then return end
  phaseTime = phaseTime + dt
  for k = #flashes, 1, -1 do
    flashes[k].t = flashes[k].t + dt
    if flashes[k].t > 0.3 then table.remove(flashes, k) end
  end
  paddleFlash = math.max(0, paddleFlash - dt)
  shake = math.max(0, shake - dt)
  if toast then
    toast.t = toast.t - dt
    if toast.t <= 0 then toast = nil end
  end

  if g.phase == "over" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame() end
    return
  end

  local input = mode == "demo" and Logic.demoInput(g) or humanInput()
  local wasPhase = g.phase
  handle(Logic.update(g, dt, input, love.math.random))
  if wasPhase == "clear" and g.phase == "serve" then
    say(string.format("STAGE %02d · %s", Logic.stageNumber(g), Logic.STAGES[g.stage].name), 1.6)
  end

  -- La scia della palla (solo la prima: con tre palle sarebbe troppo)
  local b = g.balls[1]
  if b and g.phase == "play" then
    table.insert(trail, 1, { x = b.x, y = b.y })
    if #trail > 8 then trail[#trail] = nil end
  else
    trail = {}
  end
end

-- =========================================================
-- Disegno
-- =========================================================

local function drawField()
  local ox = shake > 0 and math.sin(shake * 90) * 2 or 0
  love.graphics.push()
  love.graphics.translate(FX + ox, FY)

  -- Il campo: bianco, bordo sottile; in basso una linea tratteggiata
  love.graphics.setColor(Ui.C.white)
  love.graphics.rectangle("fill", 0, 0, FW, FH)
  love.graphics.setColor(Ui.C.mid)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", -0.5, -0.5, FW + 1, FH + 1)
  love.graphics.setColor(Ui.C.line)
  for x = 0, FW - 4, 8 do love.graphics.rectangle("fill", x, FH - 2, 4, 1) end

  -- Mattoni
  for _, b in ipairs(g.bricks) do
    local flash = 0
    for _, f in ipairs(flashes) do
      if f.hit and f.x == b.x and f.y == b.y then flash = 1 - f.t / 0.3 end
    end
    Bricks.draw(b.kind, b.x, b.y, b.w, b.h, (type(b.kind) == "number") and b.hp or nil, flash)
  end
  -- Mattoni appena rotti: si gonfiano e svaniscono
  for _, f in ipairs(flashes) do
    if not f.hit then
      local k = f.t / 0.3
      local grow = k * 4
      Bricks.draw(f.kind, f.x - grow, f.y - grow / 2, f.w + 2 * grow, f.h + grow, nil, 1 - k, 1 - k)
    end
  end

  -- Capsule dei bonus
  for _, c in ipairs(g.powers) do Bricks.capsule(c.kind, c.x, c.y) end

  -- Scia e palle
  for k, p in ipairs(trail) do
    love.graphics.setColor(Ui.alpha(Ui.C.mid, 0.35 * (1 - k / (#trail + 1))))
    love.graphics.circle("fill", p.x, p.y, S.BALL_R * (1 - k / 12), 16)
  end
  if g.phase ~= "lost" and g.phase ~= "over" then
    love.graphics.setColor(Ui.C.ink)
    for _, b in ipairs(g.balls) do love.graphics.circle("fill", b.x, b.y, S.BALL_R, 20) end
  end

  -- Racchetta: nera, arancione appena colpisce; larga col bonus W
  local p = g.paddle
  love.graphics.setColor(paddleFlash > 0 and Ui.C.accent or Ui.C.ink)
  love.graphics.rectangle("fill", p.x - p.w / 2, S.PADDLE_Y, p.w, S.PADDLE_H, 3)
  if g.wide > 0 then
    love.graphics.setColor(Ui.C.accent)
    love.graphics.rectangle("fill", p.x - p.w / 2 + 3, S.PADDLE_Y + S.PADDLE_H / 2 - 1, (p.w - 6) * g.wide / S.POWER_TIME, 2)
  end

  -- Scritte al centro
  local function banner(title, sub, a)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.94 * a))
    love.graphics.rectangle("fill", 0, 150, FW, 86)
    Dot.drawCentered(title, FW / 2, 162, 4, Ui.alpha(Ui.C.ink, a))
    if sub then Ui.text(sub, 0, 204, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", FW) end
  end
  if g.phase == "serve" and mode ~= "demo" and g.timer < S.AUTO_SERVE then
    local hint = Platform.touch and "LIFT YOUR FINGER TO LAUNCH" or "SPACE / CLICK TO LAUNCH"
    Ui.text(hint, 0, 236, Ui.C.mid, Fonts.tiny, "center", FW)
  end
  if g.phase == "clear" then
    banner("CLEAR", string.format("STAGE %02d  ·  BONUS %d x %d", Logic.stageNumber(g), S.CLEAR_BONUS, g.lives),
      math.min(1, g.timer / 0.2))
  elseif g.phase == "over" then
    local a = math.min(1, phaseTime / 0.4)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.94 * a))
    love.graphics.rectangle("fill", 0, 120, FW, 136)
    Dot.drawCentered("GAME OVER", FW / 2, 132, 4, Ui.alpha(Ui.C.ink, a))
    Ui.text(string.format("SCORE %06d  ·  STAGE %02d", g.score, Logic.stageNumber(g)),
      0, 174, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", FW)
    if mode ~= "demo" then
      local st = Scores.stats[speedInfo().id]
      Ui.text(isRecord and "NEW RECORD" or string.format("BEST %06d", st.best),
        0, 198, Ui.alpha(isRecord and Ui.C.accent or Ui.C.mid, a), Fonts.tiny, "center", FW)
      Ui.text("ENTER / TAP  NEW GAME  ·  ESC  MENU", 0, 226, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", FW)
    end
  elseif toast then
    local a = math.min(1, toast.t / 0.25)
    Ui.text(toast.text, 0, 236, Ui.alpha(Ui.C.accent, a), Fonts.small, "center", FW)
  end

  love.graphics.pop()
end

-- Colonna sinistra: punti, record, combo
local function drawLeft()
  local cx = SIDE_W / 2
  Ui.text("SCORE", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  Dot.drawCentered(string.format("%06d", g.score), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  local best = mode == "demo" and 0 or Scores.stats[speedInfo().id].best
  Ui.text(mode == "demo" and "DEMO · NO RECORDS" or string.format("BEST %06d", math.max(best, g.score)),
    cx - 100, 74, Ui.C.mid, Fonts.tiny, "center", 200)

  -- La combo: 8 tacche che si accendono, e il moltiplicatore
  Ui.text("COMBO", cx - 100, 104, Ui.C.mid, Fonts.tiny, "center", 200)
  local mult = g.combo > 0 and Logic.multiplier(g.combo) or 1
  for k = 1, S.COMBO_CAP do
    love.graphics.setColor(k <= mult and g.combo > 0 and Ui.C.accent or Ui.C.line)
    love.graphics.rectangle("fill", cx - S.COMBO_CAP * 7 + (k - 1) * 14 + 2, 124, 10, 10, 2)
  end
  Ui.text(string.format("x%d  ·  %02d HITS", mult, g.combo), cx - 100, 142, Ui.C.ink, Fonts.small, "center", 200)

  if not Screen.portrait then
    local help = mode == "demo" and "THE COMPUTER IS PLAYING\nP PAUSE · ESC MENU"
      or (Platform.touch and "DRAG TO MOVE THE PADDLE\nLIFT TO LAUNCH"
      or "←/→ OR MOUSE MOVE THE PADDLE\nSPACE LAUNCH · P PAUSE")
    Ui.text(help, cx - 115, H - 46, Ui.C.mid, Fonts.tiny, "center", 230)
  end
end

-- Colonna destra: livello, vite, bonus attivi
local function drawRight()
  local cx = W - SIDE_W / 2
  Ui.text("STAGE", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  Dot.drawCentered(string.format("%02d", Logic.stageNumber(g)), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  Ui.text(Logic.STAGES[g.stage].name .. string.format("  ·  %02d LEFT", Logic.left(g)),
    cx - 100, 74, Ui.C.mid, Fonts.tiny, "center", 200)

  Ui.text("BALLS", cx - 100, 104, Ui.C.mid, Fonts.tiny, "center", 200)
  for k = 1, S.MAX_LIVES do
    local on = k <= g.lives
    love.graphics.setColor(on and Ui.C.ink or Ui.C.line)
    love.graphics.circle("fill", cx - (S.MAX_LIVES - 1) * 9 + (k - 1) * 18, 130, 5, 16)
  end

  -- Bonus attivi: una barra che si consuma
  local y = 152
  for _, pw in ipairs({ { "W", g.wide, "WIDE" }, { "S", g.slow, "SLOW" } }) do
    if pw[2] > 0 then
      Bricks.capsule(pw[1], cx - 60, y + 4)
      love.graphics.setColor(Ui.C.line)
      love.graphics.rectangle("fill", cx - 44, y + 2, 104, 4, 2)
      love.graphics.setColor(Ui.C.accent)
      love.graphics.rectangle("fill", cx - 44, y + 2, 104 * pw[2] / S.POWER_TIME, 4, 2)
      y = y + 18
    end
  end
  if #g.balls > 1 then
    Ui.text(string.format("MULTI BALL · %d", #g.balls), cx - 100, y - 4, Ui.C.accent, Fonts.tiny, "center", 200)
  end
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or "PLAY", true }, { speedInfo().name, false },
                  { "PAUSE", paused } }
  local status = g.phase == "over" and "GAME OVER"
    or string.format("STAGE %02d  ·  %d %s", Logic.stageNumber(g), g.lives, g.lives == 1 and "BALL" or "BALLS")
  Ui.header("BREAKOUT", chips, status, g.phase == "play" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board")
  drawField()
  Arrange.pop()
  love.graphics.pop()
  if paused then Pause.draw(string.format("BREAKOUT · STAGE %02d", Logic.stageNumber(g))) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "←/→", "MOVE" }, { "SPACE", "LAUNCH" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
  end
  local sp = mode == "demo" and S.DEMO_SPEED or speed
  Ui.footer(
    { { math.min(1, (Logic.stageNumber(g) - 1) / #Logic.STAGES), "ink", "STAGE", string.format("%02d", Logic.stageNumber(g)) },
      { g.lives / S.MAX_LIVES, "mid", "BALLS", string.format("%02d", g.lives) },
      { (sp - 1) / (#S.SPEEDS - 1), "white", "SPEED", speedInfo().name:sub(1, 3) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "DRAG", "PADDLE" }, { "LIFT", "LAUNCH" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera e tocchi
-- ---------------------------------------------------------
function M.keypressed(key)
  if Ui.volumeKey(key) then return end

  if key == "escape" then
    -- Telefono: "indietro" durante la partita prima la mette in pausa,
    -- il secondo "indietro" torna al menu (non si perde la partita per sbaglio)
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
      newGame()
    end
    return
  end
  if mode == "demo" then return end
  if key == "space" or key == "return" or key == "kpenter" or key == "up" or key == "w" then
    launchKey = true
  end
end

function M.mousepressed(x, y, button)
  -- pillola MENU (solo in pausa): come il secondo "indietro"
  if button == 1 and Ui.chipTextAt(x, y) == "MENU" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  -- La pillola PAUSE in alto mette e toglie la pausa
  if button == 1 and Ui.chipAt(x, y) == 3 then
    wasDown, downInField = true, false      -- (non lanciare la palla quando si alza il dito)
    togglePause()
    return
  end
  if paused then
    if button == 1 then
      downInField = false
      pauseAction(Pause.mousepressed(x, y))
    end
    return
  end
  if g.phase == "over" then
    if button == 1 and mode ~= "demo" and phaseTime > S.OVER_TIME then
      Sfx.play("select")
      newGame()
      wasDown, downInField = true, false
    end
  end
end

return M
