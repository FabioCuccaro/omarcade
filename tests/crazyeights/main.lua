-- tests/crazyeights – le regole di crazyeights e partite giocate dal computer
--   love tests/crazyeights
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.crazyeights.logic")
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
  local g = Logic.newRound(1, shuffle)
  check(#g.hands[1] == 5 and #g.stock == 31 and Logic.top(g).r ~= 8, "5 cards each, no 8 on top")
  g.pile = { { r = 4, s = 1 } }; g.suit = 1
  check(Logic.fits(g, { r = 4, s = 2 }) and Logic.fits(g, { r = 9, s = 1 }) and Logic.fits(g, { r = 8, s = 4 })
    and not Logic.fits(g, { r = 9, s = 2 }), "suit, number or eight")
  g.hands[1] = { { r = 8, s = 4 }, { r = 2, s = 2 } }; g.turn = 1
  check(not Logic.play(g, 1, 1), "an eight needs a suit")
  check(Logic.play(g, 1, 1, 2) and g.suit == 2 and g.turn == 2, "the eight changes the suit")
  local wins = { 0, 0, 0, 0 }
  for n = 1, 4000 do
    g = Logic.newRound(n, shuffle)
    for _ = 1, 2000 do
      local p = g.turn
      local i, s = Logic.choose(g, p, p == 1 and 2 or 1, random)
      if i then assert(Logic.play(g, p, i, g.hands[p][i].r == 8 and s or nil)) else assert(Logic.draw(g, p)) end
      if g.winner then break end
    end
    assert(g.winner, "hand does not end")
    if g.winner > 0 then wins[g.winner] = wins[g.winner] + g.gain end
  end
  print("points, NORMAL vs three EASY: " .. table.concat(wins, " "))
  check(wins[1] > (wins[2] + wins[3] + wins[4]) / 3 * 1.08, "NORMAL beats EASY")
  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
