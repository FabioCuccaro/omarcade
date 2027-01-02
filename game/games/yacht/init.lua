-- =========================================================
-- games/yacht/init.lua – Yacht, i cinque dadi, sul tavolo comune
-- =========================================================
local TableGame = require("core.tablegame")
local Logic     = require("games.yacht.logic")
local Ui        = require("core.ui")
local Text      = require("core.phonemenu").text

Logic.breathe = TableGame.breathe
local g = love.graphics

local function draw(s, v)
  local size = math.floor(math.min(70, v.h * 0.2))
  local gap = 12
  local rowW = 5 * size + 4 * gap + 24 + 130
  local x = v.x + math.floor((v.w - rowW) / 2)
  local y = v.y + 2

  for i = 1, 5 do
    local dx = x + (i - 1) * (size + gap)
    local shown = s.dice[i]
    if s.rolls == 0 then shown = 0
    elseif v.age < 0.3 and not s.held[i] then shown = (math.floor(v.age * 30) + i * 2) % 6 + 1 end
    TableGame.die(dx, y, size, shown, false, s.held[i])
    if s.rolls > 0 and s.rolls < 3 then v.spot(dx, y, size, size, function() v.play({ hold = i }) end) end
  end
  local bx, can = x + 5 * (size + gap) + 12, v.human and s.rolls < 3
  g.setColor(can and Ui.C.accent or Ui.C.white)
  g.rectangle("fill", bx, y, 130, size, 8)
  Text(s.rolls < 3 and "ROLL" or "SCORE IT", bx, y + size / 2 - 18, 19, can and Ui.C.white or Ui.C.mid, { bold = true, align = "center", w = 130 })
  Text(s.rolls < 3 and (3 - s.rolls) .. " LEFT" or "PICK A BOX", bx, y + size / 2 + 6, 13, can and Ui.C.white or Ui.C.mid, { align = "center", w = 130 })
  if s.rolls < 3 then v.spot(bx, y, 130, size, function() v.play({ roll = true }) end) end

  -- Le caselle: numeri a sinistra, combinazioni a destra; P1 e P2 in colonna
  local top = y + size + 10
  local rh = math.floor((v.y + v.h - top) / 7)
  local colW = math.min(320, (v.w - 14) / 2)
  local lx = v.x + math.floor((v.w - 2 * colW - 14) / 2)
  for c = 1, 13 do
    local left = c <= 6
    local cx, cy = left and lx or lx + colW + 14, top + ((left and c or c - 6) - 1) * rh
    local free = s.card[s.turn][c] < 0
    g.setColor(Ui.C.white)
    g.rectangle("fill", cx, cy, colW, rh - 3, 5)
    local pickable = v.human and free and s.rolls > 0
    g.setColor(pickable and Ui.C.accent or Ui.C.line)
    g.rectangle("line", cx, cy, colW, rh - 3, 5)
    local ty = cy + (rh - 3) / 2 - 9
    Text(Logic.CATS[c], cx + 10, ty, 15, free and Ui.C.ink or Ui.C.mid, { bold = true, max = colW - 130 })
    for p = 1, 2 do
      local px = cx + colW - 110 + (p - 1) * 54
      if p == s.turn then
        g.setColor(Ui.C.ghost)
        g.rectangle("fill", px, cy + 2, 50, rh - 7, 4)
      end
      local got = s.card[p][c]
      if got >= 0 then
        Text(tostring(got), px, ty, 16, Ui.C.ink, { bold = true, align = "center", w = 50 })
      elseif p == s.turn and s.rolls > 0 and v.age >= 0.3 then
        Text(tostring(Logic.value(c, s.dice)), px, ty, 16, Ui.C.accent, { align = "center", w = 50 })
      end
    end
    if pickable then v.spot(cx, cy, colW, rh - 3, function() v.play({ cat = c }) end) end
  end
  -- la settima riga a sinistra: il premio dei numeri
  local cy = top + 6 * rh + (rh - 3) / 2 - 9
  Text("BONUS 35 AT 63", lx + 10, cy, 14, Ui.C.mid, { max = colW - 130 })
  for p = 1, 2 do
    local u = Logic.upper(s, p)
    Text(u >= 63 and "+35" or u .. "/63", lx + colW - 110 + (p - 1) * 54, cy, 14,
      u >= 63 and Ui.C.accent or Ui.C.mid, { bold = true, align = "center", w = 50 })
  end
end

return TableGame.new({
  id = "yacht", title = "YACHT", info = "FIVE DICE · 1-2P",
  tagline = "ROLL FIVE DICE · FILL ALL THIRTEEN BOXES",
  names = { "PLAYER 1", "PLAYER 2" }, logic = Logic, draw = draw, noUndo = true, delay = 0.6,
  art = function(cx, cy, side)
    TableGame.die(cx - 34, cy - 24, 32, side == 1 and 5 or 2)
    TableGame.die(cx + 2, cy - 6, 32, side == 1 and 6 or 4, false, side == 2)
  end,
  rules = {
    { "GOAL",
      "13 turns each. Every turn you fill one",
      "box. Highest total wins.",
    },
    { "TURN",
      "Roll up to 3 times. Tap dice to hold",
      "them, then pick a free box.",
      "A box that does not fit scores 0.",
    },
    { "SCORES",
      "FULL HOUSE 25 · SM STRAIGHT 30",
      "LG STRAIGHT 40 · YACHT 50",
      "Numbers at 63 or more: +35.",
      "A second YACHT after a 50: +100.",
    },
    { "KEYS",
      "Arrows move · ENTER roll / hold / score",
    },
    { "TOUCH",
      "Tap ROLL, the dice, then a box.",
    },
  },
  icon = function(x, y, w, h)
    local d = math.floor(math.min(w, h) * 0.3)
    local t = math.floor(Ui.time / 1.6)
    local roll = Ui.time % 1.6 < 0.35
    local spots = { { 0.06, 0.1 }, { 0.38, 0.06 }, { 0.68, 0.18 }, { 0.18, 0.55 }, { 0.55, 0.58 } }
    for i, p in ipairs(spots) do
      local n = roll and (math.floor(Ui.time * 20) + i) % 6 + 1 or (t * 5 + i * i) % 6 + 1
      TableGame.die(x + w * p[1], y + h * p[2], d, n, false, (t + i) % 4 == 0)
    end
  end,
})
