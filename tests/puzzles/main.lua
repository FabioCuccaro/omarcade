-- =========================================================
-- tests/puzzles – i rompicapo costruiti su core/puzzle.lua
-- Per ogni gioco e ogni livello: all'inizio non è risolto, e le mosse
-- di Logic.step() (quelle della demo e di HINT) lo risolvono.
--   love tests/puzzles            tutti
--   love tests/puzzles nonogram   uno solo
-- =========================================================
package.path = "./game/?.lua;" .. package.path

local ALL = { "nonogram", "triplet", "links", "pipes", "hangman", "kakuro", "hanoi", "pegs" }

function love.load(args)
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
    return cond
  end
  local list = (args[1] and args[1] ~= "") and { args[1] } or ALL
  for _, id in ipairs(list) do
    local Logic = require("games." .. id .. ".logic")
    local t0 = os.clock()
    for level = 1, Logic.LEVELS do
      local s = Logic.load(level)
      check(not Logic.solved(s), id .. " " .. level .. ": già risolto")
      local n = 0
      while not Logic.solved(s) and n < 5000 and Logic.step(s) do n = n + 1 end
      check(Logic.solved(s), id .. " " .. level .. ": non si risolve (" .. n .. " mosse)")
    end
    if Logic.test then Logic.test(check) end
    print(string.format("  %s: %d livelli, %.1f s", id, Logic.LEVELS, os.clock() - t0))
  end
  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
