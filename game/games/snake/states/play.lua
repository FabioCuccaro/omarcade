-- =========================================================
-- Stato: PLAY di Snake
-- Riceve in params:
--   mode    = "walls" -> i bordi sono muri (classico)
--             "wrap"  -> si esce da un lato e si rientra dall'altro
--             "demo"  -> il computer gioca da solo (Logic.autoDir)
--   preview = solo per gli screenshot di prova ("play" | "pause" | "gameover")
--
-- Concetti chiave:
--   - le regole stanno in logic.lua; qui ci sono tempo, input, suoni e disegno
--   - il serpente si muove a passi: accumuliamo dt e, ogni volta che
--     supera l'intervallo del livello, facciamo UN passo (come il passo
--     fisso di main.lua, ma più lento e sempre più veloce)
--   - tastiera, swipe e demo chiamano tutti Logic.turn(dir)
--   - fasi della partita: "ready" (aspetta la prima direzione),
--     "run", "pause", "over"
-- =========================================================

local Registry     = require("games.snake.registry")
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
local S            = require("games.snake.settings")
local Logic        = require("games.snake.logic")
local Scores       = require("games.snake.scores")

local M = {}

-- Questa schermata ha anche il disegno verticale (vedi core/arrange.lua)
M.portrait = true

local W, H = L.FIELD_W, L.FIELD_H

-- Campo centrato nel display
local BW, BH = S.COLS * S.CELL, S.ROWS * S.CELL
local BX = math.floor((W - BW) / 2)
local BY = math.floor((H - BH) / 2)
-- Per core/arrange.lua: il rettangolo del campo e le colonne ai lati
local BOARD_RECT = { x = BX, y = BY, w = BW, h = BH }
local SIDE_W = BX

-- ---------------------------------------------------------
-- In verticale il campo 30x20 si vede "girato" (20 colonne, 30
-- righe): stessa partita e stessi record, si disegna solo trasposto
-- (x e y scambiati) e le svolte seguono quello che si vede.
-- ---------------------------------------------------------
local function flipped() return Screen.portrait end
local TALL_RECT = { x = BX, y = BY, w = BH, h = BW }
local TALL_SIDE_H = 250        -- in verticale sotto il campo stanno solo i contatori
local SHOWN_TURN = { up = "left", down = "right", left = "up", right = "down" }

-- Larghezza e altezza del campo come si vede
local function shownSize()
  if flipped() then return BH, BW end
  return BW, BH
end

local mode            -- "walls" | "wrap" | "demo"
local recordKey       -- "walls" | "wrap": in quale record finisce la partita
local game            -- lo stato di logic.lua
local phase           -- "ready" | "run" | "pause" | "over"
local clock           -- secondi accumulati verso il prossimo passo
local phaseTime       -- secondi passati nella fase attuale
local rings           -- anelli che si allargano dove si è mangiato
local gain            -- { value, t } il "+20" che sale vicino ai punti
local levelFlash      -- secondi del lampo "LEVEL 03"
local isRecord
local swipe           -- punto di partenza del trascinamento
local saving          -- false negli screenshot di prova: niente record finti

local function rng() return love.math.random() end

-- ---------------------------------------------------------
-- La nota del cibo: sale a ogni boccone su una scala pentatonica
-- (5 note per ottava: qualsiasi sequenza suona bene) e dopo due
-- ottave ricomincia. Un semitono vale 2^(1/12) nel pitch di LÖVE.
-- ---------------------------------------------------------
local PENTA = { 0, 2, 4, 7, 9 }   -- semitoni: do re mi sol la

local function noteFor(eaten)
  local k = (eaten - 1) % 10
  local semitones = 12 * math.floor(k / 5) + PENTA[k % 5 + 1]
  return 2 ^ (semitones / 12)
end

local function level()
  return Logic.level(game.eaten, S.FOOD_PER_LEVEL)
end

