-- =========================================================
-- games/sudoku/settings.lua – i numeri "di design" di SUDOKU
-- =========================================================

local S = {}

-- Gli stessi numeri dei livelli di logic.lua (1, 2, 3)
S.LEVELS = {
  { id = "easy",   name = "EASY" },
  { id = "normal", name = "NORMAL" },
  { id = "hard",   name = "HARD" },
}
S.DEFAULT_LEVEL = 1

S.CELL = 36              -- lato di una casella
S.SIDE_W = 230           -- colonne laterali
S.SIDE_H_TALL = 262      -- quanto sono alte in verticale

S.KEY_W, S.KEY_H, S.KEY_GAP = 62, 46, 6    -- i tasti con le cifre
-- sul telefono sono più grandi: girato, e dritto (con le colonne più alte)
S.KEY_PHONE = { w = 70, h = 78 }
S.KEY_TALL  = { w = 70, h = 60 }
S.SIDE_H_PHONE = 296

S.MAKE_TIME = 0.008      -- secondi per frame spesi a creare lo schema
S.POP_TIME = 0.18        -- una cifra che compare
S.DEMO_STEP = 0.45       -- la demo scrive una cifra ogni tanto
S.DEMO_PAUSE = 3.0
S.OVER_TIME = 0.6

return S
