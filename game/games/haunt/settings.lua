-- =========================================================
-- games/haunt/settings.lua
-- Scopo: i numeri "di design" di Haunt in un solo posto.
-- Prova a cambiarli per sentire come cambia il gioco!
-- Le velocità sono in caselle al secondo, i tempi in secondi.
-- =========================================================

local S = {}

S.COLS, S.ROWS = 19, 21
S.CELL = 16
S.FIELD_W, S.FIELD_H = S.COLS * S.CELL, S.ROWS * S.CELL

-- Tu
S.PLAYER_SPEED = 6.6
S.LIVES = 3
S.MAX_LIVES = 5
S.EXTRA_AT = 5000               -- una vita in più a questi punti (una volta)
S.TOUCH_DIST = 0.6              -- più vicini di così (in caselle) ci si tocca

-- I fantasmi
S.GHOST_SPEED = 5.7             -- nella prima casa, a velocità NORMAL
S.GHOST_SPEEDUP = 1.035         -- ogni casa un po' più svelti...
S.GHOST_MAX = 0.99              -- ...ma mai più di te (frazione di PLAYER_SPEED)
S.TUNNEL_K = 0.6                -- nel passaggio segreto rallentano: tu no
S.SCARED_SPEED = 3.4
S.EYES_SPEED = 13               -- presi: gli occhi tornano di corsa a casa
S.LEAVE_SPEED = 3.5
S.RELEASE = { 0, 2, 7, 13 }     -- quando escono dalla stanza al centro
S.SLY_AHEAD = 4                 -- SLY mira a quante caselle davanti a te
S.TWIN_WIDE = 6                 -- TWIN si tiene almeno a tante caselle dall'altro lato
S.GUARD_SEES = 5                -- GUARD ti insegue se sei a meno di tanti passi

-- Si alternano: ronda (ognuno al suo angolo), caccia, ronda...
-- Finita la lista è sempre caccia.
S.PHASES = { 6, 18, 5, 20, 4, 24, 3 }

-- La batteria: per un po' la luce spaventa i fantasmi
S.POWER_TIME = 7
S.POWER_LESS = 0.6              -- ogni casa dura un po' meno...
S.POWER_MIN = 2                 -- ...fino a qui
S.POWER_WARN = 1.8              -- lampeggia quando manca così poco

-- Punti
S.SPARK = 10
S.BATTERY = 50
S.CATCH = { 100, 200, 400, 800 } -- 1°, 2°, 3°, 4° fantasma con la stessa batteria
S.GEM = 100                     -- moltiplicato per il numero della casa
S.GEM_MAX = 1000
S.GEM_WHEN = { 0.35, 0.7 }      -- appare a queste frazioni di scintille raccolte
S.GEM_TIME = 9

-- Velocità dei fantasmi (pillole del menu)
S.SPEEDS = {
  { id = "slow",   name = "SLOW",   k = 0.82 },
  { id = "normal", name = "NORMAL", k = 1.0 },
  { id = "fast",   name = "FAST",   k = 1.12 },
}
S.DEFAULT_SPEED = 2

-- Tempi della partita
S.READY_TIME = 1.8
S.CATCH_TIME = 0.35             -- un attimo fermi quando prendi un fantasma
S.HIT_TIME = 1.4
S.CLEAR_TIME = 1.8
S.OVER_TIME = 0.8
S.DEMO_PAUSE = 3.5
S.DEMO_SPEED = 2
S.SWIPE_MIN = 18                -- pixel (della tela) per contare come swipe

return S
