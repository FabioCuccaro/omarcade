-- TOUCHDOWN: atterra col razzo (core/arcade.lua fa il resto)
local Arcade = require("core.arcade")
local Ui     = require("core.ui")
local View   = require("games.touchdown.view")

return Arcade.game({
  id = "touchdown", title = "TOUCHDOWN", info = "LANDER · 1P",
  tagline = "GENTLY DOES IT · AND WATCH THE FUEL",
  logic = require("games.touchdown.logic"), view = View,
  stageName = "LANDING", previewTime = 5,
  rules = {
    { "GOAL", "Land on an orange pad: slow, level,",
      "not drifting sideways. Numbers turn",
      "orange when you are too fast." },
    { "PADS", "x1 is wide, x5 is tiny. Fuel carries",
      "over, with a refill each landing." },
    { "KEYS", "←/→ turn · ↑ or SPACE thrust", "P pause · ESC menu" },
    { "TOUCH", "Hold the TURN and THRUST keys" },
    { "SCORE", "100 x the pad, plus fuel left / 10.", "Three ships." },
  },
  art = function(cx, cy, side)
    View.ship(cx, cy - 4 + 5 * math.sin(Ui.time * 1.6 + side), 0.12 * math.sin(Ui.time + side), true, Ui.time)
    love.graphics.setColor(Ui.C.accent)
    love.graphics.rectangle("fill", cx - 20, cy + 24, 40, 4)
  end,
  icon = function(x, y, w, h)
    local k = math.min(w, h) / 80
    love.graphics.push()
    love.graphics.translate(x + w / 2, y + h / 2)
    love.graphics.scale(k)
    love.graphics.setColor(Ui.C.ink)
    love.graphics.setLineWidth(2)
    love.graphics.line(-40, 14, -28, 28, -18, 30, 18, 30, 28, 10, 40, 22)
    love.graphics.setColor(Ui.C.accent)
    love.graphics.rectangle("fill", -18, 28, 36, 5)
    local t = (Ui.time % 3) / 3
    local yy = -24 + 42 * math.min(1, t * 1.4)
    love.graphics.scale(1.7)
    View.ship(0, yy / 1.7, 0, t < 0.7, Ui.time)
    love.graphics.setLineWidth(1)
    love.graphics.pop()
  end,
})
