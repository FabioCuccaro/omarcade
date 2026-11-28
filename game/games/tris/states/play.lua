-- =========================================================
-- Stato: PLAY del Tris
-- Riceve in params:
--   mode  = "cpu"  -> tu sei X, il computer è O
--           "2p"   -> due giocatori a turno, stessa tastiera/mouse
--           "demo" -> computer contro computer
--   level = indice in S.LEVELS (quanto è bravo il computer)
--
-- Concetti chiave:
--   - il gioco è a TURNI: niente fisica, si aspetta una mossa
--   - la logica (chi vince, minimax) sta in logic.lua, qui c'è
--     solo input, tempi e disegno
--   - il computer "pensa" S.CPU_DELAY secondi: in realtà calcola
--     in un istante, la pausa serve solo a farlo sembrare umano
--   - una partita è fatta di round; chi inizia si alterna
-- =========================================================

local Registry     = require("games.tris.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local S            = require("games.tris.settings")
local Logic        = require("games.tris.logic")
local Marks        = require("games.tris.marks")
local Arrange      = require("core.arrange")

local M = {}

-- Questa schermata ha anche il disegno verticale: core/arrange.lua
-- mette la griglia in alto e le due colonne sotto (vedi core/screen.lua)
M.portrait = true

local W, H = L.FIELD_W, L.FIELD_H

-- Posizione della griglia nel display (coordinate del display)
local BOARD = S.CELL * 3
local BX = (W - BOARD) / 2
local BY = (H - BOARD) / 2
-- Per core/arrange.lua: la colonna centrale (griglia + scritte sopra
-- e sotto) e le colonne dei due giocatori ai lati
local BOARD_RECT = { x = BX, y = 0, w = BOARD, h = H }
local SIDE_W = BX

local function mouseToBoard(x, y)
  return Arrange.toBoard(Arrange.layout(BOARD_RECT, SIDE_W), x - L.FIELD_X, y - L.FIELD_Y)
end

-- Chi vince più della metà dei round vince la partita
local NEED = math.floor(S.ROUNDS / 2) + 1

local mode, level
local board, turn, starter
local round, wins, draws
local cursor              -- casella evidenziata (1..9)
local anim                -- anim[i] = secondi da quando è stato messo il segno
local result              -- nil finché il round è in corso
local thinkTimer
local ripples = {}
local lastMouse = { x = -1, y = -1 }

-- ---------------------------------------------------------
-- Centro della casella i, e casella sotto un punto del display.
-- ---------------------------------------------------------
local function cellCenter(i)
  local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
  return BX + (col + 0.5) * S.CELL, BY + (row + 0.5) * S.CELL
end

local function cellAt(x, y)
  local col = math.floor((x - BX) / S.CELL)
  local row = math.floor((y - BY) / S.CELL)
  if col < 0 or col > 2 or row < 0 or row > 2 then return nil end
  return row * 3 + col + 1
end

-- Questo segno lo muove una persona?
local function isHuman(mark)
  if mode == "2p" then return true end
  if mode == "cpu" then return mark == "X" end
  return false   -- demo
end

local function sideName(mark)
  if mode == "2p" then return mark == "X" and "P1" or "P2" end
  if mode == "cpu" then return mark == "X" and "YOU" or "CPU" end
  return "CPU " .. mark
end

local function startRound()
  board = Logic.newBoard()
  turn = starter
  anim = {}
  result = nil
  thinkTimer = S.CPU_DELAY
  print(string.format("Round %d: inizia %s", round, turn))
end

-- ---------------------------------------------------------
-- Mette il segno di chi è di turno nella casella i.
-- Poi controlla: vittoria? pareggio? altrimenti tocca all'altro.
-- ---------------------------------------------------------
local function place(i)
  board[i] = turn
  anim[i] = 0
  ripples[#ripples + 1] = { i = i, t = 0 }
  Sfx.play(turn == "X" and "markX" or "markO")

  local winner, line = Logic.winner(board)
  if winner then
    wins[winner] = wins[winner] + 1
    result = { winner = winner, line = line, t = 0 }
    Sfx.play("line")
    print(string.format("Round %d: vince %s (X %d - O %d)", round, winner, wins.X, wins.O))
  elseif Logic.isFull(board) then
    draws = draws + 1
    result = { winner = nil, t = 0 }
    Sfx.play("draw")
    print(string.format("Round %d: pareggio", round))
  else
    turn = Logic.other(turn)
    thinkTimer = S.CPU_DELAY
  end
end

-- ---------------------------------------------------------
-- Round successivo, oppure fine partita.
-- ---------------------------------------------------------
local function nextRound()
  if wins.X >= NEED or wins.O >= NEED or round >= S.ROUNDS then
    StateManager.switch(Registry.gameover, {
      mode = mode, level = level, winsX = wins.X, winsO = wins.O, draws = draws,
    })
    return
  end
  round = round + 1
  starter = Logic.other(starter)   -- a turno, si inizia una volta per uno
  startRound()
end

-- Mossa della persona sulla casella i (da tastiera o mouse)
local function humanPlay(i)
  if result then
    nextRound()
  elseif not isHuman(turn) then
    return                      -- sta pensando il computer
  elseif board[i] then
    Sfx.play("nope")            -- casella già occupata
  else
    place(i)
  end
end

-- =========================================================
-- Callback dello stato
-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "cpu"
  level = params.level or S.DEFAULT_LEVEL
  print("Entered state: tris play (" .. mode .. ", " .. S.LEVELS[level].name .. ")")

  round, draws = 1, 0
  wins = { X = 0, O = 0 }
  starter = "X"
  cursor = 5
  ripples = {}
  -- Il cursore segue il mouse solo quando il mouse SI MUOVE
  lastMouse.x, lastMouse.y = Screen.mouse()
  startRound()

  -- Solo per lo screenshot di prova: una posizione a metà partita
  if params.preview then
    board = { "X", nil, "O", nil, "X", nil, "O", nil, nil }
    for i = 1, 9 do if board[i] then anim[i] = 1 end end
    cursor = 9
  end
end

function M.update(dt)
  for i in pairs(anim) do anim[i] = anim[i] + dt end
  for i = #ripples, 1, -1 do
    ripples[i].t = ripples[i].t + dt
    if ripples[i].t > S.RIPPLE_TIME then table.remove(ripples, i) end
  end

  if result then
    result.t = result.t + dt
    if mode == "demo" and result.t > S.DEMO_PAUSE then nextRound() end
    return
  end

  -- Turno del computer: aspetta un attimo, poi minimax
  if not isHuman(turn) then
    thinkTimer = thinkTimer - dt
    if thinkTimer <= 0 then
      place(Logic.cpuMove(board, turn, S.LEVELS[level].best, love.math.random))
    end
    return
  end

  -- Turno di una persona: il mouse che si muove sposta il cursore
  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local i = cellAt(mouseToBoard(mx, my))
    if i and i ~= cursor then cursor = i end
  end
end

-- ---------------------------------------------------------
-- Disegno (coordinate del display, già traslate).
-- ---------------------------------------------------------
local function drawGrid()
  -- Linee a punti, come la linea centrale di Pong
  love.graphics.setColor(Ui.C.mid)
  for k = 1, 2 do
    local gx, gy = BX + k * S.CELL, BY + k * S.CELL
    for t = 6, BOARD - 6, 12 do
      love.graphics.rectangle("fill", gx - 2, BY + t, 4, 4, 1)
      love.graphics.rectangle("fill", BX + t, gy - 2, 4, 4, 1)
    end
  end
end

local function drawCursor()
  if result or not isHuman(turn) then return end
  local cx, cy = cellCenter(cursor)
  local half, len = S.CELL / 2 - 8, 12

  -- Anteprima trasparente del segno, se la casella è libera
  if not board[cursor] then
    local c = turn == "X" and Ui.C.ink or Ui.C.accent
    Marks.draw(turn, cx, cy, S.MARK_SIZE, S.MARK_WIDTH, Ui.alpha(c, 0.15))
  end

  -- Angoli arancioni, che "respirano" un poco
  local pulse = 1 + math.sin(Ui.time * 6) * 1.5
  half = half + pulse
  love.graphics.setColor(Ui.C.accent)
  love.graphics.setLineWidth(3)
  for _, s in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
    local x, y = cx + s[1] * half, cy + s[2] * half
    love.graphics.line(x, y - s[2] * len, x, y, x - s[1] * len, y)
  end
  love.graphics.setLineWidth(1)
end

local function isOnLine(i)
  if not (result and result.line) then return false end
  for _, j in ipairs(result.line) do if j == i then return true end end
  return false
end

local function drawMarks()
  for i = 1, 9 do
    local mark = board[i]
    if mark then
      local cx, cy = cellCenter(i)
      local c = mark == "X" and Ui.C.ink or Ui.C.accent
      -- A fine round i segni che non contano si sbiadiscono
      if result and not isOnLine(i) then c = Ui.alpha(c, 0.25) end
      local p = math.min(1, (anim[i] or 1) / S.MARK_TIME)
      Marks.draw(mark, cx, cy, S.MARK_SIZE, S.MARK_WIDTH, c, p)
    end
  end

  -- Onde quadrate, come i rimbalzi di Pong
  for _, r in ipairs(ripples) do
    local k = r.t / S.RIPPLE_TIME
    local cx, cy = cellCenter(r.i)
    local size = S.CELL * (0.6 + k * 0.5)
    love.graphics.setColor(Ui.alpha(Ui.C.accent, (1 - k) * 0.6))
    love.graphics.setLineWidth(1.5)
    love.graphics.rectangle("line", cx - size / 2, cy - size / 2, size, size, 3)
  end
  love.graphics.setLineWidth(1)

  -- Linea vincente: si traccia dal primo all'ultimo segno della fila
  if result and result.line then
    local x1, y1 = cellCenter(result.line[1])
    local x2, y2 = cellCenter(result.line[3])
    -- La allunghiamo un po' oltre i segni
    local dx, dy = (x2 - x1) * 0.18, (y2 - y1) * 0.18
    x1, y1, x2, y2 = x1 - dx, y1 - dy, x2 + dx, y2 + dy
    local k = math.min(1, result.t / S.LINE_TIME)
    love.graphics.setColor(result.winner == "X" and Ui.C.accent or Ui.C.ink)
    love.graphics.setLineWidth(6)
    love.graphics.line(x1, y1, x1 + (x2 - x1) * k, y1 + (y2 - y1) * k)
    love.graphics.setLineWidth(1)
  end
end

-- Pannello laterale di un giocatore: segno, nome, round vinti
local function drawSide(mark, cx)
  local c = mark == "X" and Ui.C.ink or Ui.C.accent
  local active = not result and turn == mark
  Marks.draw(mark, cx, 96, 30, 10, active and c or Ui.alpha(c, 0.35))
  Ui.text(sideName(mark), cx - 80, 146, active and Ui.C.ink or Ui.C.mid, Fonts.bold, "center", 160)

  local s = string.format("%02d", wins[mark])
  Dot.drawCentered(s, cx, 186, 7, (result and result.winner == mark) and Ui.C.accent or Ui.C.ink, Ui.C.ghost)

  if active then
    if isHuman(mark) then
      local label = "YOUR TURN"
      local w = Fonts.width(Fonts.tiny, label) + 16
      Ui.chip(label, cx - w / 2, 262, true)
    else
      -- Il computer "pensa": tre puntini che si accendono a turno
      for k = 0, 2 do
        local on = math.floor(Ui.time * 6) % 3 == k
        love.graphics.setColor(on and Ui.C.accent or Ui.C.line)
        love.graphics.rectangle("fill", cx - 14 + k * 12, 268, 6, 6, 1)
      end
    end
  end
end

local function drawField()
  local lay = Arrange.layout(BOARD_RECT, SIDE_W)
  Arrange.push(lay, "left");  drawSide("X", BX / 2);     Arrange.pop()
  Arrange.push(lay, "right"); drawSide("O", W - BX / 2); Arrange.pop()

  Arrange.push(lay, "board")
  Ui.text(string.format("ROUND %02d / %02d", round, S.ROUNDS), 0, 12, Ui.C.mid, Fonts.tiny, "center", W)
  drawGrid()
  drawMarks()
  drawCursor()

  -- Riga in basso: esito del round
  if result then
    local msg
    if result.winner then
      msg = sideName(result.winner) == "YOU" and "THREE IN A ROW! YOU WIN THE ROUND"
        or ("ROUND TO " .. sideName(result.winner))
    else
      msg = "DRAW"
    end
    if mode ~= "demo" then msg = msg .. "   ·   ENTER NEXT" end
    Ui.text(msg, 0, H - 26, Ui.C.ink, Fonts.small, "center", W)
  end
  Arrange.pop()
end

function M.draw()
  local chips = { { "CPU", mode == "cpu" }, { "2P", mode == "2p" }, { "DEMO", mode == "demo" } }
  if mode ~= "2p" then chips[#chips + 1] = { S.LEVELS[level].name, false } end
  Ui.header("TIC TAC TOE", chips,
    string.format("FIRST TO %02d  ·  DRAWS %02d", NEED, draws), not result)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  drawField()
  love.graphics.pop()

  local keys
  if mode == "demo" then
    keys = { { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "ARROWS", "MOVE" }, { "ENTER", "MARK" }, { "1-9", "CELL" }, { "ESC", "MENU" } }
  end
  Ui.footer(
    { { wins.X / NEED, "ink", sideName("X"), string.format("%02d", wins.X) },
      { wins.O / NEED, "mid", sideName("O"), string.format("%02d", wins.O) },
      { (level - 1) / (#S.LEVELS - 1), "white", "LVL", S.LEVELS[level].name:sub(1, 3) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "PLAY" } } or nil)
end

-- Tasti 1-9: il tastierino numerico segue la sua forma (7 8 9 in alto),
-- i numeri sopra le lettere vanno in ordine di lettura (1 2 3 in alto).
local NUMPAD = { kp7 = 1, kp8 = 2, kp9 = 3, kp4 = 4, kp5 = 5, kp6 = 6, kp1 = 7, kp2 = 8, kp3 = 9 }

function M.keypressed(key)
  if Ui.volumeKey(key) then return end

  local col, row = (cursor - 1) % 3, math.floor((cursor - 1) / 3)
  if key == "escape" then
    if not Ui.backAgain(mode ~= "demo" and not result) then return end   -- telefono: serve un secondo "indietro"
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  elseif key == "left" or key == "a" then
    cursor = row * 3 + (col + 2) % 3 + 1;  Sfx.play("move")
  elseif key == "right" or key == "d" then
    cursor = row * 3 + (col + 1) % 3 + 1;  Sfx.play("move")
  elseif key == "up" or key == "w" then
    cursor = ((row + 2) % 3) * 3 + col + 1; Sfx.play("move")
  elseif key == "down" or key == "s" then
    cursor = ((row + 1) % 3) * 3 + col + 1; Sfx.play("move")
  elseif key == "return" or key == "kpenter" or key == "space" then
    humanPlay(cursor)
  elseif NUMPAD[key] or (tonumber(key) and tonumber(key) >= 1) then
    local i = NUMPAD[key] or tonumber(key)
    if not result then cursor = i end
    humanPlay(i)
  end
end

function M.mousepressed(x, y, button)
  if button ~= 1 then return end
  local i = cellAt(mouseToBoard(x, y))
  if result then
    nextRound()
  elseif i then
    cursor = i
    humanPlay(i)
  end
end

return M
