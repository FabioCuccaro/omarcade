-- =========================================================
-- core/layout.lua
-- Scopo: le misure dello "strumento", UGUALI per tutti i giochi.
-- Ogni gioco disegna su una tela virtuale di 960x540 (vedi
-- core/screen.lua) e usa lo stesso display bianco al centro:
-- così la piattaforma sembra un solo oggetto con tante "app".
-- Le misure del gioco vero e proprio (racchette, griglia...)
-- stanno invece nel settings.lua di ogni gioco.
-- =========================================================

local L = {}

-- Tela virtuale (uguale a conf.lua)
L.WIDTH  = 960
L.HEIGHT = 540

-- Display: il rettangolo bianco dove si gioca.
-- Sopra c'è la barra con il titolo, sotto le manopole.
L.FIELD_X = 40
L.FIELD_Y = 56
L.FIELD_W = 880
L.FIELD_H = 360

-- Passo fisso della simulazione (60 aggiornamenti al secondo)
L.STEP = 1 / 60

return L
