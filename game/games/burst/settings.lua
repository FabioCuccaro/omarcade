-- =========================================================
-- games/burst/settings.lua
-- Scopo: i numeri "di design" di Burst in un solo posto.
-- Misure in pixel del campo, tempi in secondi, angoli in radianti
-- (0 = dritto in su, positivi = verso destra).
-- =========================================================

local S = {}

-- Le bolle stanno in file sfalsate, come le celle di un alveare:
-- 10 nelle file dispari, 9 (spostate di mezza) in quelle pari
S.R = 13
S.D = 2 * S.R
S.ROW_H = 22.5                  -- D * sin(60°)
S.COLS = 10
S.FIELD_W, S.FIELD_H = S.COLS * S.D, 344
S.MAX_ROWS = 12                 -- sotto questa fila si perde
S.GUN_X, S.GUN_Y = S.FIELD_W / 2, 314
S.NEXT_X = S.FIELD_W / 2 - 62   -- dove aspetta la prossima bolla

-- Mira e tiro
S.MAX_ANGLE = math.rad(80)
S.TURN, S.TURN_SLOW = 1.7, 0.45 -- coi tasti: si parte piano, per mirare fine...
S.TURN_EASE = 0.35              -- ...e in tanto si arriva alla velocità piena
S.SPEED = 760
S.STEP = 3                      -- il tiro avanza a passi così (urti precisi)
S.TOUCH = 0.86                  -- due bolle si toccano a D * TOUCH: un po' meno
                                --   del vero, così si passa nei varchi stretti

-- I livelli: quante forme diverse, quanti tiri a vuoto prima che il
-- soffitto scenda, quanto è lunga la linea di mira
S.LEVELS = {
  { id = "easy",   name = "EASY",   kinds = 4, misses = 7, guide = 900 },
  { id = "normal", name = "NORMAL", kinds = 5, misses = 5, guide = 420 },
  { id = "pro",    name = "PRO",    kinds = 6, misses = 4, guide = 150 },
}
S.DEFAULT_LEVEL = 2
S.FIRST_KINDS = 3               -- forme nel primo round; una in più ogni due
S.FIRST_ROWS, S.LAST_ROWS = 6, 9

-- Punti
S.MATCH = 3
S.POP_POINTS = 10               -- ogni bolla scoppiata
S.DROP_POINTS = 20              -- ogni bolla caduta vale questo x quante cadono
S.DROP_CAP = 10                 --   (fino a tante)
S.CLEAR_POINTS = 2000           -- round finito, meno...
S.SHOT_COST = 50                -- ...tanto per ogni tiro fatto
S.CLEAR_MIN = 300

-- La bomba: tanti scoppi di fila e la bolla dopo è una bomba
S.STREAK = 4
S.BLAST = 1.8 * S.D

-- Tempi
S.CLEAR_TIME = 1.8
S.OVER_TIME = 0.8
S.DEMO_PAUSE = 3.5
S.DEMO_THINK = 0.55             -- la demo "ci pensa" prima di ogni tiro
S.DEMO_ERROR = 0.012            -- e la sua mano trema un poco

-- Dito: più in basso di così (nel campo) si annulla il tiro
S.CANCEL_Y = S.GUN_Y - 14

return S
