-- =========================================================
-- games/invaders/settings.lua
-- Scopo: i numeri "di design" di Invaders in un solo posto.
-- Prova a cambiarli per sentire come cambia il gioco!
-- =========================================================

local S = {}

-- Il campo: come Breakout, più alto che largo (coordinate sue, y in giù)
S.FIELD_W, S.FIELD_H = 320, 344

-- La formazione: 8 colonne x 5 righe; ogni alieno è uno sprite 8x8
-- a punti da 2 px (vedi sprites.lua), la "scatola" per i colpi è più bassa
S.COLS, S.ROWS = 8, 5
S.ALIEN_W, S.ALIEN_H = 16, 12
S.DX, S.DY = 26, 22             -- passo tra due alieni
S.TOP = 46                      -- prima ondata: la riga più alta parte da qui
S.WAVE_DROP = 10                -- ogni ondata parte un po' più in basso...
S.MAX_WAVE_DROP = 50            -- ...fino a qui
S.MARGIN = 4                    -- distanza dai bordi prima di scendere
S.STEP_X = 4                    -- un passo a destra o sinistra
S.STEP_DOWN = 10                -- al bordo: giù di tanto, e si gira
-- Ogni passo arriva dopo STEP_TIME secondi con la formazione piena;
-- meno alieni restano, più vanno veloci (fino a STEP_MIN)
S.STEP_TIME = 0.50
S.STEP_MIN = 0.03
S.WAVE_SPEEDUP = 0.92           -- ogni ondata un po' più rapida

-- Punti per riga (dall'alto): 30, 20, 20, 10, 10
S.POINTS = { 30, 20, 20, 10, 10 }
S.KINDS = { 3, 2, 2, 1, 1 }     -- che sprite ha ogni riga

-- Il cannone
S.PLAYER_Y = 320                -- lato alto
S.PLAYER_W, S.PLAYER_H = 18, 10
S.PLAYER_SPEED = 150            -- pixel al secondo
S.SHOT_SPEED = 380              -- un colpo solo alla volta, ma veloce
S.SHOT_H = 6

-- I colpi degli alieni
S.BOMB_SPEED = 120
S.BOMB_H = 7
S.BOMB_TIME = { 0.7, 1.5 }      -- secondi tra due colpi (a caso), a velocità NORMAL
S.MAX_BOMBS = 3
S.AIMED = 0.35                  -- quante volte sparano dalla colonna sopra di te

-- Le protezioni: 4 blocchi di "mattoncini" 2x2 px che si sbriciolano
S.BUNKERS = 4
S.BUNKER_Y = 276
S.CELL = 2
S.BUNKER_SHAPE = {
  "   ########   ",
  "  ##########  ",
  " ############ ",
  "##############",
  "##############",
  "##############",
  "####      ####",
  "###        ###",
}

-- La nave misteriosa che passa in alto
S.UFO_Y = 24
S.UFO_W, S.UFO_H = 24, 10
S.UFO_SPEED = 60
S.UFO_TIME = { 14, 24 }         -- secondi tra un passaggio e l'altro
S.UFO_POINTS = { 50, 100, 100, 150, 300 }

-- Partita
S.LIVES = 3
S.MAX_LIVES = 5
S.EXTRA_AT = 1500               -- una vita in più a questi punti (una volta)

-- Velocità degli alieni (pillole del menu)
S.SPEEDS = {
  { id = "slow",   name = "SLOW",   k = 0.8 },
  { id = "normal", name = "NORMAL", k = 1.0 },
  { id = "fast",   name = "FAST",   k = 1.25 },
}
S.DEFAULT_SPEED = 2

-- Tempi (secondi)
S.HIT_TIME = 1.4                -- cannone colpito: pausa prima di ripartire
S.CLEAR_TIME = 1.8              -- ondata finita: scritta, poi la prossima
S.OVER_TIME = 0.8
S.DEMO_PAUSE = 3.5
S.DEMO_SPEED = 1
S.DEMO_SLIP = 0.004             -- la demo ogni tanto "si distrae"

-- La marcia: quattro note che scendono, una per passo (Hz)
S.MARCH = { 98.00, 87.31, 77.78, 73.42 }

return S
