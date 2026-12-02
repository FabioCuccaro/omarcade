-- =========================================================
-- games/simon/scores.lua – i record di Simon
-- Come games/snake/scores.lua: un file di testo nella cartella
-- dei salvataggi (love.filesystem scrive solo lì).
--   simon-record.txt
--     slow 14 6
--     normal 9 12
--     fast 5 3
-- Una riga per velocità: sequenza più lunga ripetuta e partite giocate.
-- =========================================================

local Save = require("core.save")
local M = {}

local FILE = "simon-record.txt"
local IDS = { "slow", "normal", "fast" }

M.best   = {}
M.played = {}

local function reset()
  for _, id in ipairs(IDS) do M.best[id], M.played[id] = 0, 0 end
end
reset()

function M.load()
  reset()
  if not love.filesystem.getInfo(FILE) then return end
  for line in love.filesystem.lines(FILE) do
    local id, best, played = line:match("^(%a+)%s+(%d+)%s*(%d*)")
    if id and M.best[id] then
      M.best[id] = tonumber(best)
      M.played[id] = tonumber(played) or 0
    end
  end
end

local function save()
  local out = {}
  for _, id in ipairs(IDS) do
    out[#out + 1] = string.format("%s %d %d\n", id, M.best[id], M.played[id])
  end
  Save.write(FILE, table.concat(out))
end

-- ---------------------------------------------------------
-- A fine partita: restituisce true se la lunghezza è un nuovo record.
-- ---------------------------------------------------------
function M.submit(id, length)
  local isRecord = length > M.best[id]
  if isRecord then M.best[id] = length end
  M.played[id] = M.played[id] + 1
  save()
  return isRecord
end

return M
