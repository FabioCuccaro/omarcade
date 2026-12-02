-- =========================================================
-- games/flap/scores.lua – i record di Flap
-- Come gli altri giochi: un file di testo nella cartella dei
-- salvataggi (love.filesystem scrive solo lì).
--   flap-record.txt
--     slow 31 12
--     normal 18 40
--     fast 0 0
-- Una riga per velocità: porte migliori e partite giocate.
-- =========================================================

local Save = require("core.save")
local M = {}

local FILE = "flap-record.txt"
local IDS = { "slow", "normal", "fast" }

M.best, M.played = {}, {}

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

-- A fine partita: true se le porte sono un nuovo record
function M.submit(id, gates)
  if not M.best[id] then return false end
  local isRecord = gates > M.best[id]
  if isRecord then M.best[id] = gates end
  M.played[id] = M.played[id] + 1
  save()
  return isRecord
end

return M
