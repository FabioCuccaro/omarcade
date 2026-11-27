-- =========================================================
-- games/tris/settings.lua
-- Scopo: i numeri "di design" del Tris in un solo posto.
-- Le misure del display sono comuni: stanno in core/layout.lua.
-- =========================================================

local S = {}

-- Griglia 3x3 al centro del display
S.CELL = 96               -- lato di una casella (pixel)
S.MARK_SIZE = 30          -- "raggio" di X e O dentro la casella
S.MARK_WIDTH = 9          -- spessore del tratto

-- Partita: si gioca a round. Vince chi arriva prima a 3 round
-- (cioè "al meglio di 5"); i pareggi non contano ma fanno numero.
S.ROUNDS = 5

-- Computer
S.CPU_DELAY = 0.45        -- secondi di "pensiero" prima di muovere (solo scena!)
-- best = probabilità di scegliere la mossa migliore (minimax).
-- Altrimenti sceglie una casella libera a caso: così è battibile.
S.LEVELS = {
  { name = "FACILE", best = 0.35 },
  { name = "MEDIO",  best = 0.75 },
  { name = "PRO",    best = 1.00 },  -- imbattibile: al massimo pareggi
}
S.DEFAULT_LEVEL = 2

-- Animazioni ("juice" sobrio)
S.MARK_TIME   = 0.16      -- secondi per "disegnare" una X o una O
S.LINE_TIME   = 0.30      -- secondi per tracciare la linea vincente
S.RIPPLE_TIME = 0.30      -- onda quadrata quando si piazza un segno
S.DEMO_PAUSE  = 1.4       -- in demo, pausa tra un round e l'altro

return S
