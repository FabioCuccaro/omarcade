-- tests/videopoker – le regole di videopoker e partite giocate dal computer
--   love tests/videopoker
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.videopoker.logic")
local ok = true
local function check(cond, msg)
  if not cond then ok = false; print("FAIL: " .. msg) else print("ok   " .. msg) end
end
local rng = love.math.newRandomGenerator(5)
local function shuffle(d)
  for i = #d, 2, -1 do local j = rng:random(i); d[i], d[j] = d[j], d[i] end
end
local function random(n) return rng:random(n) end
function love.load()
  local function H(list) local h = {} for i, c in ipairs(list) do h[i] = { r = c[1], s = c[2] } end return h end
  check(Logic.rank(H({ { 1, 1 }, { 13, 1 }, { 12, 1 }, { 11, 1 }, { 10, 1 } })) == 1, "royal flush")
  check(Logic.rank(H({ { 11, 1 }, { 11, 2 }, { 2, 1 }, { 5, 3 }, { 9, 4 } })) == 9, "jacks pay")
  check(not Logic.rank(H({ { 10, 1 }, { 10, 2 }, { 2, 1 }, { 5, 3 }, { 9, 4 } })), "tens do not")
  check(Logic.rank(H({ { 1, 1 }, { 2, 2 }, { 3, 1 }, { 4, 3 }, { 5, 4 } })) == 6, "A to 5 straight")
  check(Logic.pay(1, 5) == 4000 and Logic.pay(4, 2) == 18, "paytable")
  local bet, back = 0, 0
  local g = Logic.new(1e9)
  for _ = 1, 600 do
    Logic.deal(g, shuffle)
    g.held = Logic.advise(g, random, 60)
    Logic.draw(g)
    bet, back = bet + g.bet, back + g.paid
  end
  print(string.format("computer gets back %.0f%%", 100 * back / bet))
  check(back / bet > 0.75, "the advice is reasonable")
  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
