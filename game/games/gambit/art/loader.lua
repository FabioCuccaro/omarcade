-- =========================================================
-- games/gambit/art/loader.lua – prepara tutti i disegni
-- Uno per fotogramma (M.step), così all'apertura il telefono non si
-- blocca; M.all() li fa tutti subito (test, demo).
-- =========================================================

local Style   = require("games.gambit.art.style")
local Palette = require("games.gambit.art.palette")

local PARTS = {
  require("games.gambit.art.panel"), require("games.gambit.art.pieces"), require("games.gambit.art.boardview"),
  require("games.gambit.art.stage"),
}
local TOTAL = 18      -- circa: serve solo per la barra

local M = { ready = false, done = 0 }
local at = 1

-- Il tema può essere cambiato in GRAPHICS: si chiama entrando nel menu e
-- nella partita. Rifà solo i disegni che hanno dentro dei colori.
function M.sync()
  if not Style.apply() then return end
  Palette.apply(Style.name)
  for _, part in ipairs(PARTS) do if part.reset then part.reset() end end
  M.ready, M.done, at = false, 0, 1
end

function M.step()
  if M.ready then return true end
  M.done = math.min(TOTAL - 1, M.done + 1)
  if PARTS[at].prepare() <= 0 then at = at + 1 end
  M.ready = at > #PARTS
  return M.ready
end

function M.progress() return M.ready and 1 or M.done / TOTAL end

function M.all() while not M.step() do end end

return M
