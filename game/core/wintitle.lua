-- =========================================================
-- core/wintitle.lua
-- Scopo: il titolo della finestra dice quale gioco è aperto:
--   WinTitle.game(game)   titolo "OMARCADE · NOME"
--   WinTitle.reset()      torna a "OMARCADE"
-- Il launcher chiama game() quando apre un gioco e reset() quando
-- ci si torna. L'icona invece è sempre il logo di OmArcade (Fabio:
-- "un logo unico"): quella della finestra viene da conf.lua, quella
-- della barra di Windows dall'exe (tools/build.sh win la mette dentro
-- omarcade.exe con rcedit).
-- =========================================================

local M = {}

local current

function M.game(game)
  if not (love.window and game) or current == game.id then return end
  love.window.setTitle("OMARCADE · " .. game.title)
  current = game.id
end

function M.reset()
  if not love.window or current == nil then return end
  love.window.setTitle("OMARCADE")
  current = nil
end

return M
