-- =========================================================
-- Stato: PLAY di FreeCell
-- Riceve in params:
--   mode    = "play" | "demo" (il computer risolve la smazzata)
--   deal    = numero della smazzata (RESTART rigioca la stessa)
--   preview = solo per gli screenshot ("play" | "pause" | "won")
--
-- Come si gioca (come Solitaire, stesso codice per mouse e dito):
--   mouse    trascina una carta o una fila ordinata, oppure clic e
--            clic; doppio clic = posto migliore; tasto destro = fondazione
--   dito     tocco = clic, trascina, doppio tocco; tocco lungo = fondazione
--   tastiera ←/→ pila, ↑/↓ quante carte, Invio prende/posa, F posto
--            migliore, C in una cella, Z annulla, H suggerisce
-- Le carte "sicure" salgono da sole in fondazione (fase "auto").
-- Sul telefono solo in orizzontale (M.landscape).
-- =========================================================

local Registry     = require("games.freecell.registry")
local StateManager = require("core.state_manager")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local L            = require("core.layout")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Pause        = require("core.pause")
local Dot          = require("core.dotfont")
local S            = require("games.freecell.settings")
local Logic        = require("games.freecell.logic")
local Cards        = require("core.cards")
local Scores       = require("games.freecell.scores")
local Platform     = require("core.platform")

local M = {}

M.landscape = true
M.table = true        -- telefono: tutto lo schermo alle carte (core/layout.lua)

local CW, CH, Z, GAP = S.CARD_W, S.CARD_H, 1, S.COL_GAP
local ORDER = { "c1", "c2", "c3", "c4", "f1", "f2", "f3", "f4", "t1", "t2", "t3", "t4", "t5", "t6", "t7", "t8" }

local mode, g
local phase, phaseTime      -- "play" | "pause" | "auto" | "over"
local clock, started
local stuck
local sel, press, hint, anim, lastClick, cursor, kb
local autoTime, demoTime, plan, solver
local news, saving
local lastMouse = { x = -1, y = -1 }

local function stat(k) return Scores.best[k] or 0 end

-- =========================================================
-- Geometria: in alto 4 celle e 4 fondazioni, sotto 8 colonne
-- =========================================================
local function geom()
  local fx, fy, fw, fh = Screen.field()
  Z = math.max(1, math.min(S.MAX_ZOOM, fh / 360, fw / (8 * S.CARD_W + 7 * S.COL_GAP + 40)))
  CW, CH, GAP = math.floor(S.CARD_W * Z), math.floor(S.CARD_H * Z), math.floor(S.COL_GAP * Z)
  local tw = 8 * CW + 7 * GAP
  local x0 = fx + math.floor((fw - tw) / 2)
  local top = math.floor(fy + 14)
  local G = { top = top, bottom = fy + fh - 12, tx = x0, tw = tw }
  local function slot(i) return x0 + (i - 1) * (CW + GAP) end
  G.c, G.f, G.t = {}, {}, {}
  for i = 1, 4 do G.c[i] = { slot(i), top }; G.f[i] = { slot(4 + i), top } end
  G.tabTop = top + CH + math.floor(16 * Z)
  for i = 1, 8 do G.t[i] = { slot(i), G.tabTop } end
  return G
end

local function fanStep(G, col)
  local u = S.FAN * Z
  local avail = G.bottom - G.tabTop - CH
  if #col > 1 and (#col - 1) * u > avail then u = math.max(S.FAN_MIN * Z, avail / (#col - 1)) end
  return u
end

