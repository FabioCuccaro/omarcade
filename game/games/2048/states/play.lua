-- =========================================================
-- Stato: PLAY di 2048
-- Riceve in params:
--   mode    = "play" -> giochi tu
--             "demo" -> il computer gioca da solo (Logic.bestMove)
--   preview = solo per gli screenshot di prova ("play" | "gameover")
--
-- Concetti chiave:
--   - le regole stanno in logic.lua; qui ci sono input, suoni e disegno
--   - tastiera, swipe col mouse e demo chiamano tutti la stessa
--     funzione doMove(dir)
--   - "annulla" è facilissimo: prima di ogni mossa teniamo una
--     COPIA della griglia; annullare = rimettere la copia
--   - animazione separata dalle regole: la logica sposta subito le
--     tessere e restituisce l'elenco dei movimenti (da dove, a dove);
--     la grafica usa quell'elenco per farle scivolare, poi fa
--     "gonfiare" le fusioni e crescere la tessera nuova
-- =========================================================

local Registry     = require("games.2048.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Platform     = require("core.platform")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local S            = require("games.2048.settings")
local Logic        = require("games.2048.logic")
local Scores       = require("games.2048.scores")
local Tiles        = require("games.2048.tiles")
local Arrange      = require("core.arrange")

local M = {}

-- Questa schermata ha anche il disegno verticale: core/arrange.lua
-- mette la griglia in alto e le due colonne sotto (vedi core/screen.lua)
M.portrait = true

local W, H = L.FIELD_W, L.FIELD_H

-- Griglia centrata nel display
local GRID = S.SIZE * S.TILE + (S.SIZE + 1) * S.GAP
local BX = math.floor((W - GRID) / 2)
local BY = math.floor((H - GRID) / 2)
-- Per core/arrange.lua: il rettangolo della griglia e le colonne ai lati
local BOARD_RECT = { x = BX, y = BY, w = GRID, h = GRID }
local SIDE_W = BX

local mode
local board
local undo            -- copia della griglia prima dell'ultima mossa (o nil)
local anim            -- animazione dell'ultima mossa (vedi doMove)
local over            -- true = nessuna mossa possibile
local goal            -- true = il 2048 è già stato fatto in questa partita
local goalFlash       -- secondi del lampo "2048!" (scende a 0)
local gain            -- { value, t } il "+16" che sale vicino ai punti
local bump            -- { dx, dy, t } la griglia "sbatte" se la mossa non vale
local isRecord
local endTimer
local demoTimer
local swipe           -- punto dove è iniziato il trascinamento col mouse
local undoChip        -- numero della pillola UNDO nella barra in alto
local saving          -- false negli screenshot di prova: niente record finti

-- Direzione -> spostamento di un pixel (per il "bump")
local DIR_XY = { left = { -1, 0 }, right = { 1, 0 }, up = { 0, -1 }, down = { 0, 1 } }

-- ---------------------------------------------------------
-- Casella (indice 1..16) -> angolo in alto a sinistra sul display
-- ---------------------------------------------------------
local function cellPos(i)
  local col, row = (i - 1) % S.SIZE, math.floor((i - 1) / S.SIZE)
  return BX + S.GAP + col * (S.TILE + S.GAP), BY + S.GAP + row * (S.TILE + S.GAP)
end

-- ---------------------------------------------------------
-- La nota della fusione: più grande il valore, più alta la nota.
-- 4 -> la prima nota, 8 -> la seconda, ... su una scala
-- pentatonica (5 note per ottava: suona bene qualsiasi cosa esca).
-- Il pitch di LÖVE è un moltiplicatore: 2 = un'ottava sopra,
-- e un semitono vale 2^(1/12).
-- ---------------------------------------------------------
local PENTA = { 0, 2, 4, 7, 9 }   -- semitoni: do re mi sol la

local function noteFor(value)
  local k = math.floor(math.log(value) / math.log(2) + 0.5) - 2   -- 4 -> 0, 8 -> 1...
  k = math.max(0, k)
  local semitones = 12 * math.floor(k / 5) + PENTA[k % 5 + 1]
  return 2 ^ (semitones / 12)
end

-- ---------------------------------------------------------
-- Nuova partita: griglia vuota + due tessere.
-- ---------------------------------------------------------
local function newGame()
  board = Logic.new(S.SIZE)
  local a = Logic.addRandom(board, love.math.random)
  local b = Logic.addRandom(board, love.math.random)
  undo = nil
  over, goal, isRecord = false, false, false
  goalFlash, endTimer = 0, 0
  gain, bump = nil, nil
  demoTimer = 0.6
  -- Le prime due tessere crescono come quelle nuove
  anim = { t = S.SLIDE_TIME, moves = {}, merged = {}, spawn = { [a] = true, [b] = true } }
  print("2048: nuova partita (" .. mode .. ")")
end

-- Salva il record (non in demo e non durante gli screenshot)
local function submitScore()
  if mode == "play" and saving and board.score > 0 then
    return Scores.submit(board.score, Logic.maxTile(board))
  end
  return false
end

-- ---------------------------------------------------------
-- LA mossa, usata da tastiera, mouse e demo.
-- ---------------------------------------------------------
local function doMove(dir)
  if over or not dir then return end

  local before = Logic.copy(board)
  local moves, gained = Logic.move(board, dir)
  if not moves then
    -- Niente si sposta: un piccolo urto in quella direzione
    bump = { dx = DIR_XY[dir][1], dy = DIR_XY[dir][2], t = 0 }
    Sfx.play("nope")
    return
  end
  undo = before

  -- Le fusioni: dove sono finite e qual è la più grande
  local merged, biggest = {}, 0
  for _, m in ipairs(moves) do
    if m.merge then
      merged[m.to] = true
      biggest = math.max(biggest, m.value * 2)
    end
  end

  local spawn = Logic.addRandom(board, love.math.random)
  anim = { t = 0, moves = moves, merged = merged, spawn = { [spawn] = true } }

  if biggest > 0 then
    Sfx.play("merge", noteFor(biggest))
    gain = { value = gained, t = 0 }
  else
    Sfx.play("spawn")
  end

  -- Primo 2048 della partita: campana e lampo (poi si continua)
  if not goal and Logic.maxTile(board) >= S.GOAL then
    goal = true
    goalFlash = 1.6
    Sfx.play("goal")
  end

  if not Logic.canMove(board) then
    over = true
    endTimer = 0
    Sfx.play("lose")
    isRecord = submitScore()
    if isRecord then Sfx.play("record") end
    print(string.format("2048: fine, %d punti, tessera %d, %d mosse",
      board.score, Logic.maxTile(board), board.moves))
  end
end

-- ---------------------------------------------------------
-- Annulla l'ultima mossa (una sola: poi bisogna rimuoversi).
-- ---------------------------------------------------------
local function undoMove()
  if not undo or mode ~= "play" then
    Sfx.play("nope")
    return
  end
  board = undo
  undo = nil
  over = false
  anim, gain = nil, nil
  Sfx.play("undo")
end

-- ---------------------------------------------------------
-- Solo per gli screenshot: una partita "finta" sempre uguale,
-- giocata dalla demo con un generatore di numeri fisso.
-- ---------------------------------------------------------
local function makePreview(kind)
  local rng = love.math.newRandomGenerator(2048)
  local function random() return rng:random() end
  board = Logic.new(S.SIZE)
  Logic.addRandom(board, random); Logic.addRandom(board, random)
  local steps = (kind == "play") and 400 or 100000
  for _ = 1, steps do
    local dir = Logic.bestMove(board)
    if not dir then break end
    undo = Logic.copy(board)
    Logic.move(board, dir)
    Logic.addRandom(board, random)
  end
  anim, gain = nil, nil
  over = not Logic.canMove(board)
  endTimer = 10
  goal = Logic.maxTile(board) >= S.GOAL
end

-- =========================================================
-- Callback dello stato
-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  saving = not params.preview
  print("Entered state: 2048 play (" .. mode .. ")")
  newGame()
  if params.preview then makePreview(params.preview) end
  swipe = nil
end

function M.leave()
  -- Uscendo a metà partita il punteggio conta lo stesso per il record
  if not over then submitScore() end
end

function M.update(dt)
  if anim then anim.t = anim.t + dt end
  if gain then gain.t = gain.t + dt end
  if bump then bump.t = bump.t + dt end
  goalFlash = math.max(0, goalFlash - dt)
  if over then endTimer = endTimer + dt end

  if mode == "demo" then
    if over then
      if endTimer > S.DEMO_PAUSE then newGame() end
      return
    end
    demoTimer = demoTimer - dt
    if demoTimer <= 0 then
      demoTimer = S.DEMO_DELAY
      doMove(Logic.bestMove(board))
    end
    return
  end

  -- Swipe col mouse: appena il trascinamento supera SWIPE_MIN pixel
  -- in una direzione, è una mossa (non serve lasciare il tasto)
  if swipe then
    if not Screen.down() then
      swipe = nil
    else
      local mx, my = Screen.mouse()
      local dx, dy = mx - swipe.x, my - swipe.y
      if math.max(math.abs(dx), math.abs(dy)) >= S.SWIPE_MIN then
        if math.abs(dx) > math.abs(dy) then
          doMove(dx > 0 and "right" or "left")
        else
          doMove(dy > 0 and "down" or "up")
        end
        swipe = nil
      end
    end
  end
end

-- ---------------------------------------------------------
-- Disegno (coordinate del display, già traslate).
-- ---------------------------------------------------------

-- "Ease out": parte veloce e frena alla fine, più naturale di lineare
local function easeOut(u)
  return 1 - (1 - u) * (1 - u)
end

local function drawGrid()
  -- Il fondo della griglia e le caselle vuote
  love.graphics.setColor(Ui.C.line)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", BX + 0.5, BY + 0.5, GRID - 1, GRID - 1, 5)
  for i = 1, S.SIZE * S.SIZE do
    local x, y = cellPos(i)
    Tiles.empty(x, y, S.TILE)
  end

  -- 1) Mentre scivolano: disegniamo i MOVIMENTI, non la griglia.
  --    Ogni tessera va da "from" a "to" con il valore di prima.
  if anim and anim.t < S.SLIDE_TIME then
    local u = easeOut(anim.t / S.SLIDE_TIME)
    for _, m in ipairs(anim.moves) do
      local x1, y1 = cellPos(m.from)
      local x2, y2 = cellPos(m.to)
      Tiles.tile(x1 + (x2 - x1) * u, y1 + (y2 - y1) * u, S.TILE, m.value)
    end
    return
  end

  -- 2) Dopo: la griglia vera, con le fusioni che si gonfiano
  --    e la tessera nuova che cresce da zero.
  local after = anim and (anim.t - S.SLIDE_TIME) or 99
  for i, v in ipairs(board.cells) do
    if v > 0 then
      local scale = 1
      if anim and anim.merged[i] and after < S.POP_TIME then
        scale = 1 + 0.14 * math.sin(math.pi * after / S.POP_TIME)
      elseif anim and anim.spawn[i] then
        scale = easeOut(math.min(1, after / S.SPAWN_TIME))
      end
      if scale > 0 then
        local x, y = cellPos(i)
        Tiles.tile(x, y, S.TILE, v, scale)
      end
    end
  end
