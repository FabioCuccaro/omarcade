-- =========================================================
-- games/leap/settings.lua
-- Scopo: i numeri "di design" di Leap in un solo posto.
-- Misure in CASELLE (una casella = S.CELL pixel), tempi in secondi,
-- velocità in caselle al secondo (negative = verso sinistra).
-- =========================================================

local S = {}

-- Il campo: 15 colonne x 13 righe, contate dall'alto
--   1 le tane · 2-6 il fiume · 7 l'isola · 8-12 la strada · 13 la partenza
S.CELL = 26
S.COLS, S.ROWS = 15, 13
S.HOME_ROW, S.ISLAND, S.START_ROW = 1, 7, 13
S.HOMES = { 1.5, 4.5, 7.5, 10.5, 13.5 }   -- il centro di ogni tana
S.HOME_REACH = 0.65             -- quanto si può sbagliare la mira (caselle)

-- Il salto: 8 passi da 1/60 (vedi core/layout.lua)
S.HOP = 8 / 60

-- Urti e appoggi: un po' a favore di chi gioca
S.FROG_HALF = 0.28              -- mezza larghezza della rana per gli urti
S.HIT_Y = 0.52                  -- distanza in righe sotto la quale ci si tocca
S.GRIP = 0.22                   -- quanto si può sporgere da un tronco
S.JAWS = 1.0                    -- la testa del coccodrillo: non ci si sale

S.LIVES = 3
S.MAX_LIVES = 5
S.EXTRA_EVERY = 10000

-- Le tre velocità: moltiplicatore del traffico e tempo per ogni rana
S.SPEEDS = {
  { id = "slow",   name = "SLOW",   k = 0.75, time = 45 },
  { id = "normal", name = "NORMAL", k = 1.00, time = 35 },
  { id = "fast",   name = "FAST",   k = 1.25, time = 30 },
}
S.DEFAULT_SPEED = 2

-- Punti
S.ROW_POINTS = 10               -- ogni riga nuova in avanti
S.HOME_POINTS = 50              -- una rana a casa, più...
S.TIME_POINTS = 10              -- ...tanto per ogni secondo rimasto
S.FLY_POINTS = 200              -- la lucciola nella tana
S.BABY_POINTS = 200             -- il piccolo portato a casa
S.CLEAR_POINTS = 1000           -- tutte e cinque le tane

-- Le sorprese
S.FLY_EVERY, S.FLY_TIME = 7, 6
S.BABY_EVERY = 9

-- Le tartarughe che si immergono: un ciclo che si ripete
S.DIVE_CYCLE = 5.5
S.DIVE_WARN  = 3.2              -- da qui cominciano a scendere...
S.DIVE_UNDER = 4.2              -- ...da qui sono sotto...
S.DIVE_RISE  = 5.1              -- ...e da qui risalgono

-- Lunghezze (caselle)
S.LEN = { car = 1.4, racer = 1.5, van = 1.8, tractor = 1.4, truck = 3.2, bus = 2.8, gator = 4 }

-- Ogni corsia si ripete ogni PERIOD caselle: più del campo (15) più
-- l'oggetto più lungo (6), così niente appare o sparisce in vista
S.PERIOD = 22
S.PAD = 7

-- ---------------------------------------------------------
-- I percorsi. Ogni riga: { cosa, velocità, posizioni, lunghezza, ... }
--   log    = tronchi (lunghezza) · gators = { 2 }: il secondo è un coccodrillo
--   turtle = tartarughe (quante in fila) · dive = { 1 }: la prima fila si immerge
-- Dall'alto in basso: cinque righe di fiume e cinque di strada.
-- Cambia i numeri: "love tests/leap" dice se si può ancora attraversare.
-- ---------------------------------------------------------
S.STAGES = {
  { name = "THE CROSSING",
    river = {
      { "log",     1.1, { 0, 7, 14 }, 4 },
      { "turtle", -1.2, { 0, 5, 11, 16 }, 2 },
      { "log",     1.6, { 0, 11 }, 6 },
      { "log",     0.8, { 0, 6, 11, 17 }, 3 },
      { "turtle", -1.2, { 0, 5, 11, 16 }, 3 },
    },
    road = {
      { "truck",   -1.2, { 0, 8, 15 } },
      { "racer",    2.2, { 0, 11 } },
      { "van",     -1.5, { 0, 7, 14 } },
      { "tractor",  0.9, { 0, 6, 13 } },
      { "car",     -1.3, { 0, 5, 13 } },
    } },
  { name = "RUSH HOUR",
    river = {
      { "log",     1.3, { 0, 7, 14 }, 4 },
      { "turtle", -1.4, { 0, 5, 11, 16 }, 2, dive = { 2 } },
      { "log",     1.9, { 0, 11 }, 6 },
      { "log",     1.0, { 0, 6, 11, 17 }, 3 },
      { "turtle", -1.4, { 0, 5, 11, 16 }, 3, dive = { 4 } },
    },
    road = {
      { "bus",     -1.6, { 0, 6, 14 } },
      { "racer",    3.0, { 0, 4, 13 } },
      { "van",     -1.7, { 0, 5, 11, 17 } },
      { "tractor",  1.0, { 0, 5, 10, 16 } },
      { "car",     -1.6, { 0, 4, 11, 15 } },
    } },
  { name = "GATOR CREEK",
    river = {
      { "log",     1.4, { 0, 7, 14 }, 4, gators = { 2 } },
      { "turtle", -1.5, { 0, 5, 11, 16 }, 2, dive = { 1, 3 } },
      { "log",     2.1, { 0, 11 }, 5 },
      { "log",    -1.1, { 0, 6, 11, 17 }, 3 },
      { "turtle",  1.4, { 0, 5, 11, 16 }, 3, dive = { 2 } },
    },
    road = {
      { "truck",    1.6, { 0, 7, 14 } },
      { "racer",   -3.4, { 0, 4, 12 } },
      { "car",      2.0, { 0, 5, 10, 16 } },
      { "bus",     -1.5, { 0, 6, 13 } },
      { "van",      1.5, { 0, 4, 9, 15 } },
    } },
  { name = "NIGHT SHIFT",
    river = {
      { "turtle", -1.4, { 0, 5, 11, 16 }, 3, dive = { 3 } },
      { "log",     1.7, { 0, 8, 15 }, 4, gators = { 1 } },
      { "log",    -2.2, { 0, 10 }, 5 },
      { "turtle",  1.4, { 0, 5, 10, 16 }, 2, dive = { 2, 4 } },
      { "log",    -1.2, { 0, 6, 12, 17 }, 3 },
    },
    road = {
      { "racer",    3.8, { 0, 8 } },
      { "truck",   -1.9, { 0, 7, 13 } },
      { "van",      2.1, { 0, 4, 10, 14 } },
      { "racer",   -3.2, { 0, 4, 13 } },
      { "tractor",  1.3, { 0, 4, 8, 13, 17 } },
    } },
  { name = "HIGH WATER",
    river = {
      { "log",     1.9, { 0, 7, 14 }, 4, gators = { 1, 3 } },
      { "turtle", -1.9, { 0, 6, 11, 17 }, 2, dive = { 1, 3 } },
      { "log",     2.5, { 0, 11 }, 4 },
      { "turtle", -1.3, { 0, 5, 11, 16 }, 3, dive = { 2, 4 } },
      { "log",     1.5, { 0, 6, 11, 17 }, 3 },
    },
    road = {
      { "bus",     -2.1, { 0, 6, 12 } },
      { "racer",    4.0, { 0, 4, 12 } },
      { "truck",   -1.8, { 0, 6, 14 } },
      { "car",      2.4, { 0, 4, 9, 15 } },
      { "van",     -2.0, { 0, 4, 10, 15 } },
    } },
}
S.LOOP_SPEEDUP = 0.12           -- finiti i percorsi si ricomincia, più veloci...
S.MAX_SPEEDUP = 1.36            -- ...fino a questo

-- Tempi
S.DEAD_TIME = 1.0
S.HOME_TIME = 0.45
S.CLEAR_TIME = 1.8
S.OVER_TIME = 0.8
S.HURRY = 8                     -- ultimi secondi: la barra lampeggia

-- Dita: oltre SWIPE pixel della tela il trascinamento è un salto
S.SWIPE = 20

-- La demo
S.DEMO_PAUSE = 3.5
S.DEMO_SLIP = 0.018             -- ogni quanto "si distrae" e parte in ritardo
S.DEMO_NODES = 2500             -- quante mosse prova al massimo prima di partire

return S
