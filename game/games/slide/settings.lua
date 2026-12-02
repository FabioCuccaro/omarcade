-- =========================================================
-- games/slide/settings.lua
-- Scopo: i numeri "di design" di SLIDE in un solo posto.
-- =========================================================

local S = {}

S.SIZES = {
  { n = 3, name = "3x3 · EIGHT",        cell = 90, pitch = 7 },
  { n = 4, name = "4x4 · FIFTEEN",      cell = 76, pitch = 5 },
  { n = 5, name = "5x5 · TWENTY-FOUR",  cell = 62, pitch = 4 },
}
S.DEFAULT_SIZE = 2
S.SIDE_W = 230

S.SLIDE_TIME = 0.08      -- animazione di una tessera
S.SWIPE_MIN = 24         -- trascinamento minimo per uno swipe (pixel)

S.DEMO_SCRAMBLE = 26     -- la demo mescola con tante mosse a caso...
S.DEMO_STEP = 0.28       -- ...e poi la risolve, una tessera ogni tanto
S.DEMO_NODES = 400000    -- limite del risolutore nella demo
S.DEMO_PAUSE = 2.0
S.OVER_TIME = 0.6

return S
