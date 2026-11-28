-- =========================================================
-- games/reversi/settings.lua
-- Scopo: i numeri "di design" di Reversi in un solo posto.
-- Le misure del display sono comuni: stanno in core/layout.lua.
-- =========================================================

local S = {}

-- Scacchiera 8x8, al centro del display (come Checkers)
S.SIZE = 8
S.CELL = 40               -- lato di una casella (pixel): 8 x 40 = 320
S.DISC_R = 16             -- raggio di un disco

-- Computer: quante mezze mosse guarda avanti (minimax + alpha-beta),
-- quanto spesso "si distrae" giocando una mossa legale a caso, e da
-- quante caselle vuote in giù gioca il finale PERFETTO (conta i dischi
-- fino all'ultima mossa invece di dare un voto alla posizione).
S.LEVELS = {
  { id = "easy",   name = "EASY",   depth = 1, blunder = 0.30, exact = 0 },
  { id = "medium", name = "MEDIUM", depth = 3, blunder = 0.04, exact = 6 },
  { id = "hard",   name = "HARD",   depth = 5, blunder = 0.00, exact = 10 },
}
S.DEFAULT_LEVEL = 2
S.DEMO_LEVEL = 2          -- la demo: due MEDIUM (i pari merito si scelgono a caso)
S.YIELD_EVERY = 300       -- il computer pensa "a fette": un pezzo di ricerca per frame

-- Tempi (secondi)
S.CPU_DELAY  = 0.50       -- pausa minima prima della mossa del computer (scena!)
S.DEMO_DELAY = 1.20       -- in demo: lento e leggibile, come le altre demo
S.FLIP_TIME  = 0.22       -- un disco che si gira
S.FLIP_STEP  = 0.06       -- ritardo tra un disco e il prossimo (l'onda parte dal disco messo)
S.DEMO_FLIP  = 0.40       -- in demo i dischi si girano più piano
S.DEMO_STEP  = 0.11
S.PASS_TIME  = 1.40       -- quanto resta la scritta PASS prima che il turno passi
S.DEMO_PAUSE = 3.5        -- in demo, pausa a partita finita
S.OVER_TIME  = 0.6        -- dopo la fine, prima che ENTER faccia ripartire

return S
