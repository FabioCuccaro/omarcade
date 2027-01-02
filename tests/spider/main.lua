-- tests/spider – le regole di spider e partite intere giocate dal computer
--   love tests/spider
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.spider.logic")
local ok = true
local function check(cond, msg)
  if not cond then ok = false; print("FAIL: " .. msg) else print("ok   " .. msg) end
end
local rng = love.math.newRandomGenerator(5)
local function shuffle(d)
  for i = #d, 2, -1 do local j = rng:random(i); d[i], d[j] = d[j], d[i] end
end
function love.load()
  local g = Logic.new(4, shuffle)
  local n = 0
  for c = 1, 10 do n = n + #g.cols[c] end
  check(n == 54 and #g.stock == 50, "54 on the table, 50 in the stock")
  local function C(r, s) return { r = r, s = s or 3, up = true } end
  g.cols[1] = { C(9), C(8), C(7, 1) }
  g.cols[2] = { C(9, 1) }
  check(not Logic.movable(g, 1, 1), "mixed suits do not move together")
  check(Logic.movable(g, 1, 3) and not Logic.movable(g, 1, 2), "only the top run moves")
  g.cols[1] = { C(9), C(8) }
  g.cols[3] = { C(10) }
  check(Logic.move(g, 1, 1, 3) and #g.cols[3] == 3, "a run moves on a card one higher")
  local run = {}
  for r = 13, 2, -1 do run[#run + 1] = C(r) end
  g.cols[4], g.cols[5] = run, { C(1) }
  check(Logic.move(g, 5, 1, 4) and #g.done == 1 and #g.cols[4] == 0, "a full run leaves the table")
  check(not Logic.deal(g), "no deal with an empty column")
  local wins = 0
  for _ = 1, 10 do
    g = Logic.new(1, shuffle)
    local seen = {}
    for _ = 1, 1500 do
      seen[Logic.key(g)] = true
      local m = Logic.best(g, seen)
      if m then Logic.move(g, m.from, m.index, m.to)
      elseif Logic.deal(g) then seen = {} else break end
      if Logic.won(g) then wins = wins + 1 break end
    end
    local total = #g.stock + #g.done * 13
    for c = 1, 10 do total = total + #g.cols[c] end
    assert(total == 104)
  end
  print("1 suit, computer wins " .. wins .. " / 10")
  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
