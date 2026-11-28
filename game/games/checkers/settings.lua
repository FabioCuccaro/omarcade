-- =========================================================
-- games/checkers/settings.lua
-- Scopo: i numeri "di design" di Checkers in un solo posto.
-- Le misure del display sono comuni: stanno in core/layout.lua.
-- =========================================================

local S = {}

-- Scacchiera 8x8, al centro del display
S.SIZE = 8
S.CELL = 40               -- lato di una casella (pixel): 8 x 40 = 320
S.PIECE_R = 15            -- raggio di una pedina

-- Patta: tante mezze mosse di fila senza catture e senza muovere
-- una pedina semplice (solo dame avanti e indietro). 80 = 40 mosse
-- a testa, come la regola dei tornei.
S.DRAW_PLIES = 80

-- Computer: quante mezze mosse guarda avanti (minimax + alpha-beta)
-- e quanto spesso "si distrae" giocando una mossa legale a caso.
S.LEVELS = {
  { id = "easy",   name = "EASY",   depth = 2, blunder = 0.30 },
  { id = "medium", name = "MEDIUM", depth = 4, blunder = 0.05 },
  { id = "hard",   name = "HARD",   depth = 7, blunder = 0.00 },
}
S.DEFAULT_LEVEL = 2
S.DEMO_LEVEL = 2          -- la demo: due MEDIUM (mai uguali, i pari merito si scelgono a caso)
S.YIELD_EVERY = 1500      -- il computer pensa "a fette": un pezzo di ricerca per frame

-- Tempi (secondi)
S.CPU_DELAY  = 0.45       -- pausa minima prima della mossa del computer (scena!)
S.DEMO_DELAY = 1.10       -- in demo: lento e leggibile, come le altre demo
S.HOP_TIME   = 0.16       -- una pedina che salta da una casella all'altra
S.DEMO_HOP   = 0.32       -- in demo i salti sono più lenti
S.FADE_TIME  = 0.25       -- la pedina mangiata che svanisce
S.DEMO_PAUSE = 3.0        -- in demo, pausa a partita finita
S.OVER_TIME  = 0.6        -- dopo la fine, prima che ENTER faccia ripartire

return S
