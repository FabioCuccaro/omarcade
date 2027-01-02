-- games/videopoker/play.lua – il tavolo di Video Poker (core/cardtable.lua)
-- Zone: "h1".."h5", "bet", "deal".
local Fonts = require("core.fonts")
local Sfx   = require("core.sfx")
local Ui    = require("core.ui")
local Logic = require("games.videopoker.logic")
local Table = require("core.cardtable")

local D = { portrait = true, step = 0.8, previewSteps = 2 }
D.keys = { { "1-5", "HOLD" }, { "SPACE", "DEAL / DRAW" }, { "B", "BET" }, { "H", "ADVICE" }, { "ESC", "MENU" } }
D.taps = { { "TAP", "HOLD" } }

local function shuffler(T) return function(d) Table.shuffle(d, T.rng) end end

function D.new(T)
  local bank = T.mode == "demo" and Logic.START or T.rec.best.bank or Logic.START
  T.s = Logic.new(bank)
end

local function save(T)
  T:set("bank", T.s.bank)
  T:high("best", T.s.bank)
end

local function act(T)
  local g = T.s
  if g.phase == "draw" then
    Logic.draw(g)
    if g.paid > 0 then
      Sfx.play(g.row <= 6 and "ct_win" or "ct_good")
      T:high("win", g.paid)
    else
      Sfx.play("ct_card")
    end
  elseif Logic.deal(g, shuffler(T)) then
    Sfx.play("ct_deal")
  else
    return
  end
  save(T)
end

local function hold(T, i)
  local g = T.s
  if g.phase ~= "draw" then return end
  g.held[i] = not g.held[i]
  Sfx.play("ct_move")
end

local function bet(T)
  local g = T.s
  if g.phase ~= "bet" then return end
  g.bet = g.bet % math.min(5, math.max(1, g.bank)) + 1
  Sfx.play("ct_move")
end

function D.tap(T, id)
  if id == "deal" then act(T)
  elseif id == "bet" then bet(T)
  else hold(T, tonumber(id:sub(2))) end
end

local function advise(T)
  if T.s.phase == "draw" then
    T.s.held = Logic.advise(T.s, function(n) return T.rng:random(n) end)
    Sfx.play("ct_move")
  end
end

function D.chips(T) return { { "ADVICE", false } } end
function D.chip(T, text) if text == "ADVICE" then advise(T) end end

function D.key(T, key)
  local n = tonumber(key)
  if n and n >= 1 and n <= 5 then hold(T, n) return true end
  if key == "space" then act(T) return true end
  if key == "b" then bet(T) return true end
  if key == "h" then advise(T) return true end
  return false
end

function D.auto(T)
  if T.s.bank < 1 and T.s.phase == "bet" then T.s.bank = Logic.START end
  advise(T)
  act(T)
end

function D.board(T)
  if T.s.bank < 1 and T.s.phase == "bet" then
    return { title = "BROKE", lines = { "THE HOUSE LENDS YOU " .. Logic.START }, foot = "PLAY ON" }
  end
end

function D.next(T) T.s.bank = Logic.START; save(T) end

function D.status(T)
  return string.format("BANK %d · BET %d", T.s.bank, T.s.bet), T.s.phase == "draw"
end

function D.knobs(T)
  local g = T.s
  return {
    { math.min(1, g.bank / 200), "ink", "BANK", tostring(g.bank) },
    { g.bet / 5, "mid", "BET", tostring(g.bet) },
    { math.min(1, (g.paid or 0) / 50), "white", "PAID", tostring(g.paid or 0) },
  }
end

function D.draw(T, G)
  local g = T.s
  -- la tabella dei premi
  local rowH = math.floor(math.min(18, G.fh * 0.045))
  local tw = math.min(360, G.fw - 30)
  local tx, ty = G.cx - tw / 2, G.fy + (G.tall and 30 or 8)
  for i, p in ipairs(Logic.PAYS) do
    local y = ty + (i - 1) * rowH
    local hit = g.row == i and (g.phase == "draw" or g.paid > 0)
    if hit then
      love.graphics.setColor(Ui.C.accent)
      love.graphics.rectangle("fill", tx - 6, y - 1, tw + 12, rowH, 3)
    end
    local color = hit and Ui.C.white or Ui.C.mid
    Ui.text(p[1], tx, y + 1, color, Fonts.tiny)
    Ui.text(tostring(Logic.pay(i, g.bet)), tx, y + 1, color, Fonts.tiny, "right", tw)
  end
  local bh = 48
  local by = math.floor(G.fy + G.fh - bh - 10)
  local cw = math.floor(math.min((G.fw - 70) / 5, 110, (by - (ty + 9 * rowH) - 32) * 64 / 92))
  local ch = math.floor(cw * 92 / 64)
  local gap = math.min(14, math.floor(cw * 0.15))
  local x0 = math.floor(G.cx - (5 * cw + 4 * gap) / 2)
  local y = math.floor(ty + 9 * rowH + 10 + (G.tall and (by - ty - 9 * rowH - ch - 30) / 2 or 0))
  for i = 1, 5 do
    local x = x0 + (i - 1) * (cw + gap)
    local c = g.hand[i]
    if c then
      T:card(c, x, y, cw, ch, { mark = g.phase == "draw" and g.held[i], from = { G.cx, ty } })
    else
      T:card({ k = "back" .. i, r = 1, s = 1 }, x, y, cw, ch, { down = true })
    end
    if g.phase == "draw" then
      T:zone("h" .. i, x, y, cw, ch)
      if g.held[i] then Ui.text("HELD", x, y + ch + 3, Ui.C.accent, Fonts.tiny, "center", cw) end
    end
  end
  local w = math.min(190, (G.fw - 50) / 2)
  if g.phase == "bet" then T:button("bet", "BET " .. g.bet, G.cx - w - 8, by, w, bh) end
  T:button("deal", g.phase == "draw" and "DRAW" or "DEAL", g.phase == "bet" and G.cx + 8 or G.cx - w / 2, by, w, bh, true)
end

return D
