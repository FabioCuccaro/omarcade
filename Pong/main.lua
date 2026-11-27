-- =========================================================
-- main.lua – PONG
-- Avvio dalla cartella della repo:  love Pong
--
-- Novità rispetto a "Hello World":
--   - passo fisso (fixed timestep): la fisica gira sempre a 60 Hz,
--     anche se il PC disegna a 30 o 144 fps
--   - stati menu / play / gameover con passaggio di parametri
--   - suoni generati dal codice (sfx.lua): un mini synth
--   - estetica da "strumento elettronico" (ui.lua, dotfont.lua)
-- =========================================================

local StateManager = require("state_manager")
local Registry     = require("registry")
local Settings     = require("settings")
local Fonts        = require("fonts")
local Sfx          = require("sfx")
local Ui           = require("ui")

-- Registriamo gli stati: così si possono richiamare a vicenda
Registry.menu     = require("states.menu")
Registry.play     = require("states.play")
Registry.gameover = require("states.gameover")

-- Accumulatore per il passo fisso
local accumulator = 0

-- ---------------------------------------------------------
-- Scala: tutto il gioco ragiona su una tela "virtuale" di
-- S.WIDTH x S.HEIGHT (960x540). In love.draw() la ingrandiamo
-- in modo che riempia la finestra SENZA deformarla: stessa
-- proporzione 16:9, e lo spazio che avanza resta del colore
-- del corpo (non si vedono bande nere).
-- ---------------------------------------------------------
local view = { scale = 1, ox = 0, oy = 0 }

local function updateView()
  local w, h = love.graphics.getDimensions()
  view.scale = math.min(w / Settings.WIDTH, h / Settings.HEIGHT)
  view.ox = math.floor((w - Settings.WIDTH * view.scale) / 2)
  view.oy = math.floor((h - Settings.HEIGHT * view.scale) / 2)
  -- I font si ricreano alla nuova dimensione, così restano nitidi
  Fonts.load(view.scale)
end

-- ---------------------------------------------------------
-- All'avvio: finestra grande circa l'80% dello schermo, in 16:9.
-- Così su un monitor grande il gioco non è un francobollo.
-- ---------------------------------------------------------
local function fitWindowToDesktop()
  local dw, dh = love.window.getDesktopDimensions()
  local k = math.min(dw * 0.8 / Settings.WIDTH, dh * 0.8 / Settings.HEIGHT)
  if k > 1 then
    local w, h = math.floor(Settings.WIDTH * k), math.floor(Settings.HEIGHT * k)
    local _, _, flags = love.window.getMode()
    love.window.updateMode(w, h, flags)
    love.window.setPosition(math.floor((dw - w) / 2), math.floor((dh - h) / 2), flags.display)
  end
end

-- Solo per i test automatici:
--   love Pong --frames 300 --demo [--shot foto.png]
--   love Pong --frames 60 --screen gameover --shot fine.png
--   love Pong --frames 60 --size 1600x1000 --shot grande.png
local check = { frames = nil, shot = nil, count = 0 }

-- ---------------------------------------------------------
-- love.load(args)
-- Scopo: caricare risorse e scegliere lo stato iniziale.
-- ---------------------------------------------------------
function love.load(args)
  local demo, screen = false, nil
  for i, a in ipairs(args) do
    if a == "--frames" then check.frames = tonumber(args[i + 1]) end
    if a == "--shot" then check.shot = args[i + 1] end
    if a == "--demo" then demo = true end
    if a == "--screen" then screen = args[i + 1] end
    if a == "--size" then
      -- es. --size 1600x900: prova la scala con una finestra diversa
      local w, h = (args[i + 1] or ""):match("(%d+)x(%d+)")
      if w then
        local _, _, flags = love.window.getMode()
        love.window.updateMode(tonumber(w), tonumber(h), flags)
      end
    end
  end

  love.graphics.setLineStyle("smooth")
  -- Nei test automatici la finestra resta 960x540 (screenshot uguali)
  if not check.frames then fitWindowToDesktop() end
  updateView()
  Sfx.load()

  if demo then
    -- Due racchette guidate dal computer: utile per vedere il gioco "da solo"
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif screen == "gameover" then
    StateManager.switch(Registry.gameover, { winner = 1, mode = "cpu", score1 = 5, score2 = 3 })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- love.update(dt)
-- Scopo: far avanzare la simulazione a passi fissi da STEP secondi.
-- Perché: con passi sempre uguali le collisioni sono prevedibili
-- e la palla non "salta" attraverso la racchetta se il PC rallenta.
-- ---------------------------------------------------------
function love.update(dt)
  -- Se il gioco si blocca per un attimo (es. trascini la finestra),
  -- non recuperiamo più di 0.25 s, altrimenti la palla teletrasporta.
  accumulator = accumulator + math.min(dt, 0.25)

  -- Animazioni dell'interfaccia (led, oscilloscopio): basta il dt normale
  Ui.update(dt)
  Sfx.update(dt)

  while accumulator >= Settings.STEP do
    StateManager.update(Settings.STEP)
    accumulator = accumulator - Settings.STEP
  end

  -- Test automatico: dopo N frame stampa OK ed esce
  check.count = check.count + 1
  if check.frames and check.count == check.frames and check.shot then
    -- Screenshot salvato nella cartella dei salvataggi di LÖVE
    love.graphics.captureScreenshot(check.shot)
  elseif check.frames and check.count > check.frames then
    print("RUN OK frames=" .. check.frames)
    love.event.quit(0)
  end
end

-- ---------------------------------------------------------
-- love.draw()
-- ---------------------------------------------------------
function love.draw()
  -- Sfondo: il "corpo" grigio dello strumento
  love.graphics.clear(Ui.C.body)
  love.graphics.push()
  love.graphics.translate(view.ox, view.oy)
  love.graphics.scale(view.scale)
  StateManager.draw()
  love.graphics.pop()
end

-- ---------------------------------------------------------
-- love.keypressed(key)
-- Scopo: delega tutto allo stato corrente.
-- ---------------------------------------------------------
function love.keypressed(key)
  -- F11 oppure Alt+Invio: schermo intero (vale in tutte le schermate)
  if key == "f11" or (key == "return" and love.keyboard.isDown("lalt", "ralt")) then
    love.window.setFullscreen(not love.window.getFullscreen(), "desktop")
    return
  end
  StateManager.keypressed(key)
end

-- ---------------------------------------------------------
-- love.resize(w, h)
-- Scopo: la finestra è cambiata (trascinata, schermo intero...):
-- ricalcoliamo scala e margini.
-- ---------------------------------------------------------
function love.resize(w, h)
  updateView()
end
