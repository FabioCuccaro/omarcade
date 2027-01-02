-- =========================================================
-- Stato: PLAY di Chess
-- Riceve in params:
--   mode    = "2p"   -> due giocatori a turno sullo stesso schermo
--             "cpu"  -> contro il computer (level = 1..3, side = "w"|"b":
--                       il colore di chi gioca); pensa con core/chessai.lua
--             "demo" -> una partita celebre (famous.lua), mossa per mossa
--   saved   = la partita da riprendere (Scores.loadRun)
--   preview = solo per gli screenshot (vedi init.lua)
--
-- Come si muove:
--   tocco / clic  il pezzo, poi un puntino; oppure si trascina
--   tastiera      frecce + Invio, Backspace annulla la scelta
-- Un pedone in fondo apre la scelta della promozione (phase "promo").
--
-- La disposizione (geom) si adatta al display, senza Arrange: la
-- scacchiera prende tutta l'altezza che c'è, e sul telefono
-- (M.table) una casella è larga più di 50 unità.
--   orizzontale   giocatori | scacchiera | mosse e pulsanti
--   verticale     giocatore, scacchiera, giocatore, mosse, pulsanti
--
-- La posizione cambia subito, a mossa giocata; l'animazione (anim) è
-- solo disegno, ma finché dura non si tocca nulla. Lo stesso vale per la
-- scacchiera che si gira (spin), nella vista TURN.
-- =========================================================

