-- =========================================================
-- main.lua (STEP 4)
--love "C:\Users\fabio.cuccaro\Documents\LUA\Hello World"
-- love "C:\Users\fabio\Documents\source\LUA\Hello World"
-- =========================================================

local StateManager = require("state_manager")
local HelloState = require("states.hello")
local TimerState = require("states.timer")
local MovementState = require("states.movement") -- NUOVO

-- ---------------------------------------------------------
-- love.load()
-- Scopo: inizializzazione del gioco.
-- Effetto: stato iniziale = Movement.
-- ---------------------------------------------------------
function love.load()
  print("Game started (STEP 4)")
  StateManager.switch(MovementState)
end

-- ---------------------------------------------------------
-- love.update(dt)
-- Scopo: loop logico per frame.
-- Effetto: delega allo stato corrente.
-- ---------------------------------------------------------
function love.update(dt)
  StateManager.update(dt)
end

-- ---------------------------------------------------------
-- love.draw()
-- Scopo: rendering per frame.
-- Effetto: delega allo stato corrente.
-- ---------------------------------------------------------
function love.draw()
  StateManager.draw()
end

-- ---------------------------------------------------------
-- love.keypressed(key)
-- Scopo: input globale + delega allo stato corrente.
-- Effetto:
--   1 -> Hello
--   2 -> Timer
--   3 -> Movement
-- ---------------------------------------------------------
function love.keypressed(key)
  if key == "1" then
    StateManager.switch(HelloState)
    return
  end

  if key == "2" then
    StateManager.switch(TimerState)
    return
  end

  if key == "3" then
    StateManager.switch(MovementState)
    return
  end

  -- Delego allo stato corrente
  StateManager.keypressed(key)
end