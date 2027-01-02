-- =========================================================
-- games/kakuro/init.lua – la "scheda" di KAKURO (cruciverba di somme)
-- Il resto viene da core/puzzle.lua.
-- =========================================================

local Ui    = require("core.ui")
local Fonts = require("core.fonts")
local Sfx   = require("core.sfx")
local Screen = require("core.screen")
local Logic = require("games.kakuro.logic")

local Game = {
  id    = "kakuro",
  title = "KAKURO",
  info  = "CROSS SUMS · 1P",
  category = "logic",
  rules = {
    { "GOAL",
      "Write 1-9 in the white cells. Each run",
      "must add up to its number: across on the",
      "right of the line, down on the left.",
      "No digit repeats inside a run.",
    },
    { "KEYS",
      "Arrows move · 1-9 write · 0/DEL erase",
      "U undo · Y redo · R reset · H one digit",
    },
    { "TOUCH", "Tap a cell, then a number on the pad" },
    { "SCORE", "Fastest time on each puzzle." },
  },
}

local SIZE = 352
local X0, Y0 = 440 - SIZE / 2, 4
local PAD, PX = 60, 10            -- il tastierino (colonna destra)
local function padY() return Screen.portrait and 4 or 60 end

local function padRect(d)          -- d = 1..9, 10 = cancella
  if d == 10 then return PX, padY() + 3 * PAD, 3 * PAD - 4, PAD - 4 end
  return PX + ((d - 1) % 3) * PAD, padY() + math.floor((d - 1) / 3) * PAD, PAD - 4, PAD - 4
end

local function firstWhite(s)
  for i = 1, s.n * s.n do if s.white[i] then return i end end
end

local function put(P, v)
  local i = P.cursor or firstWhite(P.s)
  P.cursor = i
  if P.over() then return end
  if Logic.set(P.s, i, v) then P.commit("pz_put") else Sfx.play("move") end
end

