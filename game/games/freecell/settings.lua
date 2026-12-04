-- =========================================================
-- games/freecell/settings.lua – i numeri "di design" di FreeCell
-- =========================================================

local S = {}

S.CARD_W, S.CARD_H = 60, 86
S.COL_GAP  = 22       -- spazio tra le 8 colonne
S.MAX_ZOOM = 1.7      -- con la finestra grande le carte crescono
S.FAN      = 20       -- quanto si vede di ogni carta in colonna
S.FAN_MIN  = 11       -- mai meno: il numero deve restare leggibile

S.DEALS = 32000       -- le smazzate numerate (come il FreeCell classico)

-- Tempi
S.SLIDE_TIME   = 0.14
S.AUTO_STEP    = 0.09   -- le carte "sicure" salgono da sole, una ogni...
S.HINT_TIME    = 2.6
S.DOUBLE_CLICK = 0.4
S.LONG_PRESS   = 0.45
S.DRAG_START   = 5
S.OVER_TIME    = 0.6

-- Demo
S.DEMO_STEP  = 0.55
S.DEMO_PAUSE = 4

return S
