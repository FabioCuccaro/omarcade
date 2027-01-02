-- =========================================================
-- games/videopoker/logic.lua – Video Poker "Jacks or Better"
--   Si punta da 1 a 5, arrivano 5 carte, si tengono quelle che si
--   vuole e le altre si cambiano una volta. Paga dalla coppia di J in
--   su (tabella 9/6). La scala reale con puntata 5 paga 4000.
--   Il valore della mano è quello di Hold'em (games/holdem/hands.lua).
-- Niente love.* qui dentro (tests/videopoker).
-- =========================================================
local Hands = require("games.holdem.hands")
local M = {}

M.START = 100

-- { nome, quanto paga per gettone }, dalla più alta
M.PAYS = {
  { "ROYAL FLUSH", 250 }, { "STRAIGHT FLUSH", 50 }, { "FOUR OF A KIND", 25 },
  { "FULL HOUSE", 9 }, { "FLUSH", 6 }, { "STRAIGHT", 4 }, { "THREE OF A KIND", 3 },
  { "TWO PAIR", 2 }, { "JACKS OR BETTER", 1 },
}
local ROW = { [8] = 2, [7] = 3, [6] = 4, [5] = 5, [4] = 6, [3] = 7, [2] = 8 }

-- La riga della tabella che la mano vince, o nil
function M.rank(cards)
  local score = Hands.score(cards)
  local cat = math.floor(score / 15 ^ 5)
  local high = math.floor(score / 15 ^ 4) % 15
  if cat == 8 and high == 14 then return 1 end
  if cat == 1 then return high >= 11 and 9 or nil end
  return ROW[cat]
end

function M.pay(row, bet)
  if not row then return 0 end
  if row == 1 and bet == 5 then return 4000 end
  return M.PAYS[row][2] * bet
end

local function deck(shuffle)
  local d = {}
  for s = 1, 4 do for r = 1, 13 do d[#d + 1] = { r = r, s = s, k = #d + 1 } end end
  shuffle(d)
  return d
end

function M.new(bank)
  return { bank = bank, bet = 5, hand = {}, held = {}, phase = "bet", round = 0 }
end

function M.deal(g, shuffle)
  if g.phase == "draw" or g.bank < 1 then return false end
  g.bet = math.min(g.bet, g.bank)
  g.bank = g.bank - g.bet
  g.round = g.round + 1
  g.deck = deck(shuffle)
  g.hand, g.held = {}, {}
  for i = 1, 5 do
    g.hand[i] = table.remove(g.deck)
    g.hand[i].k = g.round * 100 + g.hand[i].k    -- carte nuove: entrano dal mazzo
  end
  g.phase, g.row, g.paid = "draw", M.rank(g.hand), 0
  return true
end

function M.draw(g)
  if g.phase ~= "draw" then return false end
  for i = 1, 5 do
    if not g.held[i] then
      g.hand[i] = table.remove(g.deck)
      g.hand[i].k = g.round * 100 + g.hand[i].k
    end
  end
  g.row = M.rank(g.hand)
  g.paid = M.pay(g.row, g.bet)
  g.bank = g.bank + g.paid
  g.phase = "bet"
  return true
end

-- Le carte da tenere: per ognuna delle 32 scelte prova dei cambi a
-- caso e prende quella che in media paga di più
function M.advise(g, random, samples)
  local rest = g.deck
  local n = #rest
  local best, bestV
  local hand = {}
  for mask = 0, 31 do
    local total = 0
    for _ = 1, samples or 200 do
      local used = 0
      for i = 1, 5 do
        if math.floor(mask / 2 ^ (i - 1)) % 2 == 1 then hand[i] = g.hand[i]
        else
          -- scambio parziale: pesca senza ripetizioni
          used = used + 1
          local j = used - 1 + random(n - used + 1)
          rest[used], rest[j] = rest[j], rest[used]
          hand[i] = rest[used]
        end
      end
      total = total + M.pay(M.rank(hand), 5)
    end
    if not bestV or total > bestV then best, bestV = mask, total end
  end
  local held = {}
  for i = 1, 5 do held[i] = math.floor(best / 2 ^ (i - 1)) % 2 == 1 end
  return held
end

return M
