-- =========================================================
-- Stato: TIMER
-- Scopo: incrementa e mostra un timer basato su dt.
-- Nota: il timer resta in memoria anche se cambi stato, come nello STEP 2.
-- =========================================================

local M = {}

-- Timer interno allo stato (persiste finché l'app resta aperta)
local timer = 0

-- ---------------------------------------------------------
-- Scopo: hook chiamato quando si entra nello stato.
-- Quando viene chiamata: da StateManager.switch().
-- Effetto: qui facciamo solo log (non resettiamo per mantenere lo stesso comportamento).
-- ---------------------------------------------------------
function M.enter(previousState)
  print("Entered state: timer")
end

-- ---------------------------------------------------------
-- Scopo: aggiornare il timer.
-- Quando viene chiamata: ogni frame se lo stato è attivo.
-- Parametri:
--   dt = delta time in secondi
-- Effetto: timer cresce nel tempo reale.
-- ---------------------------------------------------------
function M.update(dt)
  timer = timer + dt
end

-- ---------------------------------------------------------
-- Scopo: disegnare il timer e i comandi.
-- Quando viene chiamata: ogni frame se lo stato è attivo.
-- ---------------------------------------------------------
function M.draw()
  love.graphics.print(string.format("Timer: %.2f", timer), 20, 20)
   love.graphics.print("Premi 1 Hello | 3 Movement", 20, 60)
  love.graphics.print("Premi R per reset", 20, 80)
end

-- ---------------------------------------------------------
-- Scopo: input specifico dello stato timer.
-- Quando viene chiamata: se lo stato è attivo e main.lua delega l'evento.
-- Effetto:
--   - r: reset del timer
-- ---------------------------------------------------------
function M.keypressed(key)
  if key == "r" then
    timer = 0
    print("Timer reset")
  end
end

return M