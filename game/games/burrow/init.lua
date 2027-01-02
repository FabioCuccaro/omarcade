-- BURROW: gallerie, pompa e sassi (core/arcade.lua fa il resto)
local Arcade = require("core.arcade")
local Ui     = require("core.ui")
local View   = require("games.burrow.view")

return Arcade.game({
  id = "burrow", title = "BURROW", info = "DIG · 1P",
  tagline = "DIG DEEP · PUMP THEM UNTIL THEY POP",
  logic = require("games.burrow.logic"), view = View,
  stageName = "ROUND", previewTime = 9,
  rules = {
    { "GOAL", "Clear every monster from the ground.",
      "Pump one 4 times and it pops. Stop and",
      "it slowly shrinks back." },
    { "ROCKS", "Dig under a rock and it falls: it",
      "crushes monsters, and you." },
    { "EYES", "Monsters may pass through the soil:", "only their eyes show." },
    { "KEYS", "Arrows dig · hold SPACE to pump", "P pause · ESC menu" },
    { "TOUCH", "Arrows on the left, PUMP on the right" },
    { "SCORE", "Deeper is worth more. Rocks: 1000+", "Three lives." },
  },
  art = function(cx, cy, side)
    if side == 1 then View.digger(cx, cy, { 1, 0 }, Ui.time)
    else View.monster(cx, cy, math.floor(Ui.time * 2) % 4, false, Ui.time) end
  end,
  icon = function(x, y, w, h)
    local k = math.min(w, h) / 80
    love.graphics.push()
    love.graphics.translate(x + w / 2, y + h / 2)
    love.graphics.scale(k)
    love.graphics.setColor(Ui.C.square)
    love.graphics.rectangle("fill", -40, -36, 80, 72, 6)
    love.graphics.setColor(Ui.C.panel)
    love.graphics.rectangle("fill", -40, -6, 80, 28)
    View.rock(-20, -21)
    local air = math.floor(Ui.time * 2.5) % 5
    love.graphics.setColor(Ui.C.ink)
    love.graphics.line(-12, 8, 18, 8)
    View.digger(-20, 8, { 1, 0 }, 0)
    if air < 4 then View.monster(22, 8, air, false, Ui.time) end
    love.graphics.pop()
  end,
})
