-- =========================================================
-- games/breakout/settings.lua
-- Scopo: i numeri "di design" di Breakout in un solo posto.
-- Prova a cambiarli per sentire come cambia il gioco!
-- Le misure del display sono comuni: stanno in core/layout.lua.
-- =========================================================

local S = {}

-- Il campo: più alto che largo, al centro del display 880x360
S.FIELD_W, S.FIELD_H = 320, 344

-- Mattoni: 10 colonne, fino a 9 righe, a partire da BRICK_TOP
S.COLS = 10
S.BRICK_W, S.BRICK_H = 30, 12
S.BRICK_GAP = 2
S.BRICK_TOP = 30
S.BRICK_LEFT = 1          -- (320 - 10 * 32 + 2) / 2

-- Racchetta
S.PADDLE_W      = 52
S.PADDLE_WIDE   = 80      -- con il bonus W
S.PADDLE_H      = 8
S.PADDLE_Y      = 318     -- lato alto della racchetta
S.PADDLE_SPEED  = 400     -- pixel al secondo con i tasti

-- Palla
S.BALL_R = 4
S.MAX_ANGLE = math.rad(62)    -- angolo massimo (dalla verticale) sul bordo della racchetta
S.SPEEDUP = 1.025             -- ogni 6 mattoni la palla accelera un poco...
S.SPEEDUP_EVERY = 6
S.MAX_SPEEDUP = 1.45          -- ...fino a questo
S.LOOP_SPEEDUP = 1.10         -- e a ogni giro completo dei livelli

-- Velocità di partenza della palla (pixel al secondo), una per pillola
S.SPEEDS = {
  { id = "slow",   name = "SLOW",   ball = 200 },
  { id = "normal", name = "NORMAL", ball = 245 },
  { id = "fast",   name = "FAST",   ball = 290 },
}
S.DEFAULT_SPEED = 2

-- Partita
S.LIVES = 3
S.MAX_LIVES = 5
S.POINTS = { [1] = 10, [2] = 20, [3] = 30, P = 50 }   -- per tipo di mattone
S.COMBO_CAP = 8           -- il moltiplicatore della combo arriva fino a x8
S.CLEAR_BONUS = 500       -- livello finito (x il numero di vite rimaste)

-- Bonus (capsule che cadono dai mattoni arancioni): pochi e piccoli
--   W = racchetta larga, S = palla lenta, M = tre palle, L = una vita
S.POWER_FALL = 70         -- velocità di caduta (px/s)
S.POWER_TIME = 12         -- durata di W e S (secondi)
S.SLOW_FACTOR = 0.75
S.POWERS = { "W", "W", "S", "S", "M", "M", "L" }   -- L è più rara

-- Tempi (secondi)
S.CLEAR_TIME = 1.8        -- scritta STAGE CLEAR prima del livello dopo
S.LOST_TIME  = 1.0        -- palla persa: pausa prima della nuova palla
S.OVER_TIME  = 0.8        -- dopo la fine, prima che ENTER faccia ripartire
S.DEMO_PAUSE = 3.5        -- in demo, pausa a partita finita
S.DEMO_SPEED = 1          -- la demo: palla SLOW
S.DEMO_PADDLE = 280       -- e una racchetta "umana", non perfetta (px/s)
S.DEMO_SLIP = 0.03        -- ogni quanto la demo "si distrae" e manca la palla
S.AUTO_SERVE = 4.0        -- dopo questo tempo la palla parte da sola

-- Note delle combo: pentatonica, un gradino per ogni mattone di fila
S.COMBO_NOTES = { 0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24 }

return S
