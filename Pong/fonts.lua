-- =========================================================
-- fonts.lua
-- Scopo: creare i font UNA volta sola (in love.load) e riusarli.
-- Creare un font dentro love.draw() ogni frame consuma memoria!
-- =========================================================

local M = {}

function M.load()
  M.small = love.graphics.newFont(16)
  M.medium = love.graphics.newFont(28)
  M.large = love.graphics.newFont(64)
end

return M
