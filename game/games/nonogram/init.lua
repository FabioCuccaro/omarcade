-- =========================================================
-- games/nonogram/init.lua – la "scheda" di NONOGRAM
-- Disegni nascosti da scoprire coi numeri. Menu, UNDO, aiuto, demo
-- e record vengono da core/puzzle.lua.
-- =========================================================

local Ui    = require("core.ui")
local Fonts = require("core.fonts")
local Logic = require("games.nonogram.logic")

local Game = {
  id    = "nonogram",
  title = "NONOGRAM",
  info  = "PICTURE LOGIC · 1P",
  category = "logic",
  rules = {
    { "GOAL",
      "Find the hidden picture. The numbers",
      "show the blocks of filled cells in each",
      "row and column, in order, with at least",
      "one empty cell between blocks.",
    },
    { "KEYS",
      "Arrows move · ENTER fill · X cross",
      "Right click crosses a cell",
      "U undo · Y redo · R reset · H hint",
    },
    { "TOUCH",
      "Tap or drag to fill cells",
      "CROSS in the top bar marks empty ones",
    },
    { "SCORE", "Fastest time on each picture." },
  },
}

local X0, Y0, SIZE, CLUE = 260, 0, 360, 90

local function cellSize(s) return (SIZE - CLUE) / s.n end

local function cellAt(P, x, y)
  local c = cellSize(P.s)
  local cx, cy = math.floor((x - X0 - CLUE) / c), math.floor((y - Y0 - CLUE) / c)
  if cx >= 0 and cx < P.s.n and cy >= 0 and cy < P.s.n then return cy * P.s.n + cx + 1 end
end

local function paint(P, i, v)
  if P.s.cells[i] == v then return end
  P.s.cells[i] = v
  P.data.changed = true
  require("core.sfx").play("pz_put", v == 1 and 1.2 or 0.8)
end

local function done(P)
  if P.data.changed then
    P.data.changed = false
    P.s.moves = P.s.moves + 1
    P.commit(false)
  end
end

-- Il valore che la pennellata stende: tocco su una casella già così = cancella
local function brush(P, i, v)
  if P.s.cells[i] == v then return 0 end
  return v
end

