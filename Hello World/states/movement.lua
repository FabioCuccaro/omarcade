-- =========================================================
-- Stato: MOVEMENT
-- Scopo: mostra un "player" (rettangolo) che si muove con WASD.
-- Concetto chiave: movimento basato su dt (frame‑independent).
-- =========================================================

local M = {}

-- Posizione del player
local x = 100
local y = 100

local timer = 0

-- Dimensioni del player
local size = 40

-- Velocità in pixel al secondo
local speed = 300

-- Dimensione finestra
local windowWidth = love.graphics.getWidth()
local windowHeight = love.graphics.getHeight()

-- ---------------------------------------------------------
-- M.enter(previousState)
-- Scopo: hook chiamato quando si entra nello stato movement.
-- Quando viene chiamata: da StateManager.switch().
-- Effetto: qui facciamo solo logging.
-- ---------------------------------------------------------
function M.enter(previousState)
  print("Entered state: movement")
end

-- ---------------------------------------------------------
-- M.update(dt)
-- Scopo: aggiornare la posizione del player in base all'input.
-- Quando viene chiamata: ogni frame se lo stato è attivo.
-- Parametri:
--   dt = tempo trascorso dall'ultimo frame (secondi)
-- Effetto:
--   - WASD muove il player
--   - dt rende il movimento fluido e indipendente dal framerate
-- ---------------------------------------------------------

function M.update(dt)
  -- -----------------------------------------------------
  -- 1 Costruzione della DIREZIONE (dx, dy) dall'input
  -- -----------------------------------------------------

-- Direzione
  local dx = 0
  local dy = 0

  -- Verticale
  if love.keyboard.isDown("w") or love.keyboard.isDown("up") then
    dy = dy - 1
  end
  if love.keyboard.isDown("s") or love.keyboard.isDown("down") then
    dy = dy + 1
  end

  -- Orizzontale
  if love.keyboard.isDown("a") or love.keyboard.isDown("left") then
    dx = dx - 1
  end
  if love.keyboard.isDown("d") or love.keyboard.isDown("right") then
    dx = dx + 1
  end

  -- -----------------------------------------------------
  -- 2 Normalizzazione della direzione (se serve)
  -- -----------------------------------------------------
  local length = math.sqrt(dx ^ 2 + dy ^ 2)

  if length > 0 then
    -- Rendo la direzione lunga 1
    dx = dx / length
    dy = dy / length

    -- -------------------------------------------------
    -- 3 Applicazione del movimento
    -- posizione += direzione * velocità * tempo
    -- -------------------------------------------------
    x = x + dx * speed * dt
    y = y + dy * speed * dt

  end


  if x < 0 then x = 0 end
  if y < 0 then y = 0 end
  if x > windowWidth - size then x = windowWidth - size end
  if y > windowHeight - size then y = windowHeight - size end

  timer = timer + dt
end




-- ---------------------------------------------------------
-- M.draw()
-- Scopo: disegnare il player e le istruzioni a schermo.
-- Quando viene chiamata: ogni frame se lo stato è attivo.
-- ---------------------------------------------------------
function M.draw()

  love.graphics.print("MOVEMENT STATE", 20, 20)
  love.graphics.print("WASD o frecce per muovere", 20, 40)
  love.graphics.print(string.format("Timer: %.2f", timer), windowWidth-100, windowHeight-50)
  love.graphics.print("Premi R per reset", 20, 80)

  -- Disegno del player (rettangolo)
  love.graphics.rectangle("fill", x, y, size, size)
end

-- ---------------------------------------------------------
-- M.keypressed(key)
-- Scopo: gestire input specifico dello stato movement.
-- Quando viene chiamata: se lo stato è attivo e main.lua delega.
-- Nota: per ora non serve logica qui.
-- ---------------------------------------------------------
function M.keypressed(key)
  if key == "r" then
    timer = 0
    print("Timer reset")
  end
end

return M