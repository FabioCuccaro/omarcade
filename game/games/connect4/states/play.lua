-- =========================================================
-- Stato: PLAY di Connect 4
-- Riceve in params:
--   mode    = "cpu"  -> tu sei DARK (muovi per primo), il computer LIGHT
--             "2p"   -> due giocatori a turno, stessa tastiera/mouse
--             "demo" -> computer contro computer, lento e leggibile
--   level   = indice in S.LEVELS (quanto è bravo il computer)
--   preview = solo per gli screenshot di prova ("play" | "pause" | "gameover")
--
-- Come si gioca (pensato anche per il tocco):
--   il disco "aspetta" sopra la griglia, nella colonna scelta:
--   mouse/dito sopra una colonna la sceglie, clic/tocco lo fa cadere;
--   da tastiera ←/→ sceglie, Invio/↓/Spazio fa cadere, 1-7 subito.
--
-- Concetti chiave:
--   - le regole (gravità, 4 in fila, patta) stanno in logic.lua;
--     qui ci sono input, tempi e disegno
--   - la griglia "vera" cambia solo quando il disco ha finito di
--     cadere: intanto si disegna la griglia di prima più il disco
--     che scende (velocità che cresce con la gravità, un rimbalzo)
--   - il computer pensa dentro una COROUTINE, un pezzo per frame
--     (core/minimax.lua cede il passo): la finestra non si blocca;
--     poi il suo disco scivola sulla colonna scelta e cade
-- =========================================================

local Registry     = require("games.connect4.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Platform     = require("core.platform")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Theme = require("core.theme")
local Pause        = require("core.pause")
local Dot          = require("core.dotfont")
local Arrange      = require("core.arrange")
local BoardView    = require("core.boardview")
local S            = require("games.connect4.settings")
local Logic        = require("games.connect4.logic")
local Discs        = require("games.connect4.discs")
local Scores       = require("games.connect4.scores")

local M = {}

-- Questa schermata ha anche il disegno verticale: core/arrange.lua
-- mette la griglia in alto e le due colonne sotto (vedi core/screen.lua)
M.portrait = true

local W, H = L.FIELD_W, L.FIELD_H
local COLS, ROWS = S.COLS, S.ROWS
local DARK, LIGHT = Logic.DARK, Logic.LIGHT
local PER_SIDE = COLS * ROWS / 2          -- 21 dischi a testa

-- La griglia al centro del display, con lo spazio per il disco che
-- aspetta sopra; a sinistra DARK, a destra LIGHT
local BOARD_W = COLS * S.CELL
local BOARD_H = ROWS * S.CELL
local BX = (W - BOARD_W) / 2
local BY = S.GRID_Y
local VIEW = BoardView.new(COLS, ROWS, S.CELL, BX, BY)
local BOARD_RECT = { x = BX - 14, y = 0, w = BOARD_W + 28, h = H }
local SIDE_W = BX - 26

local mode, level
local game                -- lo stato di logic.lua (griglia, turno, ultima mossa)
local phase, phaseTime    -- "play" | "pause" | "over"
local result              -- { winner } a partita finita (0 = patta)
local col                 -- la colonna scelta (1..7)
local hoverX              -- dove sta, in orizzontale, il disco che aspetta
local fall                -- il disco che cade (vedi dropIn)
local think, thinkDelay, thought   -- il computer che pensa (coroutine)
local aim                 -- la colonna dove il computer sta portando il disco
local nope                -- colonna piena toccata: { c, t } per un lampo
local winT                -- secondi dalla fila vincente (per l'animazione)
local darkMoves           -- dischi giocati da DARK (per la vittoria più veloce)
local tally               -- vittorie in questa sessione { [DARK], [LIGHT] }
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

local function layout() return Arrange.layout(BOARD_RECT, SIDE_W) end

local function colX(c) return BX + (c - 0.5) * S.CELL end

-- La colonna sotto il mouse (nil se fuori dalla griglia, in orizzontale)
local function mouseToCol(x, y)
  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  if bx < BX or bx >= BX + BOARD_W or by < 0 or by > BY + BOARD_H + 16 then return nil end
  return math.floor((bx - BX) / S.CELL) + 1
end

-- ---------------------------------------------------------
-- Fine partita e inizio di un turno
-- ---------------------------------------------------------
local function finish(winner)
  phase, phaseTime = "over", 0
  result = { winner = winner }
  print(string.format("Connect 4 finito: %s dopo %d dischi",
    winner == 0 and "patta" or sideName(winner), game.ply))
  if winner == 0 then
    Sfx.play("c4_draw")
  else
    tally[winner] = tally[winner] + 1
    if mode == "cpu" and winner ~= DARK then Sfx.play("lose") else Sfx.play("win") end
  end
  if mode == "cpu" and saving then
    local outcome = winner == 0 and "draw" or (winner == DARK and "win" or "loss")
    isRecord = Scores.submit(cpuLevel().id, outcome, darkMoves)
  end
end

local function startTurn()
  local winner = Logic.result(game)
  if winner then finish(winner) return end
  aim, thought = nil, nil
  if not isHuman(game.turn) then
    -- Il computer comincia a pensare subito, ma muove dopo una pausa
    thinkDelay = mode == "demo" and S.DEMO_DELAY or S.CPU_DELAY
    local state, lv = game, cpuLevel()
    think = coroutine.create(function()
      return Logic.cpuMove(state, lv, love.math.random, S.YIELD_EVERY)
    end)
  else
    think = nil
    if not Logic.canDrop(game, col) then
      -- la colonna scelta è piena: si sposta sulla libera più vicina
      for d = 1, COLS do
        if Logic.canDrop(game, col - d) then col = col - d; break end
        if Logic.canDrop(game, col + d) then col = col + d; break end
      end
    end
  end
end

local function newGame()
  game = Logic.newGame()
  phase, phaseTime, result = "play", 0, nil
  fall, think, thought, aim, nope, winT = nil, nil, nil, nil, nil, nil
  darkMoves, isRecord = 0, false
  col = col or 4
  hoverX = hoverX or colX(col)
  startTurn()
end

-- ---------------------------------------------------------
-- La caduta: il disco parte da sopra la griglia e accelera
-- (gravità); quando tocca suona la nota della sua riga, rimbalza
-- un poco e si ferma. Solo allora la mossa entra nella griglia.
-- ---------------------------------------------------------
local function dropIn(c)
  if not Logic.canDrop(game, c) then
    nope = { c = c, t = 0 }
    Sfx.play("c4_full")
    return false
  end
  local row = Logic.dropRow(game, c)
  local _, ty = VIEW:center((row - 1) * COLS + c)
  fall = { c = c, row = row, side = game.turn, y = S.DROP_Y, vy = 0, ty = ty, hits = 0 }
  hoverX = colX(c)
  return true
end

local function applyMove()
  local c = fall.c
  if game.turn == DARK then darkMoves = darkMoves + 1 end
  print(string.format("%2d. %s colonna %d", game.ply + 1, game.turn == DARK and "DARK " or "LIGHT", c))
  game = Logic.play(game, c)
  fall = nil
  if game.winner then
    winT = 0
    Sfx.play("c4_line")
  end
  startTurn()
end

local function updateFall(dt)
  local g = mode == "demo" and S.DEMO_GRAVITY or S.GRAVITY
  fall.vy = fall.vy + g * dt
  fall.y = fall.y + fall.vy * dt
  if fall.y >= fall.ty and fall.vy > 0 then
    fall.y = fall.ty
    fall.hits = fall.hits + 1
    if fall.hits == 1 then
      -- la nota: più in alto si ferma, più è acuta (pentatonica)
      local k = ROWS - fall.row + 1
      Sfx.play(fall.side == DARK and "c4_dropD" or "c4_dropL", 2 ^ (S.NOTES[k] / 12))
    else
      Sfx.play("c4_tick", 1)
    end
    fall.vy = -fall.vy * S.BOUNCE
    if fall.hits >= 2 or math.abs(fall.vy) < 90 then applyMove() end
  end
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


-- Una persona sceglie la colonna c (e, se drop, fa cadere il disco)
local function choose(c, drop)
  if phase ~= "play" or fall or not isHuman(game.turn) then return end
  c = math.max(1, math.min(COLS, c))
  if c ~= col then col = c; Sfx.play("move") end
  if drop then dropIn(col) end
end

-- =========================================================
-- Solo per gli screenshot: posizioni preparate
-- =========================================================
local function preparePreview(kind)
  saving = false
  love.math.setRandomSeed(5)
  local lv = S.LEVELS[2]
  if kind == "gameover" then
    -- una partita intera: MEDIUM (DARK, "tu") contro EASY
    while not Logic.result(game) do
      local c = Logic.cpuMove(game, game.turn == DARK and lv or S.LEVELS[1], love.math.random)
      if game.turn == DARK then darkMoves = darkMoves + 1 end
      game = Logic.play(game, c)
    end
    winT = 2
    startTurn()
    phaseTime = 5
    return
  end
  -- metà partita: 12 dischi, poi tocca a te
  for _ = 1, 12 do
    game = Logic.play(game, Logic.cpuMove(game, lv, love.math.random))
    if game.winner then break end
  end
  startTurn()
  col = 3
  hoverX = colX(col)
  if kind == "pause" then phase = "pause" end
end

-- =========================================================
-- Callback dello stato
-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "cpu"
  level = params.level or S.DEFAULT_LEVEL
  saving = true
  tally = { [DARK] = 0, [LIGHT] = 0 }
  col, hoverX = 4, nil
  print("Entered state: connect4 play (" .. mode .. ", " .. S.LEVELS[level].name .. ")")
  lastMouse.x, lastMouse.y = Screen.mouse()
  newGame()
  if params.preview then preparePreview(params.preview) end
end

function M.update(dt)
  if phase == "pause" then return end
  phaseTime = phaseTime + dt
  if winT then winT = winT + dt end
  if nope then
    nope.t = nope.t + dt
    if nope.t > 0.4 then nope = nil end
  end

  -- Il disco che aspetta scivola verso la colonna (persona o computer)
  local targetC = (not isHuman(game.turn) and aim) or col
  local tx = colX(targetC)
  hoverX = hoverX + (tx - hoverX) * (1 - math.exp(-dt * (mode == "demo" and 9 or 16)))

  if phase == "over" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame() end
    return
  end

  if fall then updateFall(dt) return end

  -- Turno del computer: pensa a fette, porta il disco sopra la colonna, lo lascia
  if not isHuman(game.turn) then
    thinkDelay = thinkDelay - dt
    if think and coroutine.status(think) ~= "dead" then
      local ok, c = coroutine.resume(think)
      if not ok then error(c) end
      if coroutine.status(think) == "dead" then thought = c end
    end
    if thought and thinkDelay <= 0 then
      if not aim then
        aim = thought
        if aim ~= col then Sfx.play("move", 0.8) end
      end
      if math.abs(hoverX - colX(aim)) < 1.5 then
        col = aim
        think, thought, aim = nil, nil, nil
        dropIn(col)
      end
    end
    return
  end

  -- Turno di una persona: il mouse che si muove sceglie la colonna
  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local c = mouseToCol(mx, my)
    if c and c ~= col then col = c; Sfx.play("move", 1.2) end
  end
end

-- =========================================================
-- Disegno
-- =========================================================

local function inLine(i)
  if not (game.line and winT) then return false end
  for _, j in ipairs(game.line) do if j == i then return true end end
  return false
end

-- La fila vincente: i dischi accesi e una linea arancione che la
-- attraversa. Si ridisegna anche SOPRA il riquadro di fine partita.
local function drawWinLine()
  if not (game.line and winT) then return end
  local glow = math.min(1, winT / 0.25) * (0.75 + 0.25 * math.sin(winT * 7))
  for _, i in ipairs(game.line) do
    local cx, cy = VIEW:center(i)
    Discs.draw(game.board.cells[i], cx, cy, S.DISC_R, 1, glow)
  end
  local k = math.min(1, winT / 0.35)
  love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.85))
  love.graphics.setLineWidth(4)
  -- una linea per ogni fila (con un disco solo possono essere due, a croce)
  for _, run in ipairs(game.runs) do
    local fx, fy = VIEW:center(run[1])
    local lx, ly = VIEW:center(run[2])
    love.graphics.line(fx, fy, fx + (lx - fx) * k, fy + (ly - fy) * k)
  end
  love.graphics.setLineWidth(1)
end

local function drawBoard()
  -- Il telaio: caselle grigie a punti (come un display), con i buchi
  VIEW:drawSquares(false)

  -- La colonna scelta: un velo arancione chiaro (rosso se piena, per un attimo)
  local human = phase == "play" and isHuman(game.turn) and not fall
  if human then
    local x = BX + (col - 1) * S.CELL
    love.graphics.setColor(Ui.alpha(BoardView.TRAIL, Logic.canDrop(game, col) and 0.55 or 0.25))
    love.graphics.rectangle("fill", x, BY, S.CELL, BOARD_H)
  end
  if nope then
    local x = BX + (nope.c - 1) * S.CELL
    love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.5 * (1 - nope.t / 0.4)))
    love.graphics.rectangle("fill", x, BY, S.CELL, BOARD_H)
  end

  local cells = game.board.cells
  local glow = winT and math.min(1, winT / 0.25) * (0.75 + 0.25 * math.sin(winT * 7)) or 0
  for i = 1, COLS * ROWS do
    local cx, cy = VIEW:center(i)
    local v = cells[i]
    if v then
      local alpha = 1
      if phase == "over" and result.winner ~= 0 and v ~= result.winner then alpha = 0.35 end
      Discs.draw(v, cx, cy, S.DISC_R, alpha, inLine(i) and glow or 0)
    else
      Discs.hole(cx, cy, S.DISC_R)
    end
  end

  -- L'ultimo disco: un trattino arancione sotto, per ritrovarlo
  if game.last and not fall and not winT then
    local cx, cy = VIEW:center(game.last.i)
    love.graphics.setColor(Ui.C.accent)
    love.graphics.rectangle("fill", cx - 6, cy + S.DISC_R + 2, 12, 2.5, 1)
  end

  drawWinLine()

  -- Numeri delle colonne sotto la griglia
  for c = 1, COLS do
    Ui.text(tostring(c), BX + (c - 1) * S.CELL, BY + BOARD_H + 3,
      (human and c == col) and Ui.C.accent or Ui.C.mid, Fonts.tiny, "center", S.CELL)
  end
