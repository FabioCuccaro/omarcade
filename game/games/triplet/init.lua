-- =========================================================
-- games/triplet/init.lua – la "scheda" di TRIPLET (tre in fila)
-- I pezzi si riconoscono dalla FORMA (nei temi classici anche dal
-- colore). Il resto viene da core/puzzle.lua.
-- =========================================================

local Ui    = require("core.ui")
local Theme = require("core.theme")
local Sfx   = require("core.sfx")
local Logic = require("games.triplet.logic")

local Game = {
  id    = "triplet",
  title = "TRIPLET",
  info  = "THREE IN A ROW · 1P",
  category = "logic",
  rules = {
    { "GOAL",
      "Swap two neighbours to line up three",
      "or more equal pieces. Reach the target",
      "score before the moves run out.",
      "Longer lines and chains score more.",
    },
    { "KEYS",
      "Arrows move · ENTER pick up",
      "then an arrow swaps that way",
      "R restart · H best move · P pause",
    },
    { "TOUCH", "Swipe a piece, or tap two neighbours" },
    { "SCORE", "Fewer moves to the target is better." },
  },
}

local N, CELL = Logic.SIZE, 51
local X0, Y0 = 440 - N * CELL / 2, (360 - N * CELL) / 2

-- La forma numero k, centrata in (x, y), raggio r
local HUES = { "red", "blue", "green", "yellow", "purple", "teal" }
local TONES = { "ink", "accent", "mid", "accent", "ink", "mid" }
local function piece(k, x, y, r)
  love.graphics.setColor(Theme.classic and Theme.hue(HUES[k]) or Ui.C[TONES[k]])
  if k == 1 then love.graphics.circle("fill", x, y, r, 32)
  elseif k == 2 then love.graphics.rectangle("fill", x - r * 0.85, y - r * 0.85, r * 1.7, r * 1.7, 3)
  elseif k == 3 then love.graphics.polygon("fill", x, y - r, x + r, y + r * 0.8, x - r, y + r * 0.8)
  elseif k == 4 then love.graphics.polygon("fill", x, y - r * 1.1, x + r * 1.1, y, x, y + r * 1.1, x - r * 1.1, y)
  elseif k == 5 then
    love.graphics.setLineWidth(r * 0.45)
    love.graphics.circle("line", x, y, r * 0.75, 32)
    love.graphics.setLineWidth(1)
  else
    local a = r * 0.34
    love.graphics.rectangle("fill", x - r, y - a, 2 * r, 2 * a, 2)
    love.graphics.rectangle("fill", x - a, y - r, 2 * a, 2 * r, 2)
  end
end

local function xy(i) return X0 + ((i - 1) % N) * CELL, Y0 + math.floor((i - 1) / N) * CELL end
local function cellAt(x, y)
  local cx, cy = math.floor((x - X0) / CELL), math.floor((y - Y0) / CELL)
  if cx >= 0 and cx < N and cy >= 0 and cy < N then return cy * N + cx + 1 end
end

local function swap(P, a, b)
  P.data.sel, P.data.from = nil, nil
  if Logic.swap(P.s, a, b) then
    P.commit(P.s.chain > 1 and "pz_good" or "pz_put")
    return true
  end
  Sfx.play("nope")
end

