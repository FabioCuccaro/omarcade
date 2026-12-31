-- =========================================================
-- games/chess/settings.lua
-- Scopo: i numeri "di design" di Chess in un solo posto.
-- =========================================================

local S = {}

-- Come si guarda la scacchiera in due sullo stesso schermo:
--   fixed   il Bianco sempre in basso (seduti fianco a fianco)
--   turn    si gira da sola: chi muove è sempre in basso (ci si passa il telefono)
--   facing  il Nero sta di fronte: i suoi pezzi e le sue scritte sono capovolti
--           (telefono piatto sul tavolo)
S.VIEWS = {
  { id = "fixed",  name = "FIXED",  toast = "WHITE ALWAYS AT THE BOTTOM" },
  { id = "turn",   name = "TURN",   toast = "THE BOARD TURNS EVERY MOVE" },
  { id = "facing", name = "FACING", toast = "BLACK SITS OPPOSITE" },
}

-- Tempi (secondi)
S.SLIDE       = 0.18      -- un pezzo che scivola
S.TURN_WAIT   = 0.25      -- dopo la mossa, prima che la scacchiera si giri
S.TURN_TIME   = 0.45      -- la scacchiera che si gira
S.CONFIRM     = 3.0       -- RESIGN e DRAW: secondo tocco entro questo tempo
S.OVER_TIME   = 0.8       -- dopo la fine, prima che INVIO faccia ripartire
S.DRAG_START  = 6         -- di quanto si muove il dito prima di trascinare
S.DEMO_DELAY  = 1.3       -- demo: attesa tra una mossa e l'altra
S.DEMO_SLIDE  = 0.35
S.DEMO_PAUSE  = 5.0       -- demo: a partita finita, prima della prossima

return S
