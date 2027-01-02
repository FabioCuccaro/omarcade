-- SKYGUARD: difendi le città dai missili (core/arcade.lua fa il resto)
local Arcade = require("core.arcade")
local Ui     = require("core.ui")
local View   = require("games.skyguard.view")

return Arcade.game({
  id = "skyguard", title = "SKYGUARD", info = "DEFEND · 1P",
  tagline = "MISSILES ARE COMING · KEEP THE CITIES ALIVE",
  logic = require("games.skyguard.logic"), view = View,
  previewTime = 14,
  rules = {
    { "GOAL", "Missiles fall on your six cities.",
      "Your rocket bursts where you aim: what",
      "touches the fireball blows up too.",
      "Lead them: aim a bit below the missile." },
    { "BASES", "Three bases, few rockets. The nearest",
      "one fires. New rockets every wave." },
    { "KEYS", "Arrows aim · SPACE fire", "P pause · ESC menu" },
    { "MOUSE / TOUCH", "Click or tap the sky" },
    { "SCORE", "25 a missile · bonus for cities and",
      "rockets left. A city back every 8000." },
  },
  art = function(cx, cy, side)
    View.city(cx, cy + 22, true)
    local k = (Ui.time * 0.7 + side * 0.4) % 1
    love.graphics.setColor(Ui.C.accent)
    love.graphics.line(cx + (side == 1 and -26 or 26), cy - 30, cx + (side == 1 and -10 or 10), cy - 30 + 32 * math.min(1, k * 1.5))
    if k > 0.66 then love.graphics.circle("fill", cx + (side == 1 and -10 or 10), cy + 2, 14 * math.sin((k - 0.66) / 0.34 * math.pi), 24) end
  end,
  icon = function(x, y, w, h)
    local k = math.min(w, h) / 80
    love.graphics.push()
    love.graphics.translate(x + w / 2, y + h / 2)
    love.graphics.scale(k)
    View.city(-16, 30, true)
    View.city(20, 30, true)
    local t = (Ui.time % 2) / 2
    love.graphics.setColor(Ui.C.accent)
    love.graphics.setLineWidth(2)
    love.graphics.line(-30, -36, -30 + 34 * math.min(1, t * 1.6), -36 + 34 * math.min(1, t * 1.6))
    if t > 0.62 then love.graphics.circle("fill", 4, -2, 19 * math.sin((t - 0.62) / 0.38 * math.pi), 32) end
    love.graphics.setLineWidth(1)
    love.graphics.pop()
  end,
})
