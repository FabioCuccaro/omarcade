-- =========================================================
-- State Manager minimale
-- Scopo: tenere traccia dello stato corrente e delegare i callback.
-- Pattern: switch (chiama leave/enter), update/draw/keypressed delegati.
-- =========================================================

local M = {}

-- Stato corrente attivo (tabella con funzioni tipo: update, draw, keypressed, enter, leave)
local currentState = nil

-- ---------------------------------------------------------
-- Scopo: cambiare lo stato corrente in modo centralizzato.
-- Quando viene chiamata: quando vuoi passare a un'altra "schermata/test".
-- Effetto:
--   - se lo stato corrente ha leave(), viene chiamato
--   - currentState diventa newState
--   - se newState ha enter(previousState), viene chiamato
-- ---------------------------------------------------------
function M.switch(newState)
  local previousState = currentState

  if currentState and currentState.leave then
    currentState.leave()
  end

  currentState = newState

  if currentState and currentState.enter then
    currentState.enter(previousState)
  end
end

-- ---------------------------------------------------------
-- Scopo: delegare l'update allo stato corrente.
-- Quando viene chiamata: ogni frame, da love.update(dt).
-- Parametri:
--   dt = delta time in secondi
-- ---------------------------------------------------------
function M.update(dt)
  if currentState and currentState.update then
    currentState.update(dt)
  end
end

-- ---------------------------------------------------------
-- Scopo: delegare il draw allo stato corrente.
-- Quando viene chiamata: ogni frame, da love.draw().
-- ---------------------------------------------------------
function M.draw()
  if currentState and currentState.draw then
    currentState.draw()
  end
end

-- ---------------------------------------------------------
-- Scopo: delegare la pressione tasto allo stato corrente.
-- Quando viene chiamata: da love.keypressed(key), dopo eventuali tasti globali.
-- Parametri:
--   key = string del tasto premuto
-- ---------------------------------------------------------
function M.keypressed(key)
  if currentState and currentState.keypressed then
    currentState.keypressed(key)
  end
end

-- ---------------------------------------------------------
-- Scopo: restituire lo stato corrente (utile per debug/log).
-- Quando viene chiamata: quando vuoi ispezionare lo stato attivo.
-- Ritorna: tabella stato corrente (o nil)
-- ---------------------------------------------------------
function M.current()
  return currentState
end

return M