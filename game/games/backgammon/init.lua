-- =========================================================
-- games/backgammon/init.lua – Backgammon, sul tavolo comune
-- (core/tablegame.lua); regole e computer in logic.lua
-- =========================================================
local TableGame = require("core.tablegame")
local Logic     = require("games.backgammon.logic")
local Ui        = require("core.ui")
local Text      = require("core.phonemenu").text

Logic.breathe = TableGame.breathe
local g = love.graphics

-- Dove sta il punto k (nei numeri del giocatore 1): colonna 0..11 e sopra/sotto
local function place(k)
  if k <= 12 then return 12 - k, false end
  return k - 13, true
end

local function draw(s, v)
  local tray = 44
  local cw = math.floor((v.w - tray - 10) / 13)          -- 12 punte + il bar
  local bw = cw * 13
  local x, y, h = v.x + math.floor((v.w - bw - tray - 8) / 2), v.y, v.h
  local function colX(c) return x + c * cw + (c >= 6 and cw or 0) end

  g.setColor(Ui.C.boardLight)
  g.rectangle("fill", x, y, bw, h, 6)
  g.setColor(Ui.C.mid)
  g.rectangle("line", x + 0.5, y + 0.5, bw - 1, h - 1, 6)
  g.setColor(Ui.C.square)
  g.rectangle("fill", x + 6 * cw, y + 1, cw, h - 2)
  g.rectangle("fill", x + bw + 8, y, tray, h, 6)

  local p = s.turn
  local moves = v.human and Logic.moves(s) or {}
  local from = {}
  for _, mv in ipairs(moves) do from[mv.from] = from[mv.from] or {}; table.insert(from[mv.from], mv) end
  local sel = v.sel and from[v.sel] and v.sel
  local dest = {}                                         -- numeri del giocatore di turno
  for _, mv in ipairs(sel and from[sel] or {}) do
    dest[Logic.target(s, p, mv.from, mv.die)] = mv
  end
  local function own(k) return p == 1 and k or 25 - k end  -- punto del disegno -> del giocatore

  local r = math.min(cw * 0.44, h * 0.062)
  local function stack(player, n, cx, edge, up, hot)
    local gap = math.min(r * 2, (h * 0.42 - r * 2) / math.max(1, n - 1))
    for i = 1, n do
      local cy = edge + (up and -1 or 1) * (r + 2 + (i - 1) * gap)
      TableGame.stone(player, cx, cy, r)
      if hot and i == n then
        g.setColor(Ui.C.mark)
        g.setLineWidth(3)
        g.circle("line", cx, cy, r + 1, 32)
        g.setLineWidth(1)
      end
    end
  end

  local function tap(k)                                    -- k nei numeri di chi muove
    if dest[k] then v.play(dest[k])
    elseif from[k] then
      local list, first = from[k], Logic.target(s, p, k, from[k][1].die)
      local only = true
      for _, mv in ipairs(list) do only = only and Logic.target(s, p, k, mv.die) == first end
      if only then v.play(list[1]) else v.select(k) end
    else v.select(nil) end
  end

  for k = 1, 24 do
    local c, top = place(k)
    local px = colX(c)
    local base, tip = top and y or y + h, top and y + h * 0.4 or y + h * 0.6
    g.setColor((c + (top and 1 or 0)) % 2 == 0 and Ui.C.square or Ui.C.line)
    g.polygon("fill", px + 2, base, px + cw - 2, base, px + cw / 2, tip)
    local mine = own(k)
    if dest[mine] then
      g.setColor(Ui.C.mark[1], Ui.C.mark[2], Ui.C.mark[3], 0.35)
      g.rectangle("fill", px + 1, top and y + 1 or y + h * 0.56, cw - 2, h * 0.44 - 1, 4)
    end
    Text(tostring(k), px, top and y - 0 or y + h - 12, 10, Ui.C.mid, { align = "center", w = cw })
    for player = 1, 2 do
      local n = s.b[player][player == 1 and k or 25 - k]
      if n > 0 then stack(player, n, px + cw / 2, base, not top, player == p and (sel == mine or (not sel and from[mine] ~= nil))) end
    end
    if dest[mine] or from[mine] then
      v.spot(px, top and y or y + h / 2 + 24, cw, h / 2 - 24, function() tap(mine) end)
    end
  end

  -- Il bar: chi è stato colpito aspetta qui (il Nero in basso, il Bianco in alto)
  for player = 1, 2 do
    local n = s.b[player][25]
    if n > 0 then
      local cy = player == 1 and y + h * 0.5 + 28 + r or y + h * 0.5 - 28 - r
      TableGame.stone(player, x + 6.5 * cw, cy, r)
      if n > 1 then Text(tostring(n), x + 6 * cw, cy - 8, 13, player == 1 and Ui.C.stoneLight or Ui.C.stoneDark, { bold = true, align = "center", w = cw }) end
      if player == p and from[25] then
        g.setColor(Ui.C.mark)
        g.setLineWidth(3)
        g.circle("line", x + 6.5 * cw, cy, r + 1, 32)
        g.setLineWidth(1)
        v.spot(x + 6 * cw, cy - r - 8, cw, 2 * r + 16, function() tap(25) end)
      end
    end
  end

  -- La vaschetta delle pedine uscite
  local tx = x + bw + 8
  for player = 1, 2 do
    for i = 1, s.off[player] do
      local yy = player == 1 and y + h - 6 - i * 8 or y - 2 + i * 8
      g.setColor(player == 1 and Ui.C.stoneDark or Ui.C.stoneLight)
      g.rectangle("fill", tx + 6, yy, tray - 12, 6, 2)
      g.setColor(Ui.C.stoneRing)
      g.rectangle("line", tx + 6, yy, tray - 12, 6, 2)
    end
  end
  if dest[0] then
    g.setColor(Ui.C.mark)
    g.setLineWidth(3)
    g.rectangle("line", tx + 2, y + h * 0.25, tray - 4, h * 0.5, 6)
    g.setLineWidth(1)
    Text("OFF", tx, y + h / 2 - 8, 14, Ui.C.mark, { bold = true, align = "center", w = tray })
    v.spot(tx, y, tray, h, function() tap(0) end)
  end

  -- I dadi, nella metà di chi li ha tirati
  if s.phase ~= "roll" then
    local a, b = s.roll[1], s.roll[2]
    local list = a == b and { a, a, a, a } or { a, b }
    local left = #s.dice
    local size = math.min(40, cw * 0.95)
    local cx = x + (p == 1 and 10 * cw or 3 * cw)
    local total = #list * (size + 6) - 6
    for i, d in ipairs(list) do
      local used
      if a == b then used = i > left
      else used = not (s.dice[1] == d or s.dice[2] == d) end
      local shown = v.age < 0.25 and s.phase == "move" and left == #list and (math.floor(v.age * 24) + i * 2) % 6 + 1 or d
      TableGame.die(cx - total / 2 + (i - 1) * (size + 6), y + h / 2 - size / 2, size, shown, used)
    end
  end

  if s.phase == "roll" then
    local bx, byy = x + (p == 1 and 10 * cw or 3 * cw) - 60, y + h / 2 - 24
    g.setColor(v.human and Ui.C.accent or Ui.C.white)
    g.rectangle("fill", bx, byy, 120, 48, 8)
    Text("ROLL", bx, byy + 13, 19, v.human and Ui.C.white or Ui.C.mid, { bold = true, align = "center", w = 120 })
    v.spot(bx, byy, 120, 48, function() v.play({ roll = true }) end)
  elseif s.phase == "done" then
    if #s.dice > 0 then
      Text("NO MOVE", x + (p == 1 and 7 or 0) * cw, y + h / 2 + 24, 14, Ui.C.accent, { bold = true, align = "center", w = 6 * cw })
    end
    v.button("DONE", function() v.play({ done = true }) end, true)
  end
