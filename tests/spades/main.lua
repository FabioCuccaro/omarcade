-- tests/spades – le regole di spades e partite giocate dal computer
--   love tests/spades
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.spades.logic")
local ok = true
local function check(cond, msg)
  if not cond then ok = false; print("FAIL: " .. msg) else print("ok   " .. msg) end
end
local rng = love.math.newRandomGenerator(5)
local function shuffle(d)
  for i = #d, 2, -1 do local j = rng:random(i); d[i], d[j] = d[j], d[i] end
end
local function random(n) return rng:random(n) end
local function H(list) local h = {} for i, c in ipairs(list) do h[i] = { r = c[1], s = c[2] } end return h end
function love.load()
  local trick = { { p = 1, card = { r = 1, s = 1 } }, { p = 2, card = { r = 2, s = 3 } }, { p = 3, card = { r = 5, s = 1 } } }
  check(Logic.winning(trick).p == 2, "a small spade beats the ace")
  local g = Logic.newRound(1, shuffle)
  g.bids, g.won = { 4, 0, 3, 5 }, { 5, 1, 4, 3 }
  local bags = { 9, 0 }
  local pts = Logic.score(g, bags)
  check(pts[1] == 70 + 2 - 100 and bags[1] == 1, "bags: ten of them cost 100")
  check(pts[2] == -100 - 50, "nil broken and contract missed")
  check(Logic.winner({ 260, 100 }, 250) == 1 and not Logic.winner({ 200, 100 }, 250), "game end")
  local made, total, bid = 0, 0, 0
  for n = 1, 300 do
    g = Logic.newRound(n, shuffle)
    for _ = 1, 4 do assert(Logic.bid(g, Logic.guess(g.hands[g.turn]))) end
    for _ = 1, 13 do
      for _ = 1, 4 do assert(Logic.play(g, g.turn, Logic.choose(g, g.turn))) end
      Logic.collect(g)
    end
    for t = 1, 2 do
      total = total + 1
      local b = g.bids[t] + g.bids[t + 2]
      bid = bid + b
      if g.won[t] + g.won[t + 2] >= b then made = made + 1 end
    end
  end
  print(string.format("pairs make the bid %d%% of the time, average bid %.1f", 100 * made / total, bid / total))
  check(made / total > 0.55, "the computer bids sensibly")
  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
