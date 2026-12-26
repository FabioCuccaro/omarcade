-- =========================================================
-- State Manager minimale
-- Scopo: tenere traccia dello stato corrente e delegare i callback.
-- Pattern: switch (chiama leave/enter), update/draw/keypressed delegati.
-- =========================================================

local M = {}

-- Stato corrente attivo (tabella con funzioni tipo: update, draw, keypressed, enter, leave)
local currentState = nil

-- Una schermata "sopra" (RULES, core/rules.lua, oppure
-- OPTIONS, launcher/graphics.lua): se c'è,
-- viene disegnata dopo lo stato e riceve lei tasti, clic e rotella.
-- Lo stato sotto continua a fare update (in pausa o nel menu è fermo).
M.overlay = nil

-- ---------------------------------------------------------
-- Scopo: cambiare lo stato corrente in modo centralizzato.
-- Quando viene chiamata: quando vuoi passare a un'altra "schermata/test".
-- Effetto:
--   - se lo stato corrente ha leave(), viene chiamato
--   - currentState diventa newState
--   - se newState ha enter(previousState, params), viene chiamato
-- Parametri:
--   newState = tabella del nuovo stato
--   params   = (opzionale) tabella di dati da passare al nuovo stato,
--              es. { mode = "cpu" } oppure { winner = 1 }
-- ---------------------------------------------------------
function M.switch(newState, params)
  local previousState = currentState

  if currentState and currentState.leave then
    currentState.leave()
  end

  currentState = newState
  M.overlay = nil

  -- Prima di entrare: la tela prende la forma giusta per il nuovo
  -- stato (verticale o orizzontale, vedi core/screen.lua)
  if M.onSwitch then M.onSwitch(currentState) end

  if currentState and currentState.enter then
    currentState.enter(previousState, params or {})
  end
end

-- ---------------------------------------------------------
-- Scopo: delegare l'update allo stato corrente.
-- Quando viene chiamata: ogni frame, da love.update(dt).
-- Parametri:
--   dt = delta time in secondi
-- ---------------------------------------------------------
-- ---------------------------------------------------------
-- Apre una schermata sopra lo stato attuale (nil = la chiude) e
-- ricalcola la tela, che può avere una forma diversa.
-- ---------------------------------------------------------
function M.setOverlay(overlay)
  M.overlay = overlay
  if M.onSwitch then M.onSwitch(currentState) end
end

function M.update(dt)
  if currentState and currentState.update then
    currentState.update(dt)
  end
  if M.overlay and M.overlay.update then M.overlay.update(dt) end
end

-- ---------------------------------------------------------
-- Scopo: delegare il draw allo stato corrente.
-- Quando viene chiamata: ogni frame, da love.draw().
-- ---------------------------------------------------------
function M.draw()
  if currentState and currentState.draw then
    currentState.draw()
  end
  if M.overlay then M.overlay.draw() end
end

-- ---------------------------------------------------------
-- Scopo: delegare la pressione tasto allo stato corrente.
-- Quando viene chiamata: da love.keypressed(key), dopo eventuali tasti globali.
-- Parametri:
--   key = string del tasto premuto
-- ---------------------------------------------------------
function M.keypressed(key)
  if M.overlay then
    if M.overlay.keypressed then M.overlay.keypressed(key) end
    return
  end
  if currentState and currentState.keypressed then
    currentState.keypressed(key)
  end
end

-- ---------------------------------------------------------
-- Scopo: delegare il clic del mouse allo stato corrente.
-- x, y sono GIÀ in coordinate della tela 960x540 (vedi main.lua).
-- istouch = true se è un dito sullo schermo (telefono).
-- ---------------------------------------------------------
function M.mousepressed(x, y, button, istouch)
  if M.overlay then
    if M.overlay.mousepressed then M.overlay.mousepressed(x, y, button, istouch) end
    return
  end
  if currentState and currentState.mousepressed then
    currentState.mousepressed(x, y, button, istouch)
  end
end

-- ---------------------------------------------------------
-- Scopo: delegare la rotella del mouse (o lo scorrimento a due
-- dita del touchpad) allo stato corrente. dy > 0 = verso l'alto.
-- ---------------------------------------------------------
function M.wheelmoved(dx, dy)
  if M.overlay then
    if M.overlay.wheelmoved then M.overlay.wheelmoved(dx, dy) end
    return
  end
  if currentState and currentState.wheelmoved then
    currentState.wheelmoved(dx, dy)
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