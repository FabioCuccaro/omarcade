-- =========================================================
-- games/delve/scores.lua – i record di DELVE
-- delve-record.txt (core/levelscores.lua), una riga per chiave:
--   normal-runs, normal-wins, normal-score, normal-floor
-- (e lo stesso per easy e hard)
-- =========================================================
local M = require("core.levelscores").new("delve-record.txt")

-- Una partita finita: conta, e tiene i massimi. true se è record di punti
function M.finish(level, score, floor, won)
  local b = M.best
  b[level .. "-runs"] = (b[level .. "-runs"] or 0) + 1
  if won then b[level .. "-wins"] = (b[level .. "-wins"] or 0) + 1 end
  b[level .. "-floor"] = math.max(b[level .. "-floor"] or 0, floor)
  local record = score > (b[level .. "-score"] or 0)
  M.set(level .. "-score", math.max(score, b[level .. "-score"] or 0))   -- scrive tutto
  return record
end

return M
