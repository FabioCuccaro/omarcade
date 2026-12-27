-- =========================================================
-- games/gambit/scores.lua – i record di Gambit Run
--   gambit-record.txt
--     rush 340 17 6
--     calm 120 9 2
-- Una riga per modo: punti migliori, più ostacoli superati, partite.
-- La demo non conta.
-- =========================================================

local Save = require("core.save")
local M = {}

local FILE = "gambit-record.txt"
local IDS = { "rush", "calm" }

M.stats = {}

local function blank()
  for _, id in ipairs(IDS) do M.stats[id] = { best = 0, passed = 0, played = 0 } end
end
blank()

function M.load()
  blank()
  if not love.filesystem.getInfo(FILE) then return end
  for line in love.filesystem.lines(FILE) do
    local id, b, o, p = line:match("^(%a+)%s+(%d+)%s+(%d+)%s+(%d+)")
    if id and M.stats[id] then
      M.stats[id] = { best = tonumber(b), passed = tonumber(o), played = tonumber(p) }
    end
  end
end

-- A fine partita. Restituisce true se i punti sono un nuovo record.
function M.submit(id, points, passed)
  local s = M.stats[id]
  local record = points > s.best
  s.best = math.max(s.best, points)
  s.passed = math.max(s.passed, passed)
  s.played = s.played + 1
  local out = {}
  for _, k in ipairs(IDS) do
    local v = M.stats[k]
    out[#out + 1] = string.format("%s %d %d %d", k, v.best, v.passed, v.played)
  end
  Save.write(FILE, table.concat(out, "\n") .. "\n")
  return record
end

return M
