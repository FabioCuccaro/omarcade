-- =========================================================
-- games/chesspuzzles/settings.lua
-- Scopo: i numeri "di design" di Chess Puzzles in un solo posto.
-- =========================================================

local S = {}

-- I tre gruppi del menu: matto in 1, 2, 3
S.GROUPS = {
  { n = 1, name = "MATE IN 1" },
  { n = 2, name = "MATE IN 2" },
  { n = 3, name = "MATE IN 3" },
}

-- Scacchiera 8x8 al centro del display (come Checkers)
S.CELL = 40               -- 8 x 40 = 320 pixel

-- Tempi (secondi)
S.SLIDE = 0.18            -- un pezzo che scivola da una casella all'altra
S.DEMO_SLIDE = 0.35       -- in demo più lento
S.REPLY_DELAY = 0.55      -- l'avversario "pensa" un attimo prima di rispondere
S.SHOW_STEP = 1.0         -- SOLUTION: una mossa ogni tanto
S.DEMO_THINK = 1.3        -- in demo: pausa prima di ogni mossa
S.DEMO_PAUSE = 2.8        -- in demo: pausa a problema risolto
S.WRONG_TIME = 0.45       -- il pezzo che "trema" e torna indietro
S.OVER_TIME = 0.5         -- dopo il matto, prima che ENTER passi al prossimo

return S
