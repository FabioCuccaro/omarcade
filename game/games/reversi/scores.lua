-- =========================================================
-- games/reversi/scores.lua – le statistiche di Reversi
-- Come gli altri giochi: un file di testo nella cartella dei
-- salvataggi (love.filesystem scrive solo lì).
--   reversi-record.txt
--     easy 4 1 0 40
--     medium 2 3 1 12
--     hard 0 5 0 0
-- Per ogni livello del computer: vinte, perse, patte e la vittoria
-- più larga (dischi di scarto; 0 = nessuna vittoria ancora).
-- Le partite a 2 giocatori e la demo non contano.
-- =========================================================

local Save = require("core.save")
local M = {}

local FILE = "reversi-record.txt"
local IDS = { "easy", "medium", "hard" }

M.stats = {}

local function blank()
  for _, id in ipairs(IDS) do
    M.stats[id] = { wins = 0, losses = 0, draws = 0, best = 0 }
  end
end

function M.load()
  blank()
  if not love.filesystem.getInfo(FILE) then return end
  for line in love.filesystem.lines(FILE) do
    local id, w, l, d, b = line:match("^(%a+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(%d+)")
    if id and M.stats[id] then
      M.stats[id] = { wins = tonumber(w), losses = tonumber(l), draws = tonumber(d), best = tonumber(b) }
    end
  end
end

local function save()
  local out = {}
  for _, id in ipairs(IDS) do
    local s = M.stats[id]
    out[#out + 1] = string.format("%s %d %d %d %d", id, s.wins, s.losses, s.draws, s.best)
  end
  Save.write(FILE, table.concat(out, "\n") .. "\n")
end

-- ---------------------------------------------------------
-- A fine partita contro il computer.
--   outcome = "win" | "loss" | "draw";  margin = tuoi dischi - suoi
-- Restituisce true se è la vittoria più larga di sempre a quel livello.
-- ---------------------------------------------------------
function M.submit(levelId, outcome, margin)
  local s = M.stats[levelId]
  if not s then return false end
  local best = false
  if outcome == "win" then
    s.wins = s.wins + 1
    if margin > s.best then s.best, best = margin, true end
  elseif outcome == "loss" then
    s.losses = s.losses + 1
  else
    s.draws = s.draws + 1
  end
  save()
  return best
end

return M
