-- =========================================================
-- games/sudoku/scores.lua – i record di SUDOKU e lo schema a metà
--   sudoku-record.txt (core/levelscores.lua), una riga per chiave:
--     easy-solved, easy-time (secondi, solo senza aiuti)
--     (e lo stesso per normal e hard)
--   sudoku-save.txt: lo schema lasciato a metà, 4 righe:
--     livello secondi aiuti / indizi / cifre / appunti
-- =========================================================

local Save  = require("core.save")
local Logic = require("games.sudoku.logic")

local M = require("core.levelscores").new("sudoku-record.txt")

local FILE = "sudoku-save.txt"

function M.saveGame(g, level, time, hints)
  Save.write(FILE, string.format("%d %d %d\n%s\n", level, math.floor(time), hints, Logic.encode(g)))
end

function M.clearGame()
  if love.filesystem.getInfo(FILE) then love.filesystem.remove(FILE) end
end

-- { g, level, time, hints } oppure nil (niente file, o rovinato)
function M.loadGame()
  if not love.filesystem.getInfo(FILE) then return nil end
  local text = love.filesystem.read(FILE)
  if not text then return nil end
  local level, time, hints, p, c, n = text:match("^(%d+) (%d+) (%d+)\n(%d+)\n(%d+)\n([%d,]+)")
  level = tonumber(level)
  if not level or level < 1 or level > #Logic.CLUES then return nil end
  local g = Logic.decode(p, c, n)
  if not g then return nil end
  return { g = g, level = level, time = tonumber(time), hints = tonumber(hints) }
end

return M
