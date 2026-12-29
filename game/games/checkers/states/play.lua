-- =========================================================
-- Stato: PLAY di Checkers
-- Riceve in params:
--   mode    = "cpu"  -> tu sei DARK (in basso, muovi per primo), il computer LIGHT
--             "2p"   -> due giocatori a turno, stessa tastiera/mouse
--             "demo" -> computer contro computer, lento e leggibile
--   level   = indice in S.LEVELS (quanto è bravo il computer)
--   preview = solo per gli screenshot di prova ("play" | "pause" | "gameover")
--
-- Come si muove (pensato anche per il tocco):
--   tocca una tua pedina -> si solleva e compaiono i puntini arancioni
--   tocca un puntino     -> la pedina ci va; nelle prese multiple si
--                           tocca un puntino alla volta, finché si può
--   da tastiera: frecce + Invio fanno lo stesso; Tab passa alla
--   prossima pedina che può muovere, Backspace annulla la scelta.
--
-- Concetti chiave:
--   - le regole (mosse, prese, dama, fine) stanno in logic.lua;
--     qui ci sono input, tempi e disegno
--   - la scacchiera "vera" cambia solo a mossa finita: mentre la
--     pedina salta, si disegna la posizione di prima più l'animazione
--   - il computer pensa dentro una COROUTINE, un pezzo per frame
--     (core/minimax.lua cede il passo): la finestra non si blocca
-- =========================================================

