-- =========================================================
-- games/links/init.lua – la "scheda" di LINKS (unisci le coppie)
-- Le coppie hanno un NUMERO, oltre al tono (nei classici il colore).
-- Il resto viene da core/puzzle.lua.
-- =========================================================

local Ui    = require("core.ui")
local Theme = require("core.theme")
local Fonts = require("core.fonts")
local Logic = require("games.links.logic")

local Game = {
  id    = "links",
  title = "LINKS",
  info  = "JOIN THE PAIRS · 1P",
  category = "logic",
  rules = {
    { "GOAL",
      "Join each pair of equal numbers with a",
      "line. Lines cannot cross, and together",
      "they must fill the whole grid.",
    },
    { "KEYS",
      "Arrows move · ENTER take a line",
      "arrows draw it · ENTER drop it",
      "U undo · R reset · H draw one line",
    },
    { "TOUCH", "Drag from a number to its twin" },
    { "SCORE", "Fewer strokes is better. PAR = pairs." },
  },
}

local SIZE = 352
local X0, Y0 = 440 - SIZE / 2, 4

local HUES = { "red", "blue", "green", "yellow", "purple", "teal", "orange" }
local TONES = { "accent", "ink", "mid", "dark", "accent", "ink", "mid" }
local function tone(c) return Theme.classic and Theme.hue(HUES[c]) or Ui.C[TONES[c]] end

local function cell(s) return SIZE / s.n end
local function center(s, i)
  local c = cell(s)
  return X0 + ((i - 1) % s.n + 0.5) * c, Y0 + (math.floor((i - 1) / s.n) + 0.5) * c
end
local function cellAt(s, x, y)
  local c = cell(s)
  local cx, cy = math.floor((x - X0) / c), math.floor((y - Y0) / c)
  if cx >= 0 and cx < s.n and cy >= 0 and cy < s.n then return cy * s.n + cx + 1 end
end

