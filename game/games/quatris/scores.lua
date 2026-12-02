-- =========================================================
-- games/quatris/scores.lua – i record di Quatris
-- Come games/snake/scores.lua: un file di testo nella cartella
-- dei salvataggi (love.filesystem scrive solo lì).
--   quatris-record.txt
--     best 48210
--     lines 112
--     level 12
-- Punteggio migliore, più righe e livello più alto (anche di
-- partite diverse: ognuno è un record a sé).
-- =========================================================

local Save = require("core.save")
local M = {}

local FILE = "quatris-record.txt"

M.best, M.lines, M.level = 0, 0, 0

function M.load()
  M.best, M.lines, M.level = 0, 0, 0
  if not love.filesystem.getInfo(FILE) then return end
  for line in love.filesystem.lines(FILE) do
    local k, v = line:match("^(%a+)%s+(%d+)")
    if k == "best" or k == "lines" or k == "level" then M[k] = tonumber(v) end
  end
end

local function save()
  Save.write(FILE, string.format("best %d\nlines %d\nlevel %d\n", M.best, M.lines, M.level))
end

-- ---------------------------------------------------------
-- A fine partita: restituisce true se il punteggio è un nuovo record.
-- ---------------------------------------------------------
function M.submit(score, lines, level)
  local isRecord = score > M.best
  local changed = isRecord or lines > M.lines or level > M.level
  M.best = math.max(M.best, score)
  M.lines = math.max(M.lines, lines)
  M.level = math.max(M.level, level)
  if changed then save() end
  return isRecord
end

return M
