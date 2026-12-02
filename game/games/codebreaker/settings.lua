-- =========================================================
-- games/codebreaker/settings.lua
-- Scopo: i numeri "di design" di Codebreaker in un solo posto.
-- =========================================================

local S = {}

-- Livelli: quanti pioli nel codice, quanti simboli, se un simbolo
-- può ripetersi e quanti tentativi ci sono
S.LEVELS = {
  { id = "easy",   name = "EASY",   pegs = 4, symbols = 6, repeats = false, tries = 10 },
  { id = "normal", name = "NORMAL", pegs = 4, symbols = 6, repeats = true,  tries = 10 },
  { id = "hard",   name = "HARD",   pegs = 5, symbols = 6, repeats = true,  tries = 10 },
}
S.DEFAULT_LEVEL = 2
S.SYMBOLS = 6
S.MAX_PEGS = 5

-- Le note dei sei simboli (Hz): una pentatonica di do, più l'ottava
S.NOTES = { 261.63, 293.66, 329.63, 392.00, 440.00, 523.25 }

-- Disegno (coordinate della griglia, vedi states/play.lua)
S.ROW_H = 26              -- altezza di una riga di tentativo
S.PEG = 20                -- diametro di un piolo nella griglia
S.KEY_W, S.KEY_H = 30, 38 -- tasti del tastierino in basso

-- Tempi (secondi)
S.REVEAL = 0.14           -- un segnalino della risposta dopo l'altro
S.OVER_TIME = 0.8         -- a fine partita, prima che ENTER faccia ripartire
S.DEMO_STEP = 0.55        -- la demo mette un piolo ogni tanto
S.DEMO_THINK = 0.9        -- ...e "pensa" prima di confermare
S.DEMO_PAUSE = 3.5        -- pausa a partita finita prima della successiva
S.DEMO_LEVEL = 2

return S
