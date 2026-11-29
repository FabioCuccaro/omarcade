-- =========================================================
-- core/appicon.lua
-- Scopo: l'icona della finestra (quella nella barra di Windows)
-- e il titolo cambiano col gioco aperto:
--   AppIcon.game(game)   disegna game.icon() in un'immagine 128x128
--                        e la usa come icona; titolo "OMARCADE · NOME"
--   AppIcon.reset()      torna all'icona e al titolo di OmArcade
-- Il launcher chiama game() quando apre un gioco e reset() quando
-- ci si torna. Nessun file nuovo: ogni gioco ha già la sua icona
-- (quella degli slot del launcher), qui la si "fotografa".
-- Nota: su Linux con Wayland (Omarchy) la barra usa l'icona del file
-- .desktop, quindi lì resta quella di OmArcade.
-- =========================================================

local Ui = require("core.ui")

local M = {}

local SIZE = 128
local cache = {}        -- id del gioco -> ImageData già pronta
local current

local function render(game)
  local canvas = love.graphics.newCanvas(SIZE, SIZE, { msaa = 4 })
  love.graphics.push("all")
  love.graphics.setCanvas(canvas)
  love.graphics.origin()
  love.graphics.clear(0, 0, 0, 0)
  -- il "tasto" grigio dello strumento, con il display chiaro dentro
  love.graphics.setColor(Ui.C.body)
  love.graphics.rectangle("fill", 0, 0, SIZE, SIZE, 22)
  love.graphics.setColor(Ui.C.panel)
  love.graphics.rectangle("fill", 8, 8, SIZE - 16, SIZE - 16, 16)
  game.icon(12, 14, SIZE - 24, SIZE - 28)
  love.graphics.pop()
  love.graphics.setCanvas()
  -- una tela con msaa non si legge direttamente: la si copia
  local plain = love.graphics.newCanvas(SIZE, SIZE)
  love.graphics.push("all")
  love.graphics.setCanvas(plain)
  love.graphics.origin()
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(canvas)
  love.graphics.pop()
  love.graphics.setCanvas()
  return plain:newImageData()
end

function M.game(game)
  if not (love.window and love.window.setIcon and game and game.icon) then return end
  if current == game.id then return end
  local ok, data = pcall(function()
    cache[game.id] = cache[game.id] or render(game)
    return cache[game.id]
  end)
  if ok and data then
    love.window.setIcon(data)
    love.window.setTitle("OMARCADE · " .. game.title)
    current = game.id
  else
    print("AppIcon: icona non creata per " .. tostring(game.id) .. ": " .. tostring(data))
  end
end

function M.reset()
  if not (love.window and love.window.setIcon) or current == nil then return end
  local ok, data = pcall(love.image.newImageData, "assets/icon/omarcade.png")
  if ok then love.window.setIcon(data) end
  love.window.setTitle("OMARCADE")
  current = nil
end

return M
