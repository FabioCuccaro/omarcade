-- =========================================================
-- games/freecell/scores.lua – i record di FreeCell
-- freecell-record.txt (core/levelscores.lua): played, won, streak,
-- bestStreak, time (secondi, il più basso), moves (il più basso).
-- =========================================================
local M = require("core.levelscores").new("freecell-record.txt")

function M.clock(seconds)
  seconds = math.floor(seconds)
  return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
end

return M
