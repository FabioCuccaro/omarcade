-- =========================================================
-- settings.lua
-- Scopo: tutti i numeri "di design" in un solo posto.
-- Prova a cambiarli per sentire come cambia il gioco!
-- =========================================================

local S = {}

-- Finestra (uguale a conf.lua)
S.WIDTH  = 960
S.HEIGHT = 540

-- Display: il rettangolo bianco dove si gioca.
-- Sopra c'è la barra con il titolo, sotto le manopole.
S.FIELD_X = 40
S.FIELD_Y = 56
S.FIELD_W = 880
S.FIELD_H = 360

-- Racchette
S.PADDLE_W      = 10
S.PADDLE_H      = 72
S.PADDLE_SPEED  = 420     -- pixel al secondo
S.PADDLE_MARGIN = 28      -- distanza dal bordo sinistro/destro

-- Palla
S.BALL_SIZE       = 12
S.BALL_START_SPEED = 360  -- pixel al secondo al servizio
S.BALL_SPEEDUP     = 1.06 -- moltiplicatore a ogni colpo di racchetta
S.BALL_MAX_SPEED   = 900
S.MAX_BOUNCE_ANGLE = math.rad(55) -- angolo massimo se colpisci il bordo della racchetta
S.SERVE_DELAY      = 1.0  -- secondi di pausa prima di ogni servizio

-- Partita
S.WIN_SCORE = 5

-- Avversario controllato dal computer
S.CPU_SPEED    = 330      -- più lento del giocatore, così è battibile
S.CPU_DEADZONE = 12       -- non si muove se la palla è "abbastanza" centrata

-- Passo fisso della simulazione (60 aggiornamenti al secondo)
S.STEP = 1 / 60

-- Animazioni ("juice" sobrio)
S.TRAIL_LENGTH = 10       -- quanti punti lascia dietro di sé la palla
S.FLASH_TIME   = 0.12     -- secondi in cui la racchetta resta arancione
S.RIPPLE_TIME  = 0.30     -- durata dell'onda quadrata al rimbalzo

return S
