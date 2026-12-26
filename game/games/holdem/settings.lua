-- =========================================================
-- games/holdem/settings.lua – i numeri "di design" di Hold'em
-- =========================================================
local S = {}

-- Come giocano gli avversari (games/holdem/ai.lua)
S.LEVELS = { { id = "easy", name = "EASY" }, { id = "normal", name = "NORMAL" }, { id = "pro", name = "PRO" } }
S.DEFAULT_LEVEL = 2

S.STACK = 1500          -- fiches a testa all'inizio
S.CHIP = 10             -- la fiche più piccola: ogni cifra è un suo multiplo
S.HANDS_PER_LEVEL = 8   -- ogni quante mani salgono i bui
S.BLINDS = {            -- piccolo e grande buio
  { 10, 20 }, { 20, 40 }, { 30, 60 }, { 50, 100 }, { 80, 160 }, { 120, 240 },
  { 200, 400 }, { 300, 600 }, { 500, 1000 }, { 800, 1600 }, { 1200, 2400 },
}

-- Chi siede al tavolo: 1 sei tu, gli altri in senso orario.
--   loose = quante mani gioca (0 = giusto, + di più, - di meno)
--   aggro = quanto rilancia invece di vedere
--   bluff = quanto spesso punta senza niente
S.SEATS = {
  { name = "YOU",  loose = 0,     aggro = 0,     bluff = 1 },
  { name = "IVY",  loose = -0.06, aggro = 0.10,  bluff = 0.7 },
  { name = "OTTO", loose = 0.08,  aggro = -0.15, bluff = 0.5 },
  { name = "NINA", loose = 0,     aggro = 0.05,  bluff = 1.2 },
  { name = "REX",  loose = 0.06,  aggro = 0.18,  bluff = 1.8 },
}

-- Tempi (secondi)
S.CPU_STEP    = 0.75    -- una CPU decide dopo...
S.FAST        = 0.35    -- ...per questo, se tu hai già passato
S.STREET_TIME = 0.7     -- pausa prima delle carte comuni
S.RUNOUT_TIME = 1.2     -- la stessa, quando sono tutti ALL IN
S.DEAL_STEP   = 0.07    -- una carta ogni..., all'inizio della mano
S.SLIDE_TIME  = 0.25    -- una carta che scivola
S.CHIP_TIME   = 0.35    -- le fiches che vanno al piatto o al vincitore
S.DEMO_STEP   = 1.0
S.DEMO_PAUSE  = 3.2     -- risultato visibile per...
S.SIMS        = 240     -- mani provate a caso per stimare le probabilità

return S
