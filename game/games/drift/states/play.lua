-- =========================================================
-- Stato: PLAY di Drift
-- Riceve in params:
--   mode    = "play" -> giochi tu
--             "demo" -> il computer gioca da solo
--   speed   = indice in S.SPEEDS (velocità delle rocce)
--   preview = solo per gli screenshot ("play" | "pause" | "pulse" |
--             "raider" | "gameover")
--
-- Comandi:
--   ←/→ (o A/D)     girano la navetta        ↑ / W    motore
--   Spazio / Invio  spara (tenuto giù)       ↓ / S / X  onda (PULSE)
--   mouse           la navetta guarda il puntatore; tasto sinistro
--                   spara, destro accende il motore
--   dito            si trascina OVUNQUE: conta la direzione dal punto in
--                   cui si è appoggiato, così la mano non copre il campo.
--                   Vicino gira soltanto, lontano spinge; spara da sola.
--                   L'onda: il pulsante PULSE, o un secondo dito ovunque
--   telefono girato a metà partita: gira anche il campo, e va in pausa
--   P o la pillola PAUSE     pausa comune (RESUME / RESTART / MENU)
--
-- Regole e urti stanno in logic.lua (senza love.*). update() dà gli
-- EVENTI del passo: qui diventano suoni, schegge e scosse.
-- Il campo (520x344, in verticale 344x520) lo sposta e lo ingrandisce core/arrange.lua.
-- =========================================================

local Registry     = require("games.drift.registry")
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
local S            = require("games.drift.settings")
local Logic        = require("games.drift.logic")
local Art          = require("games.drift.art")
local Space        = require("games.drift.space")
local Scores       = require("games.drift.scores")

local M = {}

M.portrait = true

local W, H = 880, 360
local FW, FH, FX, FY            -- il campo: sdraiato o in piedi (useField)
local FIELD_RECT = {}
local SIDE_W = 152
local SIDE_H_TALL = 200

