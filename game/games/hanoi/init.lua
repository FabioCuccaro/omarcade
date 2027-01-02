-- =========================================================
-- games/hanoi/init.lua – la "scheda" della TORRE DI HANOI
-- Il resto viene da core/puzzle.lua.
-- =========================================================

local Ui    = require("core.ui")
local Fonts = require("core.fonts")
local Sfx   = require("core.sfx")
local Logic = require("games.hanoi.logic")

local Game = {
  id    = "hanoi",
  title = "HANOI",
  info  = "MOVE THE TOWER · 1P",
  category = "logic",
  rules = {
    { "GOAL",
      "Move the whole tower to the third peg,",
      "one disc at a time. A disc never goes",
      "on top of a smaller one.",
    },
    { "KEYS",
      "1 2 3 pick a peg (or arrows + ENTER)",
      "U undo · Y redo · R reset · H hint",
    },
    { "TOUCH", "Tap a peg to lift, tap another to drop" },
    { "SCORE", "Fewer moves is better. PAR is perfect." },
  },
}

local PW, X0 = 170, 440 - 255

local function tap(P, p)
  if P.over() then return end
  local a = P.data.from
  P.data.peg = p
  if not a then
    if #P.s.pegs[p] > 0 then P.data.from = p; Sfx.play("move") end
  elseif a == p then
    P.data.from = nil
  elseif Logic.move(P.s, a, p) then
    P.data.from = nil
    P.commit("pz_put")
  else
    Sfx.play("nope")
  end
end

local function disc(cx, y, d, n, h)
  local w = 34 + (d - 1) * (126 / math.max(1, n - 1))
  love.graphics.setColor(d % 2 == 1 and Ui.C.accent or Ui.C.ink)
  love.graphics.rectangle("fill", cx - w / 2, y + 1, w, h - 2, h / 3)
  Ui.text(tostring(d), cx - 20, y + h / 2 - 7, Ui.C.panel, Fonts.tiny, "center", 40)
end

require("core.puzzle").game(Game, {
  logic = Logic,
  hint = "MOVE THE TOWER TO THE THIRD PEG",
  demoText = "The perfect solution, move by move",
  won = "MOVED",
  endTop = true,
  demoWait = 0.35,
  name = function(i) return (i + 2) .. " DISCS" end,
  keys = { { "1 2 3", "PEG" }, { "U", "UNDO" }, { "H", "HINT" }, { "ESC", "MENU" } },
  help = "CLICK A PEG TO LIFT\nANOTHER TO DROP",
  touchHelp = "TAP A PEG TO LIFT\nANOTHER TO DROP",
  board = function() return { x = X0 - 10, y = 20, w = 530, h = 320 } end,
  stats = function(P) return { { "DISCS", P.s.n }, { "MOVES", P.s.moves }, { "PAR", P.par } } end,
  draw = function(P)
    local s = P.s
    local h = math.min(30, 240 / s.n)
    love.graphics.setColor(Ui.C.line)
    love.graphics.rectangle("fill", X0 - 5, 308, 520, 10, 4)
    for p = 1, 3 do
      local cx = X0 + (p - 0.5) * PW
      love.graphics.setColor(P.data.from == p and Ui.C.trail or Ui.C.line)
      love.graphics.rectangle("fill", cx - 5, 58, 10, 252, 4)
      Ui.text(tostring(p), cx - 20, 322, Ui.C.mid, Fonts.tiny, "center", 40)
      for k, d in ipairs(s.pegs[p]) do
        if not (P.data.from == p and k == #s.pegs[p]) then disc(cx, 308 - k * h, d, s.n, h) end
      end
    end
    local a = P.data.from
    if a and s.pegs[a][#s.pegs[a]] then
      disc(X0 + (a - 0.5) * PW, 40 - h / 2, s.pegs[a][#s.pegs[a]], s.n, h)
    end
    if P.data.cursor and P.playing() then
      local cx = X0 + (P.data.cursor - 0.5) * PW
      love.graphics.setColor(Ui.C.accent)
      love.graphics.polygon("fill", cx - 8, 338, cx + 8, 338, cx, 330)
    end
  end,
  tap = function(P, x, y)
    local p = math.floor((x - X0) / PW) + 1
    P.data.cursor = nil
    if p >= 1 and p <= 3 then tap(P, p) end
  end,
  key = function(P, key)
    local d = P.data
    if key == "1" or key == "2" or key == "3" then tap(P, tonumber(key))
    elseif key == "left" then d.cursor = ((d.cursor or 1) - 2) % 3 + 1
    elseif key == "right" then d.cursor = (d.cursor or 0) % 3 + 1
    elseif key == "return" or key == "kpenter" or key == "space" then
      d.cursor = d.cursor or 1
      tap(P, d.cursor)
    else return false end
    return true
  end,
  art = function(cx, y)
    for d = 1, 3 do
      love.graphics.setColor(d % 2 == 1 and Ui.C.accent or Ui.C.ink)
      love.graphics.rectangle("fill", cx - d * 18, y + (d - 1) * 11, d * 36, 9, 3)
    end
  end,
})

function Game.icon(x, y, w, h)
  local k = math.min(w / 100, h / 70)
  local cx, base = x + w / 2, y + h / 2 + 24 * k
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("fill", cx - 45 * k, base, 90 * k, 4 * k, 2)
  love.graphics.rectangle("fill", cx - 2 * k, base - 50 * k, 4 * k, 50 * k, 2)
  local lift = math.max(0, math.sin(Ui.time * 2)) * 16 * k
  for i, wd in ipairs({ 70, 50, 30 }) do
    love.graphics.setColor(i % 2 == 1 and Ui.C.accent or Ui.C.ink)
    love.graphics.rectangle("fill", cx - wd * k / 2, base - i * 12 * k - (i == 3 and lift or 0), wd * k, 11 * k, 4)
  end
end

return Game