local Registry     = require("games.checkers.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Platform     = require("core.platform")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Pause        = require("core.pause")
local Dot          = require("core.dotfont")
local Arrange      = require("core.arrange")
local Board        = require("core.board")
local BoardView    = require("core.boardview")
local S            = require("games.checkers.settings")
local Logic        = require("games.checkers.logic")
local Pieces       = require("games.checkers.pieces")
local Scores       = require("games.checkers.scores")

local M = {}

-- Questa schermata ha anche il disegno verticale: core/arrange.lua
-- mette la griglia in alto e le due colonne sotto (vedi core/screen.lua)
M.portrait = true

local W, H = L.FIELD_W, L.FIELD_H
local N = S.SIZE
local DARK, LIGHT = Logic.DARK, Logic.LIGHT

-- La scacchiera al centro del display; a sinistra le nere, a destra le bianche
local BOARD_PX = N * S.CELL
local BX = (W - BOARD_PX) / 2
local BY = 16
local VIEW = BoardView.new(N, N, S.CELL, BX, BY)
local BOARD_RECT = { x = BX - 26, y = 0, w = BOARD_PX + 52, h = H }
local SIDE_W = BX - 26

local mode, level
local game                -- lo stato di logic.lua (scacchiera, turno, contatori)
local moves, mustCapture  -- le mosse legali di chi muove adesso
local phase, phaseTime    -- "play" | "pause" | "over"
local result              -- { winner, reason } a partita finita
local selected, partial   -- pedina scelta e salti già fatti (presa multipla)
local cursor              -- casella del cursore (tastiera)
local view                -- animazione della mossa in corso (vedi startView)
local pending             -- la mossa da applicare quando finisce l'animazione
local think, thinkDelay, thought   -- il computer che pensa (coroutine)
local hint                -- lampeggio delle pedine che possono muovere
local crown               -- effetto della nuova dama { i, t }
local darkMoves           -- mosse giocate dalle nere (per la vittoria più veloce)
local isRecord, saving
local lastMouse = { x = -1, y = -1 }

-- ---------------------------------------------------------
-- Chi è chi
-- ---------------------------------------------------------
local function isHuman(side)
  if mode == "2p" then return true end
  if mode == "cpu" then return side == DARK end
  return false
end

local function sideName(side)
  if mode == "2p" then return side == DARK and "P1" or "P2" end
  if mode == "cpu" then return side == DARK and "YOU" or "CPU" end
  return side == DARK and "DARK" or "LIGHT"
end

local function cpuLevel()
  return S.LEVELS[mode == "demo" and S.DEMO_LEVEL or level]
end

local function hopTime() return mode == "demo" and S.DEMO_HOP or S.HOP_TIME end

local function layout() return Arrange.layout(BOARD_RECT, SIDE_W) end

local function mouseToCell(x, y)
  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  return VIEW:cellAt(bx, by)
end

-- ---------------------------------------------------------
-- Le mosse che restano possibili con la pedina scelta e i salti
-- già fatti, e le caselle dove si può andare adesso.
-- ---------------------------------------------------------
local function candidates()
  local out = {}
  if not selected then return out end
  for _, mv in ipairs(moves) do
    if mv.from == selected and #mv.path > #partial then
      local same = true
      for k = 1, #partial do
        if mv.path[k] ~= partial[k] then same = false; break end
      end
      if same then out[#out + 1] = mv end
    end
  end
  return out
end

local function nextSquares()
  local set = {}
  for _, mv in ipairs(candidates()) do set[mv.path[#partial + 1]] = true end
  return set
end

local function canMove(i)
  for _, mv in ipairs(moves) do if mv.from == i then return true end end
  return false
end

-- ---------------------------------------------------------
-- Inizio di un turno: mosse legali, fine partita?, computer?
-- ---------------------------------------------------------
local function finish(winner, reason)
  phase, phaseTime = "over", 0
  result = { winner = winner, reason = reason }
  print(string.format("Checkers finito: %s (%s) dopo %d mezze mosse",
    winner == 0 and "patta" or sideName(winner), reason, game.ply))
  if winner == 0 then
    Sfx.play("c_draw")
  elseif mode == "cpu" and winner ~= DARK then
    Sfx.play("lose")
  else
    Sfx.play("win")
  end
  if mode == "cpu" and saving then
    local outcome = winner == 0 and "draw" or (winner == DARK and "win" or "loss")
    isRecord = Scores.submit(cpuLevel().id, outcome, darkMoves)
  end
end

local function startTurn()
  moves, mustCapture = Logic.moves(game)
  selected, partial = nil, {}
  local winner, reason = Logic.result(game, moves)
  if winner then finish(winner, reason) return end

  if isHuman(game.turn) then
    -- il cursore va su una pedina che può muovere
    if not (cursor and canMove(cursor)) then cursor = moves[1].from end
    if mustCapture then hint = 1.2 end
  else
    -- Il computer comincia a pensare subito, ma muove dopo una pausa
    thinkDelay = mode == "demo" and S.DEMO_DELAY or S.CPU_DELAY
    thought = nil
    local state, lv = game, cpuLevel()
    think = coroutine.create(function()
      return Logic.cpuMove(state, lv, love.math.random, S.YIELD_EVERY)
    end)
  end
end

local function newGame()
  game = Logic.newGame()
  phase, phaseTime, result = "play", 0, nil
  view, pending, think, crown, hint = nil, nil, nil, nil, 0
  darkMoves, isRecord = 0, false
  cursor = nil
  startTurn()
end

-- ---------------------------------------------------------
-- Animazione: la pedina parte da "from" e salta lungo "path".
-- view.board è la scacchiera di PRIMA della mossa; view.shown dice
-- quanti salti sono già finiti, view.t a che punto è quello in corso.
-- Per una persona path cresce a ogni tocco (presa multipla).
-- ---------------------------------------------------------
local function startView(from, path, caps)
  view = { board = game.board, from = from, path = path, caps = caps, shown = 0, t = 0 }
end

local function applyMove(mv)
  local side = game.turn
  if side == DARK then darkMoves = darkMoves + 1 end
  print(string.format("%3d. %s %s", math.floor(game.ply / 2) + 1, side == DARK and "DARK " or "LIGHT", Logic.notation(mv)))
  game = Logic.play(game, mv)
  view, pending = nil, nil
  if game.crowned then
    crown = { i = mv.path[#mv.path], t = 0 }
    Sfx.play("c_king")
  end
  startTurn()
end

-- Una persona sceglie la prossima casella del percorso
local function advance(i)
  partial[#partial + 1] = i
  if not view then
    startView(selected, partial, {})
  end
  local cands = candidates()
  -- le caselle mangiate finora: quelle della mossa che inizia così
  local probe = cands[1]
  if not probe then
    for _, mv in ipairs(moves) do
      if mv.from == selected and #mv.path == #partial then
        local same = true
        for k = 1, #partial do if mv.path[k] ~= partial[k] then same = false end end
        if same then probe = mv end
      end
    end
  end
  view.caps = probe and probe.caps or {}

  -- Finita? (una sola mossa rimasta e il percorso è completo)
  for _, mv in ipairs(moves) do
    if Logic.sameMove(mv, { from = selected, path = partial }) then
      pending = mv
      return
    end
  end
end

-- ---------------------------------------------------------
-- Tocco / Invio su una casella
-- ---------------------------------------------------------
local function touchCell(i)
  if phase ~= "play" or not isHuman(game.turn) or pending then return end
  local v = game.board.cells[i]

  if #partial > 0 then
    -- a metà di una presa multipla si può solo continuare
    if nextSquares()[i] then advance(i) else Sfx.play("c_nope") end
    return
  end

  if v and Logic.side(v) == game.turn then
    if canMove(i) then
      if selected ~= i then Sfx.play("c_pick") end
      selected = i
    else
      selected = nil
      hint = 1.2              -- fa lampeggiare quelle che possono muovere
      Sfx.play("c_nope")
    end
  elseif selected and nextSquares()[i] then
    advance(i)
  elseif selected then
    selected = nil
    Sfx.play("move")
  end
end

-- Annulla la scelta (anche a metà di una presa: la scacchiera
-- vera non è ancora cambiata, basta togliere l'animazione)
local function cancel()
  if pending then return end
  if #partial > 0 or selected then
    selected, partial, view = nil, {}, nil
    Sfx.play("move")
  end
end

-- Tab: la prossima pedina che può muovere
local function nextPiece()
  if #partial > 0 then return end
  local froms = {}
  for _, mv in ipairs(moves) do
    if froms[#froms] ~= mv.from then froms[#froms + 1] = mv.from end
  end
  table.sort(froms)
  local pick = froms[1]
  for _, f in ipairs(froms) do
    if f > (selected or cursor or 0) then pick = f; break end
  end
  selected, cursor = pick, pick
  Sfx.play("c_pick")
end

local function togglePause()
  if phase == "play" then
    phase = "pause"
  elseif phase == "pause" then
    phase = "play"
  else
    return
  end
  if phase == "pause" then Pause.open() end
  Sfx.play("select", phase == "pause" and 0.7 or 1)
end

-- ---------------------------------------------------------
-- Pausa comune (core/pause.lua): RESUME / RESTART / MENU.
-- Si sceglie solo toccando un pulsante: un tocco altrove (per
-- esempio lo swipe dal bordo che fa "indietro") non riprende.
-- RESTART rientra nella partita con le stesse scelte del menu.
-- ---------------------------------------------------------
local function pauseAction(a)
  if a == "resume" then
    togglePause()
  elseif a == "restart" then
    Sfx.play("select")
    StateManager.switch(M, { mode = mode, level = level })
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end


-- =========================================================
-- Solo per gli screenshot: posizioni preparate
-- =========================================================
local function preparePreview(kind)
  saving = false
  love.math.setRandomSeed(11)
  local lv = S.LEVELS[2]
  if kind == "gameover" then
    -- una partita intera: MEDIUM (le nere, "tu") contro EASY
    for _ = 1, 400 do
      local mv = Logic.cpuMove(game, game.turn == DARK and lv or S.LEVELS[1], love.math.random)
      if not mv then break end
      if game.turn == DARK then darkMoves = darkMoves + 1 end
      game = Logic.play(game, mv)
      local w = Logic.result(game)
      if w then break end
    end
    startTurn()
    phaseTime = 5
    return
  end
  -- metà partita: 16 mezze mosse, poi tocca a te con una pedina scelta
  for _ = 1, 16 do
    game = Logic.play(game, Logic.cpuMove(game, lv, love.math.random))
  end
  startTurn()
  selected = moves[#moves].from
  cursor = moves[#moves].path[1]
  if kind == "pause" then phase = "pause" end
end

-- =========================================================
-- Callback dello stato
-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "cpu"
  level = params.level or S.DEFAULT_LEVEL
  saving = true
  print("Entered state: checkers play (" .. mode .. ", " .. S.LEVELS[level].name .. ")")
  lastMouse.x, lastMouse.y = Screen.mouse()
  newGame()
  if params.preview then preparePreview(params.preview) end
end

function M.update(dt)
  if crown then
    crown.t = crown.t + dt
    if crown.t > 0.8 then crown = nil end
  end
  if phase == "pause" then return end
  phaseTime = phaseTime + dt
  hint = math.max(0, (hint or 0) - dt)

  if phase == "over" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame() end
    return
  end

  -- La mossa in corso: un salto alla volta
  if view and view.shown < #view.path then
    view.t = view.t + dt / hopTime()
    if view.t >= 1 then
      view.shown, view.t = view.shown + 1, 0
      local capped = view.caps[view.shown]
      if capped then
        Sfx.play("c_jump", 2 ^ ((view.shown - 1) * 4 / 12))   -- ogni salto una terza più su
      else
        Sfx.play(game.turn == DARK and "c_dropD" or "c_dropL")
      end
    end
    return
  end
  if pending then applyMove(pending) return end
  if phase ~= "play" then return end

  -- Turno del computer: pensa a fette, poi muove
  if not isHuman(game.turn) then
    thinkDelay = thinkDelay - dt
    if think and coroutine.status(think) ~= "dead" then
      local ok, mv = coroutine.resume(think)
      if not ok then error(mv) end
      if coroutine.status(think) == "dead" then thought = mv end
    end
    if thought and thinkDelay <= 0 then
      local mv = thought
      think, thought = nil, nil
      startView(mv.from, mv.path, mv.caps)
      pending = mv
    end
    return
  end

  -- Turno di una persona: il mouse che si muove sposta il cursore
  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local i = mouseToCell(mx, my)
    if i then cursor = i end
  end
end

-- =========================================================
-- Disegno
-- =========================================================

local function smooth(k) return k * k * (3 - 2 * k) end

-- Dove sta (e quanto è alta) la pedina che si muove adesso
local function movingPiece()
  local at = view.shown == 0 and view.from or view.path[view.shown]
  local x, y = VIEW:center(at)
  if view.shown >= #view.path then return x, y, 0 end
  local tx, ty = VIEW:center(view.path[view.shown + 1])
  local e = smooth(view.t)
  local jump = view.caps[view.shown + 1] ~= nil
  local arc = math.sin(e * math.pi) * (jump and S.CELL * 0.45 or S.CELL * 0.15)
  return x + (tx - x) * e, y + (ty - y) * e - arc, math.sin(e * math.pi)
end

local function drawBoard()
  VIEW:drawSquares(true, function(i) return Board.isDark(game.board, i) end)
  VIEW:drawLabels()

  -- L'ultima mossa: caselle in arancio chiaro, e una crocetta dove c'erano
  -- le pedine mangiate
  local last = game.last
  if last and not view then
    VIEW:fill(last.from, BoardView.TRAIL, 0.7)
    for _, p in ipairs(last.path) do VIEW:fill(p, BoardView.TRAIL, 0.7) end
    love.graphics.setColor(Ui.C.mid)
    love.graphics.setLineWidth(1.5)
    for _, c in ipairs(last.caps) do
      local cx, cy = VIEW:center(c)
      love.graphics.line(cx - 5, cy - 5, cx + 5, cy + 5)
      love.graphics.line(cx - 5, cy + 5, cx + 5, cy - 5)
    end
    love.graphics.setLineWidth(1)
  end
end

local function drawPieces()
  local cells = (view and view.board or game.board).cells
  local human = phase == "play" and isHuman(game.turn) and not view
  local pulse = 0.5 + 0.5 * math.sin(Ui.time * 8)

  for i = 1, N * N do
    local v = cells[i]
    if v then
      local cx, cy = VIEW:center(i)
      local alpha = 1
      local skip = view and i == view.from
      if view then
        for k, c in ipairs(view.caps) do
          if c == i then
            if k <= view.shown then skip = true
            elseif k == view.shown + 1 then alpha = 1 - smooth(view.t) end
          end
        end
      end
      if not skip then
        if phase == "over" and result.winner ~= 0 and Logic.side(v) ~= result.winner then
          alpha = alpha * 0.35          -- a fine partita chi perde si spegne
        end
        local lift = (i == selected and #partial == 0) and 1 or 0
        Pieces.draw(v, cx, cy, S.PIECE_R, alpha, lift)

        -- Le pedine che possono muovere: un anello arancione sottile
        -- (lampeggia se c'è una presa obbligatoria o dopo un tocco sbagliato)
        if human and not selected and Logic.side(v) == game.turn and canMove(i) then
          local a = (hint > 0 or mustCapture) and (0.35 + 0.65 * pulse) or 0.45
          love.graphics.setColor(Ui.alpha(Ui.C.mark, a))
          love.graphics.setLineWidth(2)
          love.graphics.circle("line", cx, cy, S.PIECE_R + 3.5, 40)
          love.graphics.setLineWidth(1)
        end
        if i == selected and #partial == 0 then
          love.graphics.setColor(Ui.C.mark)
          love.graphics.setLineWidth(2.5)
          love.graphics.circle("line", cx, cy - S.PIECE_R * 0.25, S.PIECE_R + 4, 40)
          love.graphics.setLineWidth(1)
        end
      end
    end
  end

  -- La pedina in movimento, sopra tutte le altre
  if view then
    local v = view.board.cells[view.from]
    local x, y, lift = movingPiece()
    -- il percorso già fatto, come una linea sottile
    love.graphics.setColor(Ui.alpha(Ui.C.mark, 0.6))
    love.graphics.setLineWidth(2)
    local px, py = VIEW:center(view.from)
    for k = 1, view.shown do
      local qx, qy = VIEW:center(view.path[k])
      love.graphics.line(px, py, qx, qy)
      px, py = qx, qy
    end
    love.graphics.setLineWidth(1)
    Pieces.draw(v, x, y, S.PIECE_R, 1, math.max(lift, (#partial > 0 and not pending) and 1 or 0))
    if #partial > 0 and not pending and view.shown >= #view.path then
      love.graphics.setColor(Ui.C.mark)
      love.graphics.setLineWidth(2.5)
      love.graphics.circle("line", x, y - S.PIECE_R * 0.25, S.PIECE_R + 4, 40)
      love.graphics.setLineWidth(1)
    end
  end

  -- Nuova dama: un anello arancione che si allarga
  if crown then
    local k = crown.t / 0.8
    local cx, cy = VIEW:center(crown.i)
    love.graphics.setColor(Ui.alpha(Ui.C.mark, 1 - k))
    love.graphics.setLineWidth(3)
    love.graphics.circle("line", cx, cy, S.PIECE_R + 4 + k * 22, 48)
    love.graphics.setLineWidth(1)
  end
end

-- Puntini delle mosse possibili e cursore
local function drawHelp()
  if phase ~= "play" or not isHuman(game.turn) or pending then return end
  if view and view.shown < #view.path then return end
  for i in pairs(nextSquares()) do VIEW:dot(i, Ui.C.mark, 5.5) end
  if cursor then VIEW:cursor(cursor, Ui.C.mark) end
end

local function drawOverlay()
  local cx = BX + BOARD_PX / 2
  if phase == "over" then
    local a = math.min(1, phaseTime / 0.4)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.94 * a))
    love.graphics.rectangle("fill", BX, BY + 92, BOARD_PX, 140)
    local title
    if result.winner == 0 then
      title = "DRAW"
    elseif mode == "cpu" then
      title = result.winner == DARK and "YOU WIN" or "CPU WINS"
    else
      title = sideName(result.winner) .. " WINS"
    end
    Dot.drawCentered(title, cx, BY + 106, 4, Ui.alpha(Ui.C.ink, a))
    local why = ({
      pieces  = "NO PIECES LEFT",
      blocked = "NO MOVES LEFT",
      quiet   = string.format("%d MOVES WITHOUT A CAPTURE", S.DRAW_PLIES / 2),
    })[result.reason] or ""
    Ui.text(why, BX, BY + 148, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BOARD_PX)
    if mode == "cpu" then
      local st = Scores.stats[cpuLevel().id]
      local line = string.format("VS %s  ·  W %02d  L %02d  D %02d", cpuLevel().name, st.wins, st.losses, st.draws)
      Ui.text(line, BX, BY + 168, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", BOARD_PX)
      if isRecord then
        Ui.text(string.format("FASTEST WIN · %d MOVES", darkMoves), BX, BY + 190,
          Ui.alpha(Ui.C.accent, a), Fonts.tiny, "center", BOARD_PX)
      end
    end
    if mode ~= "demo" then
      Ui.text(Ui.again(), BX, BY + 208, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BOARD_PX)
    end
  end
end

local function chipCentered(text, cx, y, active)
  local w = Fonts.width(Fonts.tiny, text) + 16
  Ui.chip(text, cx - w / 2, y, active)
end

-- La colonna di un giocatore: pedina, nome, pezzi rimasti, stato
local function drawSide(side)
  -- (la colonna destra di core/arrange.lua si disegna a destra della tela 880)
  local cx = side == DARK and SIDE_W / 2 or W - SIDE_W / 2
  local board = (view and view.board or game.board)
  local active = phase == "play" and game.turn == side
  local mine = side > 0 and 1 or -1

  Pieces.draw(mine, cx, 52, 20, active and 1 or 0.45, active and 1 or 0)
  Ui.text(sideName(side), cx - 90, 84, active and Ui.C.ink or Ui.C.mid, Fonts.bold, "center", 180)
  local sub = side == DARK and "DARK · MOVES FIRST" or "LIGHT"
  if mode == "demo" then sub = "CPU · " .. cpuLevel().name end
  Ui.text(sub, cx - 90, 108, Ui.C.mid, Fonts.tiny, "center", 180)

  local left = Logic.count(board, side)
  local kings = Logic.count(board, side, true)
  Dot.drawCentered(string.format("%02d", left), cx, 134, 6, Ui.C.ink, Ui.C.ghost)
  Ui.text(string.format("PIECES  ·  KINGS %02d", kings), cx - 90, 182, Ui.C.mid, Fonts.tiny, "center", 180)

  -- I pezzi mangiati all'avversario: 12 puntini, si accendono
  local taken = 12 - Logic.count(board, -side)
  for k = 1, 12 do
    love.graphics.setColor(k <= taken and Ui.C.accent or Ui.C.line)
    love.graphics.rectangle("fill", cx - 6 * 14 / 2 - 1 + ((k - 1) % 6) * 14, 204 + math.floor((k - 1) / 6) * 12, 8, 8, 2)
  end
  Ui.text("TAKEN", cx - 90, 230, Ui.C.mid, Fonts.tiny, "center", 180)

  if phase == "over" then
    if result.winner == side then chipCentered("WINNER", cx, 258, true) end
    if result.winner == 0 then chipCentered("DRAW", cx, 258, false) end
  elseif active then
    if isHuman(side) then
      chipCentered(mustCapture and "MUST CAPTURE" or (mode == "2p" and "TO PLAY" or "YOUR TURN"), cx, 258, true)
    else
      -- Il computer "pensa": tre puntini che si accendono a turno
      for k = 0, 2 do
        local on = math.floor(Ui.time * 6) % 3 == k
        love.graphics.setColor(on and Ui.C.accent or Ui.C.line)
        love.graphics.rectangle("fill", cx - 14 + k * 12, 264, 6, 6, 1)
      end
      if mustCapture then Ui.text("MUST CAPTURE", cx - 90, 278, Ui.C.mid, Fonts.tiny, "center", 180) end
    end
  end

  -- Aiuto in basso, solo per chi gioca con le mani
  if isHuman(side) and (side == DARK or mode == "2p") then
    local help = side == DARK and (Platform.touch and "TAP A PIECE, THEN A DOT" or "TAP A PIECE, THEN A DOT\nARROWS + ENTER · TAB NEXT")
      or (Platform.touch and "TAP A PIECE, THEN A DOT" or "BACKSPACE UNDO CHOICE\nP PAUSE · ESC MENU")
    Ui.text(help, cx - 110, H - 46, Ui.C.mid, Fonts.tiny, "center", 220)
  end
end

local function pauseChipIndex()
  return mode == "2p" and 2 or 3
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or (mode == "2p" and "2P" or "CPU"), true } }
  if mode ~= "2p" then chips[#chips + 1] = { cpuLevel().name, false } end
  chips[#chips + 1] = { "PAUSE", phase == "pause" }
  local status = phase == "over" and "GAME OVER"
    or string.format("MOVE %02d  ·  %s TO PLAY", math.floor(game.ply / 2) + 1, game.turn == DARK and "DARK" or "LIGHT")
  Ui.header("CHECKERS", chips, status, phase == "play")

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawSide(DARK);  Arrange.pop()
  Arrange.push(lay, "right"); drawSide(LIGHT); Arrange.pop()
  Arrange.push(lay, "board")
  drawBoard()
  if phase ~= "pause" then
    drawPieces()
    drawHelp()
  end
  drawOverlay()
  Arrange.pop()
  love.graphics.pop()
  if phase == "pause" then Pause.draw(string.format("CHECKERS · MOVE %02d", math.floor(game.ply / 2) + 1)) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "ARROWS", "MOVE" }, { "ENTER", "PICK" }, { "TAB", "NEXT" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
  end
  local board = view and view.board or game.board
  local nd, nl = Logic.count(board, DARK), Logic.count(board, LIGHT)
  Ui.footer(
    { { nd / 12, "stoneDark", "DARK", string.format("%02d", nd) },
      { nl / 12, "stoneLight", "LIGHT", string.format("%02d", nl) },
      { mode == "2p" and 0 or (cpuLevel().depth - 1) / (S.LEVELS[#S.LEVELS].depth - 1), "white", "LVL",
        mode == "2p" and "---" or cpuLevel().name:sub(1, 3) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "PIECE" }, { "TAP", "DOT" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera
-- ---------------------------------------------------------
local function moveCursor(dc, dr)
  if not cursor then cursor = moves[1] and moves[1].from or 1 end
  local c, r = (cursor - 1) % N + 1, math.floor((cursor - 1) / N) + 1
  c = (c - 1 + dc) % N + 1
  r = (r - 1 + dr) % N + 1
  cursor = (r - 1) * N + c
  Sfx.play("move")
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end

  if key == "escape" then
    -- Telefono: "indietro" durante la partita prima la mette in pausa,
    -- il secondo "indietro" torna al menu (non si perde la partita per sbaglio)
    if Platform.touch and mode ~= "demo" and phase == "play" then togglePause() return end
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
      Sfx.play("select")
      newGame()
    end
    return
  end
  if mode == "demo" or not isHuman(game.turn) then return end

  if key == "left" or key == "a" then moveCursor(-1, 0)
  elseif key == "right" or key == "d" then moveCursor(1, 0)
  elseif key == "up" or key == "w" then moveCursor(0, -1)
  elseif key == "down" or key == "s" then moveCursor(0, 1)
  elseif key == "return" or key == "kpenter" or key == "space" then
    if cursor then touchCell(cursor) end
  elseif key == "tab" then nextPiece()
  elseif key == "backspace" or key == "delete" then cancel()
  end
end

function M.mousepressed(x, y, button)
  -- pillola MENU (solo in pausa): come il secondo "indietro"
  if button == 1 and Ui.chipTextAt(x, y) == "MENU" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  -- La pillola PAUSE in alto mette e toglie la pausa
  if button == 1 and Ui.chipAt(x, y) == pauseChipIndex() then togglePause() return end
  if phase == "pause" then
    if button == 1 then pauseAction(Pause.mousepressed(x, y)) end
    return
  end
  if phase == "over" then
    if button == 1 and mode ~= "demo" and phaseTime > S.OVER_TIME then
      Sfx.play("select")
      newGame()
    end
    return
  end
  if button == 2 then cancel() return end
  if button ~= 1 then return end
  local i = mouseToCell(x, y)
  if i then
    cursor = i
    touchCell(i)
  end
end

return M
