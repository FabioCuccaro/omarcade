-- =========================================================
-- Stato: MOVEMENT
-- Scopo: mostra un "player" (cerchio) che si muove con WASD o frecce.
-- Concetto chiave: movimento basato su dt (frame‑independent) e normalizzato.
-- =========================================================

local M = {}

-- Posizione iniziale del player (usata anche dal reset)
local START_X = 150
local START_Y = 150

-- Posizione del player (stato persistente)
local x = START_X
local y = START_Y

-- Timer dello stato (scorre finché sei nello stato Movement)
local movementTimer = 0

-- Dimensioni del player (size = diametro, derivato dal raggio)
local radius = 20
local size = radius * 2

-- Velocità massima in pixel al secondo (modificabile con +/-)
local DEFAULT_SPEED = 300
local MIN_SPEED     = 50
local SPEED_STEP    = 50
local speed = DEFAULT_SPEED

-- Velocità attuale del player
local vx = 0
local vy = 0

-- Parametri fisici
local acceleration = 1500   -- quanto accelera (px/s²)
local friction     = 4      -- quanto rallenta (più alto = si ferma prima)

-- Debug: mostra i vettori velocità (toggle con V)
local showVector = false

-- Fattore di scala per rendere visibili i vettori
local velocityScale = 0.2

-- ---------------------------------------------------------
-- M.enter(previousState)
-- Scopo: hook chiamato quando si entra nello stato movement.
-- Quando viene chiamata: da StateManager.switch().
-- Effetto: log di debug.
-- ---------------------------------------------------------
function M.enter(previousState)
  print("Entered state: movement")
end

-- ---------------------------------------------------------
-- M.update(dt)
-- Scopo: leggere input, costruire direzione, normalizzarla, muovere e clampare.
-- Quando viene chiamata: ogni frame se lo stato è attivo.
-- Parametri:
--   dt = tempo trascorso dall'ultimo frame (secondi)
-- ---------------------------------------------------------

function M.update(dt)
  -- -----------------------------------------------------
  -- 1) Costruzione della direzione (input istantaneo)
  -- -----------------------------------------------------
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

  -- Lunghezza della direzione
  local length = math.sqrt(dx * dx + dy * dy)

  -- -----------------------------------------------------
  -- 2) Accelerazione o attrito
  -- -----------------------------------------------------
  if length > 0 then
    -- Normalizzazione direzione
    dx = dx / length
    dy = dy / length

    -- Accelerazione
    vx = vx + dx * acceleration * dt
    vy = vy + dy * acceleration * dt

    -- Timer: scorre solo se mi muovo davvero
    movementTimer = movementTimer + dt
  else
    -- Attrito SOLO quando non c'è input
    -- Decadimento esponenziale: resta stabile anche con dt grandi
    local damping = math.exp(-friction * dt)
    vx = vx * damping
    vy = vy * damping
  end

  -- -----------------------------------------------------
  -- 3) Velocità massima (clamp vettoriale)
  -- -----------------------------------------------------
  local vlen = math.sqrt(vx * vx + vy * vy)
  if vlen > speed then
    vx = (vx / vlen) * speed
    vy = (vy / vlen) * speed
  end

  -- Elimina micro-movimenti
  if math.abs(vx) < 0.01 then vx = 0 end
  if math.abs(vy) < 0.01 then vy = 0 end

  -- -----------------------------------------------------
  -- 4) Integrazione della posizione (SEMPRE)
  -- -----------------------------------------------------
  x = x + vx * dt
  y = y + vy * dt

  -- -----------------------------------------------------
  -- 5) Clamp ai bordi della finestra (SEMPRE)
  -- -----------------------------------------------------
  local windowWidth  = love.graphics.getWidth()
  local windowHeight = love.graphics.getHeight()

  if x < 0 then x = 0 end
  if y < 0 then y = 0 end
  if x > windowWidth - size then x = windowWidth - size end
  if y > windowHeight - size then y = windowHeight - size end
end


-- ---------------------------------------------------------
-- M.draw()
-- Scopo: disegnare HUD + player.
-- Quando viene chiamata: ogni frame se lo stato è attivo.
-- ---------------------------------------------------------
function M.draw()

    -- Testi informativi
    love.graphics.print("MOVEMENT STATE", 20, 20)
    love.graphics.print("WASD o frecce per muovere", 20, 60)
    love.graphics.print("Premi R per reset", 20, 80)
    love.graphics.print("Premi V per mostrare/nascondere i vettori", 20, 100)
    love.graphics.print("Premi +/- per cambiare la velocità", 20, 120)
    love.graphics.print("Speed: " .. speed, 20, 140)

    -- Timer in basso a destra (robusto: finestra - testo - margine)
    local text = string.format("Timer: %.2f", movementTimer)
    local margin = 10

    local font = love.graphics.getFont()
    local textWidth = font:getWidth(text)
    local textHeight = font:getHeight()

    local windowWidth = love.graphics.getWidth()    
    local windowHeight = love.graphics.getHeight()  

    love.graphics.print(
      text,
      windowWidth - textWidth - margin,
      windowHeight - textHeight - margin
    )

    -- Disegno del player (cerchio)
    love.graphics.circle("fill", x + radius, y + radius, radius)

    if showVector then
      -- ---------------------------------------------------------
      -- Debug: vettore velocità e sue componenti
      -- ---------------------------------------------------------

      -- Centro del player (cerchio)
      local cx = x + radius
      local cy = y + radius

      -- Vettore velocità (rosso)
      love.graphics.setColor(1, 0, 0)
      love.graphics.line(cx, cy, cx + vx * velocityScale, cy + vy * velocityScale)

      -- Componente X (blu)
      love.graphics.setColor(0, 0, 1)
      love.graphics.line(cx, cy, cx + vx * velocityScale, cy)

      -- Componente Y (verde)
      love.graphics.setColor(0, 1, 0)
      love.graphics.line(cx, cy, cx, cy + vy * velocityScale)

      -- Ripristino colore (bianco)
      love.graphics.setColor(1, 1, 1)
    end
end

-- ---------------------------------------------------------
-- M.keypressed(key)
-- Scopo: gestire input specifico dello stato movement.
-- Quando viene chiamata: se lo stato è attivo e main.lua delega.
-- Effetto:
--   r   -> reset di timer, posizione, velocità e debug
--   +/- -> aumenta/diminuisce la velocità massima (minimo MIN_SPEED)
--   v   -> mostra/nasconde i vettori velocità
-- ---------------------------------------------------------
function M.keypressed(key)
  if key == "r" then
    movementTimer = 0
    x = START_X
    y = START_Y
    vx = 0
    vy = 0
    speed = DEFAULT_SPEED
    showVector = false
    print("Timer/position/speed reset")
  end

  if key == "+" or key == "kp+" then
    speed = speed + SPEED_STEP
  end

  if key == "-" or key == "kp-" then
    speed = math.max(MIN_SPEED, speed - SPEED_STEP)
  end

  if key == "v" then
    showVector = not showVector
  end
end

return M
