-- =========================================================
-- games/invaders/scores.lua – i record di Invaders
-- Come gli altri giochi: un file di testo nella cartella dei
-- salvataggi (love.filesystem scrive solo lì).
--   invaders-record.txt
--     slow 12450 5 8
--     normal 8030 3 4
--     fast 0 0 0
-- Una riga per velocità degli alieni: punti migliori, ondata più alta
-- raggiunto e partite giocate. La demo non conta.
-- =========================================================

local Save = require("core.save")
local M = {}

local FILE = "invaders-record.txt"
local IDS = { "slow", "normal", "fast" }

M.stats = {}

local function blank()
  for _, id in ipairs(IDS) do M.stats[id] = { best = 0, stage = 0, played = 0 } end
end
blank()

function M.load()
  blank()
  if not love.filesystem.getInfo(FILE) then return end
  for line in love.filesystem.lines(FILE) do
    local id, b, s, p = line:match("^(%a+)%s+(%d+)%s+(%d+)%s+(%d+)")
    if id and M.stats[id] then
      M.stats[id] = { best = tonumber(b), stage = tonumber(s), played = tonumber(p) }
    end
  end
end

local function save()
  local out = {}
  for _, id in ipairs(IDS) do
    local s = M.stats[id]
    out[#out + 1] = string.format("%s %d %d %d", id, s.best, s.stage, s.played)
  end
  Save.write(FILE, table.concat(out, "\n") .. "\n")
end

-- ---------------------------------------------------------
-- A fine partita. Restituisce true se i punti sono un nuovo record.
-- ---------------------------------------------------------
function M.submit(id, score, stage)
  local s = M.stats[id]
  if not s then return false end
  local record = score > s.best
  if record then s.best = score end
  s.stage = math.max(s.stage, stage)
  s.played = s.played + 1
  save()
  return record
end

return M
