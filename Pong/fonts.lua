-- =========================================================
-- fonts.lua
-- Scopo: creare i font UNA volta sola (in love.load) e riusarli.
-- Creare un font dentro love.draw() ogni frame consuma memoria!
--
-- Usiamo JetBrains Mono (monospace, licenza libera, vedi
-- assets/fonts/LICENSE-JetBrainsMono.txt): ogni carattere è largo
-- uguale, quindi colonne e numeri restano allineati come su un display.
-- I titoli grandi invece sono a punti (dotfont.lua).
-- =========================================================

local M = {}

local REGULAR = "assets/fonts/JetBrainsMono-Regular.ttf"
local BOLD    = "assets/fonts/JetBrainsMono-Bold.ttf"

function M.load()
  M.tiny   = love.graphics.newFont(REGULAR, 12)
  M.small  = love.graphics.newFont(REGULAR, 15)
  M.medium = love.graphics.newFont(REGULAR, 18)
  M.bold   = love.graphics.newFont(BOLD, 18)
end

return M
