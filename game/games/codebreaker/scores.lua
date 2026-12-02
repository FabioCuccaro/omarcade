-- =========================================================
-- games/codebreaker/scores.lua – i record di Codebreaker
--   codebreaker-record.txt
--     easy 12 10 4
--     normal 5 3 6
--     hard 0 0 0
-- Una riga per livello: partite giocate, vinte, e il minimo di
-- tentativi con cui hai trovato il codice (0 = mai). La demo non conta.
-- =========================================================

local Save = require("core.save")
local M = {}

local FILE = "codebreaker-record.txt"
local IDS = { "easy", "normal", "hard" }

M.stats = {}

local function blank()
  for _, id in ipairs(IDS) do M.stats[id] = { played = 0, won = 0, best = 0 } end
end
blank()

function M.load()
  blank()
  if not love.filesystem.getInfo(FILE) then return end
  for line in love.filesystem.lines(FILE) do
    local id, p, w, b = line:match("^(%a+)%s+(%d+)%s+(%d+)%s+(%d+)")
    if id and M.stats[id] then
      M.stats[id] = { played = tonumber(p), won = tonumber(w), best = tonumber(b) }
    end
  end
end

local function save()
  local out = {}
  for _, id in ipairs(IDS) do
    local s = M.stats[id]
    out[#out + 1] = string.format("%s %d %d %d", id, s.played, s.won, s.best)
  end
  Save.write(FILE, table.concat(out, "\n") .. "\n")
end

-- A fine partita. Restituisce true se i tentativi sono un nuovo record.
function M.submit(id, won, tries)
  local s = M.stats[id]
  if not s then return false end
  s.played = s.played + 1
  local record = false
  if won then
    s.won = s.won + 1
    record = s.best == 0 or tries < s.best
    if record then s.best = tries end
  end
  save()
  return record
end

return M
