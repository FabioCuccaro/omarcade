-- =========================================================
-- games/swarm/settings.lua – TUTTI i numeri del bilanciamento
-- Torri, insetti, ondate e soldi sono solo dati: per cambiare la
-- difficoltà si tocca questo file, mai logic.lua. Dopo una modifica
--   love tests/swarm --balance
-- fa giocare il computer con strategie diverse e dice chi vince.
-- Misure: distanze in caselle, tempi in secondi.
-- =========================================================

local S = {}

S.COLS, S.ROWS, S.CELL = 13, 9, 34

-- Soldi e vite
S.START_MONEY  = 160
S.START_LIVES  = 15
S.WAVE_BONUS   = 20      -- a ondata finita, più 2 per ogni ondata
S.INTEREST     = 0.10    -- i soldi messi da parte rendono...
S.INTEREST_MAX = 30      -- ...ma non all'infinito
S.EARLY_BONUS  = 15      -- chiamare l'ondata dopo prima di aver finito
S.SELL_BACK    = 0.7

-- ---------------------------------------------------------
-- Le torri. Ogni lista ha un valore per livello (1, 2, 3).
--   cost: quanto costa costruirla e poi ogni livello in più
--   air:  colpisce chi vola?   pierce: ignora la corazza?
-- ---------------------------------------------------------
S.TOWERS = {
  { id = "dart",  name = "DART",  about = "Fast, one bug at a time",
    cost = { 50, 45, 90 },   damage = { 6, 11, 18 },   range = { 2.3, 2.5, 2.8 }, every = 0.5,
    air = true, speed = 11 },
  { id = "blast", name = "BLAST", about = "Hits a group, not flyers",
    cost = { 80, 70, 130 },  damage = { 18, 32, 56 },  range = { 2.4, 2.6, 2.9 }, every = 1.4,
    splash = { 0.9, 1.0, 1.15 }, speed = 6 },
  { id = "chill", name = "CHILL", about = "Slows every bug around it",
    cost = { 70, 50, 90 },   damage = { 1, 2, 4 },     range = { 1.6, 1.9, 2.2 }, every = 0.8,
    air = true, slow = { 0.35, 0.45, 0.55 }, slowTime = 1.2, pierce = true },
  { id = "lance", name = "LANCE", about = "Far, slow, ignores armor",
    cost = { 130, 110, 190 }, damage = { 36, 66, 120 }, range = { 3.4, 3.8, 4.3 }, every = 2.2,
    air = true, pierce = true },
}

-- ---------------------------------------------------------
-- Gli insetti. armor si toglie da ogni colpo (resta almeno 1),
-- lives sono le vite perse se arriva in fondo.
-- ---------------------------------------------------------
S.BUGS = {
  ant    = { name = "ANT",    hp = 20,  speed = 1.2,  armor = 0, reward = 5,  lives = 1, size = 0.62 },
  mite   = { name = "MITE",   hp = 11,  speed = 2.2,  armor = 0, reward = 3,  lives = 1, size = 0.50 },
  beetle = { name = "BEETLE", hp = 60,  speed = 0.8,  armor = 6, reward = 10, lives = 2, size = 0.78 },
  moth   = { name = "MOTH",   hp = 28,  speed = 1.05, armor = 0, reward = 7,  lives = 1, size = 0.80, flies = true },
  queen  = { name = "QUEEN",  hp = 700, speed = 0.55, armor = 3, reward = 80, lives = 5, size = 1.1,
             brood = { "mite", 6 } },   -- quando muore libera i piccoli
}

-- ---------------------------------------------------------
-- Le ondate: gruppi { chi, quanti, ogni quanto, dopo quanto }.
-- Uguali in tutte le mappe; la vita cresce con hpScale.
-- ---------------------------------------------------------
S.WAVES = {
  { { "ant", 8, 1.0, 0 } },
  { { "ant", 12, 0.8, 0 } },
  { { "mite", 10, 0.5, 0 }, { "ant", 6, 0.9, 4 } },
  { { "beetle", 4, 2.0, 0 }, { "ant", 8, 0.8, 5 } },
  { { "moth", 6, 1.2, 0 }, { "ant", 8, 0.8, 4 } },
  { { "mite", 22, 0.35, 0 } },
  { { "beetle", 8, 1.5, 0 }, { "mite", 8, 0.5, 6 } },
  { { "moth", 10, 0.9, 0 }, { "ant", 14, 0.6, 3 } },
  { { "beetle", 8, 1.3, 0 }, { "moth", 6, 1.0, 5 }, { "ant", 10, 0.6, 9 } },
  { { "queen", 1, 1, 0 }, { "ant", 12, 0.8, 3 } },
  { { "mite", 24, 0.3, 0 }, { "moth", 8, 0.8, 4 } },
  { { "beetle", 14, 1.0, 0 }, { "ant", 14, 0.5, 5 } },
  { { "moth", 18, 0.6, 0 }, { "mite", 12, 0.4, 5 } },
  { { "beetle", 16, 0.9, 0 }, { "mite", 20, 0.35, 5 }, { "moth", 8, 0.8, 9 } },
  { { "queen", 2, 6, 0 }, { "beetle", 8, 1.2, 4 }, { "mite", 16, 0.4, 8 } },
}

function S.hpScale(wave)
  local n = wave - 1
  return 1 + 0.10 * n + 0.028 * n * n
end

-- ---------------------------------------------------------
-- Le mappe. paths: i punti dove il sentiero svolta (colonna, riga);
-- il primo è fuori dal campo, l'ultimo è il CORE da difendere.
-- rocks: caselle dove non si costruisce. hp: moltiplica la vita.
-- ---------------------------------------------------------
S.MAPS = {
  { id = "garden", name = "GARDEN", hp = 0.75,
    paths = { { { 0, 2 }, { 11, 2 }, { 11, 5 }, { 3, 5 }, { 3, 8 }, { 12, 8 } } },
    rocks = { { 6, 3 }, { 7, 7 }, { 1, 6 }, { 13, 4 } } },
  { id = "crossing", name = "CROSSING", hp = 0.85,
    paths = { { { 0, 5 }, { 10, 5 }, { 10, 2 }, { 5, 2 }, { 5, 8 }, { 12, 8 } } },
    rocks = { { 4, 4 }, { 8, 3 }, { 9, 7 }, { 12, 4 }, { 2, 8 } } },
  { id = "gates", name = "TWO GATES", hp = 0.85,
    paths = { { { 0, 2 }, { 4, 2 }, { 4, 5 }, { 9, 5 }, { 9, 2 }, { 12, 2 }, { 12, 8 } },
              { { 0, 8 }, { 4, 8 }, { 4, 5 }, { 9, 5 }, { 9, 2 }, { 12, 2 }, { 12, 8 } } },
    rocks = { { 2, 5 }, { 7, 3 }, { 10, 7 }, { 6, 8 } } },
}
S.DEFAULT_MAP = 1

S.SPEEDS = { 1, 2, 3 }   -- velocità del gioco (tasto F)
S.OVER_TIME = 1.2        -- prima di accettare "nuova partita"
S.DEMO_PAUSE = 5

return S
