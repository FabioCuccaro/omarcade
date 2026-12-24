-- =========================================================
-- games/battleship/settings.lua – i numeri "di design" di BATTLESHIP
-- =========================================================

local S = {}

S.LEVELS = {
  { id = "easy",   name = "EASY" },
  { id = "medium", name = "MEDIUM" },
  { id = "hard",   name = "HARD" },
}
S.DEFAULT_LEVEL = 2

S.CELL = 30              -- casella del mare grande
S.LABEL = 20             -- margine per lettere e numeri
S.SMALL = 19             -- casella del mare piccolo (la tua flotta)
S.SIDE_W = 230           -- colonne laterali
S.SIDE_H_TALL = 262      -- quanto sono alte in verticale

S.SPLASH = 0.35          -- animazione di un colpo
S.TURN_PAUSE = 0.55      -- dopo il tuo colpo, prima che il CPU miri
S.CPU_AIM = 0.55         -- il CPU mira, poi spara
S.OVER_DELAY = 0.9       -- ultima nave: pausa prima del riquadro
S.OVER_TIME = 0.5        -- e prima di accettare un tasto
S.DEMO_PAUSE = 4.0

return S
