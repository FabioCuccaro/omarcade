-- =========================================================
-- games/2048/scores.lua – il record di 2048
-- Come games/mines/scores.lua: un file di testo nella cartella
-- dei salvataggi (love.filesystem scrive solo lì).
--   2048-record.txt
--     best 12840
--     tile 1024
-- best = punteggio migliore, tile = tessera più grande mai fatta.
-- =========================================================

local Save = require("core.save")
local M = {}

local FILE = "2048-record.txt"

M.best = 0
M.tile = 0

function M.load()
  M.best, M.tile = 0, 0
  if not love.filesystem.getInfo(FILE) then return end
  for line in love.filesystem.lines(FILE) do
    local key, value = line:match("^(%w+)%s+(%d+)")
    if key == "best" then M.best = tonumber(value) end
    if key == "tile" then M.tile = tonumber(value) end
  end
end

local function save()
  Save.write(FILE, string.format("best %d\ntile %d\n", M.best, M.tile))
end

-- ---------------------------------------------------------
-- A fine partita (e anche durante, così un crash non perde nulla):
-- restituisce true se il punteggio è un nuovo record.
-- ---------------------------------------------------------
function M.submit(score, tile)
  local isRecord = score > M.best
  if isRecord then M.best = score end
  local bigger = tile > M.tile
  if bigger then M.tile = tile end
  if isRecord or bigger then save() end
  return isRecord
end

return M