end

-- Fine partita o 2048: un velo sul display con una scritta a punti
local function drawOverlay()
  local text, alpha, color
  if over then
    text, alpha, color = "END", math.min(1, endTimer / 0.4), Ui.C.ink
  elseif goalFlash > 0 then
    text, alpha, color = "2048!", math.min(1, goalFlash / 0.4), Ui.C.accent
  else
    return
  end
  love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.78 * alpha))
  love.graphics.rectangle("fill", BX, BY, GRID, GRID, 5)
  Dot.drawCentered(text, BX + GRID / 2, BY + GRID / 2 - 40, 7, Ui.alpha(color, alpha))
  if over then
    Ui.text(string.format("%d POINTS · %d MOVES", board.score, board.moves),
      BX, BY + GRID / 2 + 30, Ui.alpha(Ui.C.ink, alpha), Fonts.small, "center", GRID)
    if mode ~= "demo" then
      local again = Platform.touch and "TAP NEW GAME" or "ENTER NEW GAME"
      Ui.text(undo and again .. (Platform.touch and " · UNDO ON TOP" or " · U UNDO") or again,
        BX, BY + GRID / 2 + 56, Ui.alpha(Ui.C.mid, alpha), Fonts.tiny, "center", GRID)
    end
  end
end

local function chipCentered(text, cx, y, active)
  local w = Fonts.width(Fonts.tiny, text) + 16
  Ui.chip(text, cx - w / 2, y, active)
