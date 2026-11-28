-- =========================================================
-- games/snake/settings.lua
-- Scopo: i numeri "di design" di Snake in un solo posto.
-- Le misure del display sono comuni: stanno in core/layout.lua.
-- =========================================================

local S = {}

-- Campo: 30 x 20 caselle da 16 px (il passo della griglia a punti)
S.COLS = 30
S.ROWS = 20
S.CELL = 16
S.START_LEN = 4           -- lunghezza iniziale del serpente

-- Velocità: il serpente fa un passo ogni "intervallo" secondi.
-- Ogni FOOD_PER_LEVEL cibi si sale di livello e l'intervallo
-- scende di LEVEL_STEP, fino a MIN_STEP.
S.BASE_STEP      = 0.150
S.LEVEL_STEP     = 0.012
S.MIN_STEP       = 0.055
S.FOOD_PER_LEVEL = 5
S.POINTS         = 10     -- punti di un cibo = POINTS x livello

-- Controlli
S.SWIPE_MIN = 24          -- px di trascinamento (mouse o dito) per girare

-- Animazioni
S.EAT_TIME   = 0.35       -- l'anello che si allarga dove hai mangiato
S.DEATH_TIME = 0.9        -- il serpente si "spegne" dalla testa alla coda

-- Demo
S.DEMO_PAUSE = 2.5        -- pausa a partita finita prima della successiva

return S
