-- SKYHOP: sempre più in alto (core/arcade.lua fa il resto)
local Arcade = require("core.arcade")
local Ui     = require("core.ui")
local View   = require("games.skyhop.view")

return Arcade.game({
  id = "skyhop", title = "SKYHOP", info = "JUMP · 1P",
  tagline = "KEEP BOUNCING · DON'T LOOK DOWN",
  logic = require("games.skyhop.logic"), view = View,
  stageName = "ZONE", previewTime = 16,
  rules = {
    { "GOAL", "Bounce from ledge to ledge and climb.",
      "Fall off the bottom and it is over.",
      "Leave one side, come back on the other." },
    { "LEDGES", "Springs throw you high. Arrows move.",
      "Cracked grey ones break under you." },
    { "DRONES", "Land on top to smash them,", "any other touch ends the climb." },
    { "KEYS", "←/→ or A/D steer", "P pause · ESC menu" },
    { "TOUCH", "Hold left or right" },
  },
  art = function(cx, cy, side)
    local t = (Ui.time * 1.3 + side * 0.5) % 1
    View.platform({ x = cx - 18, y = cy + 22, w = 36, kind = side == 1 and "plain" or "spring" })
    View.hopper(cx, cy + 10 - 40 * 4 * t * (1 - t), side == 1 and 1 or -1, (2 * t - 1) * 300)
  end,
  icon = function(x, y, w, h)
    local k = math.min(w, h) / 80
    love.graphics.push()
    love.graphics.translate(x + w / 2, y + h / 2)
    love.graphics.scale(k)
    View.platform({ x = -34, y = 28, w = 34, kind = "plain" })
    View.platform({ x = 4, y = 4, w = 34, kind = "move" })
    View.platform({ x = -30, y = -24, w = 34, kind = "plain" })
    local t = (Ui.time * 1.2) % 1
    love.graphics.translate(-16, 16 - 34 * 4 * t * (1 - t))
    love.graphics.scale(1.4)
    View.hopper(0, 0, 1, (2 * t - 1) * 300)
    love.graphics.pop()
  end,
})