-- ---------------------------------------------------------
-- Nuova partita
-- ---------------------------------------------------------
local function newGame()
  game = Logic.new(S.COLS, S.ROWS, { wrap = (mode == "wrap"), len = S.START_LEN }, rng)
  phase = (mode == "demo") and "run" or "ready"
  clock, phaseTime = 0, 0
  rings, gain, levelFlash = {}, nil, 0
  isRecord = false
  swipe = nil
  print("Snake: nuova partita (" .. mode .. ")")
end

local function setPhase(p)
  phase, phaseTime = p, 0
end

-- Salva il record (non in demo e non durante gli screenshot)
local function submitScore()
  if mode ~= "demo" and saving and game.score > 0 then
    return Scores.submit(recordKey, game.score, #game.snake)
  end
  return false
end

-- ---------------------------------------------------------
-- Una svolta, da tastiera o swipe. Nella fase "ready" la prima
-- direzione fa anche partire il serpente.
-- ---------------------------------------------------------
local function steer(dir)
  if phase == "over" or phase == "pause" then return end
  if flipped() then dir = SHOWN_TURN[dir] or dir end
  local accepted = Logic.turn(game, dir)
  if phase == "ready" then
    setPhase("run")
    Sfx.play("select")
  elseif accepted then
    Sfx.play("turn")
  end
end

-- ---------------------------------------------------------
-- UN passo del serpente, con suoni ed effetti.
-- ---------------------------------------------------------
local function doStep()
  if mode == "demo" then Logic.turn(game, Logic.autoDir(game)) end

  local before = level()
  local ev, gained = Logic.step(game, rng, S.FOOD_PER_LEVEL, S.POINTS)
  if ev == "eat" or ev == "win" then
    local head = game.snake[1]
    rings[#rings + 1] = { x = head.x, y = head.y, t = 0 }
    gain = { value = gained, t = 0 }
    Sfx.play("eat", noteFor(game.eaten))
    if level() > before then
      levelFlash = 1.2
      Sfx.play("level")
    end
  end
  if ev == "die" or ev == "win" then
    setPhase("over")
    if ev == "win" then Sfx.play("win") else Sfx.play("crash"); Sfx.play("lose") end
    isRecord = submitScore()
    if isRecord then Sfx.play("record") end
    print(string.format("Snake: fine, %d punti, lunghezza %d, %d passi",
      game.score, #game.snake, game.steps))
  end
end

-- ---------------------------------------------------------
-- Solo per gli screenshot: una partita "finta" sempre uguale,
-- giocata dalla demo con un generatore di numeri fisso.
-- ---------------------------------------------------------
local function makePreview(kind)
  local gen = love.math.newRandomGenerator(7)
  local function r() return gen:random() end
  game = Logic.new(S.COLS, S.ROWS, { len = S.START_LEN }, r)
  for _ = 1, 520 do
    Logic.turn(game, Logic.autoDir(game))
    Logic.step(game, r, S.FOOD_PER_LEVEL, S.POINTS)
  end
  if kind == "gameover" then
    -- dritto finché non sbatte
    while game.alive do Logic.step(game, r, S.FOOD_PER_LEVEL, S.POINTS) end
    phase, phaseTime = "over", 10
  else
    phase, phaseTime = (kind == "pause") and "pause" or "run", 10
  end
end

-- =========================================================
-- Callback dello stato
-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "walls"
  recordKey = (mode == "wrap") and "wrap" or "walls"
  saving = not params.preview
  print("Entered state: snake play (" .. mode .. ")")
  newGame()
  if params.preview then makePreview(params.preview) end
end

function M.leave()
  -- Uscendo a metà partita il punteggio conta lo stesso per il record
  if phase ~= "over" then submitScore() end
end

function M.update(dt)
  phaseTime = phaseTime + dt
  levelFlash = math.max(0, levelFlash - dt)
  if gain then gain.t = gain.t + dt end
  for i = #rings, 1, -1 do
    rings[i].t = rings[i].t + dt
    if rings[i].t > S.EAT_TIME then table.remove(rings, i) end
  end

  if phase == "over" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame() end
    return
  end

  -- Swipe: oltre SWIPE_MIN pixel in una direzione è una svolta, e il
  -- punto di partenza si sposta lì, così si possono fare più svolte
  -- di fila senza staccare il dito (pensato per il touch)
  if swipe then
    if not Screen.down() then
      swipe = nil
    else
      local mx, my = Screen.mouse()
      local dx, dy = mx - swipe.x, my - swipe.y
      if math.max(math.abs(dx), math.abs(dy)) >= S.SWIPE_MIN then
        if math.abs(dx) > math.abs(dy) then
          steer(dx > 0 and "right" or "left")
        else
          steer(dy > 0 and "down" or "up")
        end
        swipe.x, swipe.y = mx, my
      end
    end
  end

  if phase ~= "run" then return end
  clock = clock + dt
  local interval = Logic.interval(game.eaten, S)
  while clock >= interval and phase == "run" do
    clock = clock - interval
    doStep()
    interval = Logic.interval(game.eaten, S)
  end
end

-- ---------------------------------------------------------
-- Disegno (coordinate del display, già traslate).
-- ---------------------------------------------------------

-- Angolo in alto a sinistra di una casella
local function cellXY(x, y)
  return BX + x * S.CELL, BY + y * S.CELL
end

local DOT = S.CELL - 4     -- il "punto acceso" è un po' più piccolo della casella

local function drawField()
  -- Bordo: pieno = muro; a trattini = si passa (wrap)
  love.graphics.setColor(game.wrap and Ui.C.line or Ui.C.ink)
  love.graphics.setLineWidth(game.wrap and 1 or 2)
  if game.wrap then
    local step = S.CELL
    for i = 0, S.COLS - 1 do
      local x = BX + i * step + 4
      love.graphics.line(x, BY - 3, x + step - 8, BY - 3)
      love.graphics.line(x, BY + BH + 3, x + step - 8, BY + BH + 3)
    end
    for i = 0, S.ROWS - 1 do
      local y = BY + i * step + 4
      love.graphics.line(BX - 3, y, BX - 3, y + step - 8)
      love.graphics.line(BX + BW + 3, y, BX + BW + 3, y + step - 8)
    end
  else
    love.graphics.rectangle("line", BX - 3, BY - 3, BW + 6, BH + 6, 3)
  end
  love.graphics.setLineWidth(1)

  -- Punti spenti del display, uno per casella
  love.graphics.setColor(Ui.C.line)
  for y = 0, S.ROWS - 1 do
    for x = 0, S.COLS - 1 do
      local cx, cy = cellXY(x, y)
      love.graphics.rectangle("fill", cx + S.CELL / 2 - 1, cy + S.CELL / 2 - 1, 2, 2)
    end
  end
end

local function drawFood()
  local f = game.food
  if not f then return end
  -- Il cibo "respira" (e lampeggia nella fase ready)
  if phase == "ready" and phaseTime % 0.8 > 0.55 then return end
  local k = 0.85 + 0.15 * math.sin(Ui.time * 8)
  local x, y = cellXY(f.x, f.y)
  local d = DOT * k
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", x + (S.CELL - d) / 2, y + (S.CELL - d) / 2, d, d, 2)
end

local function drawSnake()
  local n = #game.snake
  -- Fine partita: i punti si spengono uno dopo l'altro dalla testa
  local off = 0
  if phase == "over" and not game.won then
    off = math.floor(n * math.min(1, phaseTime / S.DEATH_TIME))
  end

  for i = n, 1, -1 do
    local c = game.snake[i]
    local x, y = cellXY(c.x, c.y)
    local color
    if i <= off then
      color = Ui.C.line
    elseif i == 1 then
      color = Ui.C.ink
    else
      -- il corpo sfuma appena verso la coda
      color = Ui.alpha(Ui.C.ink, 0.92 - 0.35 * (i - 1) / math.max(1, n - 1))
    end
    love.graphics.setColor(color)
    love.graphics.rectangle("fill", x + 2, y + 2, DOT, DOT, 2)

    -- Ponte verso la casella successiva, così il corpo è continuo
    -- (niente ponte se il wrap li mette ai due lati opposti del campo)
    local nx = game.snake[i - 1]
    if nx and math.abs(nx.x - c.x) + math.abs(nx.y - c.y) == 1 then
      local bx = math.min(c.x, nx.x)
      local by = math.min(c.y, nx.y)
      local px, py = cellXY(bx, by)
      if nx.x ~= c.x then
        love.graphics.rectangle("fill", px + S.CELL - 2, py + 4, 4, DOT - 4)
      else
        love.graphics.rectangle("fill", px + 4, py + S.CELL - 2, DOT - 4, 4)
      end
    end
  end

  -- Gli "occhi": due punti chiari girati nella direzione di marcia
  if off == 0 then
    local h = game.snake[1]
    local x, y = cellXY(h.x, h.y)
    local d = Logic.DIRS[game.dir]
    local cx, cy = x + S.CELL / 2 + d[1] * 2, y + S.CELL / 2 + d[2] * 2
    love.graphics.setColor(Ui.C.white)
    love.graphics.rectangle("fill", cx - 1 + d[2] * 3, cy - 1 + d[1] * 3, 2, 2)
    love.graphics.rectangle("fill", cx - 1 - d[2] * 3, cy - 1 - d[1] * 3, 2, 2)
  end

  -- Dove ha sbattuto: una crocetta arancione che lampeggia
  if phase == "over" and game.hit and phaseTime % 0.4 < 0.25 then
    local hx = math.max(-1, math.min(S.COLS, game.hit.x))
    local hy = math.max(-1, math.min(S.ROWS, game.hit.y))
    local x, y = cellXY(hx, hy)
    love.graphics.setColor(Ui.C.accent)
    love.graphics.setLineWidth(3)
    love.graphics.line(x + 3, y + 3, x + S.CELL - 3, y + S.CELL - 3)
    love.graphics.line(x + S.CELL - 3, y + 3, x + 3, y + S.CELL - 3)
    love.graphics.setLineWidth(1)
  end
end

local function drawRings()
  for _, r in ipairs(rings) do
    local u = r.t / S.EAT_TIME
    local x, y = cellXY(r.x, r.y)
    local size = S.CELL * (1 + 2 * u)
    love.graphics.setColor(Ui.alpha(Ui.C.accent, 1 - u))
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x + (S.CELL - size) / 2, y + (S.CELL - size) / 2, size, size, 3)
  end
  love.graphics.setLineWidth(1)
end

-- Velo sul campo con una scritta a punti (ready, pausa, fine, livello)
local function drawOverlay()
  -- (il campo come si vede: in verticale è girato)
  local BW, BH = shownSize()
  local function veil(a)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, a))
    love.graphics.rectangle("fill", BX, BY, BW, BH)
  end
  local cx, cy = BX + BW / 2, BY + BH / 2

  if phase == "ready" then
    Dot.drawCentered("READY", cx, cy - 70, 5, Ui.C.ink, Ui.C.ghost)
    Ui.text("ARROWS / WASD / SWIPE TO START", BX, cy + 44, Ui.C.mid, Fonts.tiny, "center", BW)
  elseif phase == "over" then
    local a = math.min(1, math.max(0, (phaseTime - S.DEATH_TIME * 0.6) / 0.4))
    if a <= 0 then return end
    veil(0.78 * a)
    local text = game.won and "FULL!" or "END"
    Dot.drawCentered(text, cx, cy - 50, 7, Ui.alpha(game.won and Ui.C.accent or Ui.C.ink, a))
    Ui.text(string.format("%d POINTS · LENGTH %d", game.score, #game.snake),
      BX, cy + 18, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", BW)
    if mode ~= "demo" then
      Ui.text("ENTER / TAP NEW GAME · ESC MENU", BX, cy + 44, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BW)
    end
  elseif levelFlash > 0 then
    local a = math.min(1, levelFlash / 0.4)
    Dot.drawCentered(string.format("LEVEL %02d", level()), cx, BY + 24, 4, Ui.alpha(Ui.C.accent, a))
  end
end

local function chipCentered(text, cx, y, active)
  local w = Fonts.width(Fonts.tiny, text) + 16
  Ui.chip(text, cx - w / 2, y, active)
end

-- Un contatore laterale: etichetta, numero a punti, nota sotto
local function drawCounter(cx, y, label, value, note)
  Ui.text(label, cx - 90, y, Ui.C.mid, Fonts.tiny, "center", 180)
  Dot.drawCentered(value, cx, y + 22, 4, Ui.C.ink, Ui.C.ghost)
  Ui.text(note, cx - 90, y + 60, Ui.C.mid, Fonts.tiny, "center", 180)
end

-- Colonne ai lati: left e right sono i loro centri (x)
local left, right = BX / 2, W - BX / 2

local function drawLeft()
  drawCounter(left, 40, "SCORE", string.format("%05d", game.score),
    string.format("LENGTH %03d", #game.snake))
  if gain and gain.t < 0.8 then
    local a = 1 - gain.t / 0.8
    Ui.text("+" .. gain.value, left - 90, 120 - gain.t * 20, Ui.alpha(Ui.C.accent, a),
      Fonts.medium, "center", 180)
  end

  -- Livello: 5 punti, uno per cibo, si accendono verso il prossimo
  Ui.text(string.format("LEVEL %02d", level()), left - 90, 160, Ui.C.ink, Fonts.small, "center", 180)
  local got = game.eaten % S.FOOD_PER_LEVEL
  for i = 1, S.FOOD_PER_LEVEL do
    love.graphics.setColor(i <= got and Ui.C.accent or Ui.C.line)
    love.graphics.rectangle("fill", left - 44 + (i - 1) * 20, 186, 8, 8, 2)
  end

  if phase == "over" then
    chipCentered(game.won and "FULL" or "END", left, 212, true)
  elseif mode == "demo" then
    chipCentered("DEMO", left, 212, false)
  elseif phase == "pause" then
    chipCentered("PAUSE", left, 212, true)
  end

  if mode ~= "demo" and not Screen.portrait then
    Ui.text(Platform.touch and "SWIPE  TURN\nPAUSE  TOP BAR" or "ARROWS / WASD  TURN\nSWIPE  TURN\nP / SPACE  PAUSE",
      left - 90, H - 66, Ui.C.mid, Fonts.tiny, "center", 180)
  end
end

local function drawRight()
  local best = Scores.best[recordKey]
  local beating = mode ~= "demo" and saving and game.score > best and game.score > 0
  drawCounter(right, 40, "RECORD", string.format("%05d", math.max(best, beating and game.score or 0)),
    beating and "BEATING IT!" or ("BEST · " .. (recordKey == "wrap" and "WRAP" or "WALLS")))
  local len = math.max(Scores.len[recordKey], beating and #game.snake or 0)
  Ui.text(string.format("LONGEST %03d", len), right - 90, 124, Ui.C.mid, Fonts.tiny, "center", 180)
  if isRecord then chipCentered("NEW RECORD", right, 150, true) end

  -- Velocità: passi al secondo
  local sps = 1 / Logic.interval(game.eaten, S)
  Ui.text("SPEED", right - 90, 190, Ui.C.mid, Fonts.tiny, "center", 180)
  Ui.text(string.format("%.1f STEP/S", sps), right - 90, 206, Ui.C.ink, Fonts.small, "center", 180)

  if mode ~= "demo" and not Screen.portrait then
    Ui.text(game.wrap and "EDGES WRAP AROUND" or "DON'T HIT THE WALLS",
      right - 90, H - 66, Ui.C.mid, Fonts.tiny, "center", 180)
    Ui.text(Platform.touch and "" or "R  NEW GAME", right - 90, H - 48, Ui.C.mid, Fonts.tiny, "center", 180)
  end
end

function M.draw()
  local chips = { { mode == "wrap" and "WRAP" or "WALLS", true } }
  if mode == "demo" then chips[#chips + 1] = { "DEMO", true } end
  -- PAUSE sempre in alto (arancione in pausa): si tocca col dito
  if mode ~= "demo" then chips[#chips + 1] = { "PAUSE", phase == "pause" } end
  Ui.header("SNAKE", chips,
    string.format("LEVEL %02d · %d POINTS", level(), game.score), phase == "run")

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  -- I tre pezzi al loro posto nel display (vedi core/arrange.lua)
  local lay = Arrange.layout(flipped() and TALL_RECT or BOARD_RECT, SIDE_W, TALL_SIDE_H)
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board")
  love.graphics.push()
  if flipped() then
    -- trasposto: il punto (BX + a, BY + b) del campo va in (BX + b, BY + a)
    love.graphics.translate(BX, BY)
    love.graphics.applyTransform(love.math.newTransform():setMatrix(
      0, 1, 0, 0,
      1, 0, 0, 0,
      0, 0, 1, 0,
      0, 0, 0, 1))
    love.graphics.translate(-BX, -BY)
  end
  drawField()
  drawFood()
  drawSnake()
  drawRings()
  love.graphics.pop()
  drawOverlay()
  Arrange.pop()
  love.graphics.pop()
  if phase == "pause" then
    Pause.draw(string.format("SNAKE · LEVEL %02d · %d POINTS", level(), game.score))
  end

  local keys
  if mode == "demo" then
    keys = { { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "ARROWS", "TURN" }, { "P", "PAUSE" }, { "R", "NEW" }, { "ESC", "MENU" } }
  end
  local lv = level()
  local sps = 1 / Logic.interval(game.eaten, S)
  Ui.footer(
    { { math.min(1, (lv - 1) / 9), "ink", "LEVEL", string.format("%02d", lv) },
      { (sps - 1 / S.BASE_STEP) / (1 / S.MIN_STEP - 1 / S.BASE_STEP), "mid", "SPEED", string.format("%04.1f", sps) },
      { #game.snake / (S.COLS * S.ROWS), "white", "LEN", string.format("%03d", #game.snake) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "SWIPE", "TURN" }, { "PAUSE", "TOP BAR" } } or nil)
end

-- Tasti -> direzioni
local KEY_DIR = {
  left = "left", a = "left", right = "right", d = "right",
  up = "up", w = "up", down = "down", s = "down",
}

local function togglePause()
  if phase == "run" then
    setPhase("pause")
    Pause.open()
    Sfx.play("select", 0.75)
  elseif phase == "pause" then
    setPhase("run")
    Sfx.play("select")
  end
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
    StateManager.switch(M, { mode = mode })
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end

  if key == "escape" then
    -- Telefono: "indietro" durante la partita prima la mette in pausa,
    -- il secondo "indietro" torna al menu (non si perde la partita per sbaglio)
    if Platform.touch and mode ~= "demo" and phase == "run" then togglePause() return end
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if mode == "demo" then return end
  if phase == "pause" and key ~= "p" then
    pauseAction(Pause.keypressed(key))
    return
  end

  if KEY_DIR[key] then
    steer(KEY_DIR[key])
  elseif key == "p" then
    togglePause()
  elseif key == "space" or key == "return" or key == "kpenter" then
    if phase == "over" then
      Sfx.play("select")
      newGame()
    elseif key == "space" then
      togglePause()
    end
  elseif key == "r" then
    if phase ~= "over" then submitScore() end
    Sfx.play("select")
    newGame()
  end
end

function M.mousepressed(x, y, button)
  -- pillola MENU (solo in pausa): come il secondo "indietro"
  if button == 1 and Ui.chipTextAt(x, y) == "MENU" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if mode == "demo" or button ~= 1 then return end
  -- La pillola PAUSE in alto (la seconda) mette e toglie la pausa
  if Ui.chipAt(x, y) == 2 then togglePause() return end
  if phase == "over" then
    if phaseTime > S.DEATH_TIME then
      Sfx.play("select")
      newGame()
    end
    return
  end
  if phase == "pause" then
    pauseAction(Pause.mousepressed(x, y))   -- RESUME / RESTART / MENU
    return
  end
  swipe = { x = x, y = y }   -- la svolta la decide update() mentre trascini
end

return M