end

return TableGame.new({
  id = "backgammon", title = "BACKGAMMON", info = "DICE RACE · 1-2P",
  tagline = "BRING YOUR 15 CHECKERS HOME AND BEAR THEM OFF",
  names = { "DARK", "LIGHT" }, logic = Logic, draw = draw, delay = 0.7,
  mark = function(p, cx, cy, r) TableGame.stone(p, cx, cy, r) end,
  art = function(cx, cy, side) TableGame.die(cx - 22, cy - 22, 44, side == 1 and 5 or 3) end,
  rules = {
    { "GOAL",
      "Move all your checkers home, then off",
      "the board, before the other player.",
    },
    { "MOVES",
      "Roll two dice: one move per die, by one",
      "checker or two. Doubles count four.",
      "A point with 2+ enemies is closed.",
      "A lone checker hit goes to the bar and",
      "must come back in before any move.",
    },
    { "BEARING OFF",
      "Only with all checkers on points 1-6.",
      "You must use both dice if you can.",
    },
    { "KEYS",
      "Arrows move · ENTER pick / roll",
      "Z undo (until DONE) · P pause",
    },
    { "TOUCH",
      "Tap ROLL, a checker, then a point.",
      "DONE passes the dice.",
    },
  },
  icon = function(x, y, w, h)
    local cw = math.floor((w - 12) / 5)
    local bx, by, bh = x + (w - cw * 5) / 2, y + 6, h - 12
    g.setColor(Ui.C.boardLight)
    g.rectangle("fill", bx, by, cw * 5, bh)
    for i = 0, 4 do
      g.setColor(i % 2 == 0 and Ui.C.square or Ui.C.mid)
      g.polygon("fill", bx + i * cw + 1, by + bh, bx + (i + 1) * cw - 1, by + bh, bx + (i + 0.5) * cw, by + bh * 0.52)
      g.polygon("fill", bx + i * cw + 1, by, bx + (i + 1) * cw - 1, by, bx + (i + 0.5) * cw, by + bh * 0.48)
    end
    local r = cw * 0.44
    TableGame.stone(1, bx + cw * 0.5, by + bh - r, r)
    TableGame.stone(1, bx + cw * 0.5, by + bh - 3 * r, r)
    TableGame.stone(2, bx + cw * 3.5, by + r, r)
    local hop = math.max(0, math.sin(Ui.time * 2.5))
    TableGame.stone(2, bx + cw * (3.5 - (Ui.time % 2.5 > 1.25 and 1 or 0)), by + r + hop * 6, r)
    local d = math.floor(Ui.time / 1.25) % 6 + 1
    TableGame.die(x + w / 2 - 11, y + h / 2 - 11, 22, d)
  end,
})
