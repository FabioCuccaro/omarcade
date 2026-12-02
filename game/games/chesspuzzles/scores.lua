-- =========================================================
-- games/chesspuzzles/scores.lua – i progressi di Chess Puzzles
--   chesspuzzles-progress.txt
--     backrank 3
--     opera 2
-- Una riga per problema toccato: id e stato
--   1 = hai guardato la soluzione
--   2 = risolto, ma con un aiuto (HINT) o un errore
--   3 = risolto pulito, al primo colpo
-- Uno stato non scende mai: se l'hai risolto, guardare la soluzione
-- dopo non te lo toglie. La demo non conta.
-- =========================================================

local Save = require("core.save")
local M = {}

local FILE = "chesspuzzles-progress.txt"

M.SEEN, M.HELPED, M.CLEAN = 1, 2, 3
M.state = {}

function M.load()
  M.state = {}
  if not love.filesystem.getInfo(FILE) then return end
  for line in love.filesystem.lines(FILE) do
    local id, st = line:match("^(%S+)%s+(%d)")
    -- (uno stato fuori da 1-3, file rovinato o scritto a mano, si ignora)
    st = tonumber(st)
    if id and st and st >= M.SEEN and st <= M.CLEAN then M.state[id] = st end
  end
end

local function save()
  local ids = {}
  for id in pairs(M.state) do ids[#ids + 1] = id end
  table.sort(ids)
  local out = {}
  for _, id in ipairs(ids) do out[#out + 1] = id .. " " .. M.state[id] end
  Save.write(FILE, table.concat(out, "\n") .. "\n")
end

function M.get(id) return M.state[id] or 0 end

-- Restituisce true se lo stato è salito
function M.submit(id, st)
  if st <= M.get(id) then return false end
  M.state[id] = st
  save()
  return true
end

-- Quanti risolti (stato 2 o 3) in una lista di problemi
function M.solved(list)
  local n, clean = 0, 0
  for _, p in ipairs(list) do
    local st = M.get(p.id)
    if st >= M.HELPED then n = n + 1 end
    if st == M.CLEAN then clean = clean + 1 end
  end
  return n, clean
end

return M
