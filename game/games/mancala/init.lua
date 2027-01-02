-- =========================================================
-- games/mancala/init.lua – Mancala, sul tavolo comune
-- =========================================================
local TableGame = require("core.tablegame")
local Logic     = require("games.mancala.logic")
local Ui        = require("core.ui")
local Theme     = require("core.theme")
local Text      = require("core.phonemenu").text

Logic.breathe = TableGame.breathe
local g = love.graphics

local function seed(cx, cy, r, i)
  if Theme.classic then g.setColor(i % 3 == 0 and Ui.C.cardRed or i % 3 == 1 and Ui.C.stoneDark or Ui.C.stoneRing)
  else g.setColor(i % 3 == 0 and Ui.C.accent or i % 3 == 1 and Ui.C.dark or Ui.C.mid) end
  g.circle("fill", cx, cy, r, 14)
end

-- n semi dentro un cerchio di raggio rad, a spirale (sempre nello stesso posto)
local function seeds(cx, cy, rad, n, r)
  for i = 1, n do
    local d = math.min(rad - r, r * 1.5 * math.sqrt(i - 0.6))
    local a = i * 2.4
    seed(cx + math.cos(a) * d, cy + math.sin(a) * d, r, i)
  end
end

local function draw(s, v)
  local cw = math.floor(math.min(v.w / 8, 92))
  local bw, bh = cw * 8, math.floor(math.min(v.h - 40, cw * 3))
  local x, y = v.x + math.floor((v.w - bw) / 2), v.y + math.floor((v.h - bh) / 2)
  local pr = math.min(cw * 0.44, bh * 0.22)

  g.setColor(Ui.C.square)
  g.rectangle("fill", x, y, bw, bh, 30)
  g.setColor(Ui.C.mid)
  g.rectangle("line", x, y, bw, bh, 30)

  local function store(i, sx)
    g.setColor(Ui.C.boardLight)
    g.rectangle("fill", sx + 6, y + 10, cw - 12, bh - 20, (cw - 12) / 2)
    if s.last == i then
      g.setColor(Ui.C.mark); g.setLineWidth(3)
      g.rectangle("line", sx + 6, y + 10, cw - 12, bh - 20, (cw - 12) / 2); g.setLineWidth(1)
    end
    local n = s.p[i]
    for k = 1, n do
      seed(sx + cw / 2 + ((k - 1) % 3 - 1) * 11, y + bh - 24 - math.floor((k - 1) / 3) * 9, 5, k)
    end
    Text(tostring(n), sx, y + 16, 24, TableGame.ink(), { bold = true, align = "center", w = cw })
  end
  store(14, x)
  store(7, x + bw - cw)

  local legal = {}
  if v.human then for _, mv in ipairs(Logic.moves(s)) do legal[mv] = true end end
  for k = 0, 5 do
    for _, side in ipairs({ { i = 1 + k, col = k + 1, top = false }, { i = 13 - k, col = k + 1, top = true } }) do
      local i = side.i
      local cx, cy = x + (side.col + 0.5) * cw, y + (side.top and bh * 0.27 or bh * 0.73)
      g.setColor(Ui.C.boardLight)
      g.circle("fill", cx, cy, pr, 36)
      if legal[i] then
        g.setColor(Ui.C.accent); g.setLineWidth(2.5)
        g.circle("line", cx, cy, pr, 36)
      elseif s.last == i or s.from == i then
        g.setColor(Ui.C.mark); g.setLineWidth(1.5)
        g.circle("line", cx, cy, pr, 36)
      end
      g.setLineWidth(1)
      seeds(cx, cy, pr, s.p[i], 5)
      Text(tostring(s.p[i]), cx - cw / 2, side.top and y - 18 or y + bh + 3, 15,
        s.last == i and Ui.C.accent or Ui.C.mid, { bold = true, align = "center", w = cw })
      if legal[i] then v.spot(cx - cw / 2, cy - bh * 0.23, cw, bh * 0.46, function() v.play(i) end) end
    end
  end
  if s.note ~= "" and not v.over then
    Text(s.note, x + cw, y + bh / 2 - 9, 16, Ui.C.accent, { bold = true, align = "center", w = bw - 2 * cw })
  end
end

return TableGame.new({
  id = "mancala", title = "MANCALA", info = "SEEDS · 1-2P",
  tagline = "SOW YOUR SEEDS AND FILL YOUR STORE",
  names = { "BOTTOM", "TOP" }, logic = Logic, draw = draw, delay = 0.9,
  art = function(cx, cy, side)
    g.setColor(Ui.C.square); g.circle("fill", cx, cy, 30)
    seeds(cx, cy, 28, side == 1 and 7 or 12, 5)
  end,
  rules = {
    { "GOAL",
      "End with more seeds in your store",
      "(yours is on the right for BOTTOM).",
    },
    { "TURN",
      "Take all seeds from one of your pits",
      "and drop one in each next pit, going",
      "counter-clockwise, your store too.",
      "Last seed in your store: play again.",
      "Last seed in your empty pit: capture",
      "it and the pit in front.",
    },
    { "END",
      "When one side is empty, the other",
      "takes the seeds left in its pits.",
    },
    { "KEYS",
      "Arrows move · ENTER sow",
      "Z undo · P pause · ESC menu",
    },
    { "TOUCH",
      "Tap one of your pits.",
    },
  },
  icon = function(x, y, w, h)
    local cw = (w - 8) / 4
    local by = y + h * 0.18
    g.setColor(Ui.C.square)
    g.rectangle("fill", x + 4, by, w - 8, h * 0.64, 16)
    local t = math.floor(Ui.time / 0.5) % 5
    for k = 0, 3 do
      for row = 0, 1 do
        local cx, cy = x + 4 + cw * (k + 0.5), by + h * (0.17 + 0.3 * row)
        g.setColor(Ui.C.boardLight); g.circle("fill", cx, cy, cw * 0.42)
        seeds(cx, cy, cw * 0.4, (k + row * 2) % 3 + 2 + ((row == 1 and k == t - 1) and 2 or 0), 3)
      end
    end
  end,
})
