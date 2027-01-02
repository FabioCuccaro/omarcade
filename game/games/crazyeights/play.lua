-- games/crazyeights/play.lua – il tavolo di Crazy Eights (core/cardtable.lua)
-- Zone: "h<i>", "stock", "s1".."s4" (il seme dopo un 8).
local Fonts = require("core.fonts")
local Sfx   = require("core.sfx")
local Ui    = require("core.ui")
local Logic = require("games.crazyeights.logic")
local Table = require("core.cardtable")

local D = { portrait = true, step = 0.7, previewSteps = 14 }
D.keys = { { "←/→", "CARD" }, { "ENTER", "PLAY" }, { "SPACE", "DRAW" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
D.taps = { { "TAP", "PICK" }, { "TAP AGAIN", "PLAY" } }

local SUIT = { "HEARTS", "DIAMONDS", "SPADES", "CLUBS" }

local function round(T)
  T.round = T.round + 1
  T.s = Logic.newRound(T.round, function(d) Table.shuffle(d, T.rng) end)
  T.sel, T.wild = nil, nil
end

function D.new(T)
  T.totals, T.round = { 0, 0, 0, 0 }, 0
  round(T)
end

local function random(T) return function(n) return T.rng:random(n) end end

local function ended(T)
  local g = T.s
  if not g.winner then return end
  if g.winner > 0 then T.totals[g.winner] = T.totals[g.winner] + g.gain end
  local champ = g.winner > 0 and T.totals[g.winner] >= Logic.END and g.winner
  T.champ = champ or nil
  Sfx.play(g.winner == 1 and T.mode ~= "demo" and "ct_win" or "ct_lose")
  if champ and T.mode ~= "demo" then
    T:add("games")
    if champ == 1 then T:add("wins") end
  end
end

local function play(T, p, i, suit)
  if Logic.play(T.s, p, i, suit) then
    T.sel, T.wild = nil, nil
    Sfx.play(suit and "ct_good" or "ct_card")
    ended(T)
  end
end

local function draw(T, p)
  local r = Logic.draw(T.s, p)
  if r == "draw" then Sfx.play("ct_move")
  elseif r == "pass" then Ui.toast(Logic.NAMES[p] .. " PASSES"); ended(T)
  elseif p == 1 then T:bad("YOU CAN PLAY") end
end

function D.cpu(T) return T.s.turn ~= 1 end

function D.auto(T)
  local g = T.s
  if g.winner then return end
  local p = g.turn
  local i, suit = Logic.choose(g, p, T.mode == "demo" and 2 or T.level, random(T))
  if not i then draw(T, p) return end
  play(T, p, i, g.hands[p][i].r == 8 and suit or nil)
end

function D.tap(T, id)
  local g = T.s
  if g.turn ~= 1 or g.winner then return end
  if T.wild then
    local s = tonumber(id:match("^s(%d)$"))
    if s then play(T, 1, T.wild, s) else T.wild = nil end
    return
  end
  if id == "stock" then draw(T, 1) return end
  local i = tonumber(id:match("^h(%d+)$"))
  local c = i and g.hands[1][i]
  if not c then return end
  if not Logic.fits(g, c) then T:bad("MATCH " .. SUIT[g.suit] .. " OR THE NUMBER") return end
  if T.sel ~= i then T.sel = i; Sfx.play("ct_move") return end
  if c.r == 8 then T.wild = i; T.sel = nil else play(T, 1, i) end
end

function D.key(T, key)
  if key == "space" and T.s.turn == 1 and not T.s.winner and not T.wild then draw(T, 1) return true end
  return false
end

function D.board(T)
  local g = T.s
  if not g.winner then return nil end
  local lines = {}
  for p = 1, 4 do
    local text = string.format("%-6s %2d CARDS   %3d", Logic.NAMES[p], #g.hands[p], T.totals[p])
    lines[p] = p == g.winner and { text } or text
  end
  local title = g.winner == 0 and "BLOCKED" or (g.winner == 1 and "YOU WIN" or Logic.NAMES[g.winner] .. " WINS")
  if T.champ then lines[5] = { "THE GAME IS OVER" } else lines[5] = "+" .. g.gain .. " POINTS" end
  return { title = title, lines = lines, foot = T.champ and "NEW GAME" or "NEXT HAND" }
end

function D.next(T)
  if T.champ then T.champ = nil; D.new(T) else round(T) end
end

function D.status(T)
  local g = T.s
  return string.format("HAND %d · %s", T.round, SUIT[g.suit]), g.turn == 1 and not g.winner
end

function D.knobs(T)
  return {
    { math.min(1, T.totals[1] / Logic.END), "ink", "SCORE", tostring(T.totals[1]) },
    { math.min(1, #T.s.hands[1] / 13), "mid", "CARDS", tostring(#T.s.hands[1]) },
    { #T.s.stock / 31, "white", "STOCK", tostring(#T.s.stock) },
  }
end

function D.draw(T, G)
  local g = T.s
  local cw, ch = T:handSize(G)
  local cy = math.floor(G.fy + G.fh * 0.43 - ch / 2)
  for p, at in pairs({ [2] = "left", [3] = "top", [4] = "right" }) do
    T:seat(G, at, Logic.NAMES[p], string.format("%d · %d CARDS", T.totals[p], #g.hands[p]),
      #g.hands[p], g.turn == p and not g.winner)
  end
  local sx, px = math.floor(G.cx - cw - 10), math.floor(G.cx + 10)
  if #g.stock > 0 then T:card({ k = "stock", r = 1, s = 1 }, sx, cy, cw, ch, { down = true })
  else T:slot(sx, cy, cw, ch) end
  T:zone("stock", sx, cy, cw, ch)
  if #g.pile > 1 then T:card(g.pile[#g.pile - 1], px, cy, cw, ch) end
  T:card(Logic.top(g), px, cy, cw, ch, { from = { G.cx, g.turn == 1 and G.fy - ch or cy - ch } })
  -- il seme da seguire, se un 8 l'ha cambiato
  if Logic.top(g).r == 8 then
    Ui.text(SUIT[g.suit], px, cy + ch + 4, Ui.C.accent, Fonts.small, "center", cw)
  end
  local y = T:hand(G, g.hands[1], {
    lift = function(i) return (T.sel == i or T.wild == i) and 16 or 0 end,
    dim = function(_, c) return g.turn == 1 and T.mode ~= "demo" and not Logic.fits(g, c) and 0.35 or nil end,
    from = { sx, cy },
  })
  Ui.text("YOU  " .. T.totals[1], G.fx + 20, y - 24, g.turn == 1 and Ui.C.accent or Ui.C.mid, Fonts.tiny)
  if T.wild then
    local w = math.min(110, (G.fw - 60) / 4)
    Ui.text("PICK THE SUIT", G.fx, y - 88, Ui.C.ink, Fonts.small, "center", G.fw)
    for s = 1, 4 do T:button("s" .. s, SUIT[s], G.cx - 2 * w - 12 + (s - 1) * (w + 8), y - 66, w, 40, true) end
  end
end

return D
