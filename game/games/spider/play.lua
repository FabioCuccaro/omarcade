-- games/spider/play.lua – il tavolo di Spider (core/cardtable.lua)
-- Zone: "c<col>:<indice>" (indice 0 = colonna vuota) e "stock".
local Fonts = require("core.fonts")
local Sfx   = require("core.sfx")
local Ui    = require("core.ui")
local Logic = require("games.spider.logic")
local Table = require("core.cardtable")

local D = { landscape = true, table = true, undo = true, newGame = true, step = 0.35, previewSteps = 30 }
D.taps = { { "DRAG", "MOVE" }, { "TAP", "AUTO" } }
D.keys = { { "ARROWS", "MOVE" }, { "ENTER", "PICK" }, { "Z", "UNDO" }, { "H", "HINT" }, { "ESC", "MENU" } }

local stockAt = { 0, 0 }
local SUITS = { 1, 2, 4 }

function D.new(T)
  T.s = Logic.new(SUITS[T.level] or 1, function(d) Table.shuffle(d, T.rng) end)
  T.s.started, T.s.over = false, false
  T.hint, T.seen, T.idle, T.mark = nil, {}, 0, nil
end

local function finish(T)
  local g = T.s
  if Logic.won(g) then
    g.over = "won"
    Sfx.play("ct_win")
    T:add("wins")
    T.record = T:high("best", g.score)
  end
end

