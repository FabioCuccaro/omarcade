-- =========================================================
-- games/pipes/init.lua – la "scheda" di PIPES (gira i tubi)
-- Il resto viene da core/puzzle.lua.
-- =========================================================

local Ui    = require("core.ui")
local Logic = require("games.pipes.logic")

local Game = {
  id    = "pipes",
  title = "PIPES",
  info  = "TURN AND CONNECT · 1P",
  category = "logic",
  rules = {
    { "GOAL",
      "Turn the pipes until the water from the",
      "source reaches every one of them.",
    },
    { "KEYS",
      "Arrows move · ENTER turn · X back",
      "Right click turns the other way",
      "U undo · R reset · H one right turn",
    },
    { "TOUCH", "Tap a pipe to turn it" },
    { "SCORE", "Fewer turns is better. PAR = fewest." },
  },
}

local SIZE = 352
local X0, Y0 = 440 - SIZE / 2, 4

local function pipe(mask, x, y, c, color)
  local mx, my = x + c / 2, y + c / 2
  local w = math.max(3, c * 0.2)
  love.graphics.setColor(color)
  for _, d in ipairs(Logic.DIRS) do
    if Logic.has(mask, d.bit) then
      love.graphics.rectangle("fill", mx + math.min(0, d.dx) * c / 2 - (d.dx == 0 and w / 2 or 0),
        my + math.min(0, d.dy) * c / 2 - (d.dy == 0 and w / 2 or 0),
        d.dx == 0 and w or c / 2, d.dy == 0 and w or c / 2)
    end
  end
  love.graphics.circle("fill", mx, my, w / 2, 16)
  -- i capi chiusi: un tondo, così si legge che il tubo finisce lì
  if mask == 1 or mask == 2 or mask == 4 or mask == 8 then love.graphics.circle("fill", mx, my, c * 0.2, 24) end
end

local function turn(P, i, dir)
  P.data.turned, P.data.t = i, 0
  Logic.turn(P.s, i, dir)
  P.commit("pz_put")
end

require("core.puzzle").game(Game, {
  logic = Logic,
  hint = "TURN THE PIPES · LET THE WATER REACH THEM ALL",
  demoText = "The computer turns them one by one",
  won = "FLOWING",
  demoWait = 0.15,
  name = function(i) local n = Logic.load(i).n; return string.format("%02d · %dX%d", i, n, n) end,
  help = "CLICK TURNS A PIPE\nRIGHT CLICK TURNS BACK",
  touchHelp = "TAP A PIPE\nTO TURN IT",
  board = function() return { x = X0, y = Y0, w = SIZE, h = SIZE } end,
  stats = function(P)
    local _, n = Logic.wet(P.s)
    return { { "CONNECTED", n .. " / " .. P.s.n * P.s.n }, { "TURNS", P.s.moves }, { "PAR", P.par } }
  end,
  update = function(P, dt) P.data.t = (P.data.t or 1) + dt end,
  draw = function(P)
    local s, c = P.s, SIZE / P.s.n
    local wet = Logic.wet(s)
    for i = 1, s.n * s.n do
      local x, y = X0 + ((i - 1) % s.n) * c, Y0 + math.floor((i - 1) / s.n) * c
      love.graphics.setColor(Ui.C.white)
      love.graphics.rectangle("fill", x + 1, y + 1, c - 2, c - 2, 4)
      love.graphics.push()
      if i == P.data.turned and (P.data.t or 1) < 0.12 then
        love.graphics.translate(x + c / 2, y + c / 2)
        love.graphics.rotate(-(1 - P.data.t / 0.12) * math.pi / 2)
        love.graphics.translate(-x - c / 2, -y - c / 2)
      end
      pipe(s.cells[i], x, y, c, wet[i] and Ui.C.accent or Ui.C.mid)
      love.graphics.pop()
      if i == s.source then
        love.graphics.setColor(Ui.C.ink)
        love.graphics.rectangle("fill", x + c * 0.32, y + c * 0.32, c * 0.36, c * 0.36, 3)
      end
    end
    if P.cursor and P.playing() then
      local x, y = X0 + ((P.cursor - 1) % s.n) * c, Y0 + math.floor((P.cursor - 1) / s.n) * c
      love.graphics.setColor(Ui.C.ink)
      love.graphics.setLineWidth(3)
      love.graphics.rectangle("line", x, y, c, c, 5)
      love.graphics.setLineWidth(1)
    end
  end,
  tap = function(P, x, y)
    local c = SIZE / P.s.n
    local cx, cy = math.floor((x - X0) / c), math.floor((y - Y0) / c)
    if P.over() or cx < 0 or cx >= P.s.n or cy < 0 or cy >= P.s.n then return end
    P.cursor = nil
    turn(P, cy * P.s.n + cx + 1, P.button == 2 and -1 or 1)
  end,
  key = function(P, key)
    local n = P.s.n
    local i = P.cursor or P.s.source
    local cx, cy = (i - 1) % n, math.floor((i - 1) / n)
    if key == "return" or key == "kpenter" or key == "space" or key == "x" then
      P.cursor = i
      turn(P, i, key == "x" and -1 or 1)
      return true
    end
    if key == "left" then cx = (cx - 1) % n
    elseif key == "right" then cx = (cx + 1) % n
    elseif key == "up" then cy = (cy - 1) % n
    elseif key == "down" then cy = (cy + 1) % n
    else return false end
    P.cursor = cy * n + cx + 1
    return true
  end,
  art = function(cx, y)
    for k, mask in ipairs({ 2, 14, 12 }) do pipe(mask, cx - 54 + (k - 1) * 36, y - 2, 36, Ui.C.accent) end
  end,
})

function Game.icon(x, y, w, h)
  local c = math.floor(math.min(w / 4, h / 3.2))
  local ox, oy = x + (w - 3 * c) / 2, y + (h - 2 * c) / 2
  local masks = { 6, 10, 12, 1, 3, 9 }
  local t = math.floor(Ui.time * 2)
  for i, m in ipairs(masks) do
    if i == 5 then for _ = 1, t % 4 do m = Logic.rot(m) end end
    pipe(m, ox + ((i - 1) % 3) * c, oy + math.floor((i - 1) / 3) * c, c, Ui.C.accent)
  end
end

return Game
