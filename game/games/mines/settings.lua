-- =========================================================
-- games/mines/settings.lua
-- Scopo: i numeri "di design" del Campo minato in un solo posto.
-- Le misure del display sono comuni: stanno in core/layout.lua.
-- =========================================================

local S = {}

-- Le tre difficoltà classiche: colonne, righe, mine.
-- id serve per salvare il record di ognuna.
S.LEVELS = {
  { id = "facile",  name = "EASY",  cols = 9,  rows = 9,  mines = 10 },
  { id = "medio",   name = "MEDIUM",   cols = 16, rows = 16, mines = 40 },
  { id = "esperto", name = "EXPERT", cols = 30, rows = 16, mines = 99 },
}
S.DEFAULT_LEVEL = 1

-- Casella: al massimo 36 px; se il campo è grande si rimpicciolisce
-- per stare nel display (vedi play.lua, cellSize).
S.MAX_CELL = 36
S.SIDE_W = 150            -- spazio ai lati per contatore e tempo

-- Touch
S.LONG_PRESS  = 0.40      -- secondi di dito fermo per mettere la bandierina
S.PRESS_SLOP  = 14        -- di quanto può scivolare il dito (px della tela)

-- Animazioni ("juice" sobrio)
S.WAVE_STEP  = 0.018      -- secondi di ritardo per ogni passo dal clic (onda)
S.MINE_STEP  = 0.03       -- a partita persa le mine compaiono una dopo l'altra
S.FLAG_TIME  = 0.12       -- la bandierina "sale" sull'asta
S.DEMO_DELAY = 0.45       -- in demo, secondi tra una mossa e l'altra (leggibile a occhio)
S.DEMO_PAUSE = 2.0        -- in demo, pausa prima della partita successiva

return S
