-- games/ginrummy/play.lua – il tavolo di Gin Rummy (core/cardtable.lua)
-- Zone: "h<i>", "stock", "pile", "discard", "knock".
local Fonts = require("core.fonts")
local Sfx   = require("core.sfx")
local Ui    = require("core.ui")
local Logic = require("games.ginrummy.logic")
local Table = require("core.cardtable")

local D = { portrait = true, step = 0.8, previewSteps = 8 }
D.keys = { { "←/→", "CARD" }, { "ENTER", "OK" }, { "K", "KNOCK" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
D.taps = { { "TAP", "PICK" }, { "TAP AGAIN", "DISCARD" } }

local function round(T)
  T.round = T.round + 1
  T.s = Logic.newRound(T.round, function(d) Table.shuffle(d, T.rng) end)
  T.sel = nil
end

function D.new(T)
  T.totals, T.round, T.champ = { 0, 0 }, 0, nil
  round(T)
end

local function random(T) return function(n) return T.rng:random(n) end end

local function ended(T)
  local r = T.s.over
  if not r then return end
  if r.winner then
    T.totals[r.winner] = T.totals[r.winner] + r.points
    if T.totals[r.winner] >= Logic.END then T.champ = r.winner end
  end
  Sfx.play(r.winner == 1 and T.mode ~= "demo" and "ct_win" or "ct_lose")
  if T.champ and T.mode ~= "demo" then
    T:add("games")
    if T.champ == 1 then T:add("wins") end
  end
end

local function draw(T, fromPile)
  if Logic.draw(T.s, fromPile) then
    T.sel = nil
    Sfx.play(fromPile and "ct_move" or "ct_card")
  end
end

local function discard(T, i, knock)
  if not Logic.discard(T.s, i, knock) then T:bad(knock and "TOO MANY POINTS" or "YOU JUST TOOK THAT CARD") return end
  T.sel = nil
  Sfx.play(knock and "ct_good" or "ct_card")
  ended(T)
end

function D.cpu(T) return T.s.turn == 2 end

function D.auto(T)
  local g = T.s
  if g.over then return end
  local level = (T.mode == "demo" or g.turn == 1) and 2 or T.level
  if g.phase == "draw" then draw(T, Logic.wantsPile(g, level, random(T)))
  else
    local i, knock = Logic.choose(g, level, random(T))
    discard(T, i, knock)
  end
end

local function canKnock(T)
  return T.sel and Logic.canDiscard(T.s, T.sel) and Logic.without(T.s.hands[1], T.sel) <= Logic.KNOCK
end

function D.tap(T, id)
  local g = T.s
  if g.turn ~= 1 or g.over then return end
  if g.phase == "draw" then
    if id == "stock" then draw(T, false) elseif id == "pile" then draw(T, true) end
    return
  end
  if id == "discard" and T.sel then discard(T, T.sel)
  elseif id == "knock" and T.sel then discard(T, T.sel, true)
  else
    local i = tonumber(id:match("^h(%d+)$"))
    if not i then return end
    if T.sel == i then discard(T, i) else T.sel = i; Sfx.play("ct_move") end
  end
end

function D.key(T, key)
  if key == "k" and T.s.turn == 1 and not T.s.over and canKnock(T) then discard(T, T.sel, true) return true end
  return false
end

function D.board(T)
  local r = T.s.over
  if not r then return nil end
  local lines = {}
  if r.kind == "DRAW" then
    lines = { "THE STOCK RAN OUT", "NO POINTS" }
  else
    lines = {
      string.format("%s KNOCKED", r.knocker == 1 and "YOU" or "THE COMPUTER"),
      string.format("POINTS OUT   YOU %d · CPU %d", r.dead[1], r.dead[2]),
      { string.format("%s +%d", r.winner == 1 and "YOU" or "CPU", r.points) },
    }
    if r.laid > 0 then lines[#lines + 1] = r.laid .. " CARDS LAID OFF" end
  end
  lines[#lines + 1] = string.format("TOTAL   YOU %d · CPU %d", T.totals[1], T.totals[2])
  local title = r.kind
  if T.champ then title = T.champ == 1 and "YOU WIN" or "CPU WINS" end
  return { title = title, lines = lines, foot = T.champ and "NEW GAME" or "NEXT HAND" }
end

function D.next(T)
  if T.champ then D.new(T) else round(T) end
end

function D.status(T)
  local g = T.s
  local what = g.over and "HAND OVER" or g.turn == 2 and "CPU PLAYS" or g.phase == "draw" and "TAKE A CARD" or "THROW A CARD"
  return string.format("HAND %d · %s", T.round, what), g.turn == 1 and not g.over
end

function D.knobs(T)
  local dead = Logic.deadwood(T.s.hands[1])
  return {
    { math.min(1, T.totals[1] / 100), "ink", "YOU", tostring(T.totals[1]) },
    { math.min(1, T.totals[2] / 100), "mid", "CPU", tostring(T.totals[2]) },
    { math.min(1, dead / 60), "white", "OUT", tostring(dead) },
  }
end

function D.draw(T, G)
  local g = T.s
  local cw, ch = T:handSize(G)
  -- le carte del computer: coperte, scoperte a mano finita
  local n = #g.hands[2]
  local sw, sh = math.floor(cw * 0.7), math.floor(ch * 0.7)
  local step = math.min(sw + 3, (G.fw - 40 - sw) / (n - 1))
  if not g.over then step = math.min(step, sw * 0.35) end
  local x0 = G.cx - (sw + (n - 1) * step) / 2
  for i, c in ipairs(g.hands[2]) do
    T:card(c, math.floor(x0 + (i - 1) * step), G.fy + 10, sw, sh, { down = not g.over })
  end
  local cy = math.floor(G.fy + G.fh * (G.tall and 0.4 or 0.36))
  local sx, px = math.floor(G.cx - cw - 10), math.floor(G.cx + 10)
  T:card({ k = "stock", r = 1, s = 1 }, sx, cy, cw, ch, { down = true })
  T:zone("stock", sx, cy, cw, ch)
  if #g.pile > 1 then T:card(g.pile[#g.pile - 1], px, cy, cw, ch) end
  if #g.pile > 0 then
    T:card(g.pile[#g.pile], px, cy, cw, ch)
    T:zone("pile", px, cy, cw, ch)
  else
    T:slot(px, cy, cw, ch)
  end
  Ui.text(tostring(#g.stock), sx - 50, cy + ch / 2 - 7, Ui.C.mid, Fonts.tiny, "right", 40)
  local y, spots = T:hand(G, g.hands[1], {
    lift = function(i, c) return T.sel == i and 16 or (c == g.drawn and g.turn == 1 and 7 or 0) end,
    from = { sx, cy },
  })
  -- una riga arancione sotto ogni combinazione
  local _, groups = Logic.split(g.hands[1])
  love.graphics.setColor(Ui.C.accent)
  for _, grp in ipairs(groups) do
    for _, c in ipairs(grp) do
      for i, x in ipairs(g.hands[1]) do
        local p = spots[i]
        if x == c then love.graphics.rectangle("fill", p.x + 2, p.y + p.h + 4, p.w - 4, 3, 1) end
      end
    end
  end
  if g.turn == 1 and g.phase == "discard" and T.sel and not g.over then
    local w = math.min(160, (G.fw - 60) / 2)
    local by = y - 66
    local knock = canKnock(T)
    T:button("discard", "DISCARD", knock and G.cx - w - 8 or G.cx - w / 2, by, w, 42)
    if knock then
      T:button("knock", Logic.without(g.hands[1], T.sel) == 0 and "GIN" or "KNOCK", G.cx + 8, by, w, 42, true)
    end
  end
end

return D
