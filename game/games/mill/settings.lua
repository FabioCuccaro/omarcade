-- =========================================================
-- games/mill/settings.lua
-- Scopo: i numeri "di design" di Mill (il Mulino) in un solo posto.
-- Le misure del display sono comuni: stanno in core/layout.lua.
-- =========================================================

local S = {}

-- Il tavoliere: 3 quadrati uno dentro l'altro su una griglia 7x7
S.STEP   = 50             -- distanza tra due righe della griglia (pixel): 6 x 50 = 300
S.MARGIN = 14             -- margine attorno ai punti
S.PIECE_R = 15            -- raggio di una pedina
S.PIECES = 9              -- pedine in mano a testa all'inizio
S.DRAW_PLIES = 50         -- mezze mosse di fila senza catture (dopo la posa) -> patta

-- Computer: quante mezze mosse guarda avanti (minimax + alpha-beta)
-- (placeDepth: nella fase di posa, quando le mosse sono tante) e
-- quanto spesso "si distrae" giocando una mossa legale a caso.
S.LEVELS = {
  { id = "easy",   name = "EASY",   depth = 1, placeDepth = 1, blunder = 0.30 },
  { id = "medium", name = "MEDIUM", depth = 3, placeDepth = 3, blunder = 0.05 },
  { id = "hard",   name = "HARD",   depth = 5, placeDepth = 4, blunder = 0.00 },
}
S.DEFAULT_LEVEL = 2
S.DEMO_LEVEL = 2
S.YIELD_EVERY = 1000      -- il computer pensa "a fette": un pezzo di ricerca per frame

-- Tempi (secondi)
S.CPU_DELAY  = 0.55       -- pausa minima prima della mossa del computer
S.DEMO_DELAY = 1.20       -- in demo: lento e leggibile
S.SLIDE_TIME = 0.22       -- una pedina che scivola / vola
S.TAKE_TIME  = 0.30       -- una pedina catturata che sparisce
S.TAKE_PAUSE = 0.45       -- il computer mostra il mulino prima di catturare
S.DEMO_PAUSE = 3.5        -- in demo, pausa a partita finita
S.OVER_TIME  = 0.6        -- dopo la fine, prima che ENTER faccia ripartire

return S
