-- =========================================================
-- games/hearts/settings.lua – i numeri "di design" di Hearts
-- =========================================================
local S = {}

S.LEVELS = { "EASY", "NORMAL" }   -- come gioca il computer (logic.lua)
S.DEFAULT_LEVEL = 2

S.CPU_STEP     = 0.55   -- la CPU gioca dopo...
S.SLIDE_TIME   = 0.2    -- una carta che va sul tavolo
S.TRICK_TIME   = 1.1    -- presa completa visibile per... (compreso il ritiro)
S.COLLECT_TIME = 0.25   -- le carte vanno a chi ha vinto la presa
S.DEMO_PASS    = 1.0
S.DEMO_PAUSE   = 3

return S
