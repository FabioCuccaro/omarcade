-- =========================================================
-- games/go/init.lua – Go 9x9, sul tavolo comune
-- =========================================================
local TableGame = require("core.tablegame")
local Logic     = require("games.go.logic")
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
  g.rectangle("fill", x - 5, y - 5, size + 10, size + 10, 8)
  g.setColor(Ui.C.line)
  g.rectangle("line", x - 5, y - 5, size + 10, size + 10, 8)
  g.setColor(Ui.C.mid)
  for k = 0, N - 1 do
    local p = (k + 0.5) * cell
    g.line(x + cell / 2, y + p, x + size - cell / 2, y + p)
    g.line(x + p, y + cell / 2, x + p, y + size - cell / 2)
  end
  for _, h in ipairs({ { 2, 2 }, { 6, 2 }, { 4, 4 }, { 2, 6 }, { 6, 6 } }) do
    g.circle("fill", x + (h[1] + 0.5) * cell, y + (h[2] + 0.5) * cell, 3)
  end

  for i = 1, N * N do
    local cx, cy = center(i)
    if s.b[i] > 0 then
      local dead = s.dead and s.dead[i]
      local grow = i == s.last and math.min(1, 0.6 + v.age * 3) or 1
      TableGame.stone(s.b[i], cx, cy, cell * 0.46 * grow, dead and 0.35 or 1)
      if i == s.last then
        g.setColor(Ui.C.mark)
        g.circle("fill", cx, cy, cell * 0.12)
      end
    else
      if i == s.ko then
        g.setColor(Ui.C.mark)
        g.rectangle("line", cx - cell * 0.18, cy - cell * 0.18, cell * 0.36, cell * 0.36)
      end
      if v.human and not s.area then
        v.spot(cx - cell / 2, cy - cell / 2, cell, cell, function()
          if Logic.legal(s, i) then v.play(i)
          else v.nope(i == s.ko and "KO: PLAY ELSEWHERE FIRST" or "NO LIBERTIES THERE") end
        end, i)
      end
      if v.preview == i then
        TableGame.stone(s.turn, cx, cy, cell * 0.46, 0.5)
        g.setColor(Ui.C.mark)
        g.setLineWidth(2)
        g.circle("line", cx, cy, cell * 0.5, 24)
        g.setLineWidth(1)
      end
    end
    -- a partita finita: un quadratino nel territorio di ciascuno
    if s.own and (s.b[i] == 0 or (s.dead and s.dead[i])) and (s.own[i] or 0) > 0 then
      local t = cell * 0.13
      g.setColor(s.own[i] == 1 and Ui.C.stoneDark or Ui.C.stoneLight)
      g.rectangle("fill", cx - t, cy - t, 2 * t, 2 * t)
      g.setColor(Ui.C.stoneRing)
      g.rectangle("line", cx - t, cy - t, 2 * t, 2 * t)
    end
  end

  if not s.area then
    if s.last == Logic.PASS then v.button("PASS (THEY DID)", function() v.play(Logic.PASS) end, true)
    else v.button("PASS", function() v.play(Logic.PASS) end) end
  end
end

return TableGame.new({
  id = "go", title = "GO", info = "9x9 TERRITORY · 1-2P",
  tagline = "SURROUND MORE OF THE BOARD THAN THE OTHER SIDE",
  names = { "DARK", "LIGHT" }, logic = Logic, draw = draw, confirm = true, delay = 0.5,
  mark = function(p, cx, cy, r) TableGame.stone(p, cx, cy, r) end,
  art = function(cx, cy, side)
    local o = 3 - side
    TableGame.stone(o, cx, cy, 11)
    for _, d in ipairs({ { -22, 0 }, { 22, 0 }, { 0, -22 }, { 0, 22 } }) do TableGame.stone(side, cx + d[1], cy + d[2], 11) end
  end,
  rules = {
    { "GOAL",
      "Place stones to surround empty points.",
      "Score: your stones plus your territory.",
      "LIGHT gets 6.5 extra points.",
    },
    { "CAPTURE",
      "A group with no empty point next to it",
      "(no liberties) is removed.",
      "No suicide. KO: you can't retake one",
      "stone right away.",
    },
    { "END",
      "When both pass, dead stones are judged",
      "by the computer and points counted.",
    },
    { "KEYS",
      "Arrows move · ENTER place",
      "Z undo · P pause · ESC menu",
    },
    { "TOUCH",
      "Tap once to aim, tap again to place.",
      "PASS is on the right.",
    },
  },
  icon = function(x, y, w, h)
    local n = 5
    local cell = math.floor(math.min(w - 10, h - 10) / n)
    local bx, by = x + (w - cell * n) / 2, y + (h - cell * n) / 2
    g.setColor(Ui.C.boardLight)
    g.rectangle("fill", bx - 3, by - 3, cell * n + 6, cell * n + 6, 4)
    g.setColor(Ui.C.mid)
    for k = 0, n - 1 do
      g.line(bx + cell / 2, by + (k + 0.5) * cell, bx + (n - 0.5) * cell, by + (k + 0.5) * cell)
      g.line(bx + (k + 0.5) * cell, by + cell / 2, bx + (k + 0.5) * cell, by + (n - 0.5) * cell)
    end
    local function put(p, c, r, a) TableGame.stone(p, bx + (c + 0.5) * cell, by + (r + 0.5) * cell, cell * 0.46, a) end
    local t = Ui.time % 3
    put(2, 2, 2, t < 1.6 and 1 or math.max(0, 1 - (t - 1.6) * 3))
    put(1, 1, 2); put(1, 3, 2); put(1, 2, 1)
    if t > 1.2 then put(1, 2, 3) end
    put(2, 1, 1); put(2, 3, 3); put(2, 0, 3)
  end,
})
