-- =========================================================
-- games/delve/run.lua – la partita in corso, sul disco
-- Morte permanente: si può uscire e riprendere, ma il file è uno solo
-- e sparisce quando la partita finisce. Ricaricare non serve nemmeno a
-- ritentare la fortuna: anche il caso (g.rng) è dentro il salvataggio.
-- =========================================================
local Save   = require("core.save")
local Serial = require("core.serial")
local Logic  = require("games.delve.logic")

local M = {}
local FILE = "delve-run.txt"

function M.save(g) return Save.write(FILE, Serial.encode(Logic.pack(g))) end

function M.exists() return love.filesystem.getInfo(FILE) ~= nil end

function M.load()
  if not M.exists() then return nil end
  local g = Logic.unpack(Serial.decode((love.filesystem.read(FILE))))
  if not g then
    print("Delve: salvataggio illeggibile, lo tolgo")
    M.clear()
  end
  return g
end

function M.clear() if M.exists() then love.filesystem.remove(FILE) end end

return M