end

-- Un contatore laterale: etichetta, numero a punti, nota sotto
local function drawCounter(cx, label, value, note)
  Ui.text(label, cx - 90, 40, Ui.C.mid, Fonts.tiny, "center", 180)
  Dot.drawCentered(value, cx, 62, 4, Ui.C.ink, Ui.C.ghost)
  Ui.text(note, cx - 90, 100, Ui.C.mid, Fonts.tiny, "center", 180)
end

-- Colonne ai lati: left e right sono i loro centri (x)
local left, right = BX / 2, W - BX / 2

local function drawLeft()
  -- Sinistra: punti e mosse, più il "+N" dell'ultima fusione
  drawCounter(left, "SCORE", string.format("%06d", board.score),
    string.format("MOVES %04d", board.moves))
  if gain and gain.t < 0.8 then
    local a = 1 - gain.t / 0.8
    Ui.text("+" .. gain.value, left - 90, 120 - gain.t * 20, Ui.alpha(Ui.C.accent, a),
      Fonts.medium, "center", 180)
  end

  -- Esito e stato
  if over then
    chipCentered("END", left, 160, true)
  elseif mode == "demo" then
    chipCentered("DEMO", left, 160, false)
  end
  if goal then chipCentered("2048 DONE", left, 186, true) end

  -- Promemoria
  if mode ~= "demo" then
    chipCentered(undo and (Platform.touch and "UNDO ON TOP" or "U  UNDO") or "UNDO ---", left, H - 96, undo ~= nil)
    Ui.text(Platform.touch and "SWIPE  MOVE\nUNDO  TOP BAR" or "ARROWS / WASD  MOVE\nDRAG  MOVE\nR  NEW GAME",
      left - 90, H - 66, Ui.C.mid, Fonts.tiny, "center", 180)
  end
