-- games/spades/play.lua – il tavolo di Spades (core/cardtable.lua)
-- Zone: "h<i>", "b0".."b13" (la dichiarazione).
local Fonts = require("core.fonts")
local Sfx   = require("core.sfx")
local Ui    = require("core.ui")
local Logic = require("games.spades.logic")
local Table = require("core.cardtable")

local D = { portrait = true, step = 0.6, previewSteps = 14 }
D.keys = { { "ARROWS", "MOVE" }, { "ENTER", "PLAY" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
D.taps = { { "TAP", "PICK" }, { "TAP AGAIN", "PLAY" } }

local function round(T)
  T.round = T.round + 1
  T.s = Logic.newRound(T.round, function(d) Table.shuffle(d, T.rng) end)
  T.sel, T.result = nil, nil
end

function D.new(T)
  T.totals, T.bags, T.round, T.champ = { 0, 0 }, { 0, 0 }, 0, nil
  T.target = T.level == 2 and 500 or 250
  round(T)
end

local function play(T, p, card)
  if not Logic.play(T.s, p, card) then T:bad(p == 1 and "FOLLOW SUIT" or nil) return end
  T.sel = nil
  Sfx.play("ct_card")
  if #T.s.trick == 4 then T:hold(1.1) end
end

function D.settle(T)
  local g = T.s
  if #g.trick < 4 then return end
  Logic.collect(g)
  if g.tricks < 13 then return end
  T.result = Logic.score(g, T.bags)
  for t = 1, 2 do T.totals[t] = T.totals[t] + T.result[t] end
  T.champ = Logic.winner(T.totals, T.target)
  Sfx.play(T.result[1] >= T.result[2] and "ct_win" or "ct_lose")
  if T.champ and T.mode ~= "demo" then
    T:add("games")
    if T.champ == 1 then T:add("wins") end
  end
end

function D.cpu(T) return T.s.turn ~= 1 and not T.result end

function D.auto(T)
  local g, p = T.s, T.s.turn
  if T.result or T:holding() then return end
  if Logic.bidding(g) then Logic.bid(g, Logic.guess(g.hands[p])); Sfx.play("ct_move")
  else play(T, p, Logic.choose(g, p)) end
end

function D.tap(T, id)
  local g = T.s
  if g.turn ~= 1 or T.result or T:holding() then return end
  if Logic.bidding(g) then
    local n = tonumber(id:match("^b(%d+)$"))
    if n and Logic.bid(g, n) then Sfx.play("ct_good") end
    return
  end
  local i = tonumber(id:match("^h(%d+)$"))
  local c = i and g.hands[1][i]
  if not c then return end
  if T.sel ~= i then T.sel = i; Sfx.play("ct_move") else play(T, 1, c) end
end

function D.board(T)
  if not T.result then return nil end
  local g = T.s
  local lines = {}
  local names = { "YOU+NORTH", "WEST+EAST" }
  for t = 1, 2 do
    lines[#lines + 1] = string.format("%s  BID %d  TOOK %d", names[t], g.bids[t] + g.bids[t + 2], g.won[t] + g.won[t + 2])
    local total = string.format("%+d  =  %d   BAGS %d", T.result[t], T.totals[t], T.bags[t])
    lines[#lines + 1] = { total }
  end
  local title = "HAND " .. T.round
  if T.champ then title = T.champ == 1 and "YOU WIN" or "YOU LOSE" end
  return { title = title, lines = lines, foot = T.champ and "NEW GAME" or "NEXT HAND" }
end

function D.next(T)
  if T.champ then D.new(T) else round(T) end
end

function D.status(T)
  local g = T.s
  local what = Logic.bidding(g) and "BIDDING" or g.broken and "SPADES OPEN" or "SPADES CLOSED"
  return string.format("TO %d · %s", T.target, what), g.turn == 1 and not T.result
end

function D.knobs(T)
  return {
    { math.max(0, math.min(1, T.totals[1] / T.target)), "ink", "US", tostring(T.totals[1]) },
    { math.max(0, math.min(1, T.totals[2] / T.target)), "mid", "THEM", tostring(T.totals[2]) },
    { T.s.tricks / 13, "white", "TRICK", tostring(T.s.tricks) },
  }
end

local function info(g, p)
  local bid = g.bids[p]
  if not bid then return "..." end
  return string.format("%d / %s", g.won[p], bid == 0 and "NIL" or bid)
end

function D.draw(T, G)
  local g = T.s
  local cw, ch = T:handSize(G)
  local handY = math.floor(G.fy + G.fh - ch - (G.tall and 24 or 10))
  local dx, dy = cw * 0.78, ch * 0.4
  local cy = math.floor(G.tall and (G.fy + G.fh * 0.4) or math.min(G.fy + 66 + ch * 0.9, handY - 30 - ch / 2 - dy))
  local spot = {
    { G.cx - cw / 2, cy - ch / 2 + dy }, { G.cx - cw / 2 - dx, cy - ch / 2 },
    { G.cx - cw / 2, cy - ch / 2 - dy }, { G.cx - cw / 2 + dx, cy - ch / 2 },
  }
  local from = { { G.cx - cw / 2, handY }, { G.fx + 30, cy - ch / 2 }, { G.cx - cw / 2, G.fy }, { G.fx + G.fw - 30 - cw, cy - ch / 2 } }
  for p, at in pairs({ [2] = "left", [3] = "top", [4] = "right" }) do
    T:seat(G, at, Logic.NAMES[p], info(g, p), #g.hands[p], g.turn == p and not T.result)
  end
  local win = #g.trick == 4 and Logic.winning(g.trick)
  for _, e in ipairs(g.trick) do
    T:card(e.card, math.floor(spot[e.p][1]), math.floor(spot[e.p][2]), cw, ch,
      { from = from[e.p], mark = win == e })
  end
  local myTurn = g.turn == 1 and not Logic.bidding(g) and #g.trick < 4
  local legal = {}
  if myTurn then for _, c in ipairs(Logic.legal(g, 1)) do legal[c] = true end end
  local y = T:hand(G, g.hands[1], {
    lift = function(i) return T.sel == i and 14 or 0 end,
    dim = function(_, c) return myTurn and T.mode ~= "demo" and not legal[c] and 0.35 or nil end,
  })
  Ui.text("YOU  " .. info(g, 1), G.fx + 20, y - 24, g.turn == 1 and Ui.C.accent or Ui.C.mid, Fonts.tiny)
  if Logic.bidding(g) and g.turn == 1 and T.mode ~= "demo" then
    local w = math.min(54, (G.fw - 60) / 7 - 8)
    local h = math.min(46, (y - G.fy - 90) / 2 - 6)
    local top = y - 34 - 2 * (h + 6)
    Ui.text("HOW MANY TRICKS?", G.fx, top - 22, Ui.C.ink, Fonts.small, "center", G.fw)
    for n = 0, 13 do
      local col, row = n % 7, math.floor(n / 7)
      T:button("b" .. n, n == 0 and "NIL" or tostring(n), G.cx - (7 * w + 6 * 8) / 2 + col * (w + 8),
        top + row * (h + 6), w, h)
    end
  end
end

return D
