-- =========================================================
-- games/connect4/settings.lua
-- Scopo: i numeri "di design" di Connect 4 in un solo posto.
-- Le misure del display sono comuni: stanno in core/layout.lua.
-- =========================================================

local S = {}

-- Griglia 7 colonne x 6 righe, 4 in fila per vincere
S.COLS, S.ROWS = 7, 6
S.CONNECT = 4
S.CELL = 46               -- lato di una casella (pixel): 7 x 46 = 322
S.DISC_R = 18             -- raggio di un disco
S.DROP_Y = 30             -- dove "aspetta" il disco sopra la griglia (centro)
S.GRID_Y = 58             -- dove comincia la griglia

-- Computer: quante mezze mosse guarda avanti (minimax + alpha-beta)
-- e quanto spesso "si distrae" giocando una colonna a caso.
S.LEVELS = {
  { id = "easy",   name = "EASY",   depth = 2, blunder = 0.35 },
  { id = "medium", name = "MEDIUM", depth = 4, blunder = 0.06 },
  { id = "hard",   name = "HARD",   depth = 8, blunder = 0.00 },
}
S.DEFAULT_LEVEL = 2
S.DEMO_LEVEL = 2          -- la demo: due MEDIUM (i pari merito si scelgono a caso)
S.YIELD_EVERY = 1200      -- il computer pensa "a fette": un pezzo di ricerca per frame

-- Tempi (secondi) e caduta
S.GRAVITY    = 2600       -- pixel/s² della caduta (della tela)
S.DEMO_GRAVITY = 1300     -- in demo la caduta è più lenta
S.BOUNCE     = 0.22       -- quanto rimbalza il disco quando tocca (0 = niente)
S.CPU_DELAY  = 0.45       -- pausa minima prima della mossa del computer (scena!)
S.DEMO_DELAY = 0.80       -- in demo: lento e leggibile, come le altre demo
S.DEMO_PAUSE = 3.0        -- in demo, pausa a partita finita
S.OVER_TIME  = 0.6        -- dopo la fine, prima che ENTER faccia ripartire

-- Note della caduta: una per riga, su una pentatonica (riga 6 = la più bassa)
S.NOTES = { 0, 2, 4, 7, 9, 12 }   -- semitoni sopra la nota base, dal basso in alto

return S
