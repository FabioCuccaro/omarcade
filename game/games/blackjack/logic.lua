-- =========================================================
-- games/blackjack/logic.lua – le regole del Blackjack
-- Niente disegno e niente tasti: solo dati (tests/blackjack).
--   sabot di 6 mazzi, si rimescola quando ne resta un quarto
--   il banco sta fermo su ogni 17 (anche "soft"), controlla subito
--   se ha blackjack (con A o 10 scoperto)
--   blackjack paga 3:2, raddoppio su due carte qualsiasi (anche
--   dopo uno split), split fino a 4 mani; due assi divisi prendono
--   una carta sola ciascuno. Niente assicurazione.
-- Una carta è { r = 1..13, s = 1..4 } (core/cards.lua).
-- Una mano: { cards = {...}, bet, doubled, split, done }
-- =========================================================

local M = {}

M.DECKS = 6
M.MAX_HANDS = 4

-- Il valore di una carta: A = 1 (o 11, vedi total), figure = 10
function M.points(c) return math.min(10, c.r) end

-- Totale della mano e se è "soft" (un asso conta 11)
function M.total(cards)
  local t, aces = 0, 0
  for _, c in ipairs(cards) do
    t = t + M.points(c)
    if c.r == 1 then aces = aces + 1 end
  end
  if aces > 0 and t + 10 <= 21 then return t + 10, true end
  return t, false
end

function M.blackjack(hand)
  return #hand.cards == 2 and not hand.split and M.total(hand.cards) == 21
end

function M.bust(cards) return (M.total(cards)) > 21 end

-- ---------------------------------------------------------
-- Il sabot. rng: un love.math RandomGenerator (o nil)
-- ---------------------------------------------------------
function M.newShoe(rng)
  local shoe = { cards = {}, rng = rng or love.math.newRandomGenerator(os.time()) }
  M.shuffle(shoe)
  return shoe
end

function M.shuffle(shoe)
  local cards = {}
  for _ = 1, M.DECKS do
    for s = 1, 4 do for r = 1, 13 do cards[#cards + 1] = { r = r, s = s } end end
  end
  for i = #cards, 2, -1 do
    local j = shoe.rng:random(i)
    cards[i], cards[j] = cards[j], cards[i]
  end
  shoe.cards = cards
end

function M.needsShuffle(shoe) return #shoe.cards < M.DECKS * 13 end

function M.draw(shoe)
  if #shoe.cards == 0 then M.shuffle(shoe) end
  return table.remove(shoe.cards)
end

-- ---------------------------------------------------------
-- Che cosa si può fare
-- ---------------------------------------------------------
function M.canHit(hand)
  return not hand.done and (M.total(hand.cards)) < 21
end

function M.canDouble(hand, bank)
  return not hand.done and #hand.cards == 2 and bank >= hand.bet
end

function M.canSplit(hand, hands, bank)
  return not hand.done and #hand.cards == 2 and #hands < M.MAX_HANDS and bank >= hand.bet
    and M.points(hand.cards[1]) == M.points(hand.cards[2])
end

-- Il banco tira sotto 17, sta da 17 in su (soft 17 compreso)
function M.dealerHits(cards) return (M.total(cards)) < 17 end

-- Il banco controlla subito il blackjack se mostra A o un 10
function M.dealerPeeks(up) return up.r == 1 or M.points(up) == 10 end

-- ---------------------------------------------------------
-- Il risultato di una mano contro il banco.
-- Restituisce l'esito e quanto torna al giocatore (puntata compresa):
--   "blackjack" 2.5x · "win" 2x · "push" 1x · "lose" / "bust" 0
-- ---------------------------------------------------------
function M.settle(hand, dealer)
  local p = M.total(hand.cards)
  local d = M.total(dealer)
  local dealerBJ = #dealer == 2 and d == 21
  if p > 21 then return "bust", 0 end
  if M.blackjack(hand) then
    if dealerBJ then return "push", hand.bet end
    return "blackjack", math.floor(hand.bet * 2.5)
  end
  if dealerBJ then return "lose", 0 end
  if d > 21 or p > d then return "win", hand.bet * 2 end
  if p == d then return "push", hand.bet end
  return "lose", 0
end

-- ---------------------------------------------------------
-- La "strategia di base" (6 mazzi, banco fermo su soft 17,
-- raddoppio dopo split): la mossa giusta in media. La usano il
-- suggerimento (TIP) e la demo.
--   up = carta scoperta del banco. Restituisce
--   "hit" | "stand" | "double" | "split"
-- ---------------------------------------------------------
local function upValue(up) return up.r == 1 and 11 or M.points(up) end

local function between(v, a, b) return v >= a and v <= b end

function M.strategy(hand, up, hands, bank)
  local d = upValue(up)
  local cards = hand.cards
  local can2 = M.canDouble(hand, bank)
  local function dbl(fallback) return can2 and "double" or fallback end
  if M.canSplit(hand, hands or { hand }, bank) then
    local p = M.points(cards[1])
    if cards[1].r == 1 or p == 8 then return "split" end
    if p == 9 and (between(d, 2, 6) or d == 8 or d == 9) then return "split" end
    if p == 7 and between(d, 2, 7) then return "split" end
    if p == 6 and between(d, 2, 6) then return "split" end
    if p == 4 and between(d, 5, 6) then return "split" end
    if (p == 2 or p == 3) and between(d, 2, 7) then return "split" end
  end
  local t, soft = M.total(cards)
  if soft then
    if t >= 19 then return "stand" end
    if t == 18 then
      if between(d, 3, 6) then return dbl("stand") end
      if d == 2 or d == 7 or d == 8 then return "stand" end
      return "hit"
    end
    if t == 17 and between(d, 3, 6) then return dbl("hit") end
    if (t == 15 or t == 16) and between(d, 4, 6) then return dbl("hit") end
    if (t == 13 or t == 14) and between(d, 5, 6) then return dbl("hit") end
    return "hit"
  end
  if t >= 17 then return "stand" end
  if t >= 13 then return d <= 6 and "stand" or "hit" end
  if t == 12 then return between(d, 4, 6) and "stand" or "hit" end
  if t == 11 then return d <= 10 and dbl("hit") or "hit" end
  if t == 10 then return d <= 9 and dbl("hit") or "hit" end
  if t == 9 then return between(d, 3, 6) and dbl("hit") or "hit" end
  return "hit"
end

return M