require("core.puzzle").game(Game, {
  logic = Logic,
  hint = "LINE UP THREE · REACH THE TARGET",
  demoText = "The computer picks the best move",
  won = "DONE", lost = "NO MOVES",
  undo = false,
  demoWait = 0.7,
  keys = { { "ENTER", "PICK" }, { "H", "BEST" }, { "R", "RESTART" }, { "ESC", "MENU" } },
  par = function() return nil end,
  help = "SWIPE OR CLICK TWO\nNEIGHBOURS TO SWAP",
  touchHelp = "SWIPE A PIECE\nTO SWAP IT",
  board = function() return { x = X0, y = Y0, w = N * CELL, h = N * CELL } end,
  endText = function(P) return string.format("%d POINTS · %d MOVES", P.s.score, P.s.moves) end,
  stats = function(P)
    return { { "SCORE", P.s.score }, { "TARGET", P.s.target }, { "MOVES LEFT", P.s.limit - P.s.moves } }
  end,
  update = function(P, dt)
    if P.data.seen ~= P.s.moves then P.data.seen, P.data.t = P.s.moves, 0 end
    P.data.t = (P.data.t or 1) + dt
  end,
  draw = function(P)
    local t = math.min(1, (P.data.t or 1) / 0.3)
    for i = 1, N * N do
      local x, y = xy(i)
      love.graphics.setColor(i == P.data.sel and Ui.C.trail or Ui.C.white)
      love.graphics.rectangle("fill", x + 1.5, y + 1.5, CELL - 3, CELL - 3, 5)
    end
    local sx, sy, sw, sh = love.graphics.getScissor()
    local ax, ay = love.graphics.transformPoint(X0, Y0)
    local bx, by = love.graphics.transformPoint(X0 + N * CELL, Y0 + N * CELL)
    love.graphics.intersectScissor(ax, ay, bx - ax, by - ay)
    for i = 1, N * N do
      local x, y = xy(i)
      local fall = (P.s.drop[i] or 0) * CELL * (1 - t * t)
      piece(P.s.cells[i], x + CELL / 2, y + CELL / 2 - fall, CELL * 0.3)
    end
    if sx then love.graphics.setScissor(sx, sy, sw, sh) else love.graphics.setScissor() end
    if P.cursor and P.playing() then
      local x, y = xy(P.cursor)
      love.graphics.setColor(Ui.C.ink)
      love.graphics.setLineWidth(3)
      love.graphics.rectangle("line", x, y, CELL, CELL, 6)
      love.graphics.setLineWidth(1)
    end
  end,
  tap = function(P, x, y)
    local i = cellAt(x, y)
    if not i then P.data.sel = nil return end
    P.cursor = nil
    if P.data.sel and P.data.sel ~= i and (math.abs(i - P.data.sel) == 1 or math.abs(i - P.data.sel) == N) then
      swap(P, P.data.sel, i)
    else
      P.data.sel, P.data.from = i, { x = x, y = y, i = i }
    end
  end,
  -- swipe: appena il dito si è mosso abbastanza, si scambia da quella parte
  drag = function(P, x, y)
    local f = P.data.from
    if not f then return end
    local dx, dy = x - f.x, y - f.y
    if math.max(math.abs(dx), math.abs(dy)) < CELL * 0.6 then return end
    local cx, cy = (f.i - 1) % N, math.floor((f.i - 1) / N)
    if math.abs(dx) > math.abs(dy) then cx = cx + (dx > 0 and 1 or -1) else cy = cy + (dy > 0 and 1 or -1) end
    P.data.from = nil
    if cx >= 0 and cx < N and cy >= 0 and cy < N then swap(P, f.i, cy * N + cx + 1) end
  end,
  key = function(P, key)
    local i = P.cursor or 25
    local cx, cy = (i - 1) % N, math.floor((i - 1) / N)
    if key == "return" or key == "kpenter" or key == "space" then
      P.cursor = i
      P.data.sel = P.data.sel ~= i and i or nil
      return true
    end
    if key == "left" then cx = cx - 1
    elseif key == "right" then cx = cx + 1
    elseif key == "up" then cy = cy - 1
    elseif key == "down" then cy = cy + 1
    else return false end
    local j = (cy % N) * N + cx % N + 1
    if P.data.sel and cx >= 0 and cx < N and cy >= 0 and cy < N then
      if swap(P, P.data.sel, j) then P.cursor = j end
      P.data.sel = nil
    else
      P.cursor = j
    end
    return true
  end,
  art = function(cx, y)
    for k = 1, 6 do piece(k, cx - 100 + (k - 1) * 40, y + 16, 11) end
  end,
})

function Game.icon(x, y, w, h)
  local c = math.floor(math.min(w / 4, h / 3.4))
  local ox, oy = x + (w - 3 * c) / 2, y + (h - 3 * c) / 2
  local rows = { { 1, 2, 4 }, { 2, 2, 2 }, { 5, 3, 1 } }
  local blink = math.floor(Ui.time * 2) % 4 == 0
  for j = 1, 3 do
    for i = 1, 3 do
      if not (blink and j == 2) then
        piece(rows[j][i], ox + (i - 0.5) * c, oy + (j - 0.5) * c, c * 0.34)
      end
    end
  end
end

return Game
