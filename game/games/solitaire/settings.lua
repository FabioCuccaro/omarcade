-- =========================================================
-- games/solitaire/settings.lua
-- Scopo: i numeri "di design" del solitario in un solo posto.
-- Le misure del display sono comuni: stanno in core/layout.lua.
-- =========================================================

local S = {}

-- Disposizione del tavolo:
--   "top"  classica: in alto mazzo, scarti e le 4 fondazioni in fila,
--          sotto le 7 colonne (allineate con le carte di sopra)
--   "side" mazzo e scarti a sinistra, fondazioni 2x2 a destra
-- Sul telefono (L.TABLE) si usa da sola quella con le carte più grandi:
-- lo schermo è largo e basso, quindi quasi sempre "side".
S.LAYOUT = "top"

-- Misure delle carte; crescono con il display fino a MAX_ZOOM
S.CARD_W, S.CARD_H = 60, 86
S.MAX_ZOOM  = 1.7
S.COL_GAP   = 28       -- "top": spazio tra le 7 colonne
S.SIDE_GAP  = 8        -- "side": spazio tra le 7 colonne
S.RAIL_GAP  = 18       -- "side": tra la colonna pesca/scarti e il tavolo (e tra tavolo e fondazioni)
S.FOUND_GAP = 8        -- "side": tra le fondazioni (blocco 2x2)
S.SIDE_H    = 270      -- "side": altezza del display che serve a zoom 1
S.FAN_DOWN  = 8        -- quanto si vede di una carta coperta in colonna
S.FAN_UP    = 20       -- ...e di una scoperta (si stringe se la colonna è lunga)
S.SIDE_FAN  = 23       -- lo stesso in "side", dove le colonne hanno più altezza: più facile da toccare
S.FAN_MIN   = 11       -- mai meno di così: il numero deve restare leggibile
S.WASTE_FAN = 20       -- DRAW 3: le tre carte degli scarti, una sotto l'altra

-- Modalità: quante carte si girano dal mazzo
S.DRAWS = {
  { id = "draw1", n = 1, name = "DRAW 1" },
  { id = "draw3", n = 3, name = "DRAW 3" },
}
S.DEFAULT_DRAW = 1

-- Punti (come il solitario classico)
S.SCORE_WASTE_TAB   = 5     -- dagli scarti a una colonna
S.SCORE_FOUNDATION  = 10    -- qualsiasi carta in fondazione
S.SCORE_FLIP        = 5     -- scopri una carta coperta
S.SCORE_FOUND_BACK  = -15   -- dalla fondazione a una colonna
S.SCORE_RECYCLE     = { -100, nil, -20 }  -- rigiri il mazzo: DRAW 1 / DRAW 3
S.TIME_BONUS        = 700   -- alla vittoria: + max(0, 700 - secondi)

-- Tempi
S.SLIDE_TIME   = 0.14   -- una carta che si sposta
S.AUTO_STEP    = 0.08   -- auto-completamento: una carta ogni...
S.HINT_TIME    = 2.6    -- quanto resta acceso un suggerimento
S.DOUBLE_CLICK = 0.4    -- doppio clic (o doppio tocco): manda la carta nel posto migliore
S.LONG_PRESS   = 0.45   -- dito fermo su una carta: la manda in fondazione (come il tasto destro)
S.DRAG_START   = 5      -- pixel prima che un clic diventi trascinamento
S.OVER_TIME    = 0.6    -- a fine partita, Invio funziona dopo...

-- Demo (launcher / menu): lenta e leggibile
S.DEMO_DRAW  = 1        -- la demo gioca a DRAW 1
S.DEMO_STEP  = 0.6      -- una mossa ogni...
S.DEMO_PAUSE = 4        -- a partita finita (vinta o bloccata), poi nuova smazzata

return S
