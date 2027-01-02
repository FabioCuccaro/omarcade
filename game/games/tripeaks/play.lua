-- games/tripeaks/play.lua – il tavolo di TriPeaks (core/cardtable.lua)
-- Zone: "p<1..28>" e "stock".
local Fonts = require("core.fonts")
local Sfx   = require("core.sfx")
local Ui    = require("core.ui")
local Logic = require("games.tripeaks.logic")
local Table = require("core.cardtable")

local D = { portrait = true, table = true, undo = true, newGame = true, step = 0.45 }
D.keys = { { "ARROWS", "MOVE" }, { "ENTER", "TAKE" }, { "SPACE", "STOCK" }, { "Z", "UNDO" }, { "H", "HINT" } }

function D.new(T)
  T.s = Logic.new(T.level == 1, function(d) Table.shuffle(d, T.rng) end)
  T.s.started, T.s.over = false, false
  T.hint, T.record = nil, false
end

local function after(T)
  local g = T.s
  if not g.started then g.started = true; T:add("games") end
  T.hint = nil
  T:push()
  if Logic.won(g) then
    g.over = "won"
    T:add("wins")
    Sfx.play("ct_win")
  elseif Logic.stuck(g) then
    g.over = "stuck"
    Sfx.play("ct_lose")
  end
  if g.over then T.record = T:high("best", g.score) end
end

local function take(T, i)
  if not Logic.play(T.s, i) then T:bad() return end
  Sfx.play("ct_move", 2 ^ (math.min(T.s.streak, 14) / 12))
  after(T)
end

local function turn(T)
  if Logic.draw(T.s) then Sfx.play("ct_card"); after(T) else T:bad("THE STOCK IS EMPTY") end
end

function D.tap(T, id)
  if T.s.over then return end
  if id == "stock" then turn(T) return end
  local i = tonumber(id:match("^p(%d+)$"))
  if i then take(T, i) end
end

function D.chips(T) return { { "UNDO", false }, { "HINT", T.hint ~= nil } } end

local function undo(T) if not T.s.over and T:undo() then T.hint = nil end end
local function hint(T)
  if T.s.over then return end
  T.hint = Logic.best(T.s) or "stock"
end

function D.chip(T, text)
  if text == "UNDO" then undo(T) elseif text == "HINT" then hint(T) end
end

function D.key(T, key)
  if key == "z" or key == "backspace" then undo(T) return true end
  if key == "h" then hint(T) return true end
  if key == "space" and not T.s.over then turn(T) return true end
  return false
end

function D.auto(T)
  if T.s.over then return end
  local i = Logic.best(T.s)
  if i then take(T, i) else turn(T) end
end

function D.board(T)
  local g = T.s
  if not g.over then return nil end
  local lines = { "SCORE " .. g.score }
  if g.over == "stuck" then lines[#lines + 1] = "CARDS LEFT " .. (28 - g.removed) end
  if T.record then lines[#lines + 1] = { "NEW BEST SCORE" } end
  return { title = g.over == "won" and "CLEAR" or "NO MOVES", lines = lines }
end

function D.next(T)
  T.rng:setSeed(love.math.random(1, 999999))
  D.new(T)
  T.hist = require("core.history").new(T.s, nil, 300)
end

function D.status(T)
  local g = T.s
  return string.format("SCORE %d · STREAK %d", g.score, g.streak), g.started and not g.over
end

function D.knobs(T)
  local g = T.s
  return {
    { g.removed / 28, "ink", "CLEAR", tostring(g.removed) },
    { math.min(1, g.streak / 10), "mid", "STREAK", string.format("%02d", g.streak) },
    { #g.stock / 23, "white", "STOCK", string.format("%02d", #g.stock) },
  }
end

function D.draw(T, G)
  local g = T.s
  local cw = math.floor(math.min((G.fw - 16) / 10.6, G.fh / 4.4 * 64 / 92, 92))
  local ch = math.floor(cw * 92 / 64)
  local half = cw * 0.52
  local x0 = G.cx - (18 * half + cw) / 2
  local stepY = math.floor(ch * 0.52)
  local height = 3 * stepY + ch
  local top = math.floor(G.fy + (G.tall and G.fh * 0.22 or math.max(6, (G.fh - height - ch - 30) / 2)))
  local by = math.floor(top + height + math.max(14, ch * 0.25))
  local sx, wx = math.floor(G.cx - cw * 1.4), math.floor(G.cx + cw * 0.4)
  for i, p in ipairs(Logic.SPOT) do
    local c = g.peaks[i]
    if c then
      local x = math.floor(x0 + p.x * half)
      local y = top + (p.row - 1) * stepY
      local free = Logic.free(g, i)
      T:card(c, x, y, cw, ch, { down = not free, mark = T.hint == i })
      if free then T:zone("p" .. i, x, y, cw, ch) end
    end
  end
  if #g.stock > 0 then
    T:card({ k = "stock", r = 1, s = 1 }, sx, by, cw, ch, { down = true, mark = T.hint == "stock" })
    T:zone("stock", sx, by, cw, ch)
  else
    T:slot(sx, by, cw, ch)
  end
  local n = #g.waste
  if n > 1 then T:card(g.waste[n - 1], wx, by, cw, ch) end
  T:card(g.waste[n], wx, by, cw, ch, { from = { sx, by } })
  Ui.text("STOCK " .. #g.stock, sx - cw * 1.6, by + ch / 2 - 7, Ui.C.mid, Fonts.tiny, "right", cw * 1.5)
end

return D
