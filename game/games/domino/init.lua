-- =========================================================
-- games/domino/init.lua – Domino, sul tavolo comune
-- In due si passa il telefono: tra un turno e l'altro la mano si copre.
-- =========================================================
local TableGame = require("core.tablegame")
local Logic     = require("games.domino.logic")
local Ui        = require("core.ui")
local Text      = require("core.phonemenu").text

Logic.breathe = TableGame.breathe
local g = love.graphics

local PIPS = { [0] = {}, { 5 }, { 1, 9 }, { 1, 5, 9 }, { 1, 3, 7, 9 }, { 1, 3, 5, 7, 9 }, { 1, 3, 4, 6, 7, 9 } }
local function half(x, y, u, n)
  for _, i in ipairs(PIPS[n]) do
    g.circle("fill", x + u * (0.22 + 0.28 * ((i - 1) % 3)), y + u * (0.22 + 0.28 * math.floor((i - 1) / 3)), u * 0.095, 12)
  end
end

-- Una tessera: u = lato del quadrato. vertical = in piedi. back = coperta
local function tile(x, y, u, a, b, vertical, back, hot)
  local w, h = vertical and u or 2 * u, vertical and 2 * u or u
  g.setColor(back and Ui.C.stoneDark or Ui.C.white)
  g.rectangle("fill", x + 0.5, y + 0.5, w - 1, h - 1, u * 0.18)
  g.setColor(hot and Ui.C.accent or back and Ui.C.stoneRing or Ui.C.mid)
  g.setLineWidth(hot and 2.5 or 1)
  g.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, u * 0.18)
  g.setLineWidth(1)
  if back then return end
  g.setColor(Ui.C.line)
  if vertical then g.line(x + 3, y + u, x + u - 3, y + u) else g.line(x + u, y + 3, x + u, y + u - 3) end
  g.setColor(Ui.C.ink)
  half(x, y, u, a)
  half(vertical and x or x + u, vertical and y + u or y, u, b)
end

-- La fila a serpentina: va a destra, scende, torna a sinistra...
local function chain(s, x, y, w, h)
  local n = #s.chain
  if n == 0 then
    Text("PLAY ANY TILE", x, y + h / 2 - 9, 17, Ui.C.mid, { align = "center", w = w })
    return {}
  end
  local u, per, rows = 30, 1, 1
  while true do
    per = math.max(1, math.floor(w / (2 * u + 2)))
    rows = math.ceil(n / per)
    if rows * (u + 6) <= h or u <= 12 then break end
    u = u - 2
  end
  local pos = {}
  local ty = y + math.floor((h - rows * (u + 6)) / 2)
  local inRow = math.min(per, n)
  local tx = x + math.floor((w - inRow * (2 * u + 2)) / 2)
  for i, t in ipairs(s.chain) do
    local row, col = math.floor((i - 1) / per), (i - 1) % per
    local back = row % 2 == 1
    local px = tx + (back and inRow - 1 - col or col) * (2 * u + 2)
    local py = ty + row * (u + 6)
    tile(px, py, u, back and t[2] or t[1], back and t[1] or t[2], false, false, i == s.first)
    pos[i] = { x = px, y = py, u = u }
  end
  return pos
end