local mode, speed
local g
local phaseTime
local paused
local isRecord, saving
local mouseMode                 -- si gioca col mouse? (l'ultimo usato vince)
local lastMouse = { x = -1, y = -1 }
local stick                     -- il dito { id, x0, y0, x, y } o nil
local stickUsed                 -- finché non la usa, la leva si mostra come aiuto
local blocked                   -- dita già giù quando si apre: non contano
local wantPulse
local bits                      -- particelle { x, y, vx, vy, t, life, r, color, kind }
                                --   kind: nil = puntino, "shard" = scheggia di roccia, "smoke" = scia
local rings                     -- onde d'urto { x, y, t, life, r }
local camX, camY                -- la strada fatta dalla navetta: muove le stelle
local skyT                      -- da quanto si vede il pianeta di questa ondata
local labels                    -- punti che salgono { x, y, t, text }
local shake
local toast
local engineT, flame
local thinkT, thought           -- la demo: quando ripensa, cosa ha deciso

local function speedInfo() return S.SPEEDS[speed] end
local function rnd() return love.math.random() end

local function layout()
  return Arrange.layout(FIELD_RECT, SIDE_W, Screen.portrait and SIDE_H_TALL or nil)
end

-- In verticale il campo sta in piedi: riempie lo schermo del telefono
local function useField(tall)
  Logic.setField(tall)
  FW, FH = Logic.field()
  Space.setField(FW, FH)
  FX, FY = (W - FW) / 2, 8
  FIELD_RECT.x, FIELD_RECT.y, FIELD_RECT.w, FIELD_RECT.h = FX - 8, 0, FW + 16, FH + 16
end

local function say(text, t) toast = { text = text, t = t or 1.2 } end

local function newGame()
  useField(Screen.portrait)
  g = Logic.newGame(speed, rnd)
  phaseTime, paused, isRecord = 0, false, false
  bits, labels, rings, shake, toast = {}, {}, {}, 0, nil
  camX, camY, skyT = 0, 0, 0
  engineT, flame, wantPulse = 0, 0, false
  thinkT, thought = 0, {}
  stick, blocked = nil, {}
  for _, t in ipairs(Screen.touches()) do blocked[t.id] = true end
  say("WAVE 01", 1.4)
end

-- ---------------------------------------------------------
-- Gli eventi diventano suoni ed effetti
-- ---------------------------------------------------------
local function burst(x, y, n, v, color, r)
  for _ = 1, n do
    local a, k = rnd() * 2 * math.pi, (0.3 + 0.7 * rnd()) * v
    local life = 0.35 + 0.45 * rnd()
    bits[#bits + 1] = { x = x, y = y, vx = math.cos(a) * k, vy = math.sin(a) * k, t = life, life = life,
      r = r or 1.6, color = color }
  end
end

-- Le schegge partono con la velocità della roccia, più la loro
local function shatter(rock)
  for _ = 1, 3 + rock.size * 3 do
    local a, v = rnd() * 2 * math.pi, 25 + rnd() * (35 + rock.size * 22)
    local life = 0.5 + 0.5 * rnd()
    bits[#bits + 1] = { x = rock.x + math.cos(a) * rock.r * 0.5, y = rock.y + math.sin(a) * rock.r * 0.5,
      vx = rock.vx * 0.5 + math.cos(a) * v, vy = rock.vy * 0.5 + math.sin(a) * v, t = life, life = life,
      r = 1.8 + rnd() * (1 + rock.size), a = rnd() * 6, spin = (rnd() - 0.5) * 14, kind = "shard" }
  end
  burst(rock.x, rock.y, 3 + rock.size * 3, 30 + rock.size * 20, Art.rockTint(), 0.9)
end

local function ring(x, y, r, life) rings[#rings + 1] = { x = x, y = y, r = r, t = life, life = life } end

local function handle(events)
  for _, e in ipairs(events) do
    local kind = e[1]
    if kind == "shot" then
      Sfx.play("d_shot")
    elseif kind == "rock" then
      local rock = e[2]
      shatter(rock)
      ring(rock.x, rock.y, rock.r * 1.5, 0.22)
      shake = math.max(shake, 0.04 * rock.size)
      Sfx.play("d_rock", ({ 2, 1.4, 1 })[rock.size])
    elseif kind == "gem" then
      labels[#labels + 1] = { x = e[3], y = e[4], t = 0.9, text = "+" .. e[2] }
      burst(e[3], e[4], 9, 60, Art.gemColor(), 1.4)
      ring(e[3], e[4], 20, 0.3)
      -- una scala pentatonica che sale con la catena
      local step = ({ 0, 2, 4, 7, 9, 12, 14, 16 })[math.min(8, e[2] / S.GEM_POINTS)]
      Sfx.play("d_gem", 2 ^ (step / 12))
    elseif kind == "lost" then
      if e[4] then
        Sfx.play("d_lost")
        labels[#labels + 1] = { x = e[2], y = e[3], t = 0.9, text = "LOST", dim = true }
      end
    elseif kind == "ready" then
      Sfx.play("d_ready")
      say("PULSE READY", 1.2)
    elseif kind == "pulse" then
      Sfx.play("d_pulse")
      Platform.buzz(0.04)
      shake = math.max(shake, 0.2)
    elseif kind == "raider_on" then
      Sfx.play("d_raider")
      say("RAIDER!", 1.2)
    elseif kind == "bolt" then
      Sfx.play("d_bolt")
    elseif kind == "stolen" then
      Sfx.play("d_steal")
      labels[#labels + 1] = { x = e[2], y = e[3], t = 0.9, text = "STOLEN", dim = true }
    elseif kind == "raider" then
      Sfx.play("d_down")
      burst(e[2], e[3], 18, 110, Ui.C.ink, 2)
      burst(e[2], e[3], 10, 70, Ui.C.accent, 1.6)
      ring(e[2], e[3], 34, 0.35)
      labels[#labels + 1] = { x = e[2], y = e[3], t = 1, text = "+" .. S.RAIDER_POINTS }
      shake = math.max(shake, 0.2)
    elseif kind == "dead" then
      Sfx.play("d_dead")
      Platform.buzz(0.08)
      burst(e[2], e[3], 16, 120, Ui.C.ink, 2.2)
      burst(e[2], e[3], 12, 80, Ui.C.accent, 2)
      ring(e[2], e[3], 44, 0.45)
      shake = 0.45
      if g.lives > 0 then say(g.lives .. (g.lives == 1 and " SHIP LEFT" or " SHIPS LEFT"), S.DEAD_TIME) end
    elseif kind == "extra" then
      Sfx.play("d_extra")
      say("EXTRA SHIP", 1.4)
    elseif kind == "clear" then
      Sfx.play("d_clear")
      say(string.format("WAVE %02d CLEAR", g.wave), S.CLEAR_TIME - 0.2)
    elseif kind == "wave" then
      skyT = 0
      say(string.format("WAVE %02d", g.wave), 1.4)
    elseif kind == "over" then
      phaseTime = 0
      Sfx.play("lose")
      print(string.format("Drift finito: %d punti, ondata %d", g.score, g.wave))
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
  if paused then
    Pause.open()
  else
    -- il dito che ha toccato RESUME non deve muovere la navetta
    stick, blocked = nil, {}
    for _, t in ipairs(Screen.touches()) do blocked[t.id] = true end
  end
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

-- Il telefono è stato girato: gira il mondo, e una pausa per orientarsi
local function checkRotation()
  local tall = Screen.portrait and true or false
  if tall == (FH > FW) then return end
  Logic.turnWorld(g, tall)
  useField(tall)
  bits, rings, labels = {}, {}, {}
  if mode ~= "demo" and not paused and g.phase ~= "over" then togglePause() end
end

-- La demo ripensa ogni DEMO_THINK secondi, con un filo di errore
local function demoInput(dt, random)
  thinkT = thinkT - dt
  if thinkT <= 0 then
    thinkT = S.DEMO_THINK
    thought = Logic.demoInput(g)
    if thought.heading then thought.heading = thought.heading + (random() - 0.5) * 0.1 end
  end
  return thought
end

-- Solo per gli screenshot: partite preparate (la demo gioca un po')
local function preparePreview(kind)
  saving = false
  local gen = love.math.newRandomGenerator(5)
  local function random() return gen:random() end
  g = Logic.newGame(speed, random)
  if kind == "raider" or kind == "pulse" then g.wave = 3; g.rocks = {}; Logic.buildWave(g, random) end
  for frame = 1, 60 * 900 do
    local input = demoInput(1 / 60, random)
    -- (l'onda e il ladro si fotografano con un po' di rocce attorno, al centro)
    local busy = #g.rocks >= 6 and math.abs(g.ship.x - FW / 2) < FW / 2 - 100 and math.abs(g.ship.y - FH / 2) < FH / 2 - 90
    if kind == "pulse" then input.pulse = busy and g.charge >= S.PULSE_COST end
    if kind == "gameover" and frame > 60 * 60 then input = {} end
    Logic.update(g, 1 / 60, input, random)
    camX, camY = camX + g.ship.vx / 60, camY + g.ship.vy / 60
    if kind == "gameover" then
      if g.phase == "over" then break end
    elseif kind == "raider" then
      if busy and g.ship.safe <= 0 and g.raider and g.raider.loot > 0 and #g.bolts > 0 and g.phase == "play" then break end
    elseif kind == "pulse" then
      if g.pulse and g.pulse.t > 0.18 then break end
    elseif frame > 60 * 9 and #g.gems > 0 and g.ship.thrust then
      break
    end
  end
  flame, skyT = 1, 9
  toast = nil
  if kind == "gameover" then phaseTime = 5 end
  if kind == "pause" then Pause.open() end
  paused = true            -- ferma tutto: l'immagine è sempre la stessa
  M.frozen = kind ~= "pause"
end

-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  speed = mode == "demo" and (params.speed or S.DEFAULT_SPEED) or params.speed or S.DEFAULT_SPEED
  saving = true
  M.frozen = false
  mouseMode = false
  print("Entered state: drift play (" .. mode .. ", " .. speedInfo().name .. ")")
  lastMouse.x, lastMouse.y = Screen.mouse()
  newGame()
  if params.preview then preparePreview(params.preview) end
end

-- ---------------------------------------------------------
-- L'input di una persona per questo passo
-- ---------------------------------------------------------
-- Il primo dito è la leva; se ne arriva un altro, parte l'onda
-- Il pulsante PULSE (la carica, a destra): è sotto questo punto?
-- In orizzontale sta in basso, dove arriva il pollice destro
local BUTTON = { x = W - SIDE_W + 4, y = 92, w = SIDE_W - 12, h = 100 }
local function placeButton()
  if Screen.portrait then BUTTON.y, BUTTON.h = 92, 100 else BUTTON.y, BUTTON.h = 196, 140 end
end
local function onButton(x, y)
  placeButton()
  local part = layout().right
  local k = part.k or 1
  x, y = (x - L.FIELD_X - part.x) / k, (y - L.FIELD_Y - part.y) / k
  return x >= BUTTON.x - 8 and x <= BUTTON.x + BUTTON.w + 8 and y >= BUTTON.y - 8 and y <= BUTTON.y + BUTTON.h + 8
end

local function touchInput(input)
  local seen, found = {}, false
  for _, t in ipairs(Screen.touches()) do
    seen[t.id] = true
    if stick and stick.id == t.id then
      stick.x, stick.y = t.x, t.y
      found = true
    end
  end
  for id in pairs(blocked) do if not seen[id] then blocked[id] = nil end end
  if stick and not found then stick = nil end
  for _, t in ipairs(Screen.touches()) do
    if not blocked[t.id] and not (stick and stick.id == t.id) then
      if t.y > L.FIELD_Y - 12 and onButton(t.x, t.y) then
        blocked[t.id] = true
        wantPulse = true
      elseif not stick and t.y > L.FIELD_Y - 12 then
        stickUsed = true
        stick = { id = t.id, x0 = t.x, y0 = t.y, x = t.x, y = t.y }
      else
        blocked[t.id] = true      -- un tocco = una sola onda
        if stick and t.y > L.FIELD_Y - 12 then wantPulse = true end   -- (non sulla pillola PAUSE)
      end
    end
  end
  if stick then
    local dx, dy = stick.x - stick.x0, stick.y - stick.y0
    local d = math.sqrt(dx * dx + dy * dy)
    if d > S.STICK_DEAD then input.heading = math.atan2(dy, dx) end
    input.thrust = d > S.STICK_PUSH
    input.fire = true
    -- la leva segue il dito se va troppo lontano: tornare indietro è subito
    local far = S.STICK_PUSH * 1.5
    if d > far then
      stick.x0, stick.y0 = stick.x - dx / d * far, stick.y - dy / d * far
    end
  end
end

local function humanInput()
  local input = {}
  local down = love.keyboard.isDown
  local turn = 0
  if down("left", "a") then turn = turn - 1 end
  if down("right", "d") then turn = turn + 1 end
  input.turn = turn
  input.thrust = down("up", "w")
  input.fire = down("space", "return", "kpenter")
  if turn ~= 0 or input.thrust then mouseMode = false end

  if Platform.touch then
    touchInput(input)
  else
    local mx, my = Screen.mouse()
    if mx ~= lastMouse.x or my ~= lastMouse.y then mouseMode = true end
    lastMouse.x, lastMouse.y = mx, my
    if mouseMode then
      local bx, by = Arrange.toBoard(layout(), mx - L.FIELD_X, my - L.FIELD_Y)
      local dx, dy = bx - FX - g.ship.x, by - FY - g.ship.y
      if dx * dx + dy * dy > 64 then input.heading = math.atan2(dy, dx) end
      if love.mouse.isDown(1) and my > L.FIELD_Y - 12 then input.fire = true end
      if love.mouse.isDown(2) then input.thrust = true end
    end
  end
  input.pulse, wantPulse = wantPulse, false
  return input
end

function M.update(dt)
  checkRotation()
  if paused then return end
  phaseTime = phaseTime + dt
  shake = math.max(0, shake - dt)
  for k = #bits, 1, -1 do
    local b = bits[k]
    b.t = b.t - dt
    b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
    if b.spin then b.a = b.a + b.spin * dt end
    if b.t <= 0 then table.remove(bits, k) end
  end
  for k = #rings, 1, -1 do
    rings[k].t = rings[k].t - dt
    if rings[k].t <= 0 then table.remove(rings, k) end
  end
  for k = #labels, 1, -1 do
    labels[k].t = labels[k].t - dt
    if labels[k].t <= 0 then table.remove(labels, k) end
  end
  if toast then
    toast.t = toast.t - dt
    if toast.t <= 0 then toast = nil end
  end

  if g.phase == "over" and mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame() return end
  -- (a partita finita le rocce continuano a scorrere sotto la scritta)
  local input = {}
  if g.phase ~= "over" then
    input = mode == "demo" and demoInput(dt, rnd) or humanInput()
  end
  handle(Logic.update(g, dt, input, rnd))

  skyT = skyT + dt
  if g.phase == "play" then camX, camY = camX + g.ship.vx * dt, camY + g.ship.vy * dt end

  -- il motore: la fiamma cresce, lascia una scia e il suono si ripete, basso
  local on = g.phase == "play" and g.ship.thrust
  if on then
    local s = g.ship
    local c, n = math.cos(s.a), math.sin(s.a)
    local side = rnd() < 0.5 and -5 or 5
    local life = 0.3 + 0.35 * rnd()
    bits[#bits + 1] = { x = s.x - c * 13 - n * side, y = s.y - n * 13 + c * side,
      vx = s.vx * 0.3 - c * (40 + 30 * rnd()) + (rnd() - 0.5) * 14, vy = s.vy * 0.3 - n * (40 + 30 * rnd()) + (rnd() - 0.5) * 14,
      t = life, life = life, r = 1.6, color = Ui.C.accent, kind = "smoke" }
  end
  flame = flame + ((on and 1 or 0) - flame) * (1 - math.exp(-dt * 20))
  engineT = on and engineT - dt or 0
  if on and engineT <= 0 then
    engineT = 0.09
    Sfx.play("d_engine")
  end
end

-- =========================================================
-- Disegno
-- =========================================================

-- Chi è a cavallo del bordo si vede da tutti e due i lati
local function wrapped(x, y, r, fn)
  for ox = -1, 1 do
    for oy = -1, 1 do
      local px, py = x + ox * FW, y + oy * FH
      if px > -r and px < FW + r and py > -r and py < FH + r then fn(px, py) end
    end
  end
end

local function drawField()
  local ox = shake > 0 and math.sin(shake * 90) * math.min(2.5, shake * 10) or 0
  love.graphics.push()
  love.graphics.translate(FX + ox, FY)

  love.graphics.setColor(Art.space())
  love.graphics.rectangle("fill", 0, 0, FW, FH)

  -- ritaglio: quello che esce dal bordo non si vede
  local wx, wy = love.graphics.transformPoint(0, 0)
  local wx2, wy2 = love.graphics.transformPoint(FW, FH)
  local sx, sy, sw, sh = love.graphics.getScissor()
  love.graphics.intersectScissor(wx, wy, math.max(0, wx2 - wx), math.max(0, wy2 - wy))

  Space.draw(g.wave, camX, camY, math.min(1, skyT / 1.5))

  -- l'onda, sotto a tutto
  if g.pulse then
    local k = math.min(1, g.pulse.t / S.PULSE_TIME)
    wrapped(g.pulse.x, g.pulse.y, S.PULSE_R, function(x, y)
      love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.22 * (1 - k * 0.6)))
      love.graphics.circle("fill", x, y, S.PULSE_R * k, 64)
      love.graphics.setColor(Ui.alpha(Ui.C.accent, 1 - k * 0.5))
      love.graphics.setLineWidth(3)
      love.graphics.circle("line", x, y, S.PULSE_R * k, 64)
      love.graphics.setLineWidth(1)
      love.graphics.circle("line", x, y, S.PULSE_R * k * 0.86, 64)
      love.graphics.circle("line", x, y, S.PULSE_R * k * 0.62, 64)
      -- tacche tutt'attorno, come su una manopola
      for i = 1, 36 do
        local a = 2 * math.pi * i / 36
        local c, n = math.cos(a) * S.PULSE_R * k, math.sin(a) * S.PULSE_R * k
        local inner = i % 3 == 0 and 0.88 or 0.93
        love.graphics.line(x + c * inner, y + n * inner, x + c * 0.97, y + n * 0.97)
      end
    end)
  end

  for _, b in ipairs(bits) do
    local k = b.t / b.life
    local x, y = b.x % FW, b.y % FH
    if b.kind == "shard" then
      Art.shard(x, y, b.r, b.a, math.min(1, 2.5 * k))
    elseif b.kind == "smoke" then
      love.graphics.setColor(Ui.alpha(b.color, 0.55 * k))
      love.graphics.circle("fill", x, y, b.r * (0.5 + 1.1 * (1 - k)), 10)
    else
      love.graphics.setColor(Ui.alpha(b.color, math.min(1, 2 * k)))
      love.graphics.circle("fill", x, y, b.r, 8)
    end
  end
  for _, q in ipairs(rings) do
    local k = q.t / q.life
    love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.7 * k))
    love.graphics.setLineWidth(0.5 + 2 * k)
    love.graphics.circle("line", q.x, q.y, q.r * (1 - k * k), 32)
  end

  for _, rock in ipairs(g.rocks) do
    wrapped(rock.x, rock.y, rock.r * 1.2, function(x, y) Art.rock(rock, x, y) end)
  end

  -- cristalli: un anello che si chiude dice quanto manca
  for _, gem in ipairs(g.gems) do
    local off = gem.t < S.GEM_BLINK and math.floor(gem.t * 8) % 2 == 1
    wrapped(gem.x, gem.y, 14, function(x, y)
      love.graphics.setColor(Ui.alpha(Ui.C.ink, 0.45))
      love.graphics.setLineWidth(1)
      love.graphics.arc("line", "open", x, y, 11, -math.pi / 2, -math.pi / 2 + 2 * math.pi * gem.t / S.GEM_LIFE, 32)
      Art.glow(x, y, 17 + 2 * math.sin(gem.t * 5), Art.gemColor(), off and 0.15 or 0.42)
      Art.crystal(x, y, S.GEM_R + 1.5, math.sin(gem.t * 3) * 0.3, off and 0.3 or 1)
      -- ogni tanto un riflesso
      local s = (gem.t * 0.9) % 1
      if s > 0.75 and not off then
        Art.sparkle(x - 2.5, y - 4, 5 * math.sin((s - 0.75) * 4 * math.pi), Ui.C.cardFace, 0.95)
      end
    end)
  end

  if g.raider then Art.raider(g.raider, g.raider.x, g.raider.y, g.ship.x, g.ship.y) end
  for _, b in ipairs(g.bolts) do
    Art.glow(b.x, b.y, 9, Ui.C.accent, 0.5)
    love.graphics.setColor(Ui.C.ink)
    love.graphics.circle("fill", b.x, b.y, 3, 14)
    love.graphics.setColor(Ui.C.accent)
    love.graphics.circle("fill", b.x, b.y, 1.5, 10)
  end

  -- i tuoi colpi: trattini nella direzione in cui vanno
  -- (con una coda che sfuma)
  for _, b in ipairs(g.shots) do
    local v = math.sqrt(b.vx * b.vx + b.vy * b.vy)
    local dx, dy = b.vx / v, b.vy / v
    wrapped(b.x, b.y, 18, function(x, y)
      Art.glow(x, y, 8, Ui.C.accent, 0.45)
      love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.3))
      love.graphics.polygon("fill", x - dy * 1.3, y + dx * 1.3, x + dy * 1.3, y - dx * 1.3, x - dx * 16, y - dy * 16)
      love.graphics.setColor(Ui.C.accent)
      love.graphics.setLineWidth(2.6)
      love.graphics.line(x - dx * 3.5, y - dy * 3.5, x + dx * 3.5, y + dy * 3.5)
    end)
  end

  if g.phase == "play" then
    local s = g.ship
    -- appena rientrata: lampeggia dentro una bolla
    local blink = s.safe > 0 and math.floor(s.safe * 8) % 2 == 1
    local fl = flame > 0.05 and flame * (0.8 + 0.2 * math.sin(Ui.time * 60)) or 0
    wrapped(s.x, s.y, 24, function(x, y)
      Art.ship(x, y, s.a, fl, 1, blink and 0.4 or 1)
      if s.safe > 0 then
        love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.7 * math.min(1, s.safe)))
        love.graphics.setLineWidth(1.2)
        love.graphics.circle("line", x, y, 17, 32)
        Art.glow(x, y, 17, Ui.C.accent, 0.18)
      end
    end)
  end

  for _, l in ipairs(labels) do
    local a = math.min(1, l.t / 0.3)
    Ui.text(l.text, math.max(0, math.min(FW - 80, l.x - 40)), math.max(2, l.y - 28 + 16 * l.t),
      Ui.alpha(l.dim and Ui.C.mid or Ui.C.ink, a), Fonts.tiny, "center", 80)
  end

  -- Scritte al centro
  if g.phase == "over" then
    love.graphics.push()
    love.graphics.translate(0, FH / 2 - S.FIELD_H / 2)
    local a = math.min(1, phaseTime / 0.4)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.94 * a))
    love.graphics.rectangle("fill", 0, 106, FW, 136)
    Dot.drawCentered("GAME OVER", FW / 2, 118, 4, Ui.alpha(Ui.C.ink, a))
    Ui.text(string.format("SCORE %06d  ·  WAVE %02d", g.score, g.wave),
      0, 160, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", FW)
    if mode ~= "demo" then
      local st = Scores.stats[speedInfo().id]
      Ui.text(isRecord and "NEW RECORD" or string.format("BEST %06d", st.best),
        0, 184, Ui.alpha(isRecord and Ui.C.accent or Ui.C.mid, a), Fonts.tiny, "center", FW)
      Ui.text(Platform.touch and "TAP  NEW GAME  ·  BACK  MENU" or "ENTER / CLICK  NEW GAME  ·  ESC  MENU",
        0, 212, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", FW)
    end
    love.graphics.pop()
  elseif toast then
    Ui.text(toast.text, 0, 54, Ui.alpha(Ui.C.accent, math.min(1, toast.t / 0.25)), Fonts.small, "center", FW)
  end

  if sx then love.graphics.setScissor(sx, sy, sw, sh) else love.graphics.setScissor() end
  love.graphics.setColor(Ui.C.mid)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", -0.5, -0.5, FW + 1, FH + 1)
  -- tacche sul bordo, come su uno strumento di misura
  love.graphics.setColor(Ui.C.line)
  for i = 1, math.floor(FW / 20) - 1 do
    local len = i % 5 == 0 and 5 or 2.5
    local tx = FW / 2 + (i - math.floor(FW / 40)) * 20
    love.graphics.line(tx, 0, tx, len)
    love.graphics.line(tx, FH, tx, FH - len)
  end
  love.graphics.pop()
end

local function title(text, cx, y) Ui.text(text, cx - 76, y, Ui.C.mid, Fonts.tiny, "center", 152) end

local function drawShips(cx, y)
  for k = 1, S.MAX_LIVES do
    Art.ship(cx + (k - (S.MAX_LIVES + 1) / 2) * 24, y, -math.pi / 2, 0, 0.9, k <= g.lives and 1 or 0.15)
  end
end

local function touchButton() return Platform.touch and mode ~= "demo" end

-- Colonna sinistra: punti, record, catena (e le navette, se a destra
-- c'è il pulsante PULSE)
local function drawLeft()
  local cx = SIDE_W / 2
  title("SCORE", cx, 18)
  Dot.drawCentered(string.format("%06d", g.score), cx, 38, 3, Ui.C.ink, Ui.C.ghost)
  local best = mode == "demo" and 0 or Scores.stats[speedInfo().id].best
  title(mode == "demo" and "DEMO" or string.format("BEST %06d", math.max(best, g.score)), cx, 68)

  title("NEXT CRYSTAL", cx, 98)
  Dot.drawCentered(tostring(S.GEM_POINTS * g.chain), cx, 116, 3, g.chain > 1 and Ui.C.accent or Ui.C.ink)
  -- la catena: otto tacche
  for k = 1, S.MAX_CHAIN do
    love.graphics.setColor(k <= g.chain and Ui.C.accent or Ui.C.line)
    love.graphics.rectangle("fill", cx - 47 + (k - 1) * 12, 146, 9, 5, 1.5)
  end

  if touchButton() then drawShips(cx, 176) end
  if not Screen.portrait then
    local help = mode == "demo" and "THE COMPUTER\nIS PLAYING"
      or (Platform.touch and ""
      or "←/→ TURN\n↑ ENGINE\nSPACE FIRE\n↓ PULSE")
    Ui.text(help, 0, 226, Ui.C.mid, Fonts.tiny, "center", SIDE_W)
  end
end

-- Colonna destra: ondata, navette, l'onda che si carica
local function drawRight()
  local cx = W - SIDE_W / 2
  title("WAVE", cx, 18)
  Dot.drawCentered(string.format("%02d", g.wave), cx, 38, 3, Ui.C.ink, Ui.C.ghost)
  title(string.format("%02d %s LEFT", #g.rocks, #g.rocks == 1 and "ROCK" or "ROCKS"), cx, 68)

  local full = g.charge >= S.PULSE_COST
  local down = 0
  if touchButton() then
    -- la carica diventa un pulsante, che si accende quando è piena
    placeButton()
    local b = BUTTON
    down = b.y + b.h / 2 - 128
    if full then
      Art.glow(cx, b.y + b.h / 2, 90, Ui.C.accent, 0.35 + 0.15 * math.sin(Ui.time * 6))
      love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.16))
    else
      love.graphics.setColor(Ui.C.white)
    end
    love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 12)
    love.graphics.setColor(full and Ui.C.accent or Ui.C.line)
    love.graphics.setLineWidth(full and 2.5 or 1.2)
    love.graphics.rectangle("line", b.x, b.y, b.w, b.h, 12)
    Ui.text(full and "TAP!" or string.format("%d MORE", S.PULSE_COST - g.charge), cx - 76, b.y + b.h / 2 + 22,
      full and Ui.C.accent or Ui.C.mid, Fonts.tiny, "center", 152)
  end
  Ui.text(full and "PULSE READY" or "PULSE", cx - 76, touchButton() and 90 + down or 98, full and Ui.C.accent or Ui.C.mid, Fonts.tiny, "center", 152)
  for k = 1, S.PULSE_COST do
    local x = cx + (k - (S.PULSE_COST + 1) / 2) * 24
    if k <= g.charge then
      Art.crystal(x, 128 + down, 9 + (full and math.sin(Ui.time * 6) or 0), 0)
    else
      love.graphics.setColor(Ui.C.line)
      love.graphics.setLineWidth(1.2)
      love.graphics.polygon("line", x, 119 + down, x + 6, 124.5 + down, x, 137 + down, x - 6, 124.5 + down)
    end
  end

  if not touchButton() then
    title("SHIPS", cx, 150)
    drawShips(cx, 180)
  end
end

-- La leva sotto il dito: dove si è appoggiato, dove tira
-- (finché non la si usa, un disegno mostra dove e come trascinare)
local function drawStick()
  if not stick then
    if not touchButton() or stickUsed or g.phase == "over" or M.frozen then return end
    local fx, fy, fw, fh = Screen.field()
    -- dove cade il pollice: a sinistra in orizzontale, in basso in verticale
    local x = Screen.portrait and fx + fw / 2 or fx + 78
    local y = Screen.portrait and fy + fh - 290 or fy + fh - 96
    local k = 0.5 - 0.5 * math.cos(Ui.time * 2.2)
    love.graphics.setLineWidth(2)
    love.graphics.setColor(Ui.alpha(Ui.C.mid, 0.8))
    love.graphics.circle("line", x, y, S.STICK_PUSH, 48)
    love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.8))
    love.graphics.circle("fill", x + 38 * k, y - 30 * k, 12, 24)
    Ui.text("DRAG TO FLY", x - 75, y + S.STICK_PUSH + 8, Ui.C.ink, Fonts.tiny, "center", 150)
    return
  end
  local dx, dy = stick.x - stick.x0, stick.y - stick.y0
  local push = dx * dx + dy * dy > S.STICK_PUSH ^ 2
  love.graphics.setLineWidth(2)
  love.graphics.setColor(Ui.alpha(push and Ui.C.accent or Ui.C.mid, 0.55))
  love.graphics.circle("line", stick.x0, stick.y0, S.STICK_PUSH, 48)
  love.graphics.circle("fill", stick.x, stick.y, 12, 24)
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or "PLAY", true }, { speedInfo().name, false },
                  { "PAUSE", paused and not M.frozen } }
  local status = g.phase == "over" and "GAME OVER"
    or string.format("WAVE %02d  ·  %d %s", g.wave, g.lives, g.lives == 1 and "SHIP" or "SHIPS")
  Ui.header("DRIFT", chips, status, g.phase == "play" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board"); drawField(); Arrange.pop()
  love.graphics.pop()
  if not paused then drawStick() end
  if paused and not M.frozen then Pause.draw(string.format("DRIFT · WAVE %02d", g.wave)) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "←/→", "TURN" }, { "↑", "ENGINE" }, { "SPACE", "FIRE" }, { "↓", "PULSE" }, { "P", "PAUSE" } }
  end
  Ui.footer(
    { { math.min(1, (g.wave - 1) / 10), "ink", "WAVE", string.format("%02d", g.wave) },
      { g.charge / S.PULSE_COST, "mid", "PULSE", string.format("%d/%d", g.charge, S.PULSE_COST) },
      { (speed - 1) / (#S.SPEEDS - 1), "white", "ROCKS", speedInfo().name:sub(1, 3) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "DRAG", "TURN" }, { "DRAG FAR", "ENGINE" }, { "TAP PULSE", "PUSH" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera e tocchi
-- ---------------------------------------------------------
local function again()
  Sfx.play("select")
  saving = true
  newGame()
end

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
      again()
    end
    return
  end
  if key == "down" or key == "s" or key == "x" then wantPulse = true end
end

function M.mousepressed(x, y, button)
  if button == 1 and Ui.chipTextAt(x, y) == "MENU" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if button == 1 and Ui.chipAt(x, y) == 3 then togglePause() return end
  if paused then
    if button == 1 then pauseAction(Pause.mousepressed(x, y)) end
    return
  end
  if g.phase == "over" then
    if button == 1 and mode ~= "demo" and phaseTime > S.OVER_TIME then again() end
    return
  end
  if button == 1 then mouseMode = true end
  if button == 3 then wantPulse = true end      -- la rotella premuta: l'onda
end

return M