local function layoutCards(G)
  local list = {}
  local function put(c, x, y, pile, index, visible)
    list[#list + 1] = { card = c, x = math.floor(x), y = math.floor(y), pile = pile, index = index, visible = visible }
  end
  for i = 1, 4 do if g.cells[i] then put(g.cells[i], G.c[i][1], G.c[i][2], "c" .. i, 1, true) end end
  for f = 1, 4 do
    local pile = g.found[f]
    for i, c in ipairs(pile) do put(c, G.f[f][1], G.f[f][2], "f" .. f, i, i == #pile) end
  end
  for t = 1, 8 do
    local col = g.tab[t]
    local u = fanStep(G, col)
    for i, c in ipairs(col) do put(c, G.t[t][1], G.t[t][2] + (i - 1) * u, "t" .. t, i, true) end
  end
  return list
end

local function pilePos(G, id)
  local k, n = id:sub(1, 1), tonumber(id:sub(2))
  local p = (k == "c" and G.c or k == "f" and G.f or G.t)[n]
  return p[1], p[2]
end

local function inside(x, y, rx, ry, rw, rh)
  return x >= rx and x < rx + rw and y >= ry and y < ry + rh
end

local function cardAt(G, x, y)
  local list = layoutCards(G)
  for i = #list, 1, -1 do
    local e = list[i]
    if e.visible and inside(x, y, e.x, e.y, CW, CH) then return e end
  end
end

local function pileAt(G, x, y)
  for t = 1, 8 do
    if inside(x, y, G.t[t][1] - GAP / 2, G.tabTop - 10, CW + GAP, G.bottom - G.tabTop + 20) then return "t" .. t end
  end
  for i = 1, 4 do
    if inside(x, y, G.f[i][1] - 4, G.f[i][2] - 4, CW + 8, CH + 8) then return "f" .. i end
    if inside(x, y, G.c[i][1] - 4, G.c[i][2] - 4, CW + 8, CH + 8) then return "c" .. i end
  end
end

-- =========================================================
-- Azioni (animazione: come Solitaire, le carte scivolano dal
-- posto di prima a quello nuovo)
-- =========================================================
local function act(fn, override)
  local G = geom()
  local before = {}
  for _, e in ipairs(layoutCards(G)) do before[e.card] = { e.x, e.y } end
  for c, p in pairs(override or {}) do before[c] = p end
  local ev, extra = fn()
  if not ev then
    if override then anim = { t = 0, items = override } end
    return nil
  end
  local items = {}
  for _, e in ipairs(layoutCards(G)) do
    local b = before[e.card]
    if b and (math.abs(b[1] - e.x) > 0.5 or math.abs(b[2] - e.y) > 0.5) then items[e.card] = b end
  end
  anim = { t = 0, items = items }
  return ev, extra
end

local function sounds(ev)
  for _, e in ipairs(ev) do
    if e[1] == "found" then Sfx.play("s_found", 2 ^ ((e[2].r - 1) / 12))
    elseif e[1] == "place" then Sfx.play("s_place")
    elseif e[1] == "cell" then Sfx.play("s_flip")
    end
  end
end

local function win()
  phase, phaseTime = "over", 0
  Sfx.play("s_win")
  print(string.format("FreeCell vinto: deal #%d, %s, %d mosse", g.deal, Scores.clock(clock), g.moves))
  if saving and mode ~= "demo" then
    news = {}
    Scores.set("won", stat("won") + 1)
    Scores.set("streak", stat("streak") + 1)
    if stat("streak") > stat("bestStreak") then Scores.set("bestStreak", stat("streak")) end
    if Scores.submit("time", math.floor(clock)) then news[#news + 1] = "BEST TIME" end
    if Scores.submit("moves", g.moves) then news[#news + 1] = "FEWEST MOVES" end
  end
end

local function afterAction()
  if not started then
    started = true
    if saving and mode ~= "demo" then Scores.set("played", stat("played") + 1) end
  end
  hint, sel = nil, nil
  phase, autoTime = "auto", 0       -- le carte sicure salgono, poi si torna a giocare
end

local function tryMove(from, index, to, override)
  local ev = act(function() return Logic.move(g, from, index, to) end, override)
  if ev then sounds(ev); afterAction() return true end
  Sfx.play("s_bad")
  if to:sub(1, 1) == "t" and Logic.movable(g, from, index) and #Logic.list(g, from) - index + 1 > Logic.capacity(g, to) then
    Ui.toast(string.format("MAX %d CARDS NOW", Logic.capacity(g, to)))
  end
  return false
end

local function undo()
  if phase ~= "play" then return end
  local ev = act(function() return Logic.undo(g) and {} or nil end)
  if ev then
    Sfx.play("s_undo")
    sel, hint = nil, nil
    stuck = Logic.stuck(g)
  else
    Sfx.play("s_bad")
  end
end

local function sendBest(from, index, foundationOnly)
  sel = nil
  local to = Logic.bestTarget(g, from, index)
  if foundationOnly and to and to:sub(1, 1) ~= "f" then to = nil end
  if to then tryMove(from, index, to) else Sfx.play("s_bad") end
end

local function toCell(from, index)
  sel = nil
  for c = 1, 4 do
    if Logic.legal(g, from, index, "c" .. c) then tryMove(from, index, "c" .. c) return end
  end
  Sfx.play("s_bad")
end

local function showHint()
  if phase ~= "play" then return end
  if hint then
    hint.i = hint.i % #hint.list + 1
    hint.t = 0
  else
    local list = Logic.ranked(g)
    if #list == 0 then list = Logic.moves(g) end
    if #list == 0 then Ui.toast("NO MORE MOVES"); Sfx.play("s_bad") return end
    hint = { list = list, i = 1, t = 0 }
  end
  Sfx.play("s_hint")
end

local function abandon()
  if saving and mode ~= "demo" and started and phase ~= "over" and stat("streak") > 0 then Scores.set("streak", 0) end
end

local function newGame(deal)
  g = Logic.newGame(deal or love.math.random(1, S.DEALS))
  phase, phaseTime = "play", 0
  clock, started, stuck = 0, false, false
  sel, press, hint, anim, lastClick = nil, nil, nil, nil, nil
  autoTime, demoTime, plan, solver = 0, 0, nil, nil
  news = nil
  cursor = { i = 9, depth = 1 }
  if mode == "demo" then
    -- il risolutore lavora un po' a ogni frame (coroutine)
    solver = coroutine.create(function() return Logic.solve(g, 30000, 150) end)
  end
  print(string.format("FreeCell: deal #%d%s", g.deal, mode == "demo" and " (demo)" or ""))
end

local function togglePause()
  if phase == "play" or phase == "auto" then
    phase = "pause"
    press = nil
    Pause.open({ newGame = true })
  elseif phase == "pause" then
    phase = "auto"
  else
    return
  end
  Sfx.play("select", phase == "pause" and 0.7 or 1)
end

local function pauseAction(a)
  if a == "resume" then togglePause()
  elseif a == "restart" then
    Sfx.play("select")
    StateManager.switch(M, { mode = mode, deal = g.deal })
  elseif a == "new" then
    Sfx.play("select")
    StateManager.switch(M, { mode = mode })
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

-- Solo per gli screenshot
local function preparePreview(kind)
  saving = false
  newGame(5)
  local path = Logic.solve(g, 20000)
  while Logic.autoStep(g) do end
  local upto = kind == "won" and #path or 14
  for i = 1, upto do
    Logic.move(g, path[i].from, path[i].index, path[i].to)
    while Logic.autoStep(g) do end
  end
  started, clock = true, kind == "won" and 248 or 95
  g.history = {}
  if kind == "won" then win(); news = { "BEST TIME" }; phaseTime = 5
  elseif kind == "pause" then phase = "pause"; Pause.open({ newGame = true })
  else hint = { list = Logic.ranked(g), i = 1, t = -100 } end
end

-- =========================================================
-- Callback dello stato
-- =========================================================
function M.enter(previousState, params)
  mode = params.mode or "play"
  saving, kb = true, false
  print("Entered state: freecell play (" .. mode .. ")")
  lastMouse.x, lastMouse.y = Screen.mouse()
  newGame(params.deal)
  if params.preview then preparePreview(params.preview) end
end

function M.leave() abandon() end

local function dragPositions(mx, my, p)
  p = p or press
  local out = {}
  if not (p and p.drag) then return out end
  local list = Logic.list(g, p.from)
  for i = p.index, #list do out[list[i]] = { mx - p.ox, my - p.oy + (i - p.index) * S.FAN * Z } end
  return out
end

local function click(p)
  if p.card then
    local now = love.timer.getTime()
    if lastClick and lastClick.card == p.card and now - lastClick.t < S.DOUBLE_CLICK then
      lastClick = nil
      sendBest(p.from, p.index)
      return
    end
    lastClick = { card = p.card, t = now }
    if sel and sel.from ~= p.from then
      if tryMove(sel.from, sel.index, p.from) then return end
    end
    if p.pickable then
      if sel and sel.from == p.from and sel.index == p.index then sel = nil
      else sel = { from = p.from, index = p.index }; Sfx.play("s_pick") end
    else
      sel = nil
    end
  elseif p.pile then
    if sel then tryMove(sel.from, sel.index, p.pile) end
    sel = nil
  end
end

local function release(mx, my)
  local p = press
  press = nil
  if p.done then return end
  if not p.drag then click(p) return end
  local G = geom()
  local over = dragPositions(mx, my, p)
  local to = pileAt(G, mx - p.ox + CW / 2, my - p.oy + 24) or pileAt(G, mx, my)
  if to and to ~= p.from then tryMove(p.from, p.index, to, over)
  else anim = { t = 0, items = over } end
end

function M.update(dt)
  if phase == "pause" then return end
  phaseTime = phaseTime + dt
  if anim then
    anim.t = anim.t + dt
    if anim.t >= S.SLIDE_TIME then anim = nil end
  end
  if hint then
    hint.t = hint.t + dt
    if hint.t > S.HINT_TIME then hint = nil end
  end
  if (phase == "play" or phase == "auto") and started and not stuck then clock = clock + dt end

  if phase == "auto" then
    autoTime = autoTime + dt
    if autoTime >= S.AUTO_STEP then
      autoTime = 0
      local ev = act(function() return Logic.autoStep(g) end)
      if ev then sounds(ev)
      elseif Logic.won(g) then win()
      else phase = "play"; stuck = Logic.stuck(g) end
    end
    return
  end

  if phase == "over" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame() end
    return
  end

  if mode == "demo" then
    if solver then
      local ok, path = coroutine.resume(solver)
      if coroutine.status(solver) == "dead" then
        solver = nil
        if ok and path then plan = path else newGame() end
      end
      return
    end
    demoTime = demoTime + dt
    if demoTime >= S.DEMO_STEP and plan then
      demoTime = 0
      local m = table.remove(plan, 1)
      if not m then newGame() return end
      local ev = act(function() return Logic.move(g, m.from, m.index, m.to) end)
      if ev then sounds(ev); afterAction() else newGame() end
    end
    return
  end

  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then lastMouse.x, lastMouse.y = mx, my; kb = false end
  if press then
    if Screen.down() then
      press.t = press.t + dt
      if not press.drag and not press.done and press.pickable and math.abs(mx - press.x0) + math.abs(my - press.y0) > S.DRAG_START then
        press.drag = true
        sel, hint = nil, nil
        Sfx.play("s_pick")
      elseif press.touch and press.card and not press.drag and not press.done and press.t >= S.LONG_PRESS then
        press.done = true
        lastClick = nil
        sendBest(press.from, press.index, true)
        Platform.buzz(0.03)
      end
    else
      release(mx, my)
    end
  end
end

-- =========================================================
-- Disegno
-- =========================================================
local function brackets(x, y, w, h, color)
  local l, p = 9, 4
  x, y, w, h = x - p, y - p, w + 2 * p, h + 2 * p
  love.graphics.setColor(color)
  love.graphics.setLineWidth(2.5)
  love.graphics.line(x, y + l, x, y, x + l, y)
  love.graphics.line(x + w - l, y, x + w, y, x + w, y + l)
  love.graphics.line(x, y + h - l, x, y + h, x + l, y + h)
  love.graphics.line(x + w - l, y + h, x + w, y + h, x + w, y + h - l)
  love.graphics.setLineWidth(1)
end

local function stackRect(G, id, index)
  local x0, y0, y1
  for _, e in ipairs(layoutCards(G)) do
    if e.pile == id and e.index >= index and e.visible then
      x0 = x0 or e.x; y0 = y0 or e.y; y1 = e.y + CH
    end
  end
  if not x0 then
    local x, y = pilePos(G, id)
    return x, y, CW, CH
  end
  return x0, y0, CW, y1 - y0
end

local function targetRect(G, id)
  local list = Logic.list(g, id)
  if #list == 0 or id:sub(1, 1) ~= "t" then
    local x, y = pilePos(G, id)
    return x, y, CW, CH
  end
  return stackRect(G, id, #list)
end

local function drawSlots(G)
  for i = 1, 4 do
    Cards.slot(G.c[i][1], G.c[i][2], CW, CH, nil)
    Cards.slot(G.f[i][1], G.f[i][2], CW, CH, i)
  end
  for t = 1, 8 do
    if #g.tab[t] == 0 then Cards.slot(G.t[t][1], G.t[t][2], CW, CH, nil) end
  end
  Ui.text("FREE CELLS", G.c[1][1], G.top + CH + 1, Ui.C.mid, Fonts.tiny, "center", 4 * CW + 3 * GAP)
  Ui.text("FOUNDATIONS", G.f[1][1], G.top + CH + 1, Ui.C.mid, Fonts.tiny, "center", 4 * CW + 3 * GAP)
end

local function drawCards(G)
  local list = layoutCards(G)
  local mx, my = Screen.mouse()
  local dragged = dragPositions(mx, my)
  local k = anim and math.min(1, anim.t / S.SLIDE_TIME) or 1
  k = 1 - (1 - k) * (1 - k)
  local moving = {}
  for _, e in ipairs(list) do
    if dragged[e.card] then
    elseif anim and anim.items[e.card] then moving[#moving + 1] = e
    elseif e.visible then Cards.face(e.card, e.x, e.y, CW, CH) end
  end
  for _, e in ipairs(moving) do
    local b = anim.items[e.card]
    Cards.face(e.card, b[1] + (e.x - b[1]) * k, b[2] + (e.y - b[2]) * k, CW, CH)
  end
  if press and press.drag then
    local listP = Logic.list(g, press.from)
    local p0 = dragged[listP[press.index]]
    if p0 then
      love.graphics.setColor(0, 0, 0, 0.12)
      love.graphics.rectangle("fill", p0[1] + 6, p0[2] + 8, CW, CH + (#listP - press.index) * S.FAN * Z, 5)
    end
    for i = press.index, #listP do
      local p = dragged[listP[i]]
      Cards.face(listP[i], p[1], p[2], CW, CH)
    end
  end
end

local function cursorIndex()
  local id = ORDER[cursor.i]
  local list = Logic.list(g, id)
  if id:sub(1, 1) == "t" then
    -- quante carte: al massimo la fila ordinata in cima
    local maxd = 0
    while maxd < #list and Logic.movable(g, id, #list - maxd) do maxd = maxd + 1 end
    cursor.depth = math.max(1, math.min(cursor.depth, math.max(1, maxd)))
    return #list - cursor.depth + 1
  end
  return #list
end

local function drawHelp(G)
  if phase ~= "play" then return end
  local pulse = 0.55 + 0.45 * math.sin(Ui.time * 9)
  if sel then
    local x, y, w, h = stackRect(G, sel.from, sel.index)
    love.graphics.setColor(Ui.C.accent)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x - 2, y - 2, w + 4, h + 4, 6)
    love.graphics.setLineWidth(1)
  end
  if hint then
    local h = hint.list[hint.i]
    local a = Ui.alpha(Ui.C.accent, pulse)
    local x, y, w, hh = stackRect(G, h.from, h.index)
    brackets(x, y, w, hh, a)
    local tx, ty, tw, th = targetRect(G, h.to)
    love.graphics.setColor(a)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", tx - 4, ty - 4, tw + 8, th + 8, 7)
    love.graphics.setLineWidth(1)
  end
  if kb and not (press and press.drag) then
    local x, y, w, h = stackRect(G, ORDER[cursor.i], math.max(1, cursorIndex()))
    brackets(x, y, w, h, Ui.C.ink)
  end
  if press and press.touch and press.card and not press.drag and not press.done and press.t > 0.1 then
    local k = math.min(1, (press.t - 0.1) / (S.LONG_PRESS - 0.1))
    local x, y, w, h = stackRect(G, press.from, press.index)
    love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.35))
    love.graphics.rectangle("fill", x, y + h * (1 - k), w, h * k, 5)
  end
end

local function drawOverlay(G)
  local cx = G.tx + G.tw / 2
  if stuck and phase == "play" then
    local w, h = 420, 56
    local bx, by = cx - w / 2, G.bottom - 64
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.95))
    love.graphics.rectangle("fill", bx, by, w, h, 4)
    love.graphics.setColor(Ui.C.line)
    love.graphics.rectangle("line", bx + 0.5, by + 0.5, w - 1, h - 1, 4)
    Ui.text("NO MORE MOVES", bx, by + 10, Ui.C.accent, Fonts.small, "center", w)
    Ui.text(Platform.touch and "UNDO ON TOP  ·  TAP HERE  NEW DEAL" or "Z UNDO  ·  ENTER NEW DEAL  ·  ESC MENU",
      bx, by + 34, Ui.C.mid, Fonts.tiny, "center", w)
  end
  if mode == "demo" and solver then
    Ui.text("THINKING" .. string.rep(".", math.floor(Ui.time * 3) % 4), G.tx, G.bottom - 24, Ui.C.mid, Fonts.tiny, "center", G.tw)
  end
  if phase == "over" then
    local a = math.min(1, phaseTime / 0.4)
    local w, h = 440, 170
    local y = G.top + (G.bottom - G.top - h) / 2
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.96 * a))
    love.graphics.rectangle("fill", cx - w / 2, y, w, h, 4)
    Dot.drawCentered("CLEAR", cx, y + 18, 6, Ui.alpha(Ui.C.ink, a), Ui.alpha(Ui.C.ghost, a))
    Ui.text(string.format("DEAL #%d  ·  TIME %s  ·  %d MOVES", g.deal, Scores.clock(clock), g.moves),
      cx - w / 2, y + 82, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", w)
    if news and #news > 0 then
      Ui.text("NEW " .. table.concat(news, " · "), cx - w / 2, y + 108, Ui.alpha(Ui.C.accent, a), Fonts.tiny, "center", w)
    end
    Ui.text(mode == "demo" and "SOLVED · NEW DEAL IN A MOMENT"
      or Platform.touch and "TAP  NEW DEAL  ·  BACK  MENU" or "ENTER / CLICK  NEW DEAL  ·  ESC  MENU",
      cx - w / 2, y + 136, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", w)
  end
end

function M.draw()
  local chips
  if mode == "demo" then
    chips = { { "DEMO", true }, { "PAUSE", phase == "pause" } }
    if L.TABLE then chips[3] = { "MENU", false } end   -- niente fondo, quindi niente BACK
  else
    chips = { { "#" .. g.deal, true }, { "UNDO", false }, { "HINT", hint ~= nil }, { "PAUSE", phase == "pause" } }
  end
  local cap = Logic.capacity(g)
  -- senza fondo, in alto si legge quante carte si possono spostare insieme
  -- (il numero della smazzata è già nella prima pillola)
  local first = L.TABLE and string.format("MAX %02d", math.min(99, cap)) or string.format("DEAL #%d", g.deal)
  local status = phase == "over" and "CLEAR" or string.format("%s · MOVES %03d · %s", first, g.moves, Scores.clock(clock))
  Ui.header("FREECELL", chips, status, phase == "play" and started and not stuck)
  Ui.panel()
  local G = geom()
  if phase == "pause" then
    Pause.draw(string.format("FREECELL · DEAL #%d", g.deal))
  else
    drawSlots(G)
    drawCards(G)
    drawHelp(G)
    drawOverlay(G)
  end
  local home = 0
  for f = 1, 4 do home = home + #g.found[f] end
  local free = Logic.freeCells(g)
  local keys = mode == "demo" and { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
    or { { "ARROWS", "MOVE" }, { "ENTER", "PICK" }, { "C", "CELL" }, { "Z", "UNDO" }, { "H", "HINT" } }
  Ui.footer(
    { { free / 4, "ink", "CELLS", tostring(free) },
      { math.min(1, cap / 13), "mid", "MAX", string.format("%02d", math.min(99, cap)) },
      { home / 52, "white", "HOME", string.format("%02d", home) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "DRAG", "MOVE" }, { "2-TAP", "AUTO" }, { "HOLD", "HOME" } } or nil)
end

-- =========================================================
-- Tastiera e mouse
-- =========================================================
local function newDeal()
  abandon()
  Sfx.play("select")
  newGame()
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and (phase == "play" or phase == "auto") then togglePause() return end
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if key == "p" then togglePause() return end
  if phase == "pause" then pauseAction(Pause.keypressed(key)) return end
  if phase == "over" then
    if mode ~= "demo" and (key == "return" or key == "kpenter" or key == "space") and phaseTime > S.OVER_TIME then newDeal() end
    return
  end
  if mode == "demo" or phase ~= "play" then return end

  local was = kb
  kb = true
  if key == "left" or key == "a" then
    if was then cursor.i = (cursor.i - 2) % #ORDER + 1; cursor.depth = 1 end
    Sfx.play("move")
  elseif key == "right" or key == "d" then
    if was then cursor.i = cursor.i % #ORDER + 1; cursor.depth = 1 end
    Sfx.play("move")
  elseif key == "up" or key == "w" then
    cursor.depth = cursor.depth + 1; cursorIndex(); Sfx.play("move")
  elseif key == "down" or key == "s" then
    cursor.depth = math.max(1, cursor.depth - 1); Sfx.play("move")
  elseif key == "return" or key == "kpenter" or key == "space" then
    if stuck and not sel then newDeal() return end
    local id = ORDER[cursor.i]
    if sel then
      if sel.from ~= id then tryMove(sel.from, sel.index, id) end
      sel = nil
    else
      local index = cursorIndex()
      if index > 0 and Logic.movable(g, id, index) then sel = { from = id, index = index }; Sfx.play("s_pick")
      else Sfx.play("s_bad") end
    end
  elseif key == "f" then
    if sel then sendBest(sel.from, sel.index) else sendBest(ORDER[cursor.i], cursorIndex()) end
  elseif key == "c" then
    local id = sel and sel.from or ORDER[cursor.i]
    toCell(id, #Logic.list(g, id))
  elseif key == "z" or key == "backspace" or key == "u" then
    undo()
  elseif key == "h" then
    showHint()
  else
    kb = was
  end
end

function M.mousepressed(x, y, button, istouch)
  if button == 1 then
    local chip = Ui.chipTextAt(x, y)
    if chip == "MENU" then
      Sfx.play("select", 0.5)
      StateManager.switch(Registry.menu)
      return
    elseif chip == "PAUSE" then togglePause() return
    elseif chip == "UNDO" then undo() return
    elseif chip == "HINT" then showHint() return
    end
  end
  if phase == "pause" then
    if button == 1 then pauseAction(Pause.mousepressed(x, y)) end
    return
  end
  if phase == "over" then
    if button == 1 and mode ~= "demo" and phaseTime > S.OVER_TIME then newDeal() end
    return
  end
  if mode == "demo" or phase ~= "play" then return end
  kb = false
  local G = geom()
  if button == 2 then
    local e = cardAt(G, x, y)
    if e then sendBest(e.pile, e.index, true) end
    return
  end
  if button ~= 1 then return end
  if stuck and istouch and inside(x, y, G.tx + G.tw / 2 - 210, G.bottom - 64, 420, 56) then newDeal() return end
  local e = cardAt(G, x, y)
  if e then
    press = { from = e.pile, index = e.index, card = e.card, x0 = x, y0 = y, ox = x - e.x, oy = y - e.y,
      pickable = Logic.movable(g, e.pile, e.index), t = 0, touch = istouch }
    return
  end
  local pile = pileAt(G, x, y)
  if pile then press = { pile = pile, x0 = x, y0 = y, t = 0 } end
end

return M
