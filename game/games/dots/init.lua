-- =========================================================
-- games/dots/init.lua – Dots and Boxes, sul tavolo comune
-- =========================================================
local TableGame = require("core.tablegame")
local Logic     = require("games.dots.logic")
local Ui        = require("core.ui")

Logic.breathe = TableGame.breathe
local g = love.graphics
local N = Logic.N

-- La casella di chi: scura piena, o arancione (i due si distinguono in ogni tema)
local function tone(p, a)
  local c = p == 1 and Ui.C.accent or Ui.C.dark
  g.setColor(c[1], c[2], c[3], a or 1)
end

local function draw(s, v)
  local cell = math.floor((math.min(v.w, v.h) - 20) / N)
  local size = cell * N
  local x, y = v.x + math.floor((v.w - size) / 2), v.y + math.floor((v.h - size) / 2)

  g.setColor(Ui.C.boardLight)
  g.rectangle("fill", x - 12, y - 10, size + 24, size + 20, 8)
  for k = 1, N * N do
    if s.box[k] > 0 then
      local bx, by = x + ((k - 1) % N) * cell, y + math.floor((k - 1) / N) * cell
      tone(s.box[k], 0.85)
      g.rectangle("fill", bx + 4, by + 4, cell - 8, cell - 8, 6)
      g.setColor(Ui.C.white)
      if s.box[k] == 1 then g.circle("line", bx + cell / 2, by + cell / 2, cell * 0.17, 24)
      else g.rectangle("line", bx + cell * 0.34, by + cell * 0.34, cell * 0.32, cell * 0.32) end
    end
  end

  local function edge(i, x1, y1, x2, y2)
    if s.e[i] ~= 0 then
      if i == s.last then g.setColor(Ui.C.accent) else g.setColor(Ui.C.ink) end
      g.setLineWidth(5)
      g.line(x1, y1, x2, y2)
    else
      g.setColor(Ui.C.line)
      g.setLineWidth(1)
      g.line(x1, y1, x2, y2)
      -- il rettangolo toccabile è largo quanto basta per un dito
      local t = cell * 0.5
      local mx, my = (x1 + x2) / 2, (y1 + y2) / 2
      if y1 == y2 then v.spot(mx - cell * 0.3, my - t / 2, cell * 0.6, t, function() v.play(i) end, i)
      else v.spot(mx - t / 2, my - cell * 0.3, t, cell * 0.6, function() v.play(i) end, i) end
    end
    g.setLineWidth(1)
  end
  for r = 0, N do
    for c = 0, N - 1 do edge(Logic.h(r, c), x + c * cell, y + r * cell, x + (c + 1) * cell, y + r * cell) end
  end
  for r = 0, N - 1 do
    for c = 0, N do edge(Logic.v(r, c), x + c * cell, y + r * cell, x + c * cell, y + (r + 1) * cell) end
  end
  g.setColor(Ui.C.ink)
  for r = 0, N do
    for c = 0, N do g.circle("fill", x + c * cell, y + r * cell, 5, 16) end
  end
end

return TableGame.new({
  id = "dots", title = "DOTS", info = "CLOSE THE BOXES · 1-2P",
  tagline = "DRAW A LINE · CLOSE A BOX AND PLAY AGAIN",
  names = { "ORANGE", "GREY" }, logic = Logic, draw = draw, delay = 0.45,
  mark = function(p, cx, cy, r)
    tone(p)
    g.rectangle("fill", cx - r, cy - r, 2 * r, 2 * r, 3)
  end,
  art = function(cx, cy, side)
    tone(side, 0.85)
    g.rectangle("fill", cx - 20, cy - 20, 40, 40, 5)
    g.setColor(Ui.C.ink)
    for i = 0, 1 do for j = 0, 1 do g.circle("fill", cx - 22 + i * 44, cy - 22 + j * 44, 4) end end
  end,
  rules = {
    { "GOAL",
      "Take turns drawing a line between two",
      "dots. The fourth side of a box makes",
      "it yours, and you play again.",
      "Most boxes wins.",
    },
    { "TIP",
      "Avoid drawing the third side of a box:",
      "the other player will take it.",
    },
    { "KEYS",
      "Arrows move · ENTER draw",
      "Z undo · P pause · ESC menu",
    },
    { "TOUCH",
      "Tap between two dots.",
    },
  },
  icon = function(x, y, w, h)
    local cell = math.floor(math.min(w - 14, h - 14) / 3)
    local bx, by = x + (w - cell * 3) / 2, y + (h - cell * 3) / 2
    local t = math.floor((Ui.time % 3) / 0.5)
    tone(2, 0.85); g.rectangle("fill", bx + 3, by + 3, cell - 6, cell - 6, 3)
    if t >= 4 then tone(1, 0.85); g.rectangle("fill", bx + cell + 3, by + cell + 3, cell - 6, cell - 6, 3) end
    g.setColor(Ui.C.ink)
    g.setLineWidth(3)
    g.line(bx, by, bx + cell, by, bx + cell, by + cell, bx, by + cell, bx, by)
    local sides = { { 1, 1, 2, 1 }, { 2, 1, 2, 2 }, { 2, 2, 1, 2 }, { 1, 2, 1, 1 } }
    for i = 1, math.min(t, 4) do
      local s = sides[i]
      g.line(bx + s[1] * cell, by + s[2] * cell, bx + s[3] * cell, by + s[4] * cell)
    end
    g.setLineWidth(1)
    for r = 0, 3 do for c = 0, 3 do g.circle("fill", bx + c * cell, by + r * cell, 3) end end
  end,
})
