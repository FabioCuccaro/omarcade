-- tests/pyramid – le regole di pyramid e partite intere giocate dal computer
--   love tests/pyramid
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.pyramid.logic")
local ok = true
local function check(cond, msg)
  if not cond then ok = false; print("FAIL: " .. msg) else print("ok   " .. msg) end
end
local rng = love.math.newRandomGenerator(5)
local function shuffle(d)
  for i = #d, 2, -1 do local j = rng:random(i); d[i], d[j] = d[j], d[i] end
end
function love.load()
  local g = Logic.new(3, shuffle)
  check(#g.stock == 24 and g.pyr[28], "28 in the pyramid, 24 in the stock")
  check(Logic.free(g, 28) and not Logic.free(g, 1), "only the bottom row is free")
  g.pyr[22], g.pyr[23], g.pyr[24] = { r = 13, s = 1 }, { r = 6, s = 1 }, { r = 7, s = 2 }
  check(Logic.remove(g, 22), "a king goes alone")
  check(Logic.remove(g, 23, 24), "6 + 7 = 13")
  check(not Logic.remove(g, 25, 25), "not the same card twice")
  local passes = 0
  while Logic.draw(g) do passes = passes + 1 end
  check(g.pass == 3 and passes == 24 * 3 + 2, "three passes")
  local wins = 0
  for _ = 1, 200 do
    g = Logic.new(3, shuffle)
    for _ = 1, 300 do
      local m = Logic.best(g)
      if m then assert(Logic.remove(g, m.a, m.b)) elseif not Logic.draw(g) then break end
    end
    if Logic.won(g) then wins = wins + 1 else assert(Logic.stuck(g)) end
  end
  print("computer clears " .. wins .. " / 200")
  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
