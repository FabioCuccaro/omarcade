-- =========================================================
-- games/snake/scores.lua – i record di Snake
-- Come games/2048/scores.lua: un file di testo nella cartella
-- dei salvataggi (love.filesystem scrive solo lì).
--   snake-record.txt
--     walls 1240 38
--     wrap 860 31
-- Una riga per modalità: punteggio migliore e lunghezza massima.
-- =========================================================

local Save = require("core.save")
local M = {}

local FILE = "snake-record.txt"

-- M.best.walls, M.best.wrap = punti; M.len.* = lunghezza massima
M.best = { walls = 0, wrap = 0 }
M.len  = { walls = 0, wrap = 0 }

function M.load()
  M.best = { walls = 0, wrap = 0 }
  M.len  = { walls = 0, wrap = 0 }
  if not love.filesystem.getInfo(FILE) then return end
  for line in love.filesystem.lines(FILE) do
    local mode, score, len = line:match("^(%a+)%s+(%d+)%s*(%d*)")
    if mode and M.best[mode] then
      M.best[mode] = tonumber(score)
      M.len[mode] = tonumber(len) or 0
    end
  end
end

local function save()
  Save.write(FILE, string.format("walls %d %d\nwrap %d %d\n",
    M.best.walls, M.len.walls, M.best.wrap, M.len.wrap))
end

-- ---------------------------------------------------------
-- A fine partita: restituisce true se il punteggio è un nuovo record.
-- mode = "walls" | "wrap"
-- ---------------------------------------------------------
function M.submit(mode, score, len)
  local isRecord = score > M.best[mode]
  if isRecord then M.best[mode] = score end
  local longer = len > M.len[mode]
  if longer then M.len[mode] = len end
  if isRecord or longer then save() end
  return isRecord
end

return M
