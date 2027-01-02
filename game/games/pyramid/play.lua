-- games/pyramid/play.lua – il tavolo di Pyramid (core/cardtable.lua)
-- Zone: "p<1..28>", "w" (scarti), "stock".
local Fonts = require("core.fonts")
local Sfx   = require("core.sfx")
local Ui    = require("core.ui")
local Logic = require("games.pyramid.logic")
local Table = require("core.cardtable")

local D = { portrait = true, table = true, undo = true, newGame = true, step = 0.5 }
D.keys = { { "ARROWS", "MOVE" }, { "ENTER", "PICK" }, { "Z", "UNDO" }, { "H", "HINT" }, { "ESC", "MENU" } }

function D.new(T)
  T.s = Logic.new(T.level == 1 and 99 or 3, function(d) Table.shuffle(d, T.rng) end)
  T.s.started, T.s.over = false, false
  T.hint, T.draws = nil, 0
end

local function spot(id) if id == "w" then return "w" end return tonumber(id:match("^p(%d+)$")) end

local function after(T, sound)
  local g = T.s
  if not g.started then g.started = true; T:add("games") end
  T.sel, T.hint = nil, nil
  Sfx.play(sound)
  T:push()
  if Logic.won(g) then
    g.over = "won"
    T:add("wins")
    T:set("left", 0)
    Sfx.play("ct_win")
  elseif Logic.stuck(g) then
    g.over = "stuck"
    local left = 28 - g.removed
    if T.saving and (not T.rec.best.left or left < T.rec.best.left) then T:set("left", left) end
    Sfx.play("ct_lose")
  end
end

local function draw(T)
  if Logic.draw(T.s) then after(T, "ct_card") else T:bad("NO MORE PASSES") end
end

function D.tap(T, id)
  local g = T.s
  if g.over then return end
  if id == "stock" then draw(T) return end
  local p = spot(id)
  if not p then return end
  local c = Logic.at(g, p)
  if not c then T:bad() return end
  if c.r == 13 then Logic.remove(g, p); after(T, "ct_good") return end
  if T.sel and T.sel ~= p then
    if Logic.remove(g, T.sel, p) then after(T, "ct_good") return end
  end
  if T.sel == p then T.sel = nil else T.sel = p; Sfx.play("ct_card") end
end

function D.drop(T, a, b)
  local x, y = spot(a), spot(b)
  if x and y then
    if Logic.remove(T.s, x, y) then after(T, "ct_good") else T:bad() end
  end
end

function D.chips(T) return { { "UNDO", false }, { "HINT", T.hint ~= nil } } end

local function undo(T) if T.s.over ~= "won" and T:undo() then T.hint = nil end end
local function hint(T)
  if T.s.over then return end
  T.hint = Logic.best(T.s)
  if not T.hint then T:bad("TURN A CARD") end
end

function D.chip(T, text)
  if text == "UNDO" then undo(T) elseif text == "HINT" then hint(T) end
end

function D.key(T, key)
  if key == "z" or key == "backspace" then undo(T) return true end
  if key == "h" then hint(T) return true end
  return false
end

function D.auto(T)
  local g = T.s
  if g.over then return end
  local m = Logic.best(g)
  if m then Logic.remove(g, m.a, m.b); T.draws = 0; after(T, "ct_good")
  elseif T.draws < 60 and Logic.draw(g) then T.draws = T.draws + 1; after(T, "ct_card")
  else g.over = "stuck" end
end

function D.board(T)
  local g = T.s
  if not g.over then return nil end
  if g.over == "won" then return { title = "CLEAR", lines = { "THE PYRAMID IS GONE" } } end
  return { title = "NO MOVES", lines = { "CARDS LEFT " .. (28 - g.removed) } }
end

function D.next(T)
  T.rng:setSeed(love.math.random(1, 999999))
  D.new(T)
  T.hist = require("core.history").new(T.s, nil, 300)
end

function D.status(T)
  local g = T.s
  local pass = g.passes > 9 and "" or string.format(" · PASS %d/%d", g.pass, g.passes)
  return string.format("LEFT %02d%s", 28 - g.removed, pass), g.started and not g.over
end

function D.knobs(T)
  local g = T.s
  return {
    { g.removed / 28, "ink", "CLEAR", tostring(g.removed) },
    { #g.stock / 24, "mid", "STOCK", string.format("%02d", #g.stock) },
    { #g.waste / 24, "white", "WASTE", string.format("%02d", #g.waste) },
  }
end

function D.draw(T, G)
  local g = T.s
  local cw = math.floor(math.min(G.fw / (G.tall and 7.6 or 12), (G.fh - 20) / 4.6 * 64 / 92, 96))
  local ch = math.floor(cw * 92 / 64)
  local gap = math.floor(cw * 0.1)
  local stepY = math.floor(ch * 0.55)
  local height = 6 * stepY + ch
  local top = G.fy + (G.tall and G.fh * 0.08 or math.max(6, (G.fh - height) / 2))
  local sx, sy, wx, wy
  if G.tall then
    sy = math.floor(top + height + ch * 0.6); wy = sy
    sx, wx = G.cx - cw - 12, G.cx + 12
  else
    sx, wx = G.fx + 20, G.fx + 20
    sy = math.floor(G.cy - ch - 10); wy = math.floor(G.cy + 10)
  end
  local function marked(p) return T.sel == p or (T.hint and (T.hint.a == p or T.hint.b == p)) end
  for i = 1, 28 do
    local c = g.pyr[i]
    if c then
      local row, n = Logic.place(i)
      local x = math.floor(G.cx - (row * (cw + gap) - gap) / 2 + (n - 1) * (cw + gap))
      local y = math.floor(top + (row - 1) * stepY)
      local free = Logic.free(g, i)
      T:card(c, x, y, cw, ch, { mark = marked(i), dim = not free and 0.45 or nil })
      if free then T:zone("p" .. i, x, y, cw, ch, { drag = { c } }) end
    end
  end
  if #g.stock > 0 then
    T:card({ k = "stock", r = 1, s = 1 }, sx, sy, cw, ch, { down = true })
  else
    T:slot(sx, sy, cw, ch)
  end
  T:zone("stock", sx, sy, cw, ch)
  T:slot(wx, wy, cw, ch)
  local n = #g.waste
  if n > 1 then T:card(g.waste[n - 1], wx, wy, cw, ch) end
  if n > 0 then
    T:card(g.waste[n], wx, wy, cw, ch, { mark = marked("w"), from = { sx, sy } })
    T:zone("w", wx, wy, cw, ch, { drag = { g.waste[n] } })
  end
  Ui.text("STOCK " .. #g.stock, sx - 20, sy + ch + 2, Ui.C.mid, Fonts.tiny, "center", cw + 40)
end

return D
