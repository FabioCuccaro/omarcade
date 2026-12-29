-- =========================================================
-- Stato: PLAY del solitario (Klondike)
-- Riceve in params:
--   mode    = "play" | "demo" (il computer gioca da solo, lento)
--   draw    = indice in S.DRAWS (DRAW 1 / DRAW 3)
--   seed    = numero della smazzata (RESTART rigioca la stessa)
--   preview = solo per gli screenshot ("play" | "pause" | "won" | "stuck")
--
-- Come si gioca:
--   mouse    trascina una carta (o un blocco di carte scoperte), oppure
--            clic sulla carta e clic sulla destinazione; doppio clic o
--            tasto destro la manda in fondazione; clic sul mazzo pesca
--   dito     come il mouse (tocco = clic, trascina, doppio tocco); il
--            tocco lungo fa come il tasto destro; UNDO, HINT e PAUSE
--            sono le pillole in alto; "indietro" mette in pausa
--   tastiera ←/→ scelgono la pila, ↑/↓ quante carte, Invio prende e
--            posa, Spazio pesca, F manda in fondazione, Z annulla,
--            H suggerisce (di nuovo = il prossimo)
--
-- Sul telefono solo in orizzontale (M.landscape, vedi main.lua).
--
-- Concetti chiave:
--   - le regole stanno in logic.lua; qui input, tempi e disegno
--   - ogni carta ha una posizione calcolata da layoutCards(): prima
--     e dopo una mossa si confrontano le posizioni e le carte che si
--     sono spostate "scivolano" (anim). Vale per mosse, pesca, undo.
-- =========================================================

local Registry     = require("games.solitaire.registry")
local StateManager = require("core.state_manager")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local L            = require("core.layout")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Pause        = require("core.pause")
local Dot          = require("core.dotfont")
local S            = require("games.solitaire.settings")
local Logic        = require("games.solitaire.logic")
local Cards        = require("core.cards")
local Scores       = require("games.solitaire.scores")
local Platform     = require("core.platform")

local M = {}

M.landscape = true
M.table = true        -- telefono: tutto lo schermo alle carte (core/layout.lua)

-- Misure delle carte: crescono con la finestra (Z = ingrandimento,
-- ricalcolato da geom() a ogni disegno; 1 con la finestra 960x472)
local CW, CH, Z, GAP = S.CARD_W, S.CARD_H, 1, S.COL_GAP
local FAN = S.FAN_UP      -- quanto si vede di una carta scoperta (a Z = 1)
-- L'ordine delle pile per la tastiera (←/→)
local ORDER = { "s", "w", "t1", "t2", "t3", "t4", "t5", "t6", "t7", "f1", "f2", "f3", "f4" }

local mode, drawIdx, g
local phase, phaseTime      -- "play" | "pause" | "auto" | "over"
local clock, started        -- secondi di gioco; la prima mossa fa partire il tempo
local stuck, stuckTime      -- nessuna mossa utile rimasta
local sel                   -- carta scelta (clic o Invio): { from, index }
local press                 -- tasto del mouse giù: { ... } (vedi mousepressed)
local hint                  -- { list, i, t }
local anim                  -- { t, items = { [carta] = {x, y} } }: da dove scivolano
local lastClick             -- per il doppio clic
local cursor                -- tastiera: { i = indice in ORDER, depth }
local kb                    -- true se l'ultima cosa usata è la tastiera
local autoTime, demoTime
local bonus, news, saving
local lastMouse = { x = -1, y = -1 }

local function drawN() return mode == "demo" and S.DEMO_DRAW or S.DRAWS[drawIdx].n end
local function modeId() return S.DRAWS[drawIdx].id end

-- =========================================================
-- Geometria: dove sta ogni pila (segue il display allargato)
-- =========================================================
-- Quanto possono crescere le carte in ognuna delle due disposizioni
local function zoomTop(fw, fh)
  return math.min(S.MAX_ZOOM, fh / 360, fw / (7 * S.CARD_W + 6 * S.COL_GAP + 40))
end

local function zoomSide(fw, fh)
  local w = 10 * S.CARD_W + 6 * S.SIDE_GAP + 2 * S.RAIL_GAP + S.FOUND_GAP
  return math.min(S.MAX_ZOOM, fh / S.SIDE_H, (fw - 28) / w)
