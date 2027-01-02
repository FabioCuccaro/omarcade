-- =========================================================
-- games/gomoku/init.lua – Gomoku (cinque in fila), sul tavolo comune
-- =========================================================
local TableGame = require("core.tablegame")
local Logic     = require("games.gomoku.logic")
local Ui        = require("core.ui")

Logic.breathe = TableGame.breathe
local g = love.graphics
local N = Logic.N

local function draw(s, v)
  local cell = math.floor(math.min(v.w, v.h) / N)
  local size = cell * N
  local x, y = v.x + math.floor((v.w - size) / 2), v.y + math.floor((v.h - size) / 2)
  local function center(i) return x + ((i - 1) % N + 0.5) * cell, y + (math.floor((i - 1) / N) + 0.5) * cell end

  g.setColor(Ui.C.boardLight)
  g.rectangle("fill", x - 6, y - 6, size + 12, size + 12, 8)
  g.setColor(Ui.C.line)
  g.rectangle("line", x - 6, y - 6, size + 12, size + 12, 8)
  g.setColor(Ui.C.mid)
  for k = 0, N - 1 do
    local p = (k + 0.5) * cell
    g.line(x + cell / 2, y + p, x + size - cell / 2, y + p)
    g.line(x + p, y + cell / 2, x + p, y + size - cell / 2)
  end
  for _, r in ipairs({ 3, 9 }) do
    for _, c in ipairs({ 3, 9 }) do g.circle("fill", x + (c + 0.5) * cell, y + (r + 0.5) * cell, 3) end
  end
  g.circle("fill", x + size / 2, y + size / 2, 3)

  local five = v.over and s.last > 0 and Logic.line(s.b, s.last)
  for i = 1, N * N do
    local cx, cy = center(i)
    if s.b[i] > 0 then
      local grow = i == s.last and math.min(1, 0.6 + v.age * 3) or 1
      TableGame.stone(s.b[i], cx, cy, cell * 0.45 * grow)
      if i == s.last then
        g.setColor(Ui.C.mark)
        g.circle("fill", cx, cy, cell * 0.12)
      end
    else
      v.spot(cx - cell / 2, cy - cell / 2, cell, cell, function() v.play(i) end, i)
      if v.preview == i then
        TableGame.stone(s.turn, cx, cy, cell * 0.45, 0.5)
        g.setColor(Ui.C.mark)
        g.setLineWidth(2)
        g.circle("line", cx, cy, cell * 0.5, 24)
        g.setLineWidth(1)
      end
    end
  end
  if five then
    local ax, ay = center(five[1])
    local bx, by = center(five[#five])
    g.setColor(Ui.C.mark)
    g.setLineWidth(4)
    g.line(ax, ay, bx, by)
    g.setLineWidth(1)
  end
end

return TableGame.new({
  id = "gomoku", title = "GOMOKU", info = "FIVE IN A ROW · 1-2P",
  tagline = "LINE UP FIVE STONES BEFORE THE OTHER SIDE DOES",
  names = { "DARK", "LIGHT" }, logic = Logic, draw = draw, confirm = true,
  mark = function(p, cx, cy, r) TableGame.stone(p, cx, cy, r) end,
  art = function(cx, cy, side)
    for k = -1, 1 do TableGame.stone(side, cx + k * 20, cy - k * 16 * (side == 1 and 1 or -1), 11) end
  end,
  rules = {
    { "GOAL",
      "Take turns placing one stone. The",
      "first with five in a row (or more)",
      "wins: across, down or diagonal.",
      "DARK starts. Against the CPU: you.",
    },
    { "KEYS",
      "Arrows move · ENTER place",
      "Z undo · P pause · ESC menu",
    },
    { "TOUCH",
      "Tap once to aim, tap again to place.",
    },
  },
  icon = function(x, y, w, h)
    local n = 6
    local cell = math.floor(math.min(w - 10, h - 10) / n)
    local bx, by = x + (w - cell * n) / 2, y + (h - cell * n) / 2
    g.setColor(Ui.C.boardLight)
    g.rectangle("fill", bx - 3, by - 3, cell * n + 6, cell * n + 6, 4)
    g.setColor(Ui.C.mid)
    for k = 0, n - 1 do
      g.line(bx + cell / 2, by + (k + 0.5) * cell, bx + (n - 0.5) * cell, by + (k + 0.5) * cell)
      g.line(bx + (k + 0.5) * cell, by + cell / 2, bx + (k + 0.5) * cell, by + (n - 0.5) * cell)
    end
    local function put(p, c, r) TableGame.stone(p, bx + (c + 0.5) * cell, by + (r + 0.5) * cell, cell * 0.46) end
    put(2, 1, 2); put(2, 2, 1); put(2, 4, 3); put(2, 2, 4)
    local shown = math.min(5, math.floor((Ui.time % 3.5) / 0.4))
    for k = 0, shown - 1 do put(1, k, 5 - k) end
    if shown == 5 then
      g.setColor(Ui.C.mark)
      g.setLineWidth(2)
      g.line(bx + cell / 2, by + 5.5 * cell, bx + 4.5 * cell, by + 1.5 * cell)
      g.setLineWidth(1)
    end
  end,
})
