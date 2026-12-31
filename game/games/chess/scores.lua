-- =========================================================
-- games/chess/scores.lua – cosa resta su disco di Chess
--   chess-record.txt   white 3 / black 1 / draws 2 / view 1
--                      (partite finite, e come si guarda la scacchiera)
--   chess-run.txt      la partita in corso, una mossa dopo l'altra:
--                      si può chiudere tutto e riprenderla
-- =========================================================

local Save     = require("core.save")
local Platform = require("core.platform")
local S        = require("games.chess.settings")
local Logic    = require("games.chess.logic")

local M = {}

local FILE, RUN = "chess-record.txt", "chess-run.txt"
local KEYS = { "white", "black", "draws", "view" }

M.best = {}

function M.load()
  -- La prima volta: sul telefono, che si passa di mano, la scacchiera si gira
  M.best = { white = 0, black = 0, draws = 0, view = Platform.mobile and 2 or 1 }
  if not love.filesystem.getInfo(FILE) then return end
  for line in love.filesystem.lines(FILE) do
    local k, v = line:match("^(%a+)%s+(%d+)$")
    if k and M.best[k] then M.best[k] = tonumber(v) end
  end
  if not S.VIEWS[M.best.view] then M.best.view = 1 end
end

function M.set(key, value)
  M.best[key] = value
  local out = {}
  for _, k in ipairs(KEYS) do out[#out + 1] = k .. " " .. M.best[k] end
  Save.write(FILE, table.concat(out, "\n") .. "\n")
end

-- Una partita finita: +1 (o -1, se con UNDO si torna a giocare)
function M.count(result, d)
  local k = result.winner == "w" and "white" or result.winner == "b" and "black" or "draws"
  M.set(k, math.max(0, M.best[k] + d))
end

-- ---------------------------------------------------------
-- La partita in corso
-- ---------------------------------------------------------
function M.clearRun()
  if love.filesystem.getInfo(RUN) then love.filesystem.remove(RUN) end
end

function M.saveRun(g)
  if #g.list == 0 or g.result then M.clearRun() return end
  Save.write(RUN, Logic.encode(g) .. "\n")
end

function M.loadRun()
  if not love.filesystem.getInfo(RUN) then return nil end
  local g = Logic.decode((love.filesystem.read(RUN)))
  if not g or g.result or #g.list == 0 then
    print("Chess: salvataggio illeggibile, lo tolgo")
    M.clearRun()
    return nil
  end
  return g
end

return M
