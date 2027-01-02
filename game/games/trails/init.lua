-- TRAILS: le scie di luce (core/arcade.lua fa il resto)
local Arcade = require("core.arcade")
local Ui     = require("core.ui")
local View   = require("games.trails.view")

return Arcade.game({
  id = "trails", title = "TRAILS", info = "LIGHT LINES · 1P",
  tagline = "BOX THEM IN BEFORE THEY BOX YOU IN",
  logic = require("games.trails.logic"), view = View,
  stageName = "ROUND", previewTime = 6,
  playText = "Outlast the rivals",
  rules = {
    { "GOAL", "Your bike never stops and leaves a wall.",
      "Hit any wall and you are out.",
      "Be the last one to win the round." },
    { "LEVELS", "EASY 1 rival · NORMAL 2 · PRO 3" },
    { "KEYS", "Arrows or WASD turn", "P pause · ESC menu" },
    { "TOUCH", "Swipe on the field, or use the arrows" },
    { "SCORE", "1 a step · 100 a rival out · 300 a round", "Three bikes." },
  },
  art = function(cx, cy, side)
    local y = side == 1 and -1 or 1
    love.graphics.setColor(side == 1 and Ui.C.accent or Ui.C.ink)
    love.graphics.setLineWidth(4)
    love.graphics.line(cx - 30, cy + 20 * y, cx - 6, cy + 20 * y, cx - 6, cy - 12 * y, cx + 22, cy - 12 * y)
    love.graphics.rectangle("fill", cx + 19, cy - 12 * y - 5, 10, 10, 3)
    love.graphics.setLineWidth(1)
  end,
  icon = function(x, y, w, h)
    local k = math.min(w, h) / 80
    love.graphics.push()
    love.graphics.translate(x + w / 2 - 40 * k, y + h / 2 - 40 * k)
    love.graphics.scale(k)
    local t = math.min(1, (Ui.time % 3) / 2)
    local function grow(pts, color)
      local out, left = { pts[1], pts[2] }, t * 140
      for i = 3, #pts - 1, 2 do
        local px, py = out[#out - 1], out[#out]
        local d = math.abs(pts[i] - px) + math.abs(pts[i + 1] - py)
        if d > left then
          local f = left / d
          out[#out + 1], out[#out + 2] = px + (pts[i] - px) * f, py + (pts[i + 1] - py) * f
          break
        end
        left = left - d
        out[#out + 1], out[#out + 2] = pts[i], pts[i + 1]
      end
      love.graphics.setColor(color)
      love.graphics.setLineWidth(5)
      if #out >= 4 then love.graphics.line(out) end
      love.graphics.rectangle("fill", out[#out - 1] - 6, out[#out] - 6, 12, 12, 3)
    end
    grow({ 4, 64, 34, 64, 34, 20, 66, 20, 66, 46 }, Ui.C.accent)
    grow({ 76, 10, 14, 10, 14, 42, 24, 42, 24, 52 }, Ui.C.ink)
    love.graphics.setLineWidth(1)
    love.graphics.pop()
  end,
})