local function draw(s, v)
  local me = v.me
  local hand, other = s.hand[me], s.hand[3 - me]
  local u = math.floor(math.min(46, v.h / 8))
  local x, w = v.x, v.w

  -- l'avversario, coperto (a mano finita si scopre)
  local ou = math.floor(math.min(18, (w - 150) / math.max(1, #other) - 3))
  for i, t in ipairs(other) do
    tile(x + (i - 1) * (ou + 3), v.y, ou, t[1], t[2], true, not s.over)
  end
  Text("BONEYARD " .. #s.yard, x + w - 162, v.y + 2, 14, Ui.C.mid, { align = "right", w = 140 })
  Text("ROUND " .. s.round .. " · TO " .. Logic.TARGET, x + w - 182, v.y + 20, 13, Ui.C.mid, { align = "right", w = 160 })

  local top = v.y + math.max(2 * ou, 38) + 8
  local handY = v.y + v.h - 2 * u
  local pos = chain(s, x, top, w, handY - top - 34)

  local moves = v.human and not s.over and Logic.moves(s) or {}
  local can = {}
  for _, mv in ipairs(moves) do
    if mv.i then can[mv.i] = can[mv.i] or {}; table.insert(can[mv.i], mv) end
  end
  local hu = math.floor(math.min(u, (w - 6) / math.max(1, #hand) - 6))
  local total = #hand * (hu + 6) - 6
  for i, t in ipairs(hand) do
    local px = x + (w - total) / 2 + (i - 1) * (hu + 6)
    local py = handY - (v.sel == i and 8 or 0) + (2 * u - 2 * hu)
    tile(px, py, hu, t[1], t[2], true, false, can[i] ~= nil)
    if can[i] then
      v.spot(px - 3, py - 8, hu + 6, 2 * hu + 8, function()
        if #can[i] == 1 then v.play(can[i][1]) else v.select(i) end
      end)
    end
  end

  -- La tessera entra da tutte e due le parti: si sceglie l'estremità
  if v.sel and can[v.sel] and #can[v.sel] == 2 and pos[1] then
    for _, mv in ipairs(can[v.sel]) do
      local p = pos[mv.left and 1 or #pos]
      g.setColor(Ui.C.mark)
      g.setLineWidth(3)
      g.rectangle("line", p.x - 3, p.y - 3, 2 * p.u + 6, p.u + 6, 5)
      g.setLineWidth(1)
      local bx = mv.left and x or x + w - 130
      g.setColor(Ui.C.accent)
      g.rectangle("fill", bx, handY - 44, 130, 36, 8)
      Text(mv.left and "< THIS END" or "THAT END >", bx, handY - 35, 15, Ui.C.white, { bold = true, align = "center", w = 130 })
      v.spot(bx, handY - 44, 130, 36, function() v.play(mv) end)
    end
  elseif s.note ~= "" then
    Text(s.note, x, handY - 26, 16, Ui.C.accent, { bold = true, align = "center", w = w })
  end

  if s.over and not v.over then
    Text(s.winner == 0 and "NOBODY SCORES" or "ROUND TO P" .. s.winner, x, handY - 48, 15, Ui.C.ink, { bold = true, align = "center", w = w })
    v.button("NEXT ROUND", function() v.play({ next = true }) end, true)
  elseif moves[1] and moves[1].draw then
    v.button("DRAW", function() v.play({ draw = true }) end, true)
  elseif moves[1] and moves[1].pass then
    v.button("PASS", function() v.play({ pass = true }) end, true)
  end
end

return TableGame.new({
  id = "domino", title = "DOMINO", info = "MATCH THE ENDS · 1-2P",
  tagline = "MATCH THE NUMBERS · EMPTY YOUR HAND FIRST",
  names = { "PLAYER 1", "PLAYER 2" }, logic = Logic, draw = draw, noUndo = true, hidden = true, delay = 0.8,
  art = function(cx, cy, side)
    tile(cx - 28, cy - 14, 28, side == 1 and 6 or 3, side == 1 and 3 or 5)
  end,
  rules = {
    { "GOAL",
      "Empty your hand. The winner of a round",
      "scores the pips left in the other hand.",
      "First to 100 points wins.",
    },
    { "TURN",
      "Play a tile that matches one end of",
      "the line. If you can't, draw until you",
      "can. Boneyard empty: pass.",
      "Both pass: fewer pips wins the round.",
    },
    { "KEYS",
      "Arrows move · ENTER play / draw",
    },
    { "TOUCH",
      "Tap a tile with an orange border.",
    },
  },
  icon = function(x, y, w, h)
    local u = math.floor(math.min(w, h) * 0.24)
    local k = math.floor(Ui.time / 0.7) % 4
    tile(x + w / 2 - 2 * u - 1, y + h * 0.3, u, 6, 4)
    if k >= 1 then tile(x + w / 2 + 1, y + h * 0.3, u, 4, 2) end
    if k >= 2 then tile(x + w / 2 + u + 1, y + h * 0.3 + u + 2, u, 2, 5, true) end
    tile(x + w * 0.14, y + h * 0.62, u * 0.8, 1, 3, true)
    tile(x + w * 0.38, y + h * 0.62, u * 0.8, 5, 5, true)
  end,
})
