-- =========================================================
-- games/delve/settings.lua – i numeri "di design" di DELVE
-- Tutto il bilanciamento sta qui: per provare un nemico più cattivo o
-- una pozione più forte basta cambiare un numero (e poi lanciare
-- love tests/delve --sim, che fa giocare il computer centinaia di volte).
-- =========================================================
local S = {}

S.W, S.H = 23, 13          -- caselle di un piano
S.FLOORS = 6               -- l'amuleto è all'ultimo
S.SIGHT = 7                -- raggio della vista

S.LEVELS = {
  { id = "easy",   name = "EASY",   hp = 16, potions = 2 },
  { id = "normal", name = "NORMAL", hp = 12, potions = 1 },
  { id = "hard",   name = "HARD",   hp = 9,  potions = 0 },
}
S.DEFAULT_LEVEL = 2

-- ---------------------------------------------------------
-- I nemici. Nessun dado nei combattimenti: atk è il danno, sempre.
--   from   = primo piano dove compaiono · weight = quanto spesso
-- Il carattere (come si muovono) è in logic.lua, tabella BRAINS.
-- ---------------------------------------------------------
S.FOES = {
  rat    = { name = "RAT",    hp = 3, atk = 1, xp = 1, from = 1, to = 3, weight = 5, tip = "RUNS AT YOU" },
  bat    = { name = "BAT",    hp = 2, atk = 1, xp = 1, from = 1, to = 4, weight = 3, tip = "FLIES AT RANDOM" },
  slime  = { name = "SLIME",  hp = 4, atk = 1, xp = 1, from = 2, to = 6, weight = 3, tip = "SPLITS WHEN HIT" },
  goblin = { name = "GOBLIN", hp = 5, atk = 3, xp = 2, from = 2, to = 6, weight = 3, tip = "RUNS AT YOU" },
  archer = { name = "ARCHER", hp = 4, atk = 3, xp = 3, from = 3, to = 6, weight = 3, tip = "AIMS, THEN SHOOTS" },
  ogre   = { name = "OGRE",   hp = 10, atk = 5, xp = 5, from = 4, to = 6, weight = 2, tip = "WINDS UP, STEP AWAY" },
  ghost  = { name = "GHOST",  hp = 4, atk = 3, xp = 3, from = 5, to = 6, weight = 3, tip = "GOES THROUGH WALLS" },
}
S.FOE_ORDER = { "rat", "bat", "slime", "goblin", "archer", "ogre", "ghost" }
S.NOISE = 6                            -- un colpo sveglia chi dorme fin qui (passi)
S.FOE_COUNT = { 5, 6, 8, 9, 10, 10 }     -- per piano
S.ASLEEP = 0.5                         -- quanti dormono all'inizio

-- ---------------------------------------------------------
-- Gli oggetti. slot = va nella borsa (si usa quando si vuole);
-- gli altri hanno effetto appena raccolti.
-- ---------------------------------------------------------
S.ITEMS = {
  potion = { name = "POTION", slot = true, weight = 3, tip = "HEALS 5" },
  fire   = { name = "FIRE",   slot = true, weight = 2, tip = "3 DAMAGE TO ALL IN SIGHT" },
  freeze = { name = "FREEZE", slot = true, weight = 2, tip = "STOPS ALL IN SIGHT, 4 TURNS" },
  blink  = { name = "BLINK",  slot = true, weight = 2, tip = "JUMPS FAR AWAY" },
  knife  = { name = "KNIFE",  slot = true, weight = 3, tip = "4 DAMAGE TO THE NEAREST" },
  sword  = { name = "SWORD",  tip = "+1 ATTACK" },
  shield = { name = "SHIELD", tip = "+1 DEFENSE" },
  gold   = { name = "GOLD" },
  amulet = { name = "AMULET" },
}
S.ITEM_ORDER = { "potion", "fire", "freeze", "blink", "knife" }
S.ITEM_COUNT = 2                       -- a caso, per piano
S.POTION_FLOORS = { [2] = true, [4] = true, [6] = true }   -- qui una pozione c'è di sicuro
S.GOLD_COUNT = 3
S.GEAR = { [2] = "sword", [4] = "shield" }  -- sempre su quel piano
S.BAG = 4

S.HEAL, S.FIRE, S.KNIFE, S.FREEZE = 5, 3, 4, 4

-- ---------------------------------------------------------
-- I livelli: esperienza totale per salire, poi si sceglie 1 di 3
-- ---------------------------------------------------------
S.XP = { 5, 14, 28, 46, 68, 94, 124 }
S.PERKS = {
  tough    = { name = "TOUGH",    text = "+3 health, now and forever", max = 3 },
  sharp    = { name = "SHARP",    text = "+1 attack", max = 2 },
  sweep    = { name = "SWEEP",    text = "Hit every enemy next to you", max = 1 },
  thorns   = { name = "THORNS",   text = "Who hits you up close takes 1", max = 1 },
  leech    = { name = "LEECH",    text = "Heal 1 every 2 kills", max = 1 },
  charge   = { name = "CHARGE",   text = "+2 damage after a step forward", max = 1 },
  pockets  = { name = "POCKETS",  text = "+2 slots in the bag", max = 1 },
  scout    = { name = "SCOUT",    text = "See stairs and items on arrival", max = 1 },
}
S.PERK_ORDER = { "tough", "sharp", "sweep", "thorns", "leech", "charge", "pockets", "scout" }

S.POINTS = { gold = 10, xp = 10, floor = 100, win = 1000 }

-- ---------------------------------------------------------
-- Schermo
-- ---------------------------------------------------------
S.CELL = 26
S.SIDE_W = 140
S.VIEW_TALL = { 13, 11 }   -- in verticale si vede un pezzo di mappa
S.SIDE_H_TALL = 268
S.STEP_TIME = 0.09         -- un passo
S.AUTO_STEP = 0.075        -- un passo quando cammina da solo
S.REPEAT_DELAY, S.REPEAT_STEP = 0.24, 0.11
S.SWIPE_MIN = 26
S.OVER_TIME = 0.7
S.DEMO_STEP = 0.16
S.DEMO_PAUSE = 4
S.SAVE_EVERY = 10          -- turni tra un salvataggio e l'altro

return S
