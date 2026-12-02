-- =========================================================
-- games/lights/settings.lua
-- Scopo: i numeri "di design" di LIGHTS in un solo posto.
-- =========================================================

local S = {}

S.CELL = 60              -- passo tra due tasti (pixel della tela)
S.KEY = 52               -- lato di un tasto
S.SIDE_W = 230           -- colonne laterali

S.FLIP_TIME = 0.16       -- una luce che cambia
S.DEMO_MOVE = 0.22       -- la demo sposta il cursore...
S.DEMO_PRESS = 0.35      -- ...e preme
S.DEMO_PAUSE = 2.0       -- livello finito: pausa prima del prossimo
S.OVER_TIME = 0.6

-- Note dei tasti (Hz): una scala pentatonica, dall'alto in basso
S.NOTES = { 659.25, 587.33, 523.25, 440.00, 392.00 }

return S