local function draw(P)
  local s = P.s
  local n, c = s.n, cellSize(s)
  local gx, gy = X0 + CLUE, Y0 + CLUE
  local font = n > 5 and Fonts.tiny or Fonts.small
  local lh = n > 5 and 12 or 18
  for k = 1, P.over() and 0 or n do
    local row = s.rows[k]
    local text = #row == 0 and "0" or table.concat(row, " ")
    Ui.text(text, X0 - 40, gy + (k - 0.5) * c - (n > 5 and 7 or 9),
      Logic.lineDone(s, true, k) and Ui.C.mid or Ui.C.ink, font, "right", CLUE + 34)
    local col = s.cols[k]
    local color = Logic.lineDone(s, false, k) and Ui.C.mid or Ui.C.ink
    for j = 1, math.max(1, #col) do
      Ui.text(tostring(col[j] or 0), gx + (k - 1) * c, gy - (math.max(1, #col) - j + 1) * lh - 4,
        color, font, "center", c)
    end
  end
  for i = 1, n * n do
    local x, y = gx + ((i - 1) % n) * c, gy + math.floor((i - 1) / n) * c
    local v = s.cells[i]
    love.graphics.setColor(v == 1 and (P.over() and Ui.C.accent or Ui.C.ink) or Ui.C.white)
    love.graphics.rectangle("fill", x + 1, y + 1, c - 2, c - 2, 2)
    if v == 2 and not P.over() then
      love.graphics.setColor(Ui.C.mid)
      local m = c * 0.3
      love.graphics.line(x + m, y + m, x + c - m, y + c - m)
      love.graphics.line(x + c - m, y + m, x + m, y + c - m)
    end
  end
  love.graphics.setColor(Ui.C.line)
  for k = 0, n, 5 do
    love.graphics.setLineWidth(2)
    love.graphics.line(gx + k * c, gy, gx + k * c, gy + n * c)
    love.graphics.line(gx, gy + k * c, gx + n * c, gy + k * c)
  end
  love.graphics.setLineWidth(1)
  if P.cursor and P.playing() then
    local i = P.cursor
    love.graphics.setColor(Ui.C.accent)
    love.graphics.setLineWidth(3)
    love.graphics.rectangle("line", gx + ((i - 1) % n) * c, gy + math.floor((i - 1) / n) * c, c, c, 3)
    love.graphics.setLineWidth(1)
  end
end

require("core.puzzle").game(Game, {
  logic = Logic,
  hint = "THE NUMBERS TELL YOU WHICH CELLS ARE FILLED",
  demoText = "The computer reasons line by line",
  time = true,
  endTop = true,
  demoWait = 0.25,
  name = function(i) local s = Logic.load(i); return string.format("%02d · %dX%d", i, s.n, s.n) end,
  endText = function(P) return "IT WAS A " .. P.s.name end,
  help = "ENTER FILL · X CROSS\nRIGHT CLICK CROSSES",
  touchHelp = "TAP OR DRAG TO FILL\nCROSS: MARK EMPTY CELLS",
  board = function() return { x = X0, y = Y0, w = SIZE, h = SIZE } end,
  stats = function(P)
    local full = 0
    for i = 1, #P.s.cells do if P.s.cells[i] == 1 then full = full + 1 end end
    return { { "SIZE", P.s.n .. "X" .. P.s.n }, { "FILLED", full } }
  end,
  draw = draw,
  chips = function(P) return { { "CROSS", P.data.cross or Game.cross } } end,
  chip = function(_, text) if text == "CROSS" then Game.cross = not Game.cross end end,
  tap = function(P, x, y)
    local i = cellAt(P, x, y)
    P.data.brush = nil
    if not i or P.over() then return end
    P.cursor = nil
    P.data.brush = brush(P, i, (P.button == 2 or Game.cross) and 2 or 1)
    paint(P, i, P.data.brush)
  end,
  drag = function(P, x, y)
    local i = cellAt(P, x, y)
    if i and P.data.brush then paint(P, i, P.data.brush) end
  end,
  release = done,
  key = function(P, key)
    local n = P.s.n
    local i = P.cursor or 1
    local cx, cy = (i - 1) % n, math.floor((i - 1) / n)
    if key == "left" then cx = (cx - 1) % n
    elseif key == "right" then cx = (cx + 1) % n
    elseif key == "up" then cy = (cy - 1) % n
    elseif key == "down" then cy = (cy + 1) % n
    elseif key == "return" or key == "kpenter" or key == "space" or key == "x" then
      paint(P, i, brush(P, i, key == "x" and 2 or 1))
      P.cursor = i
      done(P)
      return true
    else return false end
    P.cursor = cy * n + cx + 1
    return true
  end,
  art = function(cx, y)
    local heart = { ".#.#.", "#####", ".###.", "..#.." }
    for j, row in ipairs(heart) do
      for i = 1, 5 do
        love.graphics.setColor(row:sub(i, i) == "#" and Ui.C.accent or Ui.C.line)
        love.graphics.rectangle("fill", cx - 25 + (i - 1) * 10, y + (j - 1) * 9, 8, 7, 1)
      end
    end
  end,
})

function Game.icon(x, y, w, h)
  local rows = { "..#..", ".###.", "#####", "#.#.#", "#.###" }
  local c = math.floor(math.min(w, h) / 6.5)
  local ox, oy = x + (w - 5 * c) / 2, y + (h - 5 * c) / 2
  local upto = math.floor(Ui.time * 4) % 10
  for j = 1, 5 do
    for i = 1, 5 do
      local on = rows[j]:sub(i, i) == "#" and j <= upto
      love.graphics.setColor(on and Ui.C.accent or Ui.C.line)
      love.graphics.rectangle("fill", ox + (i - 1) * c + 1, oy + (j - 1) * c + 1, c - 2, c - 2, 2)
    end
  end
end

return Game
