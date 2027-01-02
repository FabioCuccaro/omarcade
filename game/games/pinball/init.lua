-- PINBALL: il flipper (core/arcade.lua fa il resto)
local Arcade = require("core.arcade")
local Ui     = require("core.ui")
local View   = require("games.pinball.view")

local function pair(x, y, s, up)
  local a = up and -0.5 or 0.5
  View.flipperShape(x - s, y, x - s + math.cos(a) * s * 0.8, y + math.sin(a) * s * 0.8)
  View.flipperShape(x + s, y, x + s - math.cos(a) * s * 0.8, y + math.sin(a) * s * 0.8)
end

return Arcade.game({
  id = "pinball", title = "PINBALL", info = "FLIPPERS · 1P",
  tagline = "KEEP IT ALIVE · LIGHT THE TARGETS",
  logic = require("games.pinball.logic"), view = View,
  stageName = "MULT", previewTime = 8,
  rules = {
    { "GOAL", "Keep the ball up with the two flippers",
      "and score as much as you can." },
    { "TABLE", "Bumpers 100. Light all three targets on",
      "a side: 1000 and the multiplier grows." },
    { "BALLS", "Lose one and you get a bonus; the",
      "multiplier goes back to 1. Ball save at", "the start of each." },
    { "KEYS", "←/→ or Z/M flip · SPACE launch", "P pause · ESC menu" },
    { "TOUCH", "Tap left or right side to flip",
      "Tap to launch" },
  },
  art = function(cx, cy, side)
    local t = (Ui.time + side * 0.4) % 1
    View.bumper(cx, cy - 14, 14, t < 0.18)
    pair(cx, cy + 18, 24, t > 0.8)
  end,
  icon = function(x, y, w, h)
    local k = math.min(w, h) / 80
    love.graphics.push()
    love.graphics.translate(x + w / 2, y + h / 2)
    love.graphics.scale(k)
    local t = (Ui.time % 1.6) / 1.6
    View.bumper(-18, -22, 14, t > 0.9 or t < 0.05)
    View.bumper(20, -14, 14, t > 0.4 and t < 0.55)
    pair(0, 22, 34, t > 0.45 and t < 0.6)
    View.ball(20 - 38 * math.min(1, t * 2), -2 + 24 * math.sin(math.min(1, t * 2) * math.pi / 2) - math.max(0, t - 0.5) * 56)
    love.graphics.pop()
  end,
})
