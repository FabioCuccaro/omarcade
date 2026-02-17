-- =========================================================
-- Stato: MOVEMENT
-- Scopo: mostra un "player" (rettangolo) che si muove con WASD.
-- Concetto chiave: movimento basato su dt (frame‑independent).
-- =========================================================

local M = {}

-- Posizione del player
local x = 100
local y = 100

-- Dimensioni del player
local size = 40

-- Velocità in pixel al secondo
local speed = 300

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
  if love.keyboard.isDown("w") or love.keyboard.isDown("up") then
    y = y - speed * dt
  end
  if love.keyboard.isDown("s") or love.keyboard.isDown("down") then
    y = y + speed * dt
  end
  if love.keyboard.isDown("a") or love.keyboard.isDown("left") then
    x = x - speed * dt
  end
  if love.keyboard.isDown("d") or love.keyboard.isDown("right") then
    x = x + speed * dt
  end
end

-- ---------------------------------------------------------
-- M.draw()
-- Scopo: disegnare il player e le istruzioni a schermo.
-- Quando viene chiamata: ogni frame se lo stato è attivo.
-- ---------------------------------------------------------
function M.draw()
  love.graphics.print("MOVEMENT STATE", 20, 20)
  love.graphics.print("WASD o frecce per muovere", 20, 40)
  love.graphics.print("Premi 1 Hello | 2 Timer ", 20, 60)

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
  -- Nessuna azione specifica per ora
end

return M