-- =========================================================
-- games/pegs/init.lua – la "scheda" di PEGS (solitario coi pioli)
-- Il resto viene da core/puzzle.lua.
-- =========================================================

local Ui    = require("core.ui")
local Sfx   = require("core.sfx")
local Logic = require("games.pegs.logic")

local Game = {
  id    = "pegs",
  title = "PEGS",
  info  = "PEG SOLITAIRE · 1P",
  category = "logic",
  rules = {
    { "GOAL",
      "A peg jumps over a neighbour into an",
      "empty hole and removes it. Leave just",
      "one peg on the board.",
    },
    { "KEYS",
      "Arrows move · ENTER pick a peg",
      "then an arrow jumps that way",
      "U undo · R reset · H hint",
    },
    { "TOUCH", "Tap a peg, then the hole to jump to" },
    { "SCORE",
      "Clear the level to unlock the next.",
      "Level 16 is the classic: try to finish",
      "in the middle.",
    },
  },
}

local N, CELL = Logic.N, 50
local X0, Y0 = 440 - N * CELL / 2, (360 - N * CELL) / 2

local function center(i) return X0 + ((i - 1) % N + 0.5) * CELL, Y0 + (math.floor((i - 1) / N) + 0.5) * CELL end

local function jump(P, a, b)
  if not Logic.jump(P.s, a, b) then return false end
  P.data.sel, P.cursor = nil, b
  P.commit("pz_put")
  return true
end

require("core.puzzle").game(Game, {
  logic = Logic,
  hint = "JUMP AND CLEAR · LEAVE ONE PEG",
  demoText = "The computer shows a way out",
  won = "CLEAR", lost = "STUCK",
  demoWait = 0.6,
  par = function() return nil end,
  name = function(i) return i == Logic.LEVELS and "16 · CLASSIC" or string.format("LEVEL %02d", i) end,
  help = "CLICK A PEG, THEN\nTHE HOLE TO JUMP TO",
  touchHelp = "TAP A PEG, THEN\nTHE HOLE TO JUMP TO",
  board = function() return { x = X0 - 6, y = Y0, w = N * CELL + 12, h = N * CELL } end,
  endText = function(P)
    if Logic.lost(P.s) then return Logic.count(P.s.peg) .. " PEGS LEFT · UNDO HELPS" end
    if P.s.classic and P.s.peg[Logic.CENTER] then return "ONE PEG, IN THE MIDDLE!" end
    return "ONE PEG LEFT · " .. P.s.moves .. " JUMPS"
  end,
  stats = function(P) return { { "PEGS", Logic.count(P.s.peg) }, { "JUMPS", P.s.moves } } end,
  draw = function(P)
    local s, sel = P.s, P.data.sel
    for i = 1, N * N do
      if Logic.HOLE[i] then
        local x, y = center(i)
        love.graphics.setColor(Ui.C.line)
        love.graphics.circle("fill", x, y, CELL * 0.2, 28)
        if s.peg[i] then
          love.graphics.setColor(i == sel and Ui.C.accent or Ui.C.ink)
          love.graphics.circle("fill", x, y, CELL * (i == sel and 0.4 or 0.34), 36)
          love.graphics.setColor(Ui.alpha(Ui.C.sheen, 0.18))
          love.graphics.circle("fill", x - 5, y - 5, CELL * 0.1, 16)
        end
      end
    end
    -- dove può saltare il piolo scelto
    if sel then
      for _, j in ipairs(Logic.JUMPS) do
        if j[1] == sel and s.peg[j[2]] and not s.peg[j[3]] then
          local x, y = center(j[3])
          love.graphics.setColor(Ui.C.accent)
          love.graphics.setLineWidth(2)
          love.graphics.circle("line", x, y, CELL * 0.32, 32)
          love.graphics.setLineWidth(1)
        end
      end
    end
    if P.cursor and P.playing() then
      local x, y = center(P.cursor)
      love.graphics.setColor(Ui.C.mid)
      love.graphics.rectangle("line", x - CELL / 2 + 1, y - CELL / 2 + 1, CELL - 2, CELL - 2, 6)
    end
  end,
  tap = function(P, x, y)
    local cx, cy = math.floor((x - X0) / CELL), math.floor((y - Y0) / CELL)
    local i = cy * N + cx + 1
    if P.over() or cx < 0 or cx >= N or cy < 0 or cy >= N or not Logic.HOLE[i] then return end
    P.cursor = nil
    if P.s.peg[i] then
      P.data.sel = P.data.sel ~= i and i or nil
      Sfx.play("move")
    elseif not (P.data.sel and jump(P, P.data.sel, i)) then
      Sfx.play("nope")
    end
  end,
  key = function(P, key)
    local i = P.cursor or Logic.CENTER
    local cx, cy = (i - 1) % N, math.floor((i - 1) / N)
    if key == "return" or key == "kpenter" or key == "space" then
      P.cursor = i
      P.data.sel = P.s.peg[i] and P.data.sel ~= i and i or nil
      return true
    end
    local dx = key == "left" and -1 or key == "right" and 1 or 0
    local dy = key == "up" and -1 or key == "down" and 1 or 0
    if dx == 0 and dy == 0 then return false end
    if P.data.sel then
      local tx, ty = cx + 2 * dx, cy + 2 * dy
      if tx >= 0 and tx < N and ty >= 0 and ty < N and jump(P, P.data.sel, ty * N + tx + 1) then return true end
      P.data.sel = nil
    end
    local nx, ny = cx + dx, cy + dy
    if nx >= 0 and nx < N and ny >= 0 and ny < N and Logic.HOLE[ny * N + nx + 1] then P.cursor = ny * N + nx + 1 end
    return true
  end,
  art = function(cx, y)
    for i = 1, 5 do
      love.graphics.setColor(i == 3 and Ui.C.line or i == 2 and Ui.C.accent or Ui.C.ink)
      love.graphics.circle("fill", cx + (i - 3) * 28, y + 16, i == 3 and 6 or 11, 28)
    end
  end,
})

function Game.icon(x, y, w, h)
  local c = math.floor(math.min(w / 6, h / 5.6))
  local ox, oy = x + (w - 5 * c) / 2, y + (h - 5 * c) / 2
  local empty = math.floor(Ui.time * 1.5) % 9
  local k = 0
  for j = 0, 4 do
    for i = 0, 4 do
      if (i >= 1 and i <= 3) or (j >= 1 and j <= 3) then
        k = k + 1
        love.graphics.setColor(k % 9 == empty and Ui.C.line or (i == 2 and j == 2) and Ui.C.accent or Ui.C.ink)
        love.graphics.circle("fill", ox + (i + 0.5) * c, oy + (j + 0.5) * c, c * (k % 9 == empty and 0.2 or 0.36), 20)
      end
    end
  end
end

return Game