require("core.puzzle").game(Game, {
  logic = Logic,
  hint = "EVERY RUN ADDS UP TO ITS NUMBER",
  demoText = "Watch the digits fall into place",
  time = true,
  demoWait = 0.3,
  par = function() return nil end,
  name = function(i) local n = Logic.load(i).n - 1; return string.format("%02d · %dX%d", i, n, n) end,
  keys = { { "1-9", "WRITE" }, { "U", "UNDO" }, { "H", "HINT" }, { "ESC", "MENU" } },
  board = function() return { x = X0, y = Y0, w = SIZE, h = SIZE } end,
  stats = function(P)
    local left = 0
    for i = 1, P.s.n * P.s.n do if P.s.white[i] and P.s.cells[i] == 0 then left = left + 1 end end
    return { { "SIZE", (P.s.n - 1) .. "X" .. (P.s.n - 1) }, { "TO FILL", left } }
  end,
  draw = function(P)
    local s = P.s
    local c = SIZE / s.n
    local function xy(i) return X0 + ((i - 1) % s.n) * c, Y0 + math.floor((i - 1) / s.n) * c end
    local bad, clues = {}, {}
    for _, run in ipairs(s.runs) do
      local state = Logic.runState(s, run)
      clues[run.head] = clues[run.head] or {}
      clues[run.head][run.across and "across" or "down"] = { sum = run.sum, state = state }
      if state == "bad" then for _, i in ipairs(run.cells) do bad[i] = true end end
    end
    local big = c > 55
    for i = 1, s.n * s.n do
      local x, y = xy(i)
      if s.white[i] then
        love.graphics.setColor(i == P.cursor and P.playing() and Ui.C.trail or Ui.C.white)
        love.graphics.rectangle("fill", x + 1, y + 1, c - 2, c - 2, 4)
        if s.cells[i] > 0 then
          local font = Fonts.bold
          Ui.text(tostring(s.cells[i]), x, y + c / 2 - font:getHeight() / Fonts.scale / 2,
            bad[i] and Ui.C.accent or Ui.C.ink, font, "center", c)
        end
        love.graphics.setColor(bad[i] and Ui.C.accent or Ui.C.line)
        love.graphics.rectangle("line", x + 1.5, y + 1.5, c - 3, c - 3, 4)
      else
        love.graphics.setColor(Ui.C.line)
        love.graphics.rectangle("fill", x + 1, y + 1, c - 2, c - 2, 4)
        local k = clues[i]
        if k then
          love.graphics.setColor(Ui.C.panel)
          love.graphics.line(x + 3, y + 3, x + c - 3, y + c - 3)
          local font = big and Fonts.small or Fonts.tiny
          local function color(q) return q.state == "bad" and Ui.C.accent or Ui.C.ink end
          if k.across then
            Ui.text(tostring(k.across.sum), x + c * 0.4, y + c * 0.07, color(k.across), font, "right", c * 0.52)
          end
          if k.down then
            Ui.text(tostring(k.down.sum), x + c * 0.07, y + c * 0.93 - (big and 18 or 14), color(k.down), font)
          end
        end
      end
    end
  end,
  panel = function(P)
    for d = 1, 10 do
      local x, y, w, h = padRect(d)
      love.graphics.setColor(Ui.C.white)
      love.graphics.rectangle("fill", x, y, w, h, 6)
      love.graphics.setColor(Ui.C.line)
      love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 6)
      Ui.text(d == 10 and "ERASE" or tostring(d), x, y + h / 2 - Fonts.bold:getHeight() / Fonts.scale / 2,
        Ui.C.ink, Fonts.bold, "center", w)
    end
  end,
  panelTap = function(P, x, y)
    for d = 1, 10 do
      local kx, ky, w, h = padRect(d)
      if x >= kx and x < kx + w + 4 and y >= ky and y < ky + h + 4 then put(P, d == 10 and 0 or d) return end
    end
  end,
  tap = function(P, x, y)
    local c = SIZE / P.s.n
    local cx, cy = math.floor((x - X0) / c), math.floor((y - Y0) / c)
    local i = cy * P.s.n + cx + 1
    if cx >= 0 and cx < P.s.n and cy >= 0 and cy < P.s.n and P.s.white[i] then
      P.cursor = i
      Sfx.play("move")
    end
  end,
  key = function(P, key)
    local d = tonumber(key:match("^k?p?(%d)$"))
    if d then put(P, d) return true end
    if key == "delete" or key == "backspace" then put(P, 0) return true end
    local step = key == "left" and -1 or key == "right" and 1 or key == "up" and -P.s.n
      or key == "down" and P.s.n
    if not step then return false end
    -- salta le caselle nere
    local i, total = P.cursor or firstWhite(P.s), P.s.n * P.s.n
    repeat i = (i - 1 + step) % total + 1 until P.s.white[i]
    P.cursor = i
    Sfx.play("move")
    return true
  end,
  art = function(cx, y)
    local t = { "4", "1", "3", "2" }
    for i = 1, 4 do
      local x = cx - 68 + (i - 1) * 34
      love.graphics.setColor(i == 1 and Ui.C.line or Ui.C.white)
      love.graphics.rectangle("fill", x, y, 32, 32, 4)
      Ui.text(i == 1 and "6" or t[i], x, y + 7, Ui.C.ink, Fonts.small, "center", 32)
    end
  end,
})

function Game.icon(x, y, w, h)
  local c = math.floor(math.min(w / 4, h / 3.4))
  local ox, oy = x + (w - 3 * c) / 2, y + (h - 3 * c) / 2
  local rows = { "##.", "#..", "..." }
  local lit = math.floor(Ui.time * 2) % 9
  local k = 0
  for j = 1, 3 do
    for i = 1, 3 do
      local white = not (j == 1 and i == 1)
      love.graphics.setColor((j == 1 or i == 1) and Ui.C.line or Ui.C.white)
      love.graphics.rectangle("fill", ox + (i - 1) * c + 1, oy + (j - 1) * c + 1, c - 2, c - 2, 3)
      if j > 1 and i > 1 then
        k = k + 1
        love.graphics.setColor(k == lit % 5 and Ui.C.accent or Ui.C.ink)
        love.graphics.circle("fill", ox + (i - 0.5) * c, oy + (j - 0.5) * c, c * 0.14)
      elseif white then
        love.graphics.setColor(Ui.C.ink)
        love.graphics.line(ox + (i - 1) * c + 4, oy + (j - 1) * c + 4, ox + i * c - 4, oy + j * c - 4)
      end
    end
  end
end

return Game
