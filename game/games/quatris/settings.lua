-- =========================================================
-- games/quatris/settings.lua
-- Scopo: i numeri "di design" di Quatris in un solo posto.
-- Le misure del display sono comuni: stanno in core/layout.lua.
-- =========================================================

local S = {}

-- Pozzo: 10 colonne x 20 righe visibili, più 2 righe nascoste
-- sopra (servono ai pezzi che ruotano o "calciano" verso l'alto)
S.COLS   = 10
S.ROWS   = 20
S.HIDDEN = 2
S.CELL   = 16              -- px di una casella (il passo della griglia a punti)

-- Tempi (secondi)
S.LOCK_DELAY  = 0.5        -- quanto resta "vivo" un pezzo appoggiato
S.MAX_RESETS  = 15         -- mosse che rinviano il blocco, poi si blocca comunque
S.SOFT_STEP   = 0.05       -- caduta veloce: al massimo un passo ogni 0,05 s
S.LINES_PER_LEVEL = 10
S.MAX_START_LEVEL = 10     -- livello di partenza scelto nel menu: 1..10

-- Tastiera: "DAS" (ritardo prima della ripetizione) e "ARR" (passo della ripetizione)
S.DAS = 0.16
S.ARR = 0.045

-- Touch / mouse sul pozzo
S.TAP_MAX   = 10           -- px: sotto questo spostamento è un tocco (ruota)
S.TAP_TIME  = 0.30         -- s: un tocco è breve
S.FLICK_MIN = 3            -- caselle verso il basso in poco tempo = caduta secca
S.FLICK_TIME = 0.25

-- Animazioni
S.CLEAR_TIME = 0.32        -- le righe piene si spengono dal centro ai lati
S.READY_TIME = 1.1         -- "READY" prima della partita
S.OVER_TIME  = 1.0         -- il pozzo si "spegne" dal basso verso l'alto
S.DEMO_STEP  = 0.14        -- la demo fa una mossa (sposta/ruota) ogni DEMO_STEP secondi
S.DEMO_REST  = 0.45        -- pausa della demo dopo aver piazzato un pezzo
S.DEMO_PAUSE = 2.5         -- pausa a partita finita prima della successiva

S.NEXT_COUNT = 3           -- quanti pezzi si vedono in NEXT

return S
