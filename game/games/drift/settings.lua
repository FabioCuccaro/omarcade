-- =========================================================
-- games/drift/settings.lua
-- Scopo: i numeri "di design" di Drift in un solo posto.
-- Prova a cambiarli per sentire come cambia il gioco!
-- Misure in pixel del campo, tempi in secondi, angoli in radianti.
-- =========================================================

local S = {}

-- Il campo: chi esce da un lato rientra dall'altro
S.FIELD_W, S.FIELD_H = 520, 344
-- In verticale il campo è lo stesso, girato: 344x520 (Logic.setField). Stessa
-- area = stessa difficoltà, quindi i record restano confrontabili

-- La navetta
S.SHIP_R = 7                    -- raggio per gli urti (un po' meno del disegno)
S.TURN = 4.6                    -- velocità di rotazione
S.TURN_EASE = 0.12              -- i tasti arrivano alla rotazione piena in tanto:
S.TURN_START = 0.35             --   si parte da qui, così un tocco breve mira fine
S.THRUST = 210                  -- accelerazione del motore
S.DRAG = 0.45                   -- attrito leggero (0 = spazio vero, difficilissimo)
S.MAX_SPEED = 250
S.LIVES = 3
S.MAX_LIVES = 5
S.EXTRA_EVERY = 10000           -- una navetta in più ogni tanti punti
S.SAFE_TIME = 2.5               -- appena rientrata non può essere colpita

-- I colpi
S.SHOT_SPEED = 340              -- si somma alla velocità della navetta
S.SHOT_LIFE = 0.85
S.SHOT_EVERY = 0.16
S.MAX_SHOTS = 5

-- Le rocce: 3 grande, 2 media, 1 piccola
S.ROCK_R     = { 9, 17, 29 }
S.ROCK_POINTS = { 100, 50, 20 }
S.ROCK_SPEED = { { 45, 85 }, { 34, 64 }, { 20, 40 } }
S.CORNERS    = { 7, 9, 11 }     -- quanti spigoli
S.FIRST_ROCKS = 3               -- ondata 1; poi una in più per ondata...
S.MAX_ROCKS = 11                -- ...fino a qui
S.WAVE_SPEEDUP = 0.06           -- ogni ondata un po' più rapide...
S.MAX_SPEEDUP = 2.2             -- ...fino a qui
S.CLEAR_OF_SHIP = 130           -- le rocce nuove nascono almeno a questa distanza

-- Il minerale: metà delle rocce grandi ne ha 2 pezzi dentro.
-- Il cristallo esce quando si rompe la roccia piccola che lo contiene.
S.ORE = 2
S.GEM_R = 6
S.GEM_LIFE = 6.5
S.GEM_BLINK = 2.5               -- negli ultimi secondi lampeggia
S.GEM_POINTS = 50               -- x la catena: 50, 100, 150...
S.MAX_CHAIN = 8                 -- la catena torna a 1 se un cristallo si spegne
S.MAGNET = 48                   -- da così vicino il cristallo viene da te
S.MAGNET_PULL = 150

-- L'onda (PULSE): si carica con i cristalli, spinge via tutto
S.PULSE_COST = 4
S.PULSE_R = 135
S.PULSE_TIME = 0.35             -- quanto ci mette ad allargarsi
S.PULSE_PUSH = 105              -- velocità che dà alle rocce

-- Il ladro (RAIDER): viene a prendersi i cristalli
S.RAIDER_WAVE = 2               -- dalla seconda ondata
S.RAIDER_TIME = { 13, 22 }
S.RAIDER_STAY = 15
S.RAIDER_R = 11
S.RAIDER_SPEED = 62
S.RAIDER_POINTS = 300
S.RAIDER_SHOT = 125             -- velocità dei suoi colpi
S.RAIDER_EVERY = 1.7
S.RAIDER_ERROR = 0.40           -- quanto sbaglia la mira (cala con le ondate)
S.RAIDER_SHOT_LIFE = 2.2

-- Velocità delle rocce (pillole del menu)
S.SPEEDS = {
  { id = "slow",   name = "SLOW",   k = 0.75 },
  { id = "normal", name = "NORMAL", k = 1.0 },
  { id = "fast",   name = "FAST",   k = 1.35 },
}
S.DEFAULT_SPEED = 2

-- Tempi
S.DEAD_TIME = 1.5
S.CLEAR_TIME = 2.0              -- tra un'ondata e l'altra (si vola lo stesso)
S.OVER_TIME = 0.8
S.DEMO_PAUSE = 3.5
S.DEMO_THINK = 0.12             -- la demo decide ogni tanto, come una persona

-- Dito: si trascina ovunque, conta la direzione. Oltre STICK_PUSH pixel
-- il motore si accende, prima si gira soltanto
S.STICK_DEAD = 10
S.STICK_PUSH = 44

return S
