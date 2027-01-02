-- tests/ginrummy – le regole di ginrummy e partite giocate dal computer
--   love tests/ginrummy
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.ginrummy.logic")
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
  -- il 5 di cuori sta meglio nella scala che nel tris
  local dead = Logic.deadwood(H({ { 3, 1 }, { 4, 1 }, { 5, 1 }, { 5, 2 }, { 5, 3 }, { 5, 4 }, { 13, 1 } }))
  check(dead == 10, "a card goes where it helps most")
  check(Logic.deadwood(H({ { 12, 1 }, { 13, 1 }, { 1, 1 } })) == 21, "no round-the-corner runs")
  local g = Logic.newRound(1, shuffle)
  g.hands[1] = H({ { 2, 1 }, { 3, 1 }, { 4, 1 }, { 7, 1 }, { 7, 2 }, { 7, 3 }, { 9, 4 }, { 10, 4 }, { 11, 4 }, { 1, 2 } })
  g.hands[2] = H({ { 5, 1 }, { 7, 4 }, { 12, 4 }, { 2, 2 }, { 4, 3 }, { 6, 2 }, { 8, 3 }, { 10, 2 }, { 13, 3 }, { 13, 2 } })
  g.turn, g.phase = 1, "draw"
  Logic.draw(g, false)
  check(Logic.discard(g, 11, true), "knock with 1 point")
  check(g.over.kind == "KNOCK" and g.over.laid == 3, "the other player lays off 5, 7 and queen")
  local score, hands, draws = { 0, 0 }, 0, 0
  for n = 1, 150 do
    g = Logic.newRound(n, shuffle)
    for _ = 1, 200 do
      local level = g.turn == 1 and 2 or 1
      if g.phase == "draw" then assert(Logic.draw(g, Logic.wantsPile(g, level, random)))
      else
        local i, knock = Logic.choose(g, level, random)
        assert(Logic.discard(g, i, knock))
      end
      if g.over then break end
    end
    assert(g.over, "hand does not end")
    if g.over.winner then score[g.over.winner] = score[g.over.winner] + g.over.points else draws = draws + 1 end
  end
  print(string.format("NORMAL %d, EASY %d points, %d hands void", score[1], score[2], draws))
  check(score[1] > score[2], "NORMAL beats EASY")
  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
