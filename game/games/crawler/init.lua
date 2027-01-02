-- CRAWLER: il millepiedi tra i funghi (core/arcade.lua fa il resto)
local Arcade = require("core.arcade")
local Ui     = require("core.ui")
local View   = require("games.crawler.view")

local function bug(x, y, n, step)
  for i = n, 1, -1 do
    View.segment(x + (i - 1) * step, y + 3 * math.sin(Ui.time * 5 + i), i == 1, -1, Ui.time * 14 + i * 2)
  end
end

return Arcade.game({
  id = "crawler", title = "CRAWLER", info = "BUG HUNT · 1P",
  tagline = "SHOOT IT IN TWO · THEN IN FOUR",
  logic = require("games.crawler.logic"), view = View,
  previewTime = 9,
  rules = {
    { "GOAL", "Shoot every piece of the crawler before",
      "it reaches you. Where a piece is hit a",
      "mushroom grows and the body splits." },
    { "SPIDER", "It eats mushrooms. Worth more the",
      "closer it is when you shoot it." },
    { "KEYS", "Arrows move · hold SPACE to fire", "P pause · ESC menu" },
    { "TOUCH", "Drag anywhere: you move and fire" },
    { "SCORE", "Head 100 · body 10 · spider 300-900", "Extra life every 12000." },
  },
  art = function(cx, cy, side)
    bug(cx - 20, cy, 5, 10)
    View.shroom(cx - 16 + side * 8, cy + 14, 4)
  end,
  icon = function(x, y, w, h)
    local k = math.min(w, h) / 80
    love.graphics.push()
    love.graphics.translate(x + w / 2, y + h / 2)
    love.graphics.scale(k * 1.6)
    bug(-18, -10, 5, 9)
    View.shroom(-22, 2, 4); View.shroom(8, -2, 2)
    View.gun(2 + 12 * math.sin(Ui.time * 1.5), 18)
    love.graphics.pop()
  end,
})
