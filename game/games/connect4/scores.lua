-- =========================================================
-- games/connect4/scores.lua – le statistiche di Connect 4
-- Come gli altri giochi: un file di testo nella cartella dei
-- salvataggi (love.filesystem scrive solo lì).
--   connect4-record.txt
--     easy 4 1 0 9
--     medium 2 3 1 14
--     hard 0 5 0 0
-- Per ogni livello del computer: vinte, perse, patte e la vittoria
-- più veloce (in dischi tuoi; 0 = nessuna vittoria ancora).
-- Le partite a 2 giocatori e la demo non contano.
-- =========================================================

local Save = require("core.save")
local M = {}

local FILE = "connect4-record.txt"
local IDS = { "easy", "medium", "hard" }

M.stats = {}

local function blank()
  for _, id in ipairs(IDS) do
    M.stats[id] = { wins = 0, losses = 0, draws = 0, fastest = 0 }
  end
end

function M.load()
  blank()
  if not love.filesystem.getInfo(FILE) then return end
  for line in love.filesystem.lines(FILE) do
    local id, w, l, d, f = line:match("^(%a+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(%d+)")
    if id and M.stats[id] then
      M.stats[id] = { wins = tonumber(w), losses = tonumber(l), draws = tonumber(d), fastest = tonumber(f) }
    end
  end
end

local function save()
  local out = {}
  for _, id in ipairs(IDS) do
    local s = M.stats[id]
    out[#out + 1] = string.format("%s %d %d %d %d", id, s.wins, s.losses, s.draws, s.fastest)
  end
  Save.write(FILE, table.concat(out, "\n") .. "\n")
end

-- ---------------------------------------------------------
-- A fine partita contro il computer.
--   outcome = "win" | "loss" | "draw";  moves = mosse giocate da te
-- Restituisce true se è la vittoria più veloce di sempre a quel livello.
-- ---------------------------------------------------------
function M.submit(levelId, outcome, moves)
  local s = M.stats[levelId]
  if not s then return false end
  local fastest = false
  if outcome == "win" then
    s.wins = s.wins + 1
    if s.fastest == 0 or moves < s.fastest then s.fastest, fastest = moves, true end
  elseif outcome == "loss" then
    s.losses = s.losses + 1
  else
    s.draws = s.draws + 1
  end
  save()
  return fastest
end

return M