-- dopo ogni mossa: conta la partita, fotografa per UNDO, controlla la fine
local function moved(T, runs)
  local g = T.s
  if not g.started then g.started = true; T:add("games") end
  T.sel, T.hint = nil, nil
  Sfx.play(#g.done > runs and "ct_good" or "ct_move")
  T:push()
  finish(T)
end

local function try(T, from, index, to)
  local runs = #T.s.done
  if Logic.move(T.s, from, index, to) then moved(T, runs) return true end
  return false
end

local function deal(T)
  local ok, why = Logic.canDeal(T.s)
  if not ok then T:bad(why == "gap" and "FILL THE EMPTY COLUMNS FIRST" or "NO CARDS LEFT") return end
  local runs = #T.s.done
  Logic.deal(T.s)
  Sfx.play("ct_deal")
  moved(T, runs)
end

local function parse(id)
  local c, i = id:match("^c(%d+):(%d+)$")
  return tonumber(c), tonumber(i)
end

-- Il posto migliore per la fila che parte da (c, i)
local function bestFor(g, c, i)
  local card, best, bestV = g.cols[c][i], nil, nil
  for to = 1, 10 do
    if Logic.legal(g, c, i, to) then
      local top = g.cols[to][#g.cols[to]]
      local v = top and (top.s == card.s and 3 or 2) or 1
      if not bestV or v > bestV then best, bestV = to, v end
    end
  end
  return best
end

function D.tap(T, id)
  if T.s.over then return end
  if id == "stock" then deal(T) return end
  local c, i = parse(id)
  if not c then return end
  if T.sel then
    local from, index = T.sel[1], T.sel[2]
    T.sel = nil
    if from == c then return end
    if try(T, from, index, c) then return end
  end
  if i == 0 then return end
  if not Logic.movable(T.s, c, i) then T:bad() return end
  local to = bestFor(T.s, c, i)
  if to then try(T, c, i, to) else T.sel = { c, i }; Sfx.play("ct_card") end
end

function D.drop(T, a, b)
  local from, index = parse(a)
  local to = parse(b)
  if from and to and not try(T, from, index, to) then T:bad() end
end

function D.chips(T)
  return { { "UNDO", false }, { "HINT", T.hint ~= nil } }
end

local function undo(T) if not T.s.over and T:undo() then T.hint = nil end end

local function hint(T)
  if T.s.over then return end
  T.hint = Logic.best(T.s)
  if not T.hint then T:bad(Logic.canDeal(T.s) and "DEAL FROM THE STOCK" or "NO GOOD MOVE") end
end

function D.chip(T, text)
  if text == "UNDO" then undo(T) elseif text == "HINT" then hint(T) end
end

function D.key(T, key)
  if key == "z" or key == "backspace" then undo(T) return true end
  if key == "h" then hint(T) return true end
  return false
end

function D.cpu() return false end

function D.auto(T)
  local g = T.s
  if g.over then return end
  T.seen[Logic.key(g)] = true
  local m = Logic.best(g, T.seen)
  -- senza progressi da un po': si distribuisce (o ci si arrende)
  local v = Logic.progress(g)
  if not T.mark or v > T.mark then T.mark, T.idle = v, 0 else T.idle = T.idle + 1 end
  if m and (T.idle < 25 or not Logic.canDeal(g) and T.idle < 60) then try(T, m.from, m.index, m.to)
  elseif Logic.canDeal(g) then T.seen, T.idle, T.mark = {}, 0, nil; deal(T)
  else g.over = "stuck" end
end

function D.leave() end

function D.board(T)
  local g = T.s
  if not g.over then return nil end
  local lines = { string.format("SCORE %d  ·  %d MOVES", g.score, g.moves) }
  if g.over == "stuck" then return { title = "STUCK", lines = lines } end
  if T.record then lines[2] = { "NEW BEST SCORE" } end
  return { title = "CLEAR", lines = lines }
end

function D.next(T) T.rng:setSeed(love.math.random(1, 999999)); D.new(T); T.hist = require("core.history").new(T.s, nil, 300) end

function D.status(T)
  local g = T.s
  return string.format("SCORE %d · MOVES %03d", g.score, g.moves), g.started and not g.over
end

function D.knobs(T)
  local g = T.s
  return {
    { math.min(1, g.score / 1300), "ink", "SCORE", tostring(g.score) },
    { #g.done / 8, "mid", "RUNS", #g.done .. "/8" },
    { #g.stock / 50, "white", "STOCK", tostring(#g.stock / 10) },
  }
end

function D.draw(T, G)
  local g = T.s
  local gap = math.max(3, math.floor(G.fw * 0.008))
  local cw = math.floor(math.min((G.fw - 20 - 9 * gap) / 10, G.fh * 0.2 * 64 / 92, 92))
  local ch = math.floor(cw * 92 / 64)
  local x0 = G.fx + math.floor((G.fw - 10 * cw - 9 * gap) / 2)
  local top = G.fy + 10
  local colY = top
  -- in basso: a destra il tallone, a sinistra le file completate
  local baseY = G.fy + G.fh - ch - 8
  stockAt[1], stockAt[2] = x0 + 9 * (cw + gap), baseY
  local maxY = baseY - 8
  for c = 1, 10 do
    local col = g.cols[c]
    local x = x0 + (c - 1) * (cw + gap)
    if #col == 0 then
      T:slot(x, colY, cw, ch)
      T:zone("c" .. c .. ":0", x, colY, cw, maxY - colY)
    end
    -- le coperte stanno strette, le scoperte si stringono se serve
    local downs = 0
    for _, card in ipairs(col) do if not card.up then downs = downs + 1 end end
    local ups = #col - downs
    local dStep, uStep = math.floor(ch * 0.13), math.floor(ch * 0.32)
    local avail = maxY - colY - ch - downs * dStep
    if ups > 1 and (ups - 1) * uStep > avail then uStep = math.max(ch * 0.14, avail / (ups - 1)) end
    local y = colY
    for i, card in ipairs(col) do
      local nextStep = card.up and uStep or dStep
      local sel = T.sel and T.sel[1] == c and i >= T.sel[2]
      local hinted = T.hint and ((T.hint.from == c and i >= T.hint.index) or (T.hint.to == c and i == #col))
      T:card(card, x, y, cw, ch, { down = not card.up, mark = sel or hinted, from = { stockAt[1], stockAt[2] } })
      local drag
      if card.up and Logic.movable(g, c, i) then
        drag = {}
        for j = i, #col do drag[#drag + 1] = col[j] end
      end
      if card.up then T:zone("c" .. c .. ":" .. i, x, y, cw, i == #col and ch or nextStep, { drag = drag }) end
      y = y + nextStep
    end
  end
  for i = 1, #g.done do
    T:card({ r = 13, s = g.done[i], k = "done" .. i }, x0 + (i - 1) * cw * 0.35, baseY, cw, ch)
  end
  if #g.stock > 0 then
    local n = #g.stock / 10
    for i = 1, n do T:card({ k = "stock" .. i, r = 1, s = 1 }, stockAt[1] - (i - 1) * cw * 0.2, baseY, cw, ch, { down = true }) end
    T:zone("stock", stockAt[1] - (n - 1) * cw * 0.2, baseY, cw + (n - 1) * cw * 0.2, ch)
    Ui.text("DEAL " .. n, stockAt[1] - cw * 1.6 - (n - 1) * cw * 0.2, baseY + ch - 18, Ui.C.mid, Fonts.tiny, "right", cw * 1.5)
  end
end

return D
