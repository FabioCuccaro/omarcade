-- =========================================================
-- games/blackjack/settings.lua – i numeri "di design" del Blackjack
-- =========================================================
local S = {}

S.START_BANK = 1000                  -- fiches all'inizio (e dopo un BROKE)
S.BETS = { 10, 25, 50, 100, 250 }    -- le puntate possibili
S.DEFAULT_BET = 2

S.DEAL_STEP  = 0.32    -- una carta ogni...
S.SLIDE_TIME = 0.22    -- quanto scivola una carta dal sabot alla mano
S.DEMO_STEP  = 0.8     -- la demo pensa per...
S.DEMO_PAUSE = 2.2     -- risultato visibile per...

return S
