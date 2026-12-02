-- =========================================================
-- games/words/settings.lua
-- Scopo: i numeri "di design" di WORDS in un solo posto.
-- =========================================================

local S = {}

S.LETTERS = 5

-- Livelli: quanti tentativi, e se gli indizi trovati vanno riusati
--   HARD: una lettera arancione resta al suo posto, una arancio
--   chiaro deve esserci nel tentativo dopo (come nel gioco originale)
S.LEVELS = {
  { id = "easy",   name = "EASY",   tries = 7, hard = false },
  { id = "normal", name = "NORMAL", tries = 6, hard = false },
  { id = "hard",   name = "HARD",   tries = 6, hard = true },
}
S.DEFAULT_LEVEL = 2
S.MAX_TRIES = 7

-- La tastiera a schermo (DEL e ENTER sono tasti larghi)
S.KEY_ROWS = { "QWERTYUIOP", "ASDFGHJKL", "<ZXCVBNM>" }   -- < = ENTER, > = DEL
S.KEY_W, S.KEY_H, S.KEY_GAP = 26, 30, 4
S.WIDE_W = 41

-- Tempi (secondi)
S.FLIP = 0.16             -- una casella si gira dopo l'altra
S.OVER_TIME = 0.8         -- a fine partita, prima che ENTER faccia ripartire
S.DEMO_KEY = 0.18         -- la demo scrive una lettera ogni tanto
S.DEMO_THINK = 0.8        -- ...e "pensa" prima di INVIO
S.DEMO_PAUSE = 3.5
S.DEMO_LEVEL = 2

-- Le prime parole della demo (una a caso): tante vocali e lettere comuni
S.OPENERS = { "crane", "slate", "trace", "raise", "stare", "least" }

-- Note dei tasti: una pentatonica che sale lungo la tastiera
S.SCALE = { 0, 2, 4, 7, 9, 12, 14, 16, 19, 21 }

return S
