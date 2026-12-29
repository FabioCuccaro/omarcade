-- =========================================================
-- Stato: PLAY del Campo minato
-- Riceve in params:
--   mode    = "play" -> giochi tu
--             "demo" -> il computer gioca da solo (Logic.hint)
--   level   = indice in S.LEVELS (FACILE, MEDIO, ESPERTO)
--   preview = solo per gli screenshot di prova ("play" | "lost" | "won")
--
-- Concetti chiave:
--   - le regole (mine, numeri, flood fill) stanno in logic.lua;
--     qui ci sono solo input, tempo, suoni e disegno
--   - la casella si sceglie col mouse OPPURE con il cursore da
--     tastiera: tutte e due le strade chiamano le stesse funzioni
--     (openCell e flagCell)
--   - l'animazione è separata dalle regole: la logica apre subito
--     tutte le caselle, la grafica le mostra una dopo l'altra
--     ("onda") usando la distanza dal clic
-- =========================================================

local Registry     = require("games.mines.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local S            = require("games.mines.settings")
local Logic        = require("games.mines.logic")
local Scores       = require("games.mines.scores")
local Tiles        = require("games.mines.tiles")
local Arrange      = require("core.arrange")
local Platform     = require("core.platform")

local M = {}

-- Questa schermata ha anche il disegno verticale (vedi core/arrange.lua)
M.portrait = true

local W, H = L.FIELD_W, L.FIELD_H

local mode, level, lv
local board
local CS, BX, BY          -- lato della casella e angolo del campo (coord. del display)
local cursor              -- casella evidenziata
local time                -- secondi di gioco (partono al primo clic)
local reveal              -- reveal[i] = secondi che mancano prima di mostrare la casella
local flagAnim            -- flagAnim[i] = secondi da quando è stata messa la bandierina
local mineDelay           -- a partita persa: quando compare ogni mina
local endTimer            -- secondi dalla fine della partita
local isRecord
local previewing = false  -- true mentre si prepara uno screenshot di prova
local shake = 0
local demoTimer = 0
local lastMouse = { x = -1, y = -1 }
local lastClick = { i = nil, t = -1 }   -- per riconoscere il doppio clic
local DOUBLE_CLICK = 0.35               -- secondi massimi tra i due clic
-- Touch: dito giù su una casella. Si decide quando si alza
-- (tocco = apri) o dopo S.LONG_PRESS secondi fermo (= bandierina).
local press = nil                       -- { i, x, y, t, done }
local tapCell                           -- (definita più sotto)

-- ---------------------------------------------------------
-- Dove stanno campo e colonne nel display allargato (core/arrange.lua)
-- ---------------------------------------------------------
-- ---------------------------------------------------------
-- In verticale un campo più largo che alto (EXPERT, 30x16) si vede
-- girato: 16 colonne e 30 righe. Le regole non cambiano, cambia solo
-- dove si disegna ogni casella (cellPos / cellAt): così il telefono
-- si può girare anche a metà partita.
-- ---------------------------------------------------------
local function flipped()
  return Screen.portrait and lv.cols > lv.rows
end

-- Colonne e righe come si VEDONO
local function shownSize()
  if flipped() then return lv.rows, lv.cols end
  return lv.cols, lv.rows
end

-- In verticale sotto il campo stanno solo i contatori (240 px):
-- i promemoria dei tasti sono già nella legenda in basso
local TALL_SIDE_H = 240

local function layout()
  local c, r = shownSize()
  return Arrange.layout({ x = BX, y = BY, w = CS * c, h = CS * r }, S.SIDE_W, TALL_SIDE_H)
end

-- Mouse: da coordinate della tela a coordinate del campo di sempre
local function mouseToBoard(x, y)
  return Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
end

-- ---------------------------------------------------------
-- Casella <-> posizione sullo schermo
-- ---------------------------------------------------------
local function cellPos(i)
  local col, row = (i - 1) % lv.cols, math.floor((i - 1) / lv.cols)
  if flipped() then col, row = row, col end
  return BX + col * CS, BY + row * CS
end

local function cellAt(x, y)
  local col = math.floor((x - BX) / CS)
  local row = math.floor((y - BY) / CS)
  if flipped() then col, row = row, col end
  if col < 0 or col >= lv.cols or row < 0 or row >= lv.rows then return nil end
  return row * lv.cols + col + 1
end

-- ---------------------------------------------------------
-- Nuova partita con la difficoltà corrente.
-- La casella si rimpicciolisce se il campo è grande, così
-- ESPERTO (30x16) sta nel display lasciando spazio ai lati.
-- ---------------------------------------------------------
local function newGame()
  press = nil
  lv = S.LEVELS[level]
  board = Logic.new(lv.cols, lv.rows, lv.mines)
  CS = math.floor(math.min(S.MAX_CELL, (H - 24) / lv.rows, (W - 2 * S.SIDE_W) / lv.cols))
  BX = math.floor((W - CS * lv.cols) / 2)
  BY = math.floor((H - CS * lv.rows) / 2)
  cursor = math.floor(lv.rows / 2) * lv.cols + math.floor(lv.cols / 2) + 1
  time = 0
  reveal, flagAnim, mineDelay = {}, {}, {}
  endTimer = 0
  isRecord = false
  demoTimer = 0.6
  print(string.format("Minesweeper: nuova partita %s (%dx%d, %d mine)", lv.name, lv.cols, lv.rows, lv.mines))
end

-- ---------------------------------------------------------
-- La partita è appena finita? Suoni, record, mine che compaiono.
-- ---------------------------------------------------------
local function checkEnd()
  if board.state == "lost" then
    Sfx.play("boom")
    Sfx.play("noise")
    shake = 0.35
    -- Le mine compaiono a "onda" partendo da quella esplosa
    local bc, br = (board.boom - 1) % lv.cols, math.floor((board.boom - 1) / lv.cols)
    for i, cell in ipairs(board.cells) do
      if cell.mine then
        local c, r = (i - 1) % lv.cols, math.floor((i - 1) / lv.cols)
        mineDelay[i] = math.sqrt((c - bc) ^ 2 + (r - br) ^ 2) * S.MINE_STEP
      end
    end
    print(string.format("Minesweeper: BOOM dopo %.1f s", time))
  elseif board.state == "won" then
    -- Le mine rimaste si coprono da sole con la bandierina
    for i, cell in ipairs(board.cells) do
      if cell.mine and not cell.flag then
        cell.flag = true
        flagAnim[i] = -math.random() * 0.3   -- piccolo ritardo diverso per ognuna
      end
    end
    board.flags = lv.mines
    Sfx.play("win")
    if mode == "play" and not previewing then
      isRecord = Scores.submit(lv.id, time)
      if isRecord then Sfx.play("record") end
    end
    print(string.format("Minesweeper: LIBERO in %.1f s%s", time, isRecord and " (record!)" or ""))
  end
end

-- ---------------------------------------------------------
-- Scopre la casella i (o fa l'"accordo" se è un numero già aperto).
-- ---------------------------------------------------------
local function openCell(i)
  local cell = board.cells[i]
  local opened
  if cell.open then
    opened = Logic.chord(board, i)
  elseif cell.flag then
    opened = Logic.chordFlag(board, i)    -- apre intorno alla bandierina
  else
    opened = Logic.open(board, i, love.math.random)
  end

  if #opened == 0 then
    Sfx.play("nope")          -- bandierina, numero senza bandiere giuste...
    return
  end

  -- Ogni casella aperta aspetta un po' in base alla distanza: onda
  for _, item in ipairs(opened) do
    reveal[item.i] = item.d * S.WAVE_STEP
  end
  -- Più caselle si aprono, più sale la nota
  Sfx.play("dig", 1 + math.min(#opened, 40) / 40)
  checkEnd()
end

local function flagCell(i)
  local on = Logic.toggleFlag(board, i)
  if on == nil then
    Sfx.play("nope")          -- casella già aperta
    return
  end
  flagAnim[i] = 0
  Sfx.play("flag", on and 1 or 0.6)   -- togliere = nota più bassa
end

-- =========================================================
-- Callback dello stato
-- =========================================================

-- Solo per gli screenshot: una partita "finta" sempre uguale
local function makePreview(kind)
  local rng = love.math.newRandomGenerator(7)
  local function random() return rng:random() end
  for _ = 1, 100 do
    newGame()
    local steps = kind == "won" and 1000 or 40
    for _ = 1, steps do
      if board.state ~= "play" then break end
      local action, i = Logic.hint(board, random)
      if action == "flag" then Logic.toggleFlag(board, i) else Logic.open(board, i, random) end
      cursor = i
    end
    local wanted = (kind == "won") and "won" or "play"
    if board.state == wanted then break end
  end
  time = kind == "won" and 38.6 or 74.2
  if kind == "lost" then
    for i, cell in ipairs(board.cells) do
      if cell.mine and not cell.flag then Logic.open(board, i); cursor = i; break end
    end
  end
  for i, cell in ipairs(board.cells) do
    if cell.flag then flagAnim[i] = 1 end
  end
  checkEnd()
  if kind == "won" then isRecord = true end
  for i in pairs(mineDelay) do mineDelay[i] = 0 end
  shake = 0
end

function M.enter(previousState, params)
  mode = params.mode or "play"
  level = params.level or S.DEFAULT_LEVEL
  print("Entered state: mines play (" .. mode .. ", " .. S.LEVELS[level].name .. ")")
  newGame()
  if params.preview then
    previewing = true
    makePreview(params.preview)
    previewing = false
  end
  -- Il cursore segue il mouse solo quando il mouse SI MUOVE
  lastMouse.x, lastMouse.y = Screen.mouse()
end

-- ---------------------------------------------------------
-- Clic sinistro o tocco breve su una casella.
-- Primo clic su una bandierina: non fa nulla (e non suona "nope").
-- Il secondo clic entro DOUBLE_CLICK secondi apre intorno a lei.
-- ---------------------------------------------------------
tapCell = function(i)
  local double = lastClick.i == i and Ui.time - lastClick.t < DOUBLE_CLICK
  lastClick.i, lastClick.t = i, Ui.time
  if double then lastClick.i = nil end   -- un terzo clic non conta come doppio
  if board.cells[i].flag and not double then return end
  openCell(i)                 -- su un numero già aperto fa l'accordo
end

function M.update(dt)
  for i in pairs(reveal) do reveal[i] = reveal[i] - dt end
  for i in pairs(flagAnim) do flagAnim[i] = flagAnim[i] + dt end
  for i in pairs(mineDelay) do mineDelay[i] = mineDelay[i] - dt end
  shake = math.max(0, shake - dt)

  -- Il tempo scorre solo a partita iniziata (dopo il primo clic) e non finita
  if board.state == "play" and board.placed then
    time = math.min(999, time + dt)
  elseif board.state ~= "play" then
    endTimer = endTimer + dt
  end

  if mode == "demo" then
    if board.state ~= "play" then
      if endTimer > S.DEMO_PAUSE then newGame() end
      return
    end
    demoTimer = demoTimer - dt
    if demoTimer <= 0 then
      demoTimer = S.DEMO_DELAY
      local action, i = Logic.hint(board, love.math.random)
      cursor = i
      if action == "flag" then flagCell(i) else openCell(i) end
    end
    return
  end

  -- Touch: tocco lungo = bandierina, tocco breve = apri
  if press then
    local px, py = Screen.mouse()
    press.t = press.t + dt
    if math.abs(px - press.x) > S.PRESS_SLOP or math.abs(py - press.y) > S.PRESS_SLOP then
      press = nil                                     -- il dito è scivolato: niente
    elseif not Screen.down() then
      if not press.done then tapCell(press.i) end     -- alzato presto: è un tocco
      press = nil
    elseif not press.done and press.t >= S.LONG_PRESS then
      press.done = true                               -- fermo abbastanza: bandierina
      flagCell(press.i)
      Platform.buzz(0.03)
    end
  end

  -- Il mouse che si muove sposta il cursore
  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local i = cellAt(mouseToBoard(mx, my))
    if i then cursor = i end
  end
end

-- ---------------------------------------------------------
-- Disegno (coordinate del display, già traslate).
-- ---------------------------------------------------------
local REVEAL_TIME = 0.10    -- il "tasto" si rimpicciolisce in 0,1 s

local function drawCell(i)
  local x, y = cellPos(i)
  local cell = board.cells[i]

  -- Partita persa: le mine compaiono a onda
  -- (le mine con la bandierina giusta restano con la bandierina)
  if board.state == "lost" and cell.mine and not cell.flag and mineDelay[i] <= 0 then
    Tiles.open(x, y, CS, i == board.boom and Ui.C.accent or nil)
    Tiles.mine(x, y, CS)
    return
  end

  -- reveal[i] = nil vuol dire "nessuna animazione": già scoperta
  local wait = reveal[i] or -1
  if cell.open and wait <= 0 then
    Tiles.open(x, y, CS)
    if cell.n > 0 then Tiles.number(cell.n, x, y, CS) end
    -- Appena scoperta: il tasto bianco si rimpicciolisce e sparisce
    local age = -wait
    if age < REVEAL_TIME then
      local k = 1 - age / REVEAL_TIME
      local m = CS * (1 - k) / 2
      love.graphics.setColor(Ui.alpha(Ui.C.white, k))
      love.graphics.rectangle("fill", x + m, y + m, CS - 2 * m, CS - 2 * m, 2)
    end
    return
  end

  -- Casella chiusa (o in attesa dell'onda)
  local hover = (i == cursor) and board.state == "play"
  Tiles.closed(x, y, CS, hover)
  if cell.flag then
    if board.state == "lost" and not cell.mine then
      Tiles.wrongFlag(x, y, CS)
    else
      local p = math.max(0, math.min(1, (flagAnim[i] or 1) / S.FLAG_TIME))
      Tiles.flag(x, y, CS, p)
    end
  end
end

local function drawCursor()
  if board.state ~= "play" then return end
  local x, y = cellPos(cursor)
  local pulse = 1 + math.sin(Ui.time * 6)
  local m, len = -2 - pulse, math.max(4, CS / 3)
  love.graphics.setColor(Ui.C.accent)
  love.graphics.setLineWidth(2)
  local x1, y1, x2, y2 = x - m, y - m, x + CS + m, y + CS + m
  love.graphics.line(x1, y1 + len, x1, y1, x1 + len, y1)
  love.graphics.line(x2 - len, y1, x2, y1, x2, y1 + len)
  love.graphics.line(x1, y2 - len, x1, y2, x1 + len, y2)
  love.graphics.line(x2 - len, y2, x2, y2, x2, y2 - len)

  -- Tocco lungo in corso: la casella si riempie piano di arancio
  if press and not press.done and press.t > 0.1 then
    local k = math.min(1, (press.t - 0.1) / (S.LONG_PRESS - 0.1))
    local px, py = cellPos(press.i)
    love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.35))
    love.graphics.rectangle("fill", px, py + CS * (1 - k), CS, CS * k)
  end
  love.graphics.setLineWidth(1)
end

-- Numero a 3 cifre per i contatori; sotto zero diventa "-05"
local function three(n)
  if n < 0 then return string.format("-%02d", math.min(99, -n)) end
  return string.format("%03d", math.min(999, n))
end

-- Un contatore laterale: etichetta, numero a punti, riga sotto
local function drawCounter(cx, label, value, color, note)
  Ui.text(label, cx - 70, 40, Ui.C.mid, Fonts.tiny, "center", 140)
  Dot.drawCentered(value, cx, 62, 6, color, Ui.C.ghost)
  Ui.text(note, cx - 70, 116, Ui.C.mid, Fonts.tiny, "center", 140)
end

local function chipCentered(text, cx, y, active)
  local w = Fonts.width(Fonts.tiny, text) + 16
  Ui.chip(text, cx - w / 2, y, active)
end

-- Colonne ai lati: left e right sono i loro centri (x)
local left, right = S.SIDE_W / 2, W - S.SIDE_W / 2

local function drawLeft()
  -- Sinistra: mine rimaste (mine - bandierine)
  local left_n = Logic.minesLeft(board)
  drawCounter(left, "MINES", three(left_n), left_n < 0 and Ui.C.accent or Ui.C.ink,
    string.format("FLAGS %02d", board.flags))

  -- Esito della partita
  if board.state == "lost" then
    chipCentered("BOOM!", left, 160, true)
  elseif board.state == "won" then
    chipCentered("CLEARED!", left, 160, true)
    Ui.text(string.format("%.1f S", time), left - 70, 186, Ui.C.ink, Fonts.small, "center", 140)
  elseif mode == "demo" then
    chipCentered("DEMO", left, 160, false)
  end

  -- Promemoria per il mouse (in verticale c'è solo la legenda in basso)
  if mode ~= "demo" and not Screen.portrait then
    Ui.text(Platform.touch and "TAP  OPEN\nHOLD  FLAG\nTAP ON N.  CHORD\n2-TAP FLAG  CHORD"
      or "CLICK  OPEN\nRIGHT CLICK  FLAG\nCLICK ON N.  CHORD\n2-CLICK FLAG  CHORD\nR  NEW GAME",
      left - 76, H - 92, Ui.C.mid, Fonts.tiny, "center", 152)
  end
end

local function drawRight()
  -- Destra: tempo e record
  local best = Scores.best[lv.id]
  drawCounter(right, "TIME", three(math.floor(time)), Ui.C.ink,
    best and string.format("REC %.1f S", best) or "REC ---")
  if board.state == "won" and isRecord then chipCentered("NEW RECORD", right, 160, true) end
  if board.state ~= "play" and mode ~= "demo" then
    Ui.text(Platform.touch and "TAP\nNEW GAME" or "ENTER / CLICK\nNEW GAME", right - 70, 200, Ui.C.mid, Fonts.tiny, "center", 140)
  end
end

-- Campo e colonne, ognuno al suo posto (vedi core/arrange.lua)
local function drawField()
  local lay = layout()
  Arrange.push(lay, "board")
  for i = 1, #board.cells do drawCell(i) end
  drawCursor()
  Arrange.pop()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
end

function M.draw()
  local chips = {}
  for i, l in ipairs(S.LEVELS) do chips[i] = { l.name, i == level } end
  if mode == "demo" then chips[#chips + 1] = { "DEMO", true } end
  Ui.header("MINESWEEPER", chips,
    string.format("%dX%d · %d MINES", (shownSize()), select(2, shownSize()), lv.mines),
    board.state == "play" and board.placed)

  Ui.panel()
  love.graphics.push()
  -- Dopo l'esplosione il display trema per un attimo
  local sx, sy = 0, 0
  if shake > 0 then
    sx = (love.math.random() - 0.5) * 12 * shake
    sy = (love.math.random() - 0.5) * 12 * shake
  end
  love.graphics.translate(L.FIELD_X + sx, L.FIELD_Y + sy)
  drawField()
  love.graphics.pop()

  local keys
  if mode == "demo" then
    keys = { { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "ARROWS", "MOVE" }, { "SPACE", "OPEN" }, { "F", "FLAG" }, { "ESC", "MENU" } }
  end
  local left_n = Logic.minesLeft(board)
  Ui.footer(
    { { math.max(0, left_n) / lv.mines, "ink", "MINES", three(left_n) },
      { (time % 60) / 60, "mid", "TIME", three(math.floor(time)) },
      { (level - 1) / (#S.LEVELS - 1), "white", "LVL", lv.name:sub(1, 3) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "OPEN" }, { "HOLD", "FLAG" } } or nil)
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end

  if key == "escape" then
    if not Ui.backAgain(mode ~= "demo" and board.state == "play" and board.placed) then return end   -- telefono: serve un secondo "indietro"
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if mode == "demo" then return end

  if key == "r" then
    Sfx.play("select")
    newGame()
    return
  end

  -- Partita finita: Invio (o Spazio) ricomincia
  if board.state ~= "play" then
    if key == "return" or key == "kpenter" or key == "space" then
      Sfx.play("select")
      newGame()
    end
    return
  end

  -- Il cursore si ferma ai bordi del campo
  local col, row = (cursor - 1) % lv.cols, math.floor((cursor - 1) / lv.cols)
  local before = cursor
  -- campo girato (verticale): le frecce seguono quello che si vede
  if flipped() then
    local turn = { left = "up", a = "up", right = "down", d = "down", up = "left", w = "left", down = "right", s = "right" }
    key = turn[key] or key
  end
  if key == "left" or key == "a" then col = math.max(0, col - 1)
  elseif key == "right" or key == "d" then col = math.min(lv.cols - 1, col + 1)
  elseif key == "up" or key == "w" then row = math.max(0, row - 1)
  elseif key == "down" or key == "s" then row = math.min(lv.rows - 1, row + 1)
  elseif key == "return" or key == "kpenter" or key == "space" then openCell(cursor)
  elseif key == "f" or key == "e" then flagCell(cursor)
  end
  cursor = row * lv.cols + col + 1
  if cursor ~= before then Sfx.play("move") end
end

function M.mousepressed(x, y, button, istouch)
  if mode == "demo" then return end
  if board.state ~= "play" then
    if button == 1 then Sfx.play("select"); newGame() end
    return
  end

  local i = cellAt(mouseToBoard(x, y))
  if not i then return end
  cursor = i
  if button == 1 and istouch then
    -- Dito: aspettiamo di sapere se è un tocco o un tocco lungo (update)
    press = { i = i, x = x, y = y, t = 0 }
  elseif button == 1 then
    tapCell(i)
  elseif button == 2 then
    flagCell(i)
  elseif button == 3 and (board.cells[i].open or board.cells[i].flag) then
    openCell(i)                 -- tasto centrale: accordo, come nel classico
  end
end

return M
