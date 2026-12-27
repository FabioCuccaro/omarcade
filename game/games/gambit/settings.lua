-- =========================================================
-- games/gambit/settings.lua – i numeri di Gambit Run
-- =========================================================

local S = {}

S.LIVES = 3
S.AREA = 5                -- ostacoli per zona: il quinto è il portone (matto in 1)
S.MAX_STREAK = 5          -- il moltiplicatore si ferma qui

-- Punti per tipo di problema (poi per la serie)
S.POINTS = { take = 10, flee = 10, mate = 30 }
S.SWIFT = 5               -- premio se risolvi con ancora S.SWIFT_AT di strada davanti
S.SWIFT_AT = 0.7

S.MODES = {
  { id = "rush", name = "RUSH", text = "Beat the clock" },
  { id = "calm", name = "CALM", text = "No clock, a slip costs a life" },
}

-- Quanto tempo c'è (RUSH). Scende con gli ostacoli superati.
S.MATE_TIME = 50
function S.thinkTime(kind, level)
  if kind == "mate" then return S.MATE_TIME end
  return math.max(9, 20 - level * 0.7)
end

S.CALM_WALK = 6           -- CALM: secondi per arrivare davanti all'ostacolo...
S.CALM_STOP = 0.26        -- ...che poi aspetta a questa distanza

S.SLIP = 0.2              -- RUSH: una mossa sbagliata accorcia la strada di tanto
S.WRONG_TIME = 1.5        -- quanto si vede la mossa sbagliata, poi si rimette a posto
S.CRASH_TIME = 1.9        -- quanto si vede la soluzione dopo l'urto
S.RISE_TIME = 0.6         -- poi l'esploratore si rialza e riparte

-- Dopo la mossa giusta: lo scatto fino all'ostacolo, poi il superamento
S.DASH_MIN, S.DASH_SPAN = 0.32, 0.38
S.PASS_TIME = 0.6
S.PASS_SPEED = 1.6        -- "strade" al secondo, una volta superato

-- DEMO: quanto ci pensa il computer
S.DEMO_THINK = { 1.3, 2.4 }
S.DEMO_SLIP = 0.12        -- ogni tanto sbaglia

return S