end

-- Il disco che aspetta sopra la griglia, e quello che cade
local function drawHover()
  if fall then
    Discs.draw(fall.side, colX(fall.c), fall.y, S.DISC_R)
    return
  end
  if phase ~= "play" then return end
  local side = game.turn
  local ok = Logic.canDrop(game, aim or col)
  local bob = isHuman(side) and math.sin(Ui.time * 5) * 1.5 or 0
  Discs.draw(side, hoverX, S.DROP_Y + bob, S.DISC_R, ok and 1 or 0.4)
  -- una freccina arancione: "cade qui"
  love.graphics.setColor(Ui.C.accent)
  love.graphics.polygon("fill", hoverX - 5, BY - 7, hoverX + 5, BY - 7, hoverX, BY - 2)

  -- Dove cadrebbe: un anello tratteggiato, solo per chi gioca con le mani
  if isHuman(side) and ok then
    local row = Logic.dropRow(game, col)
    local cx, cy = VIEW:center((row - 1) * COLS + col)
    love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.8))
    love.graphics.setLineWidth(2)
    for a = 0, 11 do
      local a0 = a * math.pi / 6 + Ui.time * 0.8
      love.graphics.arc("line", "open", cx, cy, S.DISC_R - 2, a0, a0 + math.pi / 12, 6)
    end
    love.graphics.setLineWidth(1)
  end