end

local function resize(zoom, gap, fanUp)
  FAN = fanUp
  Z = math.max(1, zoom)
  CW, CH, GAP = math.floor(S.CARD_W * Z), math.floor(S.CARD_H * Z), math.floor(gap * Z)
end

-- Classica: mazzo, scarti e fondazioni in fila sopra le colonne
local function geomTop(fx, fy, fw, fh)
  -- più display (finestra grande o 16:9) = carte più grandi, fino a 1.7x
  resize(zoomTop(fw, fh), S.COL_GAP, S.FAN_UP)
  local tw = 7 * CW + 6 * GAP
  local x0 = fx + math.floor((fw - tw) / 2)
  local top = math.floor(fy + 14)
  local G = { top = top, bottom = fy + fh - 12, tx = x0, tw = tw, wdx = math.floor(S.WASTE_FAN * Z), wdy = 0 }
  local function slot(i) return x0 + (i - 1) * (CW + GAP) end
  G.s = { slot(1), top }
  G.w = { slot(2), top }
  G.f = {}
  for i = 1, 4 do G.f[i] = { slot(3 + i), top } end
  G.tabTop = top + CH + math.floor(16 * Z)
  G.t = {}
  for i = 1, 7 do G.t[i] = { slot(i), G.tabTop } end
  return G
end

-- Di lato: mazzo e scarti a sinistra, fondazioni a destra. Le colonne
-- hanno tutta l'altezza, quindi su uno schermo largo le carte sono più grandi
local function geomSide(fx, fy, fw, fh)
  resize(zoomSide(fw, fh), S.SIDE_GAP, S.SIDE_FAN)
  local rail, fgap = math.floor(S.RAIL_GAP * Z), math.floor(S.FOUND_GAP * Z)
  local tw = 7 * CW + 6 * GAP
  local x0 = fx + math.floor((fw - (tw + 3 * CW + 2 * rail + fgap)) / 2)
  local top = math.floor(fy + 14)
  local G = { side = true, top = top, tabTop = top, bottom = fy + fh - 12, tx = x0 + CW + rail, tw = tw,
    wdx = 0, wdy = math.floor(S.WASTE_FAN * Z) }
  G.s = { x0, top }
  G.w = { x0, top + CH + 30 }       -- in mezzo c'è scritto STOCK
  G.t, G.f = {}, {}
  for i = 1, 7 do G.t[i] = { G.tx + (i - 1) * (CW + GAP), top } end
  local rx = G.tx + tw + rail
  for i = 1, 4 do
    G.f[i] = { rx + ((i - 1) % 2) * (CW + fgap), top + math.floor((i - 1) / 2) * (CH + fgap) }
  end
  return G
end

local function geom()
  local fx, fy, fw, fh = Screen.field()
  local side = S.LAYOUT == "side"
  if L.TABLE then side = zoomSide(fw, fh) > zoomTop(fw, fh) end
  return (side and geomSide or geomTop)(fx, fy, fw, fh)
end

-- Quanto si vede di ogni carta in una colonna (si stringe se è lunga)
local function fan(G, col)
  local up = #col.cards - col.down
  local d, u = S.FAN_DOWN * Z, FAN * Z
  local avail = G.bottom - G.tabTop - CH
  if col.down * d + math.max(0, up - 1) * u > avail and up > 1 then
    u = math.max(S.FAN_MIN * Z, (avail - col.down * d) / (up - 1))
    if col.down * d + (up - 1) * u > avail then
      d = math.max(3, (avail - (up - 1) * u) / math.max(1, col.down))
    end
  end
  return d, u
end

