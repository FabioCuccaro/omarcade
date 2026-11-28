-- =========================================================
-- games/simon/settings.lua
-- Scopo: i numeri "di design" di Simon in un solo posto.
-- Le misure del display sono comuni: stanno in core/layout.lua.
-- =========================================================

local S = {}

-- I quattro pad a croce: lato di un pad e spazio tra i pad
S.PAD  = 100
S.GAP  = 14
S.HUB  = 44              -- raggio del cerchio al centro (numero del round)

-- Le note dei pad (Hz): un accordo di do maggiore, dall'alto in
-- senso orario. Note di un accordo = qualsiasi sequenza suona bene.
--   1 su = SOL4, 2 destra = MI4, 3 giù = DO4, 4 sinistra = SOL3
S.NOTES = { 392.00, 329.63, 261.63, 196.00 }

-- Velocità: quanto resta acceso un pad (on) e la pausa tra due
-- note (gap) mentre il gioco mostra la sequenza, e quanti secondi
-- hai per premere il pad successivo (answer).
S.SPEEDS = {
  { id = "slow",   name = "SLOW",   on = 0.60, gap = 0.22, answer = 5.0 },
  { id = "normal", name = "NORMAL", on = 0.45, gap = 0.16, answer = 4.0 },
  { id = "fast",   name = "FAST",   on = 0.32, gap = 0.11, answer = 3.0 },
}
S.DEFAULT_SPEED = 2

-- Come nel Simon originale la sequenza accelera mentre si allunga:
-- da una certa lunghezza in su i tempi si moltiplicano per k.
S.SPEEDUP = {
  { len = 6,  k = 0.88 },
  { len = 10, k = 0.78 },
  { len = 14, k = 0.70 },
}

S.MAX_REPEAT = 2         -- mai più di 2 volte di fila lo stesso pad (leggibilità)

-- Tempi della partita
S.LEAD       = 0.55      -- silenzio prima che parta la sequenza
S.GOOD_TIME  = 0.75      -- pausa dopo un round riuscito
S.PRESS_LIGHT = 0.22     -- quanto resta acceso un pad premuto da te
S.FAIL_TIME  = 1.4       -- il pad giusto lampeggia prima del "END"

-- Demo: lenta e leggibile
S.DEMO_SPEED = 1         -- SLOW
S.DEMO_PRESS = 0.60      -- secondi tra due pressioni del computer
S.DEMO_FAIL  = { 7, 11 } -- sbaglia apposta a un round tra questi due
S.DEMO_PAUSE = 3.0       -- pausa a partita finita prima della successiva

-- Free play: un piccolo sequencer
S.PATTERN = 16           -- passi del pattern (gli ultimi pad suonati)
S.BPM     = 120          -- un passo = un ottavo
S.STEP_TIME = 60 / S.BPM / 2

return S