local function extend(P, i)
  local c = P.data.color
  if c and Logic.extend(P.s, c, i) then
    require("core.sfx").play("pz_put", Logic.joined(P.s, c) and 1.5 or 0.8 + #P.s.paths[c] * 0.04)
  end
end

local function drop(P)
  local c = P.data.color
  if not c then return end
  P.data.color = nil
  if #P.s.paths[c] == 1 then P.s.paths[c] = {} end
  P.s.moves = P.s.moves + 1
  P.commit(Logic.joined(P.s, c) and "pz_good" or false)
end

local function line(s, c, width)
  local p = s.paths[c]
  if #p == 0 then return end
  love.graphics.setColor(tone(c))
  love.graphics.setLineWidth(width)
  for k = 1, #p do
    local x, y = center(s, p[k])
    love.graphics.circle("fill", x, y, width / 2, 20)
    if k > 1 then
      local px, py = center(s, p[k - 1])
      love.graphics.line(px, py, x, y)
    end
  end
  love.graphics.setLineWidth(1)
end

local function dot(x, y, r, c)
  love.graphics.setColor(tone(c))
  love.graphics.circle("fill", x, y, r, 40)
  local font = Fonts.bold
  local color = Theme.classic and Theme.onHue(tone(c)) or Ui.C.panel
  Ui.text(tostring(c), x - r, y - font:getHeight() / Fonts.scale / 2, color, font, "center", 2 * r)
end

require("core.puzzle").game(Game, {
  logic = Logic,
  hint = "JOIN EQUAL NUMBERS · FILL EVERY CELL",
  demoText = "Watch the lines being drawn",
  demoWait = 0.7,
  par = function(i) return #Logic.load(i).ends end,
  name = function(i) local n = Logic.load(i).n; return string.format("%02d · %dX%d", i, n, n) end,
  help = "DRAG FROM A NUMBER\nTO ITS TWIN\nFILL EVERY CELL",
  touchHelp = "DRAG FROM A NUMBER\nTO ITS TWIN\nFILL EVERY CELL",
  board = function() return { x = X0, y = Y0, w = SIZE, h = SIZE } end,
  stats = function(P)
    local joined = 0
    for c = 1, #P.s.ends do if Logic.joined(P.s, c) then joined = joined + 1 end end
    return { { "PAIRS", joined .. " / " .. #P.s.ends },
      { "FILLED", math.floor(100 * Logic.filled(P.s) / (P.s.n * P.s.n)) .. "%" }, { "STROKES", P.s.moves } }
  end,
  draw = function(P)
    local s, c = P.s, cell(P.s)
    for i = 1, s.n * s.n do
      local x, y = center(s, i)
      love.graphics.setColor(Ui.C.white)
      love.graphics.rectangle("fill", x - c / 2 + 1, y - c / 2 + 1, c - 2, c - 2, 4)
    end
    for color = 1, #s.ends do line(s, color, c * 0.34) end
    for color, e in ipairs(s.ends) do
      for _, i in ipairs(e) do
        local x, y = center(s, i)
        dot(x, y, c * 0.34, color)
      end
    end
    if P.cursor and P.playing() then
      local x, y = center(s, P.cursor)
      love.graphics.setColor(Ui.C.ink)
      love.graphics.setLineWidth(P.data.color and 4 or 2)
      love.graphics.rectangle("line", x - c / 2, y - c / 2, c, c, 5)
      love.graphics.setLineWidth(1)
    end
  end,
  tap = function(P, x, y)
    local i = cellAt(P.s, x, y)
    drop(P)
    if i then P.cursor, P.data.color = nil, Logic.grab(P.s, i) end
  end,
  drag = function(P, x, y)
    local i = cellAt(P.s, x, y)
    if not i or not P.data.color then return end
    -- un dito veloce può saltare una casella d'angolo: si passa dai vicini
    local p = P.s.paths[P.data.color]
    for _ = 1, 2 do
      local tip = p[#p]
      if not tip or tip == i then break end
      local n = P.s.n
      local dx = (i - 1) % n - (tip - 1) % n
      local dy = math.floor((i - 1) / n) - math.floor((tip - 1) / n)
      if math.abs(dx) + math.abs(dy) <= 1 then extend(P, i) break end
      extend(P, math.abs(dx) >= math.abs(dy) and tip + (dx > 0 and 1 or -1) or tip + (dy > 0 and n or -n))
    end
  end,
  release = drop,
  key = function(P, key)
    local n = P.s.n
    local i = P.cursor or P.s.ends[1][1]
    local cx, cy = (i - 1) % n, math.floor((i - 1) / n)
    if key == "return" or key == "kpenter" or key == "space" then
      P.cursor = i
      if P.data.color then drop(P) else P.data.color = Logic.grab(P.s, i) end
      return true
    end
    if key == "left" then cx = math.max(0, cx - 1)
    elseif key == "right" then cx = math.min(n - 1, cx + 1)
    elseif key == "up" then cy = math.max(0, cy - 1)
    elseif key == "down" then cy = math.min(n - 1, cy + 1)
    else return false end
    local j = cy * n + cx + 1
    if P.data.color then
      extend(P, j)
      local p = P.s.paths[P.data.color]
      P.cursor = p[#p]
      if Logic.joined(P.s, P.data.color) then drop(P) end
    else
      P.cursor = j
    end
    return true
  end,
  art = function(cx, y)
    love.graphics.setColor(tone(1))
    love.graphics.setLineWidth(6)
    love.graphics.line(cx - 60, y + 6, cx + 20, y + 6, cx + 20, y + 28)
    love.graphics.setLineWidth(1)
    dot(cx - 60, y + 6, 10, 1); dot(cx + 20, y + 28, 10, 1)
    dot(cx - 30, y + 28, 10, 2); dot(cx + 55, y + 6, 10, 2)
  end,
})

function Game.icon(x, y, w, h)
  local c = math.floor(math.min(w / 5, h / 4))
  local ox, oy = x + (w - 4 * c) / 2, y + (h - 3 * c) / 2
  local function at(i, j) return ox + (i + 0.5) * c, oy + (j + 0.5) * c end
  local paths = { { { 0, 2 }, { 0, 0 }, { 2, 0 } }, { { 1, 2 }, { 1, 1 }, { 3, 1 }, { 3, 0 } } }
  local grow = (Ui.time / 2.5) % 1.4
  for k, p in ipairs(paths) do
    love.graphics.setColor(tone(k))
    love.graphics.setLineWidth(c * 0.3)
    for j = 2, #p do
      local t = math.max(0, math.min(1, grow * (#p - 1) - (j - 2)))
      if t > 0 then
        local ax, ay = at(p[j - 1][1], p[j - 1][2])
        local bx, by = at(p[j][1], p[j][2])
        love.graphics.line(ax, ay, ax + (bx - ax) * t, ay + (by - ay) * t)
      end
    end
    love.graphics.setLineWidth(1)
    for _, e in ipairs({ p[1], p[#p] }) do
      local px, py = at(e[1], e[2])
      love.graphics.circle("fill", px, py, c * 0.34, 20)
    end
  end
end

return Game