-- Tutte le carte, nell'ordine di disegno: { card, x, y, up, pile, index, visible }
local function layoutCards(G)
  local list = {}
  local function put(c, x, y, up, pile, index, visible)
    list[#list + 1] = { card = c, x = math.floor(x), y = math.floor(y), up = up, pile = pile, index = index, visible = visible }
  end
  for i, c in ipairs(g.stock) do put(c, G.s[1], G.s[2], false, "s", i, i == #g.stock) end
  local v = math.max(1, math.min(g.fan, #g.waste))
  local first = #g.waste - v + 1
  for i, c in ipairs(g.waste) do
    local k = math.max(0, i - first)
    put(c, G.w[1] + k * G.wdx, G.w[2] + k * G.wdy, true, "w", i, i >= first)
  end
  for f = 1, 4 do
    local pile = g.found[f]
    for i, c in ipairs(pile) do put(c, G.f[f][1], G.f[f][2], true, "f" .. f, i, i == #pile) end
  end
  for t = 1, 7 do
    local col = g.tab[t]
    local d, u = fan(G, col)
    local y = G.t[t][2]
    for i, c in ipairs(col.cards) do
      local up = i > col.down
      put(c, G.t[t][1], y, up, "t" .. t, i, true)
      y = y + (up and u or d)
    end
  end
  return list
end

local function pilePos(G, id)
  local k, n = id:sub(1, 1), tonumber(id:sub(2))
  if k == "s" then return G.s[1], G.s[2] end
  if k == "w" then return G.w[1], G.w[2] end
  if k == "f" then return G.f[n][1], G.f[n][2] end
  return G.t[n][1], G.t[n][2]
end

local function inside(x, y, rx, ry, rw, rh)
  return x >= rx and x < rx + rw and y >= ry and y < ry + rh
end

-- La carta visibile più in alto sotto il punto
local function cardAt(G, x, y)
  local list = layoutCards(G)
  for i = #list, 1, -1 do
    local e = list[i]
    if e.visible and inside(x, y, e.x, e.y, CW, CH) then return e end
  end
  return nil
end

-- La pila sotto il punto (per posare): colonne alte fino in fondo
local function pileAt(G, x, y)
  for t = 1, 7 do
    if inside(x, y, G.t[t][1] - GAP / 2, G.tabTop - 10, CW + GAP, G.bottom - G.tabTop + 20) then return "t" .. t end
  end
  for f = 1, 4 do
    if inside(x, y, G.f[f][1] - 4, G.f[f][2] - 4, CW + 8, CH + 8) then return "f" .. f end
  end
  if inside(x, y, G.s[1], G.s[2], CW, CH) then return "s" end
  return nil
end

-- =========================================================
-- Azioni (con animazione e suoni)
-- =========================================================

-- Fa girare fn() (un'operazione di logic.lua) e fa scivolare le carte
-- che hanno cambiato posto. override = { [carta] = {x, y} }: da dove
-- partono quelle trascinate (se la mossa non vale, tornano a casa).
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
    elseif e[1] == "flip" then Sfx.play("s_flip")
    elseif e[1] == "draw" then Sfx.play("s_draw")
    elseif e[1] == "recycle" then Sfx.play("s_recycle")
    end
  end
end

local function win()
  phase, phaseTime = "over", 0
  bonus = Logic.timeBonus(clock)
  g.score = g.score + bonus
  Sfx.play("s_win")
  print(string.format("Solitaire vinto: deal #%d, %d punti, %s, %d mosse", g.seed, g.score, Scores.clock(clock), g.moves))
  if saving and mode ~= "demo" then news = Scores.win(modeId(), g.score, math.floor(clock), g.moves) end
end

-- Dopo ogni mossa riuscita
local function afterAction()
  if not started then
    started = true
    if saving and mode ~= "demo" then Scores.start(modeId()) end
  end
  hint, sel = nil, nil
  if Logic.won(g) then win() return end
  if Logic.autoReady(g) then phase, autoTime = "auto", 0 return end
  stuck = Logic.stuck(g)
  stuckTime = 0
end

local function tryMove(from, index, to, override)
  local ev = act(function() return Logic.move(g, from, index, to) end, override)
  if ev then
    sounds(ev)
    afterAction()
    return true
  end
  Sfx.play("s_bad")
  return false
end

local function doDraw()
  sel = nil
  local ev = act(function() return Logic.drawCards(g) end)
  if ev then sounds(ev); afterAction() else Sfx.play("s_bad") end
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

-- Doppio clic / F / tasto destro: nel posto migliore
local function sendBest(from, index, foundationOnly)
  sel = nil
  local to = Logic.bestTarget(g, from, index)
  if foundationOnly and to and to:sub(1, 1) ~= "f" then to = nil end
  if to then tryMove(from, index, to) else Sfx.play("s_bad") end
end

local function showHint()
  if phase ~= "play" then return end
  if hint then
    hint.i = hint.i % #hint.list + 1
    hint.t = 0
  else
    local list = Logic.hints(g)
    if #list == 0 then
      Ui.toast("NO MORE MOVES")
      Sfx.play("s_bad")
      return
    end
    hint = { list = list, i = 1, t = 0 }
  end
  Sfx.play("s_hint")
end

-- Partita lasciata a metà: la serie di vittorie si azzera
local function abandon()
  if saving and mode ~= "demo" and started and phase ~= "over" then Scores.abandon(modeId()) end
end

local function newGame(seed)
  g = Logic.newGame(seed or love.math.random(1, 99999), drawN())
  phase, phaseTime = "play", 0
  clock, started = 0, false
  stuck, stuckTime = false, 0
  sel, press, hint, anim, lastClick = nil, nil, nil, nil, nil
  autoTime, demoTime = 0, 0
  bonus, news = 0, nil
  cursor = { i = 3, depth = 1 }
  print(string.format("Solitaire: deal #%d, %s", g.seed, mode == "demo" and "demo" or S.DRAWS[drawIdx].name))
end

local function togglePause()
  if phase == "play" then
    phase = "pause"
    press = nil
    Pause.open({ newGame = true })
  elseif phase == "pause" then
    phase = "play"
  else
    return
  end
  Sfx.play("select", phase == "pause" and 0.7 or 1)
end

local function pauseAction(a)
  if a == "resume" then
    togglePause()
  elseif a == "restart" then
    Sfx.play("select")
    StateManager.switch(M, { mode = mode, draw = drawIdx, seed = g.seed })
  elseif a == "new" then
    Sfx.play("select")
    StateManager.switch(M, { mode = mode, draw = drawIdx })
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

-- =========================================================
-- Solo per gli screenshot: posizioni preparate
-- =========================================================
local function playOut(maxSteps)
  for _ = 1, maxSteps do
    if Logic.won(g) then return "won" end
    if Logic.autoReady(g) then Logic.autoStep(g)
    elseif not Logic.botStep(g) then return "stuck" end
  end
  return "busy"
end

local function preparePreview(kind)
  saving = false
  if kind == "won" or kind == "stuck" then
    for seed = 1, 300 do
      newGame(seed)
      if playOut(3000) == kind then break end
    end
    started, clock = true, 291
    if kind == "won" then
      win()
      news = { "BEST TIME" }
      phaseTime = 5
    else
      stuck = true
    end
    return
  end
  newGame(4821)
  playOut(22)
  started, clock = true, 192
  g.history = {}
  if kind == "pause" then
    phase = "pause"
    Pause.open({ newGame = true })
  else
    hint = { list = Logic.hints(g), i = 1, t = -100 }
  end
end

-- =========================================================
-- Callback dello stato
-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  drawIdx = params.draw or S.DEFAULT_DRAW
  saving = true
  kb = false
  print("Entered state: solitaire play (" .. mode .. ")")
  lastMouse.x, lastMouse.y = Screen.mouse()
  newGame(params.seed)
  if params.preview then preparePreview(params.preview) end
end

function M.leave()
  abandon()
end

-- Le carte trascinate, dove sono adesso (seguono il mouse)
local function dragPositions(mx, my, p)
  p = p or press
  local out = {}
  if not (p and p.drag) then return out end
  local list = Logic.list(g, p.from)
  for i = p.index, #list do
    out[list[i]] = { mx - p.ox, my - p.oy + (i - p.index) * FAN * Z }
  end
  return out
end

local function click(p)
  if p.pile == "s" then doDraw() return end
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
      if sel and sel.from == p.from and sel.index == p.index then
        sel = nil
      else
        sel = { from = p.from, index = p.index }
        Sfx.play("s_pick")
      end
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
  if p.done then return end             -- tocco lungo: la carta è già partita
  if not p.drag then click(p) return end
  local G = geom()
  -- da dove partono le carte: il punto in cui le hai lasciate
  -- (press è già nil, quindi si passa p)
  local over = dragPositions(mx, my, p)
  p.drag = false
  local to = pileAt(G, mx - p.ox + CW / 2, my - p.oy + 24) or pileAt(G, mx, my)
  if to and to ~= p.from and to ~= "s" then
    tryMove(p.from, p.index, to, over)
  else
    anim = { t = 0, items = over }      -- torna a casa
  end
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
  if phase == "play" and started and not stuck then clock = clock + dt end

  if phase == "auto" then
    autoTime = autoTime + dt
    if autoTime >= S.AUTO_STEP then
      autoTime = 0
      local ev = act(function() return Logic.autoStep(g) end)
      if ev then sounds(ev) end
      if Logic.won(g) then win() end
    end
    return
  end

  if phase == "over" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame() end
    return
  end

  if mode == "demo" then
    if stuck then
      stuckTime = stuckTime + dt
      if stuckTime > S.DEMO_PAUSE then newGame() end
      return
    end
    demoTime = demoTime + dt
    if demoTime >= S.DEMO_STEP then
      demoTime = 0
      local ev = act(function() return Logic.botStep(g) end)
      if ev then sounds(ev); afterAction() else stuck = true end
    end
    return
  end

  -- Mouse: un clic diventa trascinamento appena si sposta un po'
  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    kb = false
  end
  if press then
    if Screen.down() then
      press.t = press.t + dt
      if not press.drag and not press.done and press.pickable and math.abs(mx - press.x0) + math.abs(my - press.y0) > S.DRAG_START then
        press.drag = true
        sel, hint = nil, nil
        Sfx.play("s_pick")
      elseif press.touch and press.up and not press.drag and not press.done and press.t >= S.LONG_PRESS then
        -- dito fermo abbastanza: come il tasto destro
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

-- Il rettangolo che contiene le carte da "index" in su di una pila
local function stackRect(G, id, index)
  local list = layoutCards(G)
  local x0, y0, y1
  for _, e in ipairs(list) do
    if e.pile == id and e.index >= index and e.visible then
      x0 = x0 or e.x
      y0 = y0 or e.y
      y1 = e.y + CH
    end
  end
  if not x0 then
    local x, y = pilePos(G, id)
    return x, y, CW, CH
  end
  return x0, y0, CW, y1 - y0
end

-- Dove andrebbe a finire una carta posata su una pila
local function targetRect(G, id)
  local list = Logic.list(g, id)
  if #list == 0 or id:sub(1, 1) == "f" then
    local x, y = pilePos(G, id)
    return x, y, CW, CH
  end
  local _, y, _, h = stackRect(G, id, #list)
  local x = pilePos(G, id)
  return x, y, CW, h
end

local function drawSlots(G)
  Cards.slot(G.s[1], G.s[2], CW, CH, nil)
  for f = 1, 4 do Cards.slot(G.f[f][1], G.f[f][2], CW, CH, f) end
  for t = 1, 7 do
    if #g.tab[t].cards == 0 then Cards.slot(G.t[t][1], G.t[t][2], CW, CH, "K") end
  end
  -- il mazzo vuoto si può rigirare: due frecce a punti
  if #g.stock == 0 and #g.waste > 0 then
    Ui.text("TURN", G.s[1], G.s[2] + CH / 2 - 7, Ui.C.mid, Fonts.tiny, "center", CW)
  end
  if G.side then
    Ui.text(string.format("STOCK %02d", #g.stock), G.s[1] - 10, G.s[2] + CH + 8, Ui.C.mid, Fonts.tiny, "center", CW + 20)
    Ui.text("FOUNDATIONS", G.f[1][1] - 20, G.f[3][2] + CH + 6, Ui.C.mid, Fonts.tiny, "center", 2 * CW + S.FOUND_GAP + 40)
  end
end

local function drawEntry(e, x, y)
  if e.up then Cards.face(e.card, x, y, CW, CH) else Cards.back(x, y, CW, CH) end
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
      -- disegnate alla fine, sopra tutto
    elseif anim and anim.items[e.card] then
      moving[#moving + 1] = e
    elseif e.visible then
      drawEntry(e, e.x, e.y)
    end
  end
  for _, e in ipairs(moving) do
    local b = anim.items[e.card]
    drawEntry(e, b[1] + (e.x - b[1]) * k, b[2] + (e.y - b[2]) * k)
  end
  if press and press.drag then
    local listP = Logic.list(g, press.from)
    local p0 = dragged[listP[press.index]]
    if p0 then
      love.graphics.setColor(0, 0, 0, 0.12)
      local n = #listP - press.index
      love.graphics.rectangle("fill", p0[1] + 6, p0[2] + 8, CW, CH + n * FAN * Z, 5)
    end
    for i = press.index, #listP do
      local p = dragged[listP[i]]
      Cards.face(listP[i], p[1], p[2], CW, CH)
    end
  end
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
    if h.draw then
      brackets(G.s[1], G.s[2], CW, CH, a)
    else
      local x, y, w, hh = stackRect(G, h.from, h.index)
      brackets(x, y, w, hh, a)
      local tx, ty, tw, th = targetRect(G, h.to)
      love.graphics.setColor(a)
      love.graphics.setLineWidth(2)
      love.graphics.rectangle("line", tx - 4, ty - 4, tw + 8, th + 8, 7)
      love.graphics.setLineWidth(1)
    end
  end
  if kb and not (press and press.drag) then
    local id = ORDER[cursor.i]
    local list = Logic.list(g, id)
    local index = #list
    if id:sub(1, 1) == "t" then index = math.max(1, #list - cursor.depth + 1) end
    local x, y, w, h = stackRect(G, id, math.max(1, index))
    brackets(x, y, w, h, Ui.C.ink)
  end
  -- Tocco lungo in corso: la carta si riempie piano di arancio
  if press and press.touch and press.up and not press.drag and not press.done and press.t > 0.1 then
    local k = math.min(1, (press.t - 0.1) / (S.LONG_PRESS - 0.1))
    local x, y, w, h = stackRect(G, press.from, press.index)
    love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.35))
    love.graphics.rectangle("fill", x, y + h * (1 - k), w, h * k, 5)
  end
end

local STUCK_W, STUCK_H = 420, 56

-- Il riquadro "NO MORE MOVES" (sul telefono toccarlo = nuova mano)
local function stuckBox(G)
  return G.tx + G.tw / 2 - STUCK_W / 2, G.bottom - 64, STUCK_W, STUCK_H
end

local function drawOverlay(G)
  local cx = G.tx + G.tw / 2
  if stuck and phase == "play" then
    local w = STUCK_W
    local bx, by = stuckBox(G)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.95))
    love.graphics.rectangle("fill", bx, by, w, STUCK_H, 4)
    love.graphics.setColor(Ui.C.line)
    love.graphics.rectangle("line", bx + 0.5, by + 0.5, w - 1, STUCK_H - 1, 4)
    Ui.text("NO MORE MOVES", bx, by + 10, Ui.C.accent, Fonts.small, "center", w)
    Ui.text(mode == "demo" and "NEW DEAL IN A MOMENT"
      or Platform.touch and "UNDO ON TOP  ·  TAP HERE  NEW DEAL"
      or "Z UNDO  ·  ENTER NEW DEAL  ·  ESC MENU",
      bx, by + 34, Ui.C.mid, Fonts.tiny, "center", w)
  end
  if phase == "over" then
    local a = math.min(1, phaseTime / 0.4)
    local w, h = 440, 190
    local y = G.top + (G.bottom - G.top - h) / 2
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.96 * a))
    love.graphics.rectangle("fill", cx - w / 2, y, w, h, 4)
    Dot.drawCentered("CLEAR", cx, y + 18, 6, Ui.alpha(Ui.C.ink, a), Ui.alpha(Ui.C.ghost, a))
    Ui.text(string.format("SCORE %04d  ·  TIME %s  ·  %d MOVES", g.score, Scores.clock(clock), g.moves),
      cx - w / 2, y + 82, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", w)
    Ui.text(string.format("TIME BONUS +%d  ·  DEAL #%d", bonus, g.seed), cx - w / 2, y + 106,
      Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", w)
    if news and #news > 0 then
      Ui.text("NEW " .. table.concat(news, " · "),
        cx - w / 2, y + 128, Ui.alpha(Ui.C.accent, a), Fonts.tiny, "center", w)
    end
    Ui.text(mode == "demo" and "THE COMPUTER WON · NEW DEAL IN A MOMENT"
      or Platform.touch and "TAP  NEW DEAL  ·  BACK  MENU"
      or "ENTER / CLICK  NEW DEAL  ·  ESC  MENU",
      cx - w / 2, y + 156, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", w)
  end
end

function M.draw()
  local chips
  if mode == "demo" then
    chips = { { "DEMO", true }, { "PAUSE", phase == "pause" } }
    if L.TABLE then chips[3] = { "MENU", false } end   -- niente fondo, quindi niente BACK
  else
    chips = { { S.DRAWS[drawIdx].name, true }, { "UNDO", false }, { "HINT", hint ~= nil }, { "PAUSE", phase == "pause" } }
  end
  local status = phase == "over" and "CLEAR"
    or string.format("SCORE %04d · MOVES %03d · %s", g.score, g.moves, Scores.clock(clock))
  Ui.header("SOLITAIRE", chips, status, phase == "play" and started and not stuck)
  Ui.panel()

  local G = geom()
  if phase == "pause" then
    Pause.draw(string.format("SOLITAIRE · DEAL #%d", g.seed))
  else
    drawSlots(G)
    drawCards(G)
    drawHelp(G)
    drawOverlay(G)
  end

  local home = 0
  for f = 1, 4 do home = home + #g.found[f] end
  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "ARROWS", "MOVE" }, { "ENTER", "PICK" }, { "SPACE", "DRAW" }, { "Z", "UNDO" }, { "H", "HINT" } }
  end
  Ui.footer(
    { { (drawN() - 1) / 2, "ink", "DRAW", tostring(drawN()) },
      { #g.stock / 24, "mid", "STOCK", string.format("%02d", #g.stock) },
      { home / 52, "white", "HOME", string.format("%02d", home) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "DRAG", "MOVE" }, { "2-TAP", "AUTO" }, { "HOLD", "HOME" } } or nil)
end

-- =========================================================
-- Tastiera
-- =========================================================
local function cursorIndex()
  local id = ORDER[cursor.i]
  local list = Logic.list(g, id)
  if id:sub(1, 1) == "t" then
    local col = g.tab[tonumber(id:sub(2))]
    cursor.depth = math.max(1, math.min(cursor.depth, #list - col.down))
    return #list - cursor.depth + 1
  end
  return #list
end

local function newDeal()
  abandon()
  Sfx.play("select")
  newGame()
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and phase == "play" then togglePause() return end   -- telefono: "indietro" mette in pausa
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if key == "p" then togglePause() return end
  if phase == "pause" then
    pauseAction(Pause.keypressed(key))
    return
  end
  if phase == "over" then
    if mode ~= "demo" and (key == "return" or key == "kpenter" or key == "space") and phaseTime > S.OVER_TIME then
      newDeal()
    end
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
    cursor.depth = cursor.depth + 1
    cursorIndex()
    Sfx.play("move")
  elseif key == "down" or key == "s" then
    cursor.depth = math.max(1, cursor.depth - 1)
    Sfx.play("move")
  elseif key == "return" or key == "kpenter" then
    if stuck and not sel then newDeal() return end
    local id = ORDER[cursor.i]
    if sel then
      if sel.from == id then sel = nil else tryMove(sel.from, sel.index, id); sel = nil end
    elseif id == "s" then
      doDraw()
    else
      local index = cursorIndex()
      if index > 0 and Logic.movable(g, id, index) then
        sel = { from = id, index = index }
        Sfx.play("s_pick")
      else
        Sfx.play("s_bad")
      end
    end
  elseif key == "space" then
    doDraw()
  elseif key == "f" then
    local index = cursorIndex()
    if sel then sendBest(sel.from, sel.index) else sendBest(ORDER[cursor.i], index) end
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
    if e and e.up then sendBest(e.pile, e.index, true) end
    return
  end
  if button ~= 1 then return end
  if stuck and istouch and inside(x, y, stuckBox(G)) then newDeal() return end
  if inside(x, y, G.s[1], G.s[2], CW, CH) then
    press = { pile = "s", x0 = x, y0 = y, t = 0 }
    return
  end
  local e = cardAt(G, x, y)
  if e and e.pile ~= "s" then
    press = { from = e.pile, index = e.index, card = e.card, x0 = x, y0 = y, ox = x - e.x, oy = y - e.y,
      pickable = Logic.movable(g, e.pile, e.index), t = 0, touch = istouch, up = e.up }
    return
  end
  local pile = pileAt(G, x, y)
  if pile then press = { pile = pile, x0 = x, y0 = y, t = 0 } end
end

return M