local Registry     = require("games.chess.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Platform     = require("core.platform")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Pause        = require("core.pause")
local Dot          = require("core.dotfont")
local Text         = require("core.phonemenu").text     -- testo di misura libera
local BoardView    = require("core.boardview")
local Chess        = require("core.chess")
local Pieces       = require("core.chesspieces")
local AI           = require("core.chessai")
local S            = require("games.chess.settings")
local Logic        = require("games.chess.logic")
local Scores       = require("games.chess.scores")
local Famous       = require("games.chess.famous")

local g = love.graphics
local M = {}

M.portrait = true
M.table = true            -- telefono girato: tutto lo schermo alla scacchiera

local mode, game
local phase, phaseTime    -- "play" | "promo" | "pause" | "over"
local resumeTo            -- dove si torna dopo la pausa ("play" o "promo")
local flip                -- true: il Nero è in basso
local spin                -- la scacchiera che si gira { t }, da non-flip a flip
local selected, targets   -- casella del pezzo scelto, e dove può andare
local promo               -- { from, to, pick } la promozione da scegliere
local cursor, kb          -- cursore da tastiera (casella), e se si vede
local press               -- dito o mouse giù { from, x0, y0, drag, again }
local anim                -- il pezzo che scivola { mv, before, t, back }
local confirm             -- { id, t } DRAW o RESIGN in attesa del secondo tocco
local famous, script, demoWait, demoMove    -- demo
local level, me = 2, "w"  -- contro il computer: livello e colore di chi gioca
local think               -- la coroutine che cerca la mossa { co, t }
local saving
local lastMouse = { x = -1, y = -1 }
local buttons = {}        -- i pulsanti dell'ultimo disegno
local tiles = {}          -- le quattro promozioni dell'ultimo disegno

local NAME = { w = "WHITE", b = "BLACK" }
local WHY = {
  mate = "CHECKMATE", resign = "RESIGNED", stalemate = "STALEMATE", material = "TOO FEW PIECES",
  repetition = "SAME POSITION 3 TIMES", fifty = "50 MOVES, NO CAPTURE", agreed = "BY AGREEMENT",
}

local function view() return S.VIEWS[Scores.best.view].id end
local function facing() return mode == "2p" and view() == "facing" end
local function cpuTurn() return mode == "cpu" and not game.result and game.pos.turn ~= me end
local function busy() return anim ~= nil or spin ~= nil end

-- =========================================================
-- Geometria, in coordinate della tela
-- =========================================================
local LABEL = 22          -- posto per i numeri a sinistra
local FOOT = 18           -- e per le lettere sotto

local function geom()
  local fx, fy, fw, fh = Screen.field()
  local G = { tall = Screen.portrait }
  if G.tall then
    local pad, ph = 10, L.PHONE and 62 or 52
    G.btnH = L.PHONE and 62 or 40
    local rest = 2 * ph + G.btnH + FOOT + 62 + 5 * pad
    G.cell = math.floor(math.min((fw - LABEL - 12) / 8, (fh - rest) / 8))
    local size = G.cell * 8
    -- lo spazio che avanza si divide tra i pezzi, così nulla resta appeso
    local gap = pad + math.max(0, math.min(18, (fh - rest - size) / 6))
    G.bx = math.floor(fx + (fw - size + LABEL - 6) / 2)
    G.top = { x = fx + 12, y = fy + gap, w = fw - 24, h = ph }
    G.by = math.floor(G.top.y + ph + gap)
    G.bottom = { x = fx + 12, y = G.by + size + FOOT + gap * 0.6, w = fw - 24, h = ph }
    G.btnY = fy + fh - gap - G.btnH
    local my = G.bottom.y + ph + gap * 0.6
    G.info = { x = fx + 12, y = my, w = fw - 24, h = G.btnY - my - 6 }
    G.btn = { x = fx + 12, y = G.btnY, w = fw - 24, h = G.btnH }
  else
    local pad = L.PHONE and 8 or 12
    G.cell = math.floor(math.min((fh - 2 * pad - FOOT + 4) / 8, (fw - 2 * 200) / 8))
    local size = G.cell * 8
    G.bx = math.floor(fx + (fw - size) / 2)
    G.by = math.floor(fy + (fh - size - FOOT + 4) / 2)
    -- le colonne: non troppo larghe, accanto alla scacchiera
    local sw = math.min(250, G.bx - LABEL - 16 - fx - 12)
    local lx, rx = G.bx - LABEL - 14 - sw, G.bx + size + 18
    local ph = math.min(150, size * 0.36)
    G.top = { x = lx, y = G.by, w = sw, h = ph }
    G.bottom = { x = lx, y = G.by + size - ph, w = sw, h = ph }
    G.btnH = L.PHONE and 58 or 36
    local bh = 2 * G.btnH + 10
    G.btn = { x = rx, y = G.by + size - bh, w = sw, h = bh }
    G.info = { x = rx, y = G.by, w = sw, h = size - bh - 12 }
  end
  G.view = BoardView.new(8, 8, G.cell, G.bx, G.by)
  return G
end

local function toDisp(sq) return flip and 65 - sq or sq end

-- Centro di una casella; mentre la scacchiera si gira, a metà strada
local function smooth(k) k = math.max(0, math.min(1, k)); return k * k * (3 - 2 * k) end

local function center(G, sq)
  local x, y = G.view:center(toDisp(sq))
  if spin then
    local px, py = G.view:center(65 - toDisp(sq))
    local e = smooth(spin.t / S.TURN_TIME)
    return px + (x - px) * e, py + (y - py) * e
  end
  return x, y
end

local function squareAt(G, x, y)
  local d = G.view:cellAt(x, y)
  return d and toDisp(d)
end

local function piece(p, cx, cy, size, alpha, lift)
  if facing() and Chess.color(p) == "b" then
    g.push()
    g.translate(cx, cy)
    g.rotate(math.pi)
    Pieces.draw(p, 0, 0, size, alpha, lift)
    g.pop()
  else
    Pieces.draw(p, cx, cy, size, alpha, lift)
  end
end

-- =========================================================
-- La partita
-- =========================================================
local function deselect() selected, targets, press = nil, {}, nil end

local function select(sq)
  selected, targets = sq, {}
  for _, mv in ipairs(Logic.from(game, sq)) do targets[mv.to] = true end
end

-- Chi deve stare in basso adesso?
local function wantFlip()
  if mode == "cpu" then return me == "b" end
  return mode ~= "demo" and view() == "turn" and game.pos.turn == "b"
end

local function save()
  if saving and mode ~= "demo" then Scores.saveRun(game, mode == "cpu" and level or 0, me) end
end

local function finish()
  phase, phaseTime, confirm, think = "over", 0, nil, nil
  deselect()
  local r = game.result
  print(string.format("Chess finito: %s (%s) dopo %d mezze mosse", r.winner and NAME[r.winner] or "patta", r.reason, #game.list))
  Sfx.play(r.winner and "ch_mate" or "ch_draw")
  if saving and mode ~= "demo" then Scores.count(r, 1, mode == "cpu" and me) end
  save()
end

local function commit(mv, dropped)
  local before = game.pos
  Logic.play(game, mv)
  deselect()
  promo, confirm = nil, nil
  phase = "play"
  -- trascinato: il pezzo è già arrivato, niente scivolata
  anim = { mv = mv, before = before, t = dropped and 1 or 0 }
  cursor = mv.to
  save()
end

-- Il pezzo scelto prova ad andare in "to"
local function try(to, dropped)
  local list = Logic.options(game, selected, to)
  if #list == 0 then return false end
  if #list > 1 then
    promo = { from = selected, to = to, list = list, pick = 1 }
    phase = "promo"
    press = nil
    Sfx.play("ch_pick")
    return true
  end
  commit(list[1], dropped)
  return true
end

local function newGame(saved)
  game = saved or Logic.new()
  phase, phaseTime = "play", 0
  promo, anim, spin, confirm, think = nil, nil, nil, nil, nil
  deselect()
  flip = wantFlip()
  cursor = Chess.index(game.pos.turn == "w" and "e2" or "e7")
  if mode == "demo" then
    famous = (famous or love.math.random(#Famous)) % #Famous + 1
    script = {}
    for san in Famous[famous].moves:gmatch("%S+") do script[#script + 1] = san end
    demoWait, demoMove = S.DEMO_DELAY, nil
  end
end

local function undo()
  if mode == "demo" or busy() then return end
  confirm = nil
  if phase == "promo" then phase, promo = "play", nil; deselect(); Sfx.play("ch_undo") return end
  -- contro il computer si torna a una mossa propria: serve averne fatta una
  if mode == "cpu" and #game.list < (me == "w" and 1 or 2) then
    Sfx.play("ch_nope"); Ui.toast("NO MOVES YET") return
  end
  local was = game.result
  local what, mv = Logic.undo(game)
  if not what then Sfx.play("ch_nope"); Ui.toast("NO MOVES YET") return end
  if was and saving then Scores.count(was, -1, mode == "cpu" and me) end
  think = nil
  -- ...quindi via anche la risposta del computer
  if mode == "cpu" and what == "move" and game.pos.turn ~= me then
    local _, mine = Logic.undo(game)
    mv = mine or mv
  end
  phase, phaseTime = "play", 0
  deselect()
  -- il pezzo scivola all'indietro
  if mv then
    anim = { mv = mv, before = game.pos, t = 0, back = true }
    cursor = mv.from
  end
  Sfx.play("ch_undo")
  save()
end

local function cycleView()
  if mode ~= "2p" or busy() then return end
  Scores.set("view", Scores.best.view % #S.VIEWS + 1)
  Ui.toast(S.VIEWS[Scores.best.view].toast)
  Sfx.play("select")
  if flip ~= wantFlip() then flip = wantFlip(); spin = { t = 0 } end
end

-- DRAW e RESIGN: il primo tocco chiede, il secondo conferma
local function ask(id)
  if phase ~= "play" or mode == "demo" or busy() or cpuTurn() then return end
  if #game.list == 0 then Sfx.play("ch_nope"); Ui.toast("NO MOVES YET") return end
  if not (confirm and confirm.id == id) then
    confirm = { id = id, t = 0 }
    Sfx.play("ch_ask")
    Ui.toast(id == "draw" and "DO BOTH PLAYERS AGREE?"
      or (mode == "cpu" and "GIVE UP THIS GAME?" or NAME[game.pos.turn] .. " GIVES UP?"), S.CONFIRM)
    return
  end
  Ui.toast("", 0)
  if id == "draw" then Logic.agreeDraw(game) else Logic.resign(game) end
  finish()
end

local function toMenu()
  Sfx.play("select", 0.5)
  StateManager.switch(Registry.menu)
end

local function again()
  Sfx.play("select")
  newGame()
end

local function togglePause()
  if phase == "pause" then phase = resumeTo
  elseif phase == "play" or phase == "promo" then
    resumeTo, phase = phase, "pause"
    press, confirm = nil, nil
    Pause.open()
  else return end
  Sfx.play("select", phase == "pause" and 0.7 or 1)
end

local function pauseAction(a)
  if a == "resume" then togglePause()
  elseif a == "restart" then
    if mode == "demo" then famous = famous - 1 end   -- la stessa partita celebre
    again()
    save()
  elseif a == "menu" then toMenu() end
end

local function pressButton(id)
  if id == "undo" then undo()
  elseif id == "view" then cycleView()
  elseif id == "draw" or id == "resign" then ask(id)
  elseif id == "new" then again()
  elseif id == "menu" then toMenu() end
end

local function choosePromo(i)
  Sfx.play("ch_check")
  commit(promo.list[i])
end

local function cancelPromo()
  phase, promo = "play", nil
  deselect()
  Sfx.play("move")
end

-- Tocco / Invio su una casella. Restituisce true se ha preso un pezzo
local function touch(sq)
  confirm = nil
  if selected and targets[sq] then try(sq) return end
  local p = game.pos.board[sq]
  if p and Chess.color(p) == game.pos.turn then
    if #Logic.from(game, sq) == 0 then
      -- nessuna mossa per questo pezzo: spesso perché c'è scacco
      deselect()
      Sfx.play("ch_nope")
      Ui.toast(game.check and "CHECK! SAVE THE KING" or "THIS PIECE CAN'T MOVE")
      return
    end
    Sfx.play("ch_pick")
    select(sq)
    return true
  end
  if selected then Sfx.play("move") end
  deselect()
end

-- =========================================================
-- Solo per gli screenshot: partite preparate
-- =========================================================
local PREVIEW = {
  play     = { "e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d4 exd4 cxd4 Bb4+ Nc3 Nxe4 O-O Bxc3", view = 1, pick = "b2" },
  check    = { "e4 e5 f4 exf4 Bc4 Qh4+", view = 1 },
  promo    = { "e4 d5 exd5 c6 dxc6 Nf6 cxb7 Nbd7", view = 1, pick = "b7", to = "a8" },
  pause    = { "e4 e5 Nf3", view = 1 },
  gameover = { Famous[1].moves, view = 1 },
  draw     = { "e4 e5 Nf3 Nf6 Nxe5 d6 Nf3 Nxe4", view = 1 },
  facing   = { "d4 d5 c4 e6 Nc3 Nf6 Bg5 Be7 e3 O-O Nf3 h6 Bxf6 Bxf6 cxd5 exd5", view = 3, pick = "f1" },
}

local function preparePreview(kind)
  local p = PREVIEW[kind]
  saving = false
  Scores.best.view = p.view
  for san in p[1]:gmatch("%S+") do Logic.play(game, Logic.find(game, san)) end
  flip = wantFlip()
  if p.pick then select(Chess.index(p.pick)) end
  if p.to then try(Chess.index(p.to)) end
  if kind == "draw" then Logic.agreeDraw(game) end
  if kind == "pause" then togglePause() end
  if game.result then finish(); phaseTime = 5 end
end

-- =========================================================
-- Callback dello stato
-- =========================================================
function M.enter(previousState, params)
  mode = params.mode or "2p"
  level, me = params.level or 2, params.side or "w"
  print("Entered state: chess play (" .. mode .. ")")
  saving, kb = true, false
  lastMouse.x, lastMouse.y = Screen.mouse()
  newGame(params.saved)
  if params.preview then preparePreview(params.preview) end
end

-- La mossa è arrivata: suono, fine partita, scacchiera che si gira
local function landed()
  local a = anim
  anim = nil
  if not a.back then
    if game.result then finish() return end
    if game.check then Sfx.play("ch_check")
    elseif a.mv.capture then Sfx.play("ch_take")
    else Sfx.play(Chess.color(a.mv.piece) == "w" and "ch_white" or "ch_black") end
  end
  if flip ~= wantFlip() then
    flip = wantFlip()
    spin = { t = a.back and 0 or -S.TURN_WAIT }
  end
end

local function updatePress(mx, my)
  if Screen.down() then
    if not press.drag and math.abs(mx - press.x0) + math.abs(my - press.y0) > S.DRAG_START then
      press.drag = true
      if not selected then select(press.from) end
    end
    return
  end
  local p = press
  press = nil
  if p.drag then
    local to = squareAt(geom(), mx, my)
    if to and targets[to] then try(to, true)
    else
      if to and to ~= p.from then Sfx.play("ch_nope") end
      deselect()
    end
  elseif p.again then         -- un secondo tocco sullo stesso pezzo lo posa
    deselect()
    Sfx.play("move")
  end
end

-- Il computer cerca la mossa a fette, un po' per ogni frame
local function startThinking()
  local seen = {}
  for _, e in ipairs(game.list) do seen[AI.hash(e.before)] = true end
  local lv, pos = S.LEVELS[level], game.pos
  think = { t = 0, co = coroutine.create(function()
    return AI.best(pos, { depth = lv.depth, time = lv.time, blunder = lv.blunder, noise = lv.noise,
      seen = seen, random = love.math.random })
  end) }
end

local function updateThinking(dt)
  if not think then startThinking() end
  think.t = think.t + dt
  if not think.mv then
    local ok, mv = coroutine.resume(think.co)
    if not ok then error(mv) end
    if coroutine.status(think.co) == "dead" then think.mv = mv end
  end
  if think.mv and think.t >= S.CPU_DELAY then
    local mv = think.mv
    think = nil
    commit(mv)
  end
end

function M.update(dt)
  if phase == "pause" then return end
  phaseTime = phaseTime + dt
  if confirm then
    confirm.t = confirm.t + dt
    if confirm.t > S.CONFIRM then confirm = nil end
  end
  if anim then
    anim.t = anim.t + dt / (mode == "demo" and S.DEMO_SLIDE or S.SLIDE)
    if anim.t >= 1 then landed() end
    return
  end
  if spin then
    spin.t = spin.t + dt
    if spin.t >= S.TURN_TIME then spin = nil end
    return
  end

  if mode == "demo" then
    if phase == "over" then
      if phaseTime > S.DEMO_PAUSE then newGame() end
      return
    end
    demoWait = demoWait - dt
    -- (la mossa si cerca una volta sola: tradurre "Nbd7" costa)
    demoMove = demoMove or Logic.find(game, script[#game.list + 1])
    if demoWait < S.DEMO_DELAY * 0.45 and not selected then select(demoMove.from) end
    if demoWait <= 0 then
      local mv = demoMove
      demoWait, demoMove = S.DEMO_DELAY, nil
      commit(mv)
    end
    return
  end

  if phase == "play" and cpuTurn() then updateThinking(dt) return end

  local mx, my = Screen.mouse()
  if press then updatePress(mx, my) return end
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    kb = false
  end
end

-- =========================================================
-- Disegno: la scacchiera
-- =========================================================
local function drawBoard(G)
  local v = G.view
  v:drawSquares(true, function(d)
    return ((d - 1) % 8 + math.floor((d - 1) / 8)) % 2 == 1
  end)
  v:drawLabels(flip)
  if spin then return end

  local last = game.list[#game.list]
  if last and not anim then
    v:fill(toDisp(last.mv.from), BoardView.TRAIL, 0.75)
    v:fill(toDisp(last.mv.to), BoardView.TRAIL, 0.75)
  end
  -- il re sotto scacco; a matto fatto pulsa
  if game.check and not anim then
    local mate = game.result and game.result.reason == "mate"
    v:fill(toDisp(game.pos.kings[game.pos.turn]), Ui.C.mark, mate and 0.6 + 0.2 * math.sin(Ui.time * 6) or 0.4)
  end
end

-- La torre dell'arrocco: da dove a dove
local function castleRook(mv)
  if mv.flag ~= "castle" then return nil end
  if mv.to > mv.from then return mv.from + 3, mv.from + 1 end
  return mv.from - 4, mv.from - 1
end

-- Il centro di una casella sullo schermo (serve a tests/chessplay)
function M.squareCenter(sq) return center(geom(), sq) end

local function drawPieces(G)
  local size = G.cell
  local a = anim
  local board = a and a.before.board or game.pos.board
  local e = a and smooth(a.t) or 0
  if a and a.back then e = 1 - e end
  local rookFrom, rookTo
  if a then rookFrom, rookTo = castleRook(a.mv) end
  -- la casella del pezzo mangiato (en passant: non è quella d'arrivo)
  local eaten = a and (a.mv.flag == "ep" and a.mv.to + (Chess.color(a.mv.piece) == "w" and 8 or -8) or a.mv.to)
  local hidden = (press and press.drag and press.from) or (promo and promo.from)

  for i = 1, 64 do
    local p = board[i]
    if p and i ~= hidden and not (a and (i == a.mv.from or i == rookFrom)) then
      local cx, cy = center(G, i)
      piece(p, cx, cy, size, i == eaten and 1 - e or 1, i == selected and 1 or 0)
    end
  end

  local function glide(p, from, to, lift)
    local fx, fy = center(G, from)
    local tx, ty = center(G, to)
    piece(p, fx + (tx - fx) * e, fy + (ty - fy) * e, size, 1, lift)
  end
  if a then
    if rookFrom then glide(board[rookFrom], rookFrom, rookTo, 0) end
    glide(a.mv.piece, a.mv.from, a.mv.to, math.sin(e * math.pi))
  end
end

local function drawHelp(G)
  if phase ~= "play" or busy() then return end
  local mx, my = Screen.mouse()
  local over = press and press.drag and squareAt(G, mx, my)
  for sq in pairs(targets) do
    local d = toDisp(sq)
    if over == sq then
      G.view:fill(d, Ui.C.mark, 0.35)
    elseif game.pos.board[sq] then
      -- una presa: un anello attorno al pezzo, non un punto sopra
      local cx, cy = G.view:center(d)
      g.setColor(Ui.C.mark)
      g.setLineWidth(3)
      g.circle("line", cx, cy, G.cell * 0.44, 40)
      g.setLineWidth(1)
    else
      G.view:dot(d, Ui.C.mark, G.cell * 0.14)
    end
  end
  if selected and not over then G.view:outline(toDisp(selected), Ui.C.mark, 2.5, 1.5) end
  if kb and mode ~= "demo" then G.view:cursor(toDisp(cursor), Ui.C.mark) end
  if press and press.drag then
    -- più grande, e col dito un po' sopra: altrimenti il dito lo copre
    local p = game.pos.board[press.from]
    local lift = press.touch and G.cell * 0.55 or 0
    if facing() and game.pos.turn == "b" then lift = -lift end
    piece(p, mx, my - lift, G.cell * (press.touch and 1.35 or 1.1), 1, 1)
  end
end

-- La scelta della promozione: quattro pezzi grandi sulla scacchiera
local function drawPromo(G)
  local size = G.cell * 8
  local side = game.pos.turn
  local pitch = math.max(56, G.cell * 1.45)
  local w, h = pitch * 4 + 50, pitch + 62
  local x, y = G.bx + (size - w) / 2, G.by + (size - h) / 2
  g.setColor(Ui.alpha(Ui.C.panel, 0.55))
  g.rectangle("fill", G.bx, G.by, size, size)
  g.push()
  if facing() and side == "b" then      -- la legge chi sta di fronte
    g.translate(2 * x + w, 2 * y + h)
    g.rotate(math.pi)
  end
  g.setColor(Ui.C.panel)
  g.rectangle("fill", x, y, w, h, 10)
  g.setColor(Ui.C.line)
  g.setLineWidth(2)
  g.rectangle("line", x, y, w, h, 10)
  g.setLineWidth(1)
  Text("PROMOTE TO", x, y + 11, 17, Ui.C.ink, { bold = true, align = "center", w = w })
  tiles = {}
  for i, mv in ipairs(promo.list) do
    local tx, ty = x + 10 + (i - 1) * (pitch + 10), y + 42
    local on = i == promo.pick and not Platform.touch
    g.setColor(Ui.C.square)
    g.rectangle("fill", tx, ty, pitch, pitch, 8)
    if on then
      g.setColor(Ui.C.accent)
      g.setLineWidth(3)
      g.rectangle("line", tx, ty, pitch, pitch, 8)
      g.setLineWidth(1)
    end
    Pieces.draw(side == "w" and mv.promo:upper() or mv.promo, tx + pitch / 2, ty + pitch / 2, pitch * 0.86)
    tiles[i] = { x = tx, y = ty, w = pitch, h = pitch }
    if facing() and side == "b" then
      tiles[i].x, tiles[i].y = 2 * x + w - tx - pitch, 2 * y + h - ty - pitch
    end
  end
  g.pop()
end

-- =========================================================
-- Disegno: i giocatori, le mosse, i pulsanti
-- =========================================================
local function stateOf(side)
  if phase == "over" then
    local r = game.result
    if not r.winner then return "DRAW", false end
    return r.winner == side and "WINNER" or WHY[r.reason], r.winner == side
  end
  if game.pos.turn ~= side or anim then return "WAITING", false end
  if cpuTurn() then return game.check and "CHECK! THINKING" or "THINKING" .. string.rep(".", math.floor(Ui.time * 3) % 4), true end
  return game.check and "CHECK!" or "TO MOVE", true
end

-- I pezzi presi, in fila
local function drawTaken(side, x, y, w, size)
  local list = Logic.taken(game, side)
  -- (tanti pezzi: prima più piccoli, poi anche un po' sovrapposti)
  local small = math.max(size * 0.6, math.min(size, (w - 34) / math.max(1, #list)))
  y, size = y + (size - small) / 2, small
  local step = math.min(size * 1.02, (w - size - 34) / math.max(1, #list - 1))
  for i, p in ipairs(list) do
    Pieces.draw(p, x + size / 2 + (i - 1) * step, y + size / 2, size)
  end
  local lead = Logic.lead(game, side)
  if lead > 0 then
    local lx = #list > 0 and x + size + (#list - 1) * step + 4 or x
    Text("+" .. lead, lx, y + size / 2 - 9, 15, Ui.C.mid, { bold = true })
  end
end

local function drawPlayer(G, r, side)
  local text, hot = stateOf(side)
  local name = mode == "demo" and Famous[famous][side == "w" and "white" or "black"] or NAME[side]
  if mode == "cpu" then name = side == me and "YOU" or "CPU " .. S.LEVELS[level].name end
  g.push()
  if facing() and side == "b" then
    g.translate(2 * r.x + r.w, 2 * r.y + r.h)
    g.rotate(math.pi)
  end
  -- il cartellino: bordo arancione per chi muove (o ha vinto)
  g.setColor(Ui.C.white)
  g.rectangle("fill", r.x, r.y, r.w, r.h, 8)
  g.setColor(hot and Ui.C.accent or Ui.C.line)
  g.setLineWidth(hot and 3 or 1.5)
  g.rectangle("line", r.x, r.y, r.w, r.h, 8)
  g.setLineWidth(1)
  local king = side == "w" and "K" or "k"
  if G.tall then
    local s = r.h - 8
    Pieces.draw(king, r.x + 8 + s / 2, r.y + r.h / 2, s)
    local tx = r.x + s + 20
    Text(name, tx, r.y + r.h / 2 - 22, 18, Ui.C.ink, { bold = true, max = 160 })
    Text(text, tx, r.y + r.h / 2 + 3, 14, hot and Ui.C.accent or Ui.C.mid, { bold = hot, max = 160 })
    local cx = tx + 172
    drawTaken(side, cx, r.y + r.h / 2 - 14, r.x + r.w - 10 - cx, 28)
  else
    local s = math.min(64, r.h * 0.5)
    Pieces.draw(king, r.x + 10 + s / 2, r.y + 8 + s / 2, s)
    local tx = r.x + s + 22
    local max = r.x + r.w - tx - 10
    Text(name, tx, r.y + 6 + s / 2 - 22, 20, Ui.C.ink, { bold = true, max = max })
    Text(text, tx, r.y + 6 + s / 2 + 5, 15, hot and Ui.C.accent or Ui.C.mid, { bold = hot, max = max })
    local size = math.min(34, r.h - s - 22)
    drawTaken(side, r.x + 10, r.y + s + 12 + (r.h - s - 12 - size) / 2 - 2, r.w - 20, size)
  end
  g.pop()
end

-- Le mosse giocate, a coppie, le ultime che ci stanno
local function drawMovesWide(r)
  Text("MOVES", r.x, r.y, 14, Ui.C.mid)
  local row, y = 22, r.y + 24
  local rows = math.floor((r.h - 24) / row)
  local n = math.ceil(#game.list / 2)
  if n == 0 then
    Text("WHITE PLAYS FIRST", r.x, y, 15, Ui.C.mid)
    return
  end
  local colW = math.min(150, (r.w - 34) / 2)
  for k = math.max(1, n - rows + 1), n do
    Text(k .. ".", r.x, y, 15, Ui.C.mid)
    for j = 0, 1 do
      local i = 2 * k - 1 + j
      local e = game.list[i]
      if e then
        Text(e.san, r.x + 34 + j * colW, y, 16, i == #game.list and Ui.C.accent or Ui.C.ink,
          { bold = i == #game.list, max = colW - 6 })
      end
    end
    y = y + row
  end
end

-- In verticale, se lo spazio è poco: una riga sola, le ultime tre coppie
local function drawMovesTall(r)
  local n = math.ceil(#game.list / 2)
  if n == 0 then
    Text("WHITE PLAYS FIRST", r.x, r.y + r.h / 2 - 9, 16, Ui.C.mid, { align = "center", w = r.w })
    return
  end
  local first, w = math.max(1, n - 2), r.w / 3
  for k = first, n do
    local a, b = game.list[2 * k - 1], game.list[2 * k]
    local s = string.format("%d. %s %s", k, a.san, b and b.san or "")
    Text(s, r.x + (k - first) * w, r.y + r.h / 2 - 9, 16, k == n and Ui.C.ink or Ui.C.mid,
      { bold = k == n, align = "center", w = w, max = w - 8 })
  end
end

local function drawResult(r, tall)
  local res = game.result
  local title = res.winner and NAME[res.winner] .. " WINS" or "DRAW"
  if mode == "cpu" and res.winner then title = res.winner == me and "YOU WIN" or "CPU WINS" end
  local cx = r.x + r.w / 2
  local pitch = math.min(tall and 4 or 5, (r.w - 4) / (#title * 6 - 1))
  local h = Dot.height(pitch) + 28
  local y = tall and r.y + (r.h - h) / 2 or r.y + r.h - h - 4
  Dot.drawCentered(title, cx, y, pitch, Ui.C.accent, Ui.C.ghost)
  Text(WHY[res.reason], r.x, y + Dot.height(pitch) + 8, 15, Ui.C.ink, { align = "center", w = r.w, max = r.w })
  return h + 14
end

local function button(id, label, key, x, y, w, h, hot, dim)
  g.setColor(hot and Ui.C.accent or Ui.C.white)
  g.rectangle("fill", x, y, w, h, 8)
  if not hot then
    g.setColor(Ui.C.line)
    g.setLineWidth(1.5)
    g.rectangle("line", x, y, w, h, 8)
    g.setLineWidth(1)
  end
  local ink = hot and Ui.C.white or dim and Ui.C.mid or Ui.C.ink
  local px = L.PHONE and 18 or 15
  if key and not Platform.touch then
    Text(label, x + 12, y + h / 2 - px * 0.62, px, ink, { bold = true, max = w - 34 })
    Text(key, x + w - 19, y + h / 2 - 8, 13, hot and Ui.C.white or Ui.C.mid)
  else
    Text(label, x, y + h / 2 - px * 0.62, px, ink, { bold = true, align = "center", w = w, max = w - 8 })
  end
  buttons[#buttons + 1] = { id = id, x = x, y = y, w = w, h = h }
end

local function drawButtons(G)
  buttons = {}
  local r, gap, h = G.btn, 10, G.btnH
  if mode == "demo" then
    Text(Famous[famous].event, r.x, r.y + r.h / 2 - 18, 15, Ui.C.mid, { align = "center", w = r.w, wrap = true })
    return
  end
  local list
  if phase == "over" then
    list = { { "new", "NEW GAME", nil, true }, { "undo", "UNDO", "Z" }, { "menu", "MENU" } }
  elseif mode == "cpu" then
    local c = confirm and confirm.id
    list = { { "undo", "UNDO", "Z", false, #game.list < (me == "w" and 1 or 2) },
      { "new", "NEW", nil, false }, { "resign", c == "resign" and "SURE?" or "RESIGN", "R", c == "resign" } }
  else
    local c = confirm and confirm.id
    list = { { "undo", "UNDO", "Z", false, #game.list == 0 }, { "view", "VIEW", "V" },
      { "draw", c == "draw" and "AGREE?" or "DRAW", "D", c == "draw" },
      { "resign", c == "resign" and "SURE?" or "RESIGN", "R", c == "resign" } }
  end
  if G.tall then
    local w = (r.w - gap * (#list - 1)) / #list
    for i, b in ipairs(list) do button(b[1], b[2], b[3], r.x + (i - 1) * (w + gap), r.y, w, h, b[4], b[5]) end
    return
  end
  local w = (r.w - gap) / 2
  if #list == 3 then
    button(list[1][1], list[1][2], nil, r.x, r.y, r.w, h, phase == "over", list[1][5])
    button(list[2][1], list[2][2], list[2][3], r.x, r.y + h + gap, w, h)
    button(list[3][1], list[3][2], nil, r.x + w + gap, r.y + h + gap, w, h)
    return
  end
  for i, b in ipairs(list) do
    button(b[1], b[2], b[3], r.x + (i - 1) % 2 * (w + gap), r.y + math.floor((i - 1) / 2) * (h + gap), w, h, b[4], b[5])
  end
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or mode == "cpu" and "CPU" or "2P", true }, { "PAUSE", phase == "pause" } }
  if L.TABLE then chips[#chips + 1] = { "MENU", false } end      -- qui BACK non c'è
  local status
  if phase == "over" then status = game.result.winner and WHY[game.result.reason] or "DRAW"
  else status = string.format("MOVE %02d  ·  %s%s", math.floor(#game.list / 2) + 1, NAME[game.pos.turn],
    game.check and " IN CHECK" or " TO MOVE") end
  Ui.header("CHESS", chips, status, phase == "play")
  Ui.panel()

  if phase == "pause" then
    Pause.draw(string.format("CHESS · MOVE %02d", math.floor(#game.list / 2) + 1))
  else
    local G = geom()
    local below = flip and "b" or "w"
    drawPlayer(G, G.top, Chess.other(below))
    drawPlayer(G, G.bottom, below)
    if phase == "over" and G.tall then drawResult(G.info, true)
    elseif G.tall and G.info.h < 120 then drawMovesTall(G.info)
    else
      local r = { x = G.info.x, y = G.info.y, w = G.info.w, h = G.info.h }
      if phase == "over" then r.h = r.h - drawResult(r, false) end
      drawMovesWide(r)
    end
    drawButtons(G)
    drawBoard(G)
    drawPieces(G)
    drawHelp(G)
    if phase == "promo" then drawPromo(G) end
  end

  local lead = Logic.lead(game, "w")
  Ui.footer(
    { { game.pos.turn == "w" and 1 or 0, "ink", "TURN", game.pos.turn == "w" and "WHT" or "BLK" },
      { math.max(0, math.min(1, 0.5 + lead / 20)), "mid", "LEAD", string.format("%+d", lead) },
      { math.min(1, #game.list / 100), "white", "MOVE", string.format("%02d", math.floor(#game.list / 2) + 1) },
      Ui.volumeKnob() },
    mode == "demo" and { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
      or { { "ARROWS", "MOVE" }, { "ENTER", "PICK" }, { "Z", "UNDO" }, { "P", "PAUSE" }, { "ESC", "MENU" } },
    mode ~= "demo" and { { "TAP", "PIECE" }, { "DRAG", "MOVE" } } or nil)
end

-- =========================================================
-- Tastiera, mouse e dita
-- =========================================================
-- Le frecce seguono lo schermo, non la scacchiera
local function moveCursor(dc, dr)
  kb = true
  local d = toDisp(cursor)
  local c, r = ((d - 1) % 8 + dc) % 8, (math.floor((d - 1) / 8) + dr) % 8
  cursor = toDisp(r * 8 + c + 1)
  Sfx.play("move")
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if phase == "promo" then cancelPromo() return end
    if Platform.touch and mode ~= "demo" and phase == "play" then togglePause() return end
    toMenu()
    return
  end
  if key == "p" then togglePause() return end
  if phase == "pause" then pauseAction(Pause.keypressed(key)) return end
  if mode == "demo" then return end
  local enter = key == "return" or key == "kpenter" or key == "space"

  if phase == "promo" then
    if key == "left" or key == "a" then promo.pick = (promo.pick - 2) % 4 + 1; Sfx.play("move")
    elseif key == "right" or key == "d" then promo.pick = promo.pick % 4 + 1; Sfx.play("move")
    elseif enter then choosePromo(promo.pick)
    elseif key == "backspace" or key == "delete" or key == "z" then cancelPromo()
    else
      -- anche con la lettera del pezzo: Q, R, B, N
      for i, mv in ipairs(promo.list) do if mv.promo == key then choosePromo(i) return end end
    end
    return
  end
  if key == "z" or key == "u" then undo() return end
  if key == "v" then cycleView() return end
  if phase == "over" then
    if enter and phaseTime > S.OVER_TIME then again() end
    return
  end
  if busy() then return end
  if key == "left" then moveCursor(-1, 0)
  elseif key == "right" then moveCursor(1, 0)
  elseif key == "up" then moveCursor(0, -1)
  elseif key == "down" then moveCursor(0, 1)
  elseif enter then
    if cpuTurn() then return end
    kb = true
    if cursor == selected then deselect(); Sfx.play("move") else touch(cursor) end
  elseif key == "backspace" or key == "delete" then
    if selected then deselect(); Sfx.play("move") end
  elseif key == "d" then ask("draw")
  elseif key == "r" then ask("resign")
  end
end

local function inside(r, x, y)
  return x >= r.x - 4 and x <= r.x + r.w + 4 and y >= r.y - 4 and y <= r.y + r.h + 4
end

function M.mousepressed(x, y, button, istouch)
  if button == 1 then
    local chip = Ui.chipTextAt(x, y)
    if chip == "MENU" then toMenu() return end
    if chip == "PAUSE" then togglePause() return end
  end
  if phase == "pause" then
    if button == 1 then pauseAction(Pause.mousepressed(x, y)) end
    return
  end
  if mode == "demo" then return end
  kb = false
  if phase == "promo" then
    if button == 1 then
      for i, t in ipairs(tiles) do if inside(t, x, y) then choosePromo(i) return end end
    end
    cancelPromo()          -- fuori dai quattro pezzi: ci ha ripensato
    return
  end
  if button == 2 then deselect() return end
  if button ~= 1 or (busy() and not cpuTurn()) then return end
  for _, b in ipairs(buttons) do
    if inside(b, x, y) then
      if b.id == "new" and phaseTime < S.OVER_TIME then return end
      pressButton(b.id)
      return
    end
  end
  if phase ~= "play" or busy() or cpuTurn() then return end
  local sq = squareAt(geom(), x, y)
  if not sq then return end
  cursor = sq
  local was = selected == sq
  if touch(sq) then
    press = { from = sq, x0 = x, y0 = y, again = was, touch = istouch }
  end
end

return M
