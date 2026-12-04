-- =========================================================
-- tests/blackjack – prova automatica delle regole del Blackjack
-- (games/blackjack/logic.lua): totali, soft, blackjack, banco,
-- pagamenti, split/double, strategia di base, sabot.
-- Avvio dalla cartella della repo:  love tests/blackjack
-- =========================================================
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.blackjack.logic")

local function C(r) return { r = r, s = 1 } end
local function hand(...)
  local h = { cards = {}, bet = 10 }
  for _, r in ipairs({ ... }) do h.cards[#h.cards + 1] = C(r) end
  return h
end
local function cards(...) return hand(...).cards end

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) else print("ok   " .. msg) end
  end

  -- 1. Totali
  local t, soft = Logic.total(cards(1, 6))
  check(t == 17 and soft, "A+6 = soft 17")
  t, soft = Logic.total(cards(1, 6, 10))
  check(t == 17 and not soft, "A+6+10 = hard 17")
  check(Logic.total(cards(1, 1, 9)) == 21, "A+A+9 = 21")
  check(Logic.total(cards(13, 12, 2)) == 22 and Logic.bust(cards(13, 12, 2)), "K+Q+2 = 22, bust")
  check(Logic.blackjack(hand(1, 13)), "A+K is blackjack")
  local sp = hand(1, 13); sp.split = true
  check(not Logic.blackjack(sp), "A+K after a split is just 21")

  -- 2. Il banco
  check(Logic.dealerHits(cards(10, 6)), "dealer hits 16")
  check(not Logic.dealerHits(cards(1, 6)), "dealer stands on soft 17")
  check(Logic.dealerPeeks(C(1)) and Logic.dealerPeeks(C(12)) and not Logic.dealerPeeks(C(9)), "dealer peeks with A or 10")

  -- 3. Pagamenti (puntata 10)
  local function pay(h, d) local r, p = Logic.settle(h, cards(unpack(d))) return r, p end
  local r, p = pay(hand(1, 12), { 10, 9 })
  check(r == "blackjack" and p == 25, "blackjack pays 3:2")
  r, p = pay(hand(1, 12), { 1, 10 })
  check(r == "push" and p == 10, "blackjack against blackjack: push")
  r, p = pay(hand(10, 9), { 1, 13 })
  check(r == "lose" and p == 0, "19 loses to the dealer's blackjack")
  r, p = pay(hand(10, 9), { 10, 6, 8 })
  check(r == "win" and p == 20, "dealer busts: win 1:1")
  r, p = pay(hand(10, 8), { 10, 8 })
  check(r == "push" and p == 10, "18 against 18: push")
  r, p = pay(hand(10, 6, 9), { 10, 6, 8 })
  check(r == "bust" and p == 0, "player busts first and loses")

  -- 4. Split e double
  check(Logic.canSplit(hand(8, 8), { hand(8, 8) }, 100), "8-8 can be split")
  check(Logic.canSplit(hand(10, 13), { hand(10, 13) }, 100), "10-K can be split (same value)")
  check(not Logic.canSplit(hand(8, 8), { hand(8, 8) }, 5), "no split without chips")
  check(not Logic.canSplit(hand(8, 8), { 1, 2, 3, 4 }, 100), "at most four hands")
  check(Logic.canDouble(hand(5, 6), 10) and not Logic.canDouble(hand(5, 6, 2), 10), "double only on two cards")

  -- 5. Strategia di base
  local function S(h, up, bank) return Logic.strategy(h, C(up), { h }, bank or 1000) end
  check(S(hand(8, 8), 10) == "split", "8-8 against 10: split")
  check(S(hand(1, 1), 6) == "split", "A-A: split")
  check(S(hand(10, 10), 6) == "stand", "10-10: stand")
  check(S(hand(5, 6), 10) == "double", "11 against 10: double")
  check(S(hand(5, 6), 1) == "hit", "11 against A: hit")
  check(S(hand(5, 6), 10, 5) == "hit", "11 without chips to double: hit")
  check(S(hand(10, 2), 3) == "hit" and S(hand(10, 2), 4) == "stand", "12: hit against 3, stand against 4")
  check(S(hand(10, 6), 7) == "hit" and S(hand(10, 6), 6) == "stand", "16: hit against 7, stand against 6")
  check(S(hand(1, 7), 9) == "hit" and S(hand(1, 7), 4) == "double" and S(hand(1, 7), 8) == "stand", "soft 18")
  check(S(hand(10, 7), 1) == "stand", "hard 17 stands")

  -- 6. Sabot
  local shoe = Logic.newShoe(love.math.newRandomGenerator(3))
  check(#shoe.cards == 312, "six decks = 312 cards")
  local aces = 0
  for _, c in ipairs(shoe.cards) do if c.r == 1 then aces = aces + 1 end end
  check(aces == 24, "24 aces in the shoe")
  for _ = 1, 240 do Logic.draw(shoe) end
  check(Logic.needsShuffle(shoe), "reshuffle when a quarter is left")

  print(ok and "ALL TESTS PASSED" or "SOME TESTS FAILED")
  love.event.quit(ok and 0 or 1)
end
