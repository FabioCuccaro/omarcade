-- =========================================================
-- Stato: HELLO
-- Scopo: mostra "Hello World" e suggerisce i tasti di navigazione.
-- =========================================================

local M = {}

-- ---------------------------------------------------------
-- Scopo: hook chiamato quando si entra nello stato.
-- Quando viene chiamata: da StateManager.switch().
-- Parametri:
--   previousState = tabella stato precedente (può essere nil)
-- ---------------------------------------------------------
function M.enter(previousState)
  print("Entered state: hello")
end

-- ---------------------------------------------------------
-- Scopo: logica dello stato (qui non serve, quindi vuoto).
-- Quando viene chiamata: ogni frame se lo stato è attivo.
-- ---------------------------------------------------------
function M.update(dt)
  -- Nessuna logica per ora
end

-- ---------------------------------------------------------
-- Scopo: disegna la schermata Hello.
-- Quando viene chiamata: ogni frame se lo stato è attivo.
-- ---------------------------------------------------------
function M.draw()
  love.graphics.print("Hello World", 20, 20)
  love.graphics.print("Premi 2 Timer | 3 Movement", 20, 60)
end

-- ---------------------------------------------------------
-- Scopo: gestire input specifico di questo stato.
-- Quando viene chiamata: se lo stato è attivo e main.lua delega l'evento.
-- ---------------------------------------------------------
function M.keypressed(key)
  -- In questo step, i tasti 1/2 li gestiamo come "global" in main.lua,
  -- quindi qui non serve gestire nulla.
end

return M