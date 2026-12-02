-- =========================================================
-- games/flap/settings.lua
-- Scopo: i numeri "di design" di Flap in un solo posto.
-- Prova a cambiarli per sentire come cambia il gioco!
-- =========================================================

local S = {}

-- Il campo: più alto che largo, come quello di Breakout
S.FIELD_W, S.FIELD_H = 320, 344
S.GROUND = 18             -- striscia di terra in basso (toccarla = fine)

-- Il "punto" che vola (un quadratino arancione)
S.BIRD_X = 84             -- dove sta, in orizzontale (non si muove)
S.BIRD_R = 7              -- mezzo lato del quadratino (anche per gli urti)
S.GRAVITY = 980           -- px/s²
S.FLAP_V = -285           -- velocità verso l'alto a ogni battito
S.MAX_FALL = 430          -- velocità massima di caduta

-- Le porte: due colonne con un varco in mezzo
S.GATE_W = 36
S.GATE_EVERY = 168        -- distanza orizzontale tra due porte
S.FIRST_GATE = 300        -- quanto è lontana la prima porta
S.GAP_MARGIN = 26         -- il varco non tocca mai il cielo o la terra
S.MAX_SHIFT = 120         -- di quanto può spostarsi il varco tra due porte

-- Velocità: scorrimento (px/s) e altezza del varco, una per pillola
S.SPEEDS = {
  { id = "slow",   name = "SLOW",   scroll = 92,  gap = 124 },
  { id = "normal", name = "NORMAL", scroll = 112, gap = 108 },
  { id = "fast",   name = "FAST",   scroll = 134, gap = 96 },
}
S.DEFAULT_SPEED = 2
-- Ogni 10 porte lo scorrimento accelera un poco (fino a MAX_RAMP)
S.RAMP_EVERY, S.RAMP, S.MAX_RAMP = 10, 1.04, 1.25

-- Tempi (secondi)
S.OVER_TIME  = 0.9        -- dopo l'urto, prima che ENTER faccia ripartire
S.DEMO_SPEED = 1          -- la demo: SLOW
S.DEMO_FAIL  = { 6, 12 }  -- la demo sbaglia apposta a una porta tra queste
S.DEMO_PAUSE = 2.5        -- pausa a partita finita prima della successiva

-- Note dei punti: pentatonica che sale con le porte di fila
S.SCORE_NOTES = { 0, 2, 4, 7, 9, 12 }

return S
