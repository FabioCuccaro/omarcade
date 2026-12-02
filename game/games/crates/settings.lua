-- =========================================================
-- games/crates/settings.lua
-- Scopo: i numeri "di design" di CRATES in un solo posto.
-- =========================================================

local S = {}

S.MAX_CELL = 40          -- lato massimo di una casella (pixel della tela)
S.AREA_W, S.AREA_H = 420, 330   -- spazio per la griglia nella tela 880x360
S.SIDE_W = 200           -- colonne laterali

S.STEP_TIME = 0.07       -- animazione di un passo
S.WALK_STEP = 0.075      -- camminata col tocco: un passo ogni tanto
S.REPEAT_DELAY = 0.22    -- tasto tenuto giù: dopo quanto ripete
S.REPEAT_STEP = 0.085    -- ...e ogni quanto
S.SWIPE_MIN = 24         -- trascinamento minimo per uno swipe (pixel)

S.DEMO_STEP = 0.16       -- la demo fa un passo ogni tanto
S.DEMO_PAUSE = 2.2       -- livello finito: pausa prima del prossimo
S.OVER_TIME = 0.6        -- livello finito: prima che ENTER vada avanti

return S
