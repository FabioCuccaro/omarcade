-- tests/tripeaks – le regole di tripeaks e partite intere giocate dal computer
--   love tests/tripeaks
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.tripeaks.logic")
local ok = true
local function check(cond, msg)
  if not cond then ok = false; print("FAIL: " .. msg) else print("ok   " .. msg) end
end
local rng = love.math.newRandomGenerator(5)
local function shuffle(d)
  for i = #d, 2, -1 do local j = rng:random(i); d[i], d[j] = d[j], d[i] end
end
function love.load()
  local g = Logic.new(true, shuffle)
  check(#Logic.SPOT == 28 and #g.stock == 23 and #g.waste == 1, "28 + 23 + 1 cards")
  check(Logic.free(g, 19) and not Logic.free(g, 1), "only the bottom row is free")
  check(#Logic.COVER[1] == 2 and #Logic.COVER[10] == 2, "each card is covered by two")
  g.waste = { { r = 13, s = 1 } }
  g.peaks[19] = { r = 1, s = 1 }
  check(Logic.play(g, 19) and g.score == 1, "wrap: A on K")
  g.wrap = false
  g.peaks[20] = { r = 13, s = 2 }
  check(not Logic.play(g, 20), "no wrap: K not on A")
  local wins = 0
  for _ = 1, 200 do
    g = Logic.new(true, shuffle)
    for _ = 1, 100 do
      local i = Logic.best(g)
      if i then assert(Logic.play(g, i)) elseif not Logic.draw(g) then break end
    end
    if Logic.won(g) then wins = wins + 1 end
  end
  print("computer clears " .. wins .. " / 200")
  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