end

local function drawRight()
  -- Destra: record (se lo stai battendo, sale con te) e tessera più grande
  local best = math.max(Scores.best, mode == "play" and board.score or 0)
  drawCounter(right, "RECORD", string.format("%06d", best),
    (mode == "play" and board.score > Scores.best and board.score > 0) and "BEATING IT!" or "BEST SCORE")
  local top = Logic.maxTile(board)
  Ui.text("MAX TILE", right - 90, 132, Ui.C.mid, Fonts.tiny, "center", 180)
  Tiles.tile(right - 24, 152, 48, top)
  if isRecord then chipCentered("NEW RECORD", right, 214, true) end
end

function M.draw()
  local chips = { { "4X4", true } }
  if mode == "demo" then chips[#chips + 1] = { "DEMO", true } end
  if goal then chips[#chips + 1] = { "2048", true } end
  -- UNDO in alto: si tocca col dito (arancione se c'è una mossa da annullare)
  undoChip = nil
  if mode == "play" then
    chips[#chips + 1] = { "UNDO", undo ~= nil }
    undoChip = #chips
  end
  Ui.header("2048", chips, string.format("%d POINTS", board.score), not over)

  Ui.panel()
  love.graphics.push()
  -- Mossa non valida: la griglia "sbatte" di qualche pixel
  local ox, oy = 0, 0
  if bump and bump.t < 0.12 then
    local k = math.sin(math.pi * bump.t / 0.12) * 4
    ox, oy = bump.dx * k, bump.dy * k
  end
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  -- I tre pezzi al loro posto nel display (vedi core/arrange.lua)
  local lay = Arrange.layout(BOARD_RECT, SIDE_W)
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  love.graphics.translate(ox, oy)
  Arrange.push(lay, "board")
  drawGrid()
  drawOverlay()
  Arrange.pop()
  love.graphics.pop()

  local keys
  if mode == "demo" then
    keys = { { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "ARROWS", "MOVE" }, { "U", "UNDO" }, { "R", "NEW" }, { "ESC", "MENU" } }
  end
  local top = Logic.maxTile(board)
  Ui.footer(
    { { math.log(math.max(2, top)) / math.log(S.GOAL), "ink", "MAX", tostring(top) },
      { (board.moves % 100) / 100, "mid", "MOVES", string.format("%03d", math.min(999, board.moves)) },
      { undo and 1 or 0, "white", "UNDO", undo and "01" or "00" },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "SWIPE", "MOVE" }, { "UNDO", "TOP BAR" } } or nil)
end

-- Tasti -> direzioni
local KEY_DIR = {
  left = "left", a = "left", right = "right", d = "right",
  up = "up", w = "up", down = "down", s = "down",
}

function M.keypressed(key)
  if Ui.volumeKey(key) then return end

  if key == "escape" then
    if not Ui.backAgain(mode == "play" and not over and board.moves > 0) then return end   -- telefono: serve un secondo "indietro"
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if mode == "demo" then return end

  if KEY_DIR[key] then
    doMove(KEY_DIR[key])
  elseif key == "u" or key == "z" or key == "backspace" then
    undoMove()
  elseif key == "r" then
    submitScore()
    Sfx.play("select")
    newGame()
  elseif over and (key == "return" or key == "kpenter" or key == "space") then
    Sfx.play("select")
    newGame()
  end
end

function M.mousepressed(x, y, button)
  if mode == "demo" or button ~= 1 then return end
  if undoChip and Ui.chipAt(x, y) == undoChip then undoMove() return end
  if over then
    Sfx.play("select")
    newGame()
    return
  end
  swipe = { x = x, y = y }   -- la mossa la decide update() mentre trascini
end

return M
