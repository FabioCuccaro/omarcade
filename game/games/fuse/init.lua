-- FUSE: bombe e labirinti (core/arcade.lua fa il resto)
local Arcade = require("core.arcade")
local Ui     = require("core.ui")
local View   = require("games.fuse.view")

return Arcade.game({
  id = "fuse", title = "FUSE", info = "BOMBS · 1P",
  tagline = "LIGHT IT · THEN GET AROUND THE CORNER",
  logic = require("games.fuse.logic"), view = View,
  stageName = "STAGE", previewTime = 9,
  rules = {
    { "GOAL", "Blow up every monster, then walk into",
      "the exit hidden under one of the crates.",
      "Your own flames hurt you too." },
    { "BONUS", "+B one more bomb · +F longer flames", "+S faster. They hide in crates." },
    { "KEYS", "Arrows move · SPACE drops a bomb", "P pause · ESC menu" },
    { "TOUCH", "Arrows on the left, BOMB on the right" },
    { "SCORE", "Crate 10 · monster 200 · stage 500", "Three lives." },
  },
  art = function(cx, cy, side)
    if side == 1 then View.hero(cx, cy, { 0, 1 }, Ui.time); View.crate(cx - 36, cy - 12)
    else View.bomb(cx - 12, cy, Ui.time); View.enemy(cx + 20, cy, Ui.time) end
  end,
  icon = function(x, y, w, h)
    local k = math.min(w, h) / 80
    love.graphics.push()
    love.graphics.translate(x + w / 2, y + h / 2)
    love.graphics.scale(k)
    View.crate(-38, -36); View.crate(8, -36); View.crate(-38, 6)
    local t = Ui.time % 2.4
    if t < 1.7 then
      love.graphics.push(); love.graphics.translate(-2, -4); love.graphics.scale(1.7)
      View.bomb(0, 0, Ui.time); love.graphics.pop()
    else
      local s = 12 * math.sin((t - 1.7) / 0.7 * math.pi)
      love.graphics.setColor(Ui.C.accent)
      love.graphics.rectangle("fill", -2 - s * 2.6, -4 - s / 2, s * 5.2, s, s / 2)
      love.graphics.rectangle("fill", -2 - s / 2, -4 - s * 2.6, s, s * 5.2, s / 2)
    end
    View.hero(24, 24, { -1, 0 }, 0)
    love.graphics.pop()
  end,
})
