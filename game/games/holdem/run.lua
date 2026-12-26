-- =========================================================
-- games/holdem/run.lua – il torneo in corso, sul disco
-- Si salva dopo ogni mossa: uscire a metà di una mano non la annulla e
-- non cambia le carte (il mazzo e il caso sono nel salvataggio). Il
-- file sparisce quando il torneo finisce.
-- =========================================================
local Save   = require("core.save")
local Serial = require("core.serial")
local Logic  = require("games.holdem.logic")

local M = {}
local FILE = "holdem-run.txt"

function M.save(g) return Save.write(FILE, Serial.encode(g)) end

function M.exists() return love.filesystem.getInfo(FILE) ~= nil end

function M.clear() if M.exists() then love.filesystem.remove(FILE) end end

function M.load()
  if not M.exists() then return nil end
  local g = Logic.restore(Serial.decode((love.filesystem.read(FILE))))
  if not g then
    print("Hold'em: salvataggio illeggibile, lo tolgo")
    M.clear()
  end
  return g
end

return M
