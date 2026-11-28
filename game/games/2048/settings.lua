-- =========================================================
-- games/2048/settings.lua
-- Scopo: i numeri "di design" di 2048 in un solo posto.
-- Le misure del display sono comuni: stanno in core/layout.lua.
-- =========================================================

local S = {}

S.SIZE = 4                -- griglia 4x4
S.TILE = 76               -- lato di una tessera (px)
S.GAP  = 8                -- spazio tra le tessere
S.GOAL = 2048             -- la tessera che "vince" (poi si può continuare)

-- Animazioni ("juice" sobrio)
S.SLIDE_TIME = 0.09       -- le tessere scivolano in 0,09 s
S.POP_TIME   = 0.14       -- la tessera fusa si gonfia e torna normale
S.SPAWN_TIME = 0.12       -- la tessera nuova cresce da zero
S.SWIPE_MIN  = 30         -- px di trascinamento col mouse per una mossa

-- Demo
S.DEMO_DELAY = 0.5        -- secondi tra una mossa e l'altra (leggibile a occhio)
S.DEMO_PAUSE = 2.5        -- pausa a partita finita prima della successiva

return S
