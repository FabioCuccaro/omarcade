-- =========================================================
-- Stato: PLAY di Reversi
-- Riceve in params:
--   mode    = "cpu"  -> tu sei DARK (muovi per primo), il computer LIGHT
--             "2p"   -> due giocatori a turno, stessa tastiera/mouse
--             "demo" -> computer contro computer, lento e leggibile
--   level   = indice in S.LEVELS (quanto è bravo il computer)
--   preview = solo per gli screenshot di prova ("play" | "pause" | "gameover")
--
-- Come si gioca (pensato anche per il tocco): i puntini grigi sono
-- le caselle dove puoi mettere un disco. Un tocco su un puntino
-- mette il disco; da tastiera frecce + Invio, Tab salta alla
-- prossima mossa legale. Col mouse, passando sopra un puntino si
-- vede in trasparenza il disco e quali dischi girerebbe.
-- Chi non ha mosse PASSA da solo (compare la scritta PASS).
--
-- Concetti chiave:
--   - le regole (mosse, dischi girati, fine) stanno in logic.lua;
--     qui ci sono input, tempi e disegno
--   - la scacchiera "vera" cambia subito; l'animazione disegna i
--     dischi girati con la faccia di prima finché non tocca a loro
--     (un'onda che parte dal disco messo)
--   - il computer pensa dentro una COROUTINE, un pezzo per frame
--     (core/minimax.lua cede il passo): la finestra non si blocca
-- =========================================================

local Registry     = require("games.reversi.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Platform     = require("core.platform")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Theme = require("core.theme")
local Pause        = require("core.pause")
local Dot          = require("core.dotfont")
local Arrange      = require("core.arrange")
local BoardView    = require("core.boardview")
local S            = require("games.reversi.settings")
local Logic        = require("games.reversi.logic")
local Discs        = require("games.reversi.discs")
local Scores       = require("games.reversi.scores")

local M = {}

-- Questa schermata ha anche il disegno verticale: core/arrange.lua
-- mette la scacchiera in alto e le due colonne sotto (vedi core/screen.lua)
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
local moves, legal        -- le mosse di chi muove adesso, e casella -> mossa
local phase, phaseTime    -- "play" | "pause" | "over"
local result              -- { winner, dark, light } a partita finita
local cursor              -- casella del cursore (tastiera e mouse)
local anim                -- i dischi che si girano (vedi applyMove)
local passing             -- { side, t }: chi deve passare, e da quanto
local think, thinkDelay, thought   -- il computer che pensa (coroutine)
local hint                -- lampeggio dei puntini dopo un tocco sbagliato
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

local function flipTime() return mode == "demo" and S.DEMO_FLIP or S.FLIP_TIME end
local function flipStep() return mode == "demo" and S.DEMO_STEP or S.FLIP_STEP end

local function layout() return Arrange.layout(BOARD_RECT, SIDE_W) end

local function mouseToCell(x, y)
  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  return VIEW:cellAt(bx, by)
end

local function isCorner(i)
  for _, c in ipairs(Logic.CORNERS) do if c == i then return true end end
  return false
end

-- Distanza "da re" tra due caselle: l'onda dei dischi girati
local function ring(a, b)
  local ac, ar = (a - 1) % N, math.floor((a - 1) / N)
  local bc, br = (b - 1) % N, math.floor((b - 1) / N)
  return math.max(math.abs(ac - bc), math.abs(ar - br))
end

-- ---------------------------------------------------------
-- Inizio di un turno: mosse legali, fine partita?, pass?, computer?
-- ---------------------------------------------------------
local function finish(winner)
  phase, phaseTime = "over", 0
  local d, l = Logic.count(game.board, DARK), Logic.count(game.board, LIGHT)
  result = { winner = winner, dark = d, light = l }
  print(string.format("Reversi finito: %s, %d-%d dopo %d mezze mosse",
    winner == 0 and "patta" or sideName(winner), d, l, game.ply))
  if winner == 0 then
    Sfx.play("r_draw")
  elseif mode == "cpu" and winner ~= DARK then
    Sfx.play("lose")
  else
    Sfx.play("win")
  end
  if mode == "cpu" and saving then
    local outcome = winner == 0 and "draw" or (winner == DARK and "win" or "loss")
    isRecord = Scores.submit(cpuLevel().id, outcome, d - l)
  end
end

local function startTurn()
  moves = Logic.moves(game)
  legal = {}
  for _, mv in ipairs(moves) do if mv.i then legal[mv.i] = mv end end
  passing, think, thought = nil, nil, nil
  local winner = Logic.result(game, moves)
  if winner then finish(winner) return end

  if moves[1].pass then
    passing = { side = game.turn, t = 0 }
    Sfx.play("r_pass")
    print(string.format("%3d. %s pass", math.floor(game.ply / 2) + 1, game.turn == DARK and "DARK " or "LIGHT"))
    return
  end

  if isHuman(game.turn) then
    if not (cursor and legal[cursor]) then cursor = moves[1].i end
  else
    -- Il computer comincia a pensare subito, ma muove dopo una pausa
    thinkDelay = mode == "demo" and S.DEMO_DELAY or S.CPU_DELAY
    local state, lv = game, cpuLevel()
    think = coroutine.create(function()
      return Logic.cpuMove(state, lv, love.math.random, S.YIELD_EVERY)
    end)
  end
end

local function newGame()
  game = Logic.newGame()
  phase, phaseTime, result = "play", 0, nil
  anim, passing, think, hint = nil, nil, nil, 0
  isRecord = false
  cursor = nil
  startTurn()
end

-- ---------------------------------------------------------
-- Una mossa: la scacchiera cambia subito, l'animazione parte.
-- anim.delay[j] = quando comincia a girarsi il disco j (secondi)
-- ---------------------------------------------------------
local function applyMove(mv)
  local side = game.turn
  print(string.format("%3d. %s %s (+%d)", math.floor(game.ply / 2) + 1, side == DARK and "DARK " or "LIGHT",
    Logic.notation(mv), mv.flips and #mv.flips or 0))
  game = Logic.play(game, mv)
  if mv.pass then startTurn() return end

  local delay, last = {}, 0
  for _, j in ipairs(mv.flips) do
    delay[j] = 0.08 + (ring(mv.i, j) - 1) * flipStep()
    last = math.max(last, delay[j])
  end
  anim = { mv = mv, side = side, t = 0, delay = delay, done = {}, total = last + flipTime(), ticks = 0 }
  Sfx.play(side == DARK and "r_placeD" or "r_placeL")
  if isCorner(mv.i) then Sfx.play("r_corner") end
end

-- Tocco / Invio su una casella
local function touchCell(i)
  if phase ~= "play" or not isHuman(game.turn) or anim or passing then return end
  local mv = legal[i]
  if mv then
    applyMove(mv)
  else
    hint = 1.0                -- fa lampeggiare i puntini delle mosse buone
    Sfx.play("r_nope")
  end
end

-- Tab: la prossima mossa legale (in ordine di casella)
local function nextMove(dir)
  local list = {}
  for i in pairs(legal) do list[#list + 1] = i end
  if #list == 0 then return end
  table.sort(list)
  local pick = dir > 0 and list[1] or list[#list]
  for k = 1, #list do
    local i = dir > 0 and list[k] or list[#list - k + 1]
    if (dir > 0 and i > (cursor or 0)) or (dir < 0 and i < (cursor or 0)) then pick = i; break end
  end
  cursor = pick
  Sfx.play("move")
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
    while true do
      local mv = Logic.cpuMove(game, game.turn == DARK and lv or S.LEVELS[1], love.math.random)
      if not mv then break end
      game = Logic.play(game, mv)
    end
    startTurn()
    phaseTime = 5
    return
  end
  -- metà partita: 20 mezze mosse, poi tocca a te
  for _ = 1, 20 do
    game = Logic.play(game, Logic.cpuMove(game, game.turn == DARK and lv or S.LEVELS[1], love.math.random))
  end
  startTurn()
  local most = moves[1]
  for _, mv in ipairs(moves) do if mv.i and #mv.flips > #most.flips then most = mv end end
  cursor = most.i
  if kind == "pause" then phase = "pause" end
end

-- =========================================================
-- Callback dello stato
-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "cpu"
  level = params.level or S.DEFAULT_LEVEL
  saving = true
  print("Entered state: reversi play (" .. mode .. ", " .. S.LEVELS[level].name .. ")")
  lastMouse.x, lastMouse.y = Screen.mouse()
  newGame()
  if params.preview then preparePreview(params.preview) end
end

function M.update(dt)
  if phase == "pause" then return end
  phaseTime = phaseTime + dt
  hint = math.max(0, (hint or 0) - dt)

  if phase == "over" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame() end
    return
  end

  -- I dischi che si girano: un tic per disco, sempre più acuto
  if anim then
    anim.t = anim.t + dt
    for j, d in pairs(anim.delay) do
      if not anim.done[j] and anim.t >= d + flipTime() / 2 then
        anim.done[j] = true
        anim.ticks = anim.ticks + 1
        Sfx.play("r_flip", 2 ^ (math.min(anim.ticks - 1, 12) * 2 / 12))
      end
    end
    if anim.t >= anim.total then
      anim = nil
      startTurn()
    end
    return
  end

  -- Chi non ha mosse: la scritta PASS resta un attimo, poi tocca all'altro
  if passing then
    passing.t = passing.t + dt
    if passing.t >= S.PASS_TIME then applyMove(Logic.PASS) end
    return
  end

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
      applyMove(mv)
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

local function drawBoard()
  VIEW:drawSquares(false)
  VIEW:drawLabels()
  -- L'ultima mossa: la casella in arancio chiaro
  local last = game.last
  if last and last.i then VIEW:fill(last.i, BoardView.TRAIL, 0.7) end
  -- I quattro punti "di riferimento" della scacchiera, come sul tavolo vero
  love.graphics.setColor(Ui.C.mid)
  for _, p in ipairs({ { 2, 2 }, { 6, 2 }, { 2, 6 }, { 6, 6 } }) do
    love.graphics.circle("fill", BX + p[1] * S.CELL, BY + p[2] * S.CELL, 2.5, 12)
  end
end

local function drawDiscs()
  local cells = game.board.cells
  local loser = phase == "over" and result.winner ~= 0 and -result.winner
  for i = 1, N * N do
    local v = cells[i]
    if v then
      local cx, cy = VIEW:center(i)
      local alpha = (loser and v == loser) and 0.35 or 1   -- a fine partita chi perde si spegne
      if anim and anim.delay[i] then
        local p = math.max(0, math.min(1, (anim.t - anim.delay[i]) / flipTime()))
        local e = smooth(p)
        Discs.draw(e < 0.5 and -anim.side or anim.side, cx, cy, S.DISC_R, alpha,
          math.abs(math.cos(e * math.pi)), math.sin(e * math.pi))
      elseif anim and i == anim.mv.i then
        -- il disco nuovo "scende" sulla casella
        local k = smooth(math.min(1, anim.t / 0.12))
        Discs.draw(v, cx, cy, S.DISC_R * (1.15 - 0.15 * k), alpha * (0.4 + 0.6 * k), 1, 1 - k)
      else
        Discs.draw(v, cx, cy, S.DISC_R, alpha)
      end
    end
  end
end

-- Puntini delle mosse legali, anteprima sotto il cursore, cursore
local function drawHelp()
  if phase ~= "play" or not isHuman(game.turn) or anim or passing then return end
  local pulse = 0.5 + 0.5 * math.sin(Ui.time * 10)
  for i in pairs(legal) do
    if i ~= cursor then
      local c = hint > 0 and Ui.alpha(Ui.C.mark, 0.4 + 0.6 * pulse)
        or (Theme.classic and Ui.C.stoneRing or Ui.C.mid)
      VIEW:dot(i, c, 3.5)
    end
  end
  if cursor then
    local mv = legal[cursor]
    if mv then
      -- in trasparenza il disco, e un puntino arancione su quelli che girerebbe
      local cx, cy = VIEW:center(cursor)
      Discs.draw(game.turn, cx, cy, S.DISC_R, 0.35)
      for _, j in ipairs(mv.flips) do VIEW:dot(j, Ui.C.mark, 3.5) end
    end
    VIEW:cursor(cursor, mv and Ui.C.mark or Ui.C.mid)
  end
end

local function drawOverlay()
  local cx = BX + BOARD_PX / 2
  if passing then
    local a = math.min(1, passing.t / 0.2) * math.min(1, (S.PASS_TIME - passing.t) / 0.25)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.94 * a))
    love.graphics.rectangle("fill", BX, BY + 120, BOARD_PX, 80)
    Dot.drawCentered("PASS", cx, BY + 132, 4, Ui.alpha(Ui.C.ink, a))
    Ui.text(sideName(passing.side) .. " HAS NO MOVES", BX, BY + 174, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BOARD_PX)
  end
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
    Ui.text(string.format("DARK %02d  ·  LIGHT %02d", result.dark, result.light),
      BX, BY + 146, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BOARD_PX)
    if mode == "cpu" then
      local st = Scores.stats[cpuLevel().id]
      local line = string.format("VS %s  ·  W %02d  L %02d  D %02d", cpuLevel().name, st.wins, st.losses, st.draws)
      Ui.text(line, BX, BY + 166, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", BOARD_PX)
      if isRecord then
        Ui.text(string.format("BEST WIN · +%d DISCS", result.dark - result.light), BX, BY + 188,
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

-- La colonna di un giocatore: disco, nome, dischi, mosse possibili, stato
local function drawSide(side)
  -- (la colonna destra di core/arrange.lua si disegna a destra della tela 880)
  local cx = side == DARK and SIDE_W / 2 or W - SIDE_W / 2
  local active = phase == "play" and game.turn == side
  local busy = anim ~= nil or passing ~= nil

  local lit = active or (phase == "over" and result.winner == side)
  Discs.draw(side, cx, 52, 20, lit and 1 or 0.45)
  if active and not busy then
    love.graphics.setColor(Ui.C.accent)
    love.graphics.setLineWidth(2)
    love.graphics.circle("line", cx, 52, 25, 40)
    love.graphics.setLineWidth(1)
  end
  Ui.text(sideName(side), cx - 90, 84, active and Ui.C.ink or Ui.C.mid, Fonts.bold, "center", 180)
  local sub = side == DARK and "DARK · MOVES FIRST" or "LIGHT"
  if mode == "demo" then sub = "CPU · " .. cpuLevel().name end
  Ui.text(sub, cx - 90, 108, Ui.C.mid, Fonts.tiny, "center", 180)

  local n = Logic.count(game.board, side)
  Dot.drawCentered(string.format("%02d", n), cx, 134, 6, Ui.C.ink, Ui.C.ghost)
  Ui.text("DISCS", cx - 90, 182, Ui.C.mid, Fonts.tiny, "center", 180)

  -- La barra della scacchiera: 64 caselle, quante sono di chi
  local bw = 140
  local share = n / 64
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("fill", cx - bw / 2, 204, bw, 6, 2)
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", cx - bw / 2, 204, bw * share, 6, 2)
  local mob = Logic.mobility(game.board.cells, side)
  Ui.text(string.format("%02d MOVES", mob), cx - 90, 218, Ui.C.mid, Fonts.tiny, "center", 180)

  if phase == "over" then
    if result.winner == side then chipCentered("WINNER", cx, 258, true) end
    if result.winner == 0 then chipCentered("DRAW", cx, 258, false) end
  elseif passing and passing.side == side then
    chipCentered("PASS", cx, 258, false)
  elseif active and not busy then
    if isHuman(side) then
      chipCentered(mode == "2p" and "TO PLAY" or "YOUR TURN", cx, 258, true)
    else
      -- Il computer "pensa": tre puntini che si accendono a turno
      for k = 0, 2 do
        local on = math.floor(Ui.time * 6) % 3 == k
        love.graphics.setColor(on and Ui.C.accent or Ui.C.line)
        love.graphics.rectangle("fill", cx - 14 + k * 12, 264, 6, 6, 1)
      end
    end
  end

  -- Aiuto in basso, solo per chi gioca con le mani
  if isHuman(side) and (side == DARK or mode == "2p") then
    local help = side == DARK and (Platform.touch and "TAP A DOT TO PREVIEW\nTAP AGAIN TO PLACE"
      or "CLICK A DOT TO PLACE A DISC\nARROWS + ENTER · TAB NEXT")
      or (Platform.touch and "NO MOVES? YOU PASS" or "NO MOVES? YOU PASS\nP PAUSE · ESC MENU")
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
  Ui.header("REVERSI", chips, status, phase == "play")

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawSide(DARK);  Arrange.pop()
  Arrange.push(lay, "right"); drawSide(LIGHT); Arrange.pop()
  Arrange.push(lay, "board")
  drawBoard()
  if phase ~= "pause" then
    drawDiscs()
    drawHelp()
  end
  drawOverlay()
  Arrange.pop()
  love.graphics.pop()
  if phase == "pause" then Pause.draw(string.format("REVERSI · MOVE %02d", math.floor(game.ply / 2) + 1)) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "ARROWS", "MOVE" }, { "ENTER", "PLACE" }, { "TAB", "NEXT" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
  end
  local nd, nl = Logic.count(game.board, DARK), Logic.count(game.board, LIGHT)
  Ui.footer(
    { { nd / 64, "stoneDark", "DARK", string.format("%02d", nd) },
      { nl / 64, "stoneLight", "LIGHT", string.format("%02d", nl) },
      { mode == "2p" and 0 or (level and (cpuLevel().depth - 1) / (S.LEVELS[#S.LEVELS].depth - 1) or 0), "white", "LVL",
        mode == "2p" and "---" or cpuLevel().name:sub(1, 3) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "PREVIEW" }, { "TAP AGAIN", "PLACE" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera
-- ---------------------------------------------------------
local function moveCursor(dc, dr)
  if not cursor then cursor = moves[1] and moves[1].i or 1 end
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
  elseif key == "tab" then nextMove(love.keyboard.isDown("lshift", "rshift") and -1 or 1)
  end
end

function M.mousepressed(x, y, button, istouch)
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
  if button ~= 1 then return end
  local i = mouseToCell(x, y)
  if i then
    -- col dito: il primo tocco su un puntino mostra l'anteprima (il
    -- disco in trasparenza e quelli che girerebbe), il secondo lo mette
    if legal[i] and isHuman(game.turn) and not anim and not passing
      and Ui.firstTap(istouch, i, cursor) then cursor = i return end
    cursor = i
    touchCell(i)
  end
end

return M