end

local function drawOverlay()
  local cx = BX + BOARD_W / 2
  if phase == "over" then
    local a = math.min(1, math.max(0, (phaseTime - 0.5) / 0.4))   -- prima si guarda la fila
    if a <= 0 then return end
    -- Il riquadro copre la metà della griglia dove la fila vincente NON
    -- c'è (sopra o sotto), così la fila resta visibile
    local top = BY - 46                     -- sopra: anche sulla zona del disco che aspetta
    if game.line then
      local low = 0
      for _, i in ipairs(game.line) do
        if math.floor((i - 1) / COLS) + 1 <= ROWS / 2 then low = low + 1 end
      end
      if low > #game.line / 2 then top = BY + BOARD_H - 138 end
    end
    local y0 = top - (BY + 70)              -- le righe sotto usano le misure di prima (BY + 70)
    love.graphics.push()
    love.graphics.translate(0, y0)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.94 * a))
    love.graphics.rectangle("fill", BX - 6, BY + 70, BOARD_W + 12, 134, 3)
    local title
    if result.winner == 0 then
      title = "DRAW"
    elseif mode == "cpu" then
      title = result.winner == DARK and "YOU WIN" or "CPU WINS"
    else
      title = sideName(result.winner) .. " WINS"
    end
    Dot.drawCentered(title, cx, BY + 82, 4, Ui.alpha(Ui.C.ink, a))
    Ui.text(result.winner == 0 and "THE GRID IS FULL" or "FOUR IN A ROW", BX, BY + 122,
      Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BOARD_W)
    if mode == "cpu" then
      local st = Scores.stats[cpuLevel().id]
      local line = string.format("VS %s  ·  W %02d  L %02d  D %02d", cpuLevel().name, st.wins, st.losses, st.draws)
      Ui.text(line, BX, BY + 142, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", BOARD_W)
      if isRecord then
        Ui.text(string.format("FASTEST WIN · %d DISCS", darkMoves), BX, BY + 164,
          Ui.alpha(Ui.C.accent, a), Fonts.tiny, "center", BOARD_W)
      end
    end
    if mode ~= "demo" then
      Ui.text(Ui.again(), BX, BY + 182, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BOARD_W)
    end
    love.graphics.pop()
    drawWinLine()
  end
end

local function chipCentered(text, cx, y, active)
  local w = Fonts.width(Fonts.tiny, text) + 16
  Ui.chip(text, cx - w / 2, y, active)
end

-- La colonna di un giocatore: disco, nome, vittorie, dischi rimasti, stato
local function drawSide(side)
  local cx = side == DARK and SIDE_W / 2 or W - SIDE_W / 2
  local active = phase == "play" and game.turn == side

  Discs.draw(side, cx, 52, 20, active and 1 or 0.45)
  Ui.text(sideName(side), cx - 90, 84, active and Ui.C.ink or Ui.C.mid, Fonts.bold, "center", 180)
  local sub = side == DARK and "DARK · MOVES FIRST" or "LIGHT"
  if mode == "demo" then sub = "CPU · " .. cpuLevel().name end
  Ui.text(sub, cx - 90, 108, Ui.C.mid, Fonts.tiny, "center", 180)

  Dot.drawCentered(string.format("%02d", tally[side]), cx, 134, 6, Ui.C.ink, Ui.C.ghost)
  Ui.text("WINS THIS SESSION", cx - 90, 182, Ui.C.mid, Fonts.tiny, "center", 180)

  -- I dischi ancora in mano: 21 puntini, si spengono man mano
  local used = Logic.count(game, side) + ((fall and fall.side == side) and 1 or 0)
  for k = 1, PER_SIDE do
    local on = k > used
    love.graphics.setColor(on and (side == DARK and (Theme.classic and Ui.C.stoneDark or Ui.C.ink)
      or (Theme.name == "table" and Ui.C.stoneLight or Discs.DARK_GREY)) or Ui.C.line)
    love.graphics.rectangle("fill", cx - 7 * 12 / 2 + ((k - 1) % 7) * 12, 204 + math.floor((k - 1) / 7) * 11, 7, 7, 2)
  end
  Ui.text(string.format("DISCS LEFT %02d", PER_SIDE - used), cx - 90, 238, Ui.C.mid, Fonts.tiny, "center", 180)

  if phase == "over" then
    if result.winner == side then chipCentered("WINNER", cx, 262, true) end
    if result.winner == 0 then chipCentered("DRAW", cx, 262, false) end
  elseif active then
    if isHuman(side) then
      chipCentered(mode == "2p" and "TO PLAY" or "YOUR TURN", cx, 262, true)
    else
      -- Il computer "pensa": tre puntini che si accendono a turno
      for k = 0, 2 do
        local on = math.floor(Ui.time * 6) % 3 == k
        love.graphics.setColor(on and Ui.C.accent or Ui.C.line)
        love.graphics.rectangle("fill", cx - 14 + k * 12, 268, 6, 6, 1)
      end
    end
  end

  -- Aiuto in basso, solo per chi gioca con le mani
  if isHuman(side) and (side == DARK or mode == "2p") then
    local help = side == DARK and (Platform.touch and "TAP A COLUMN TO DROP" or "TAP A COLUMN TO DROP\n← → CHOOSE · ENTER DROP")
      or (Platform.touch and "TAP A COLUMN TO DROP" or "1-7 DROP AT ONCE\nP PAUSE · ESC MENU")
    if Platform.touch then
      help = side == DARK and "TAP A COLUMN TO DROP" or "PAUSE  TOP BAR"
    end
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
    or string.format("DISC %02d  ·  %s TO PLAY", game.ply + 1, game.turn == DARK and "DARK" or "LIGHT")
  Ui.header("CONNECT 4", chips, status, phase == "play")

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawSide(DARK);  Arrange.pop()
  Arrange.push(lay, "right"); drawSide(LIGHT); Arrange.pop()
  Arrange.push(lay, "board")
  if phase == "pause" then
    VIEW:drawSquares(false)
  else
    drawBoard()
    drawHover()
  end
  drawOverlay()
  Arrange.pop()
  love.graphics.pop()
  if phase == "pause" then Pause.draw("CONNECT 4 · " .. string.format("ROUND %02d", tally[DARK] + tally[LIGHT] + 1)) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "←/→", "COLUMN" }, { "ENTER", "DROP" }, { "1-7", "DIRECT" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
  end
  local nd, nl = Logic.count(game, DARK), Logic.count(game, LIGHT)
  Ui.footer(
    { { nd / PER_SIDE, "stoneDark", "DARK", string.format("%02d", nd) },
      { nl / PER_SIDE, "stoneLight", "LIGHT", string.format("%02d", nl) },
      { mode == "2p" and 0 or (cpuLevel().depth - 2) / (S.LEVELS[#S.LEVELS].depth - 2), "white", "LVL",
        mode == "2p" and "---" or cpuLevel().name:sub(1, 3) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "DROP" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera e mouse
-- ---------------------------------------------------------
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
  if mode == "demo" then return end

  if key == "left" or key == "a" then choose(col - 1)
  elseif key == "right" or key == "d" then choose(col + 1)
  elseif key == "home" then choose(1)
  elseif key == "end" then choose(COLS)
  elseif key == "return" or key == "kpenter" or key == "space" or key == "down" or key == "s" then
    choose(col, true)
  elseif tonumber(key) and tonumber(key) >= 1 and tonumber(key) <= COLS then
    choose(tonumber(key), true)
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
  if button ~= 1 or mode == "demo" then return end
  local c = mouseToCol(x, y)
  if c then choose(c, true) end
end

return M
