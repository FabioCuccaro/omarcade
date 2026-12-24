-- =========================================================
-- games/memory/settings.lua – i numeri "di design" di MEMORY
-- =========================================================

local S = {}

-- pairs = coppie sul tavolo; recall e slip = la memoria del computer
-- (vedi logic.lua: quanto trattiene, quanto dimentica)
S.LEVELS = {
  { id = "easy",   name = "EASY",   pairs = 9,  recall = 0.45, slip = 0.35 },
  { id = "normal", name = "NORMAL", pairs = 12, recall = 0.75, slip = 0.15 },
  { id = "hard",   name = "HARD",   pairs = 18, recall = 0.95, slip = 0.05 },
}
S.DEFAULT_LEVEL = 2

S.SIDE_W = 170           -- colonne laterali
S.SIDE_H_TALL = 170      -- quanto sono alte in verticale
S.AREA_W, S.AREA_H = 536, 332   -- posto per le carte (tela orizzontale)
S.GAP = 8                -- spazio tra le carte
S.RATIO = 64 / 92        -- larghezza / altezza di una carta

S.FLIP_TIME = 0.18       -- una carta che si gira
S.SHOW_TIME = 1.1        -- due carte diverse restano scoperte
S.CPU_FIRST = 0.7        -- il computer "pensa", poi gira la prima...
S.CPU_SECOND = 0.65      -- ...e la seconda
S.OVER_DELAY = 0.7       -- ultima coppia: pausa prima del riquadro
S.OVER_TIME = 0.5        -- e prima di accettare un tasto
S.DEMO_PAUSE = 3.0

return S
