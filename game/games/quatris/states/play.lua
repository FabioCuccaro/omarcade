-- =========================================================
-- Stato: PLAY di Quatris
-- Riceve in params:
--   mode    = "marathon" -> si gioca, sempre più veloce ogni 10 righe
--             "demo"     -> il computer gioca da solo (Logic.plan)
--   level   = livello di partenza (dal menu)
--   preview = solo per gli screenshot di prova ("play" | "pause" | "gameover")
--
-- Concetti chiave:
--   - le regole (e il tempo della gravità) stanno in logic.lua; qui
--     ci sono input, suoni, effetti e disegno
--   - fasi della partita: "ready" (un attimo prima di partire),
--     "run", "clear" (le righe piene si spengono), "pause", "over"
--   - tastiera con DAS/ARR: tieni premuto ← e dopo un attimo il pezzo
--     "scivola" da solo di una colonna ogni ARR secondi
--   - touch / mouse: trascina per spostare, tocca per ruotare,
--     trascina giù per la caduta veloce, "lancia" giù per quella secca,
--     tocca il riquadro HOLD per metterlo da parte
--   - in verticale (telefono dritto) il pozzo sta in alto, grande,
--     e HOLD / NEXT / punti stanno sotto, in due colonne
--   - la pausa è quella comune a tutti i giochi (core/pause.lua)
-- =========================================================

local Registry     = require("games.quatris.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Platform     = require("core.platform")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local Arrange      = require("core.arrange")
local Pause        = require("core.pause")
local S            = require("games.quatris.settings")
local Logic        = require("games.quatris.logic")
local Tiles        = require("games.quatris.tiles")
local Scores       = require("games.quatris.scores")

local M = {}

-- Questa schermata ha anche il disegno verticale (vedi core/screen.lua)
M.portrait = true

-- Misure del disegno ORIZZONTALE (lette all'avvio, quando la tela è
-- 960x540). Il pozzo usa queste coordinate anche in verticale: lì
-- viene solo spostato e ingrandito (vedi layout()).
local W, H = L.FIELD_W, L.FIELD_H
local C = S.CELL

-- Pozzo centrato nel display
local BW, BH = S.COLS * C, S.ROWS * C
local BX = math.floor((W - BW) / 2)
local BY = math.floor((H - BH) / 2)
-- Per core/arrange.lua: il rettangolo del pozzo e le colonne ai lati
local BOARD_RECT = { x = BX, y = BY, w = BW, h = BH }
local SIDE_W = 240
local LC, RC = SIDE_W / 2, W - SIDE_W / 2     -- centri delle due colonne

-- Riquadri di HOLD e del primo NEXT (coordinate della loro colonna)
local HOLD_BOX = { x = LC - 60, y = 34, w = 120, h = 60 }
local NEXT_BOX = { x = RC - 60, y = 34, w = 120, h = 60 }

local mode, startLevel
local game            -- lo stato di logic.lua
local phase           -- "ready" | "run" | "clear" | "pause" | "over"
local phaseTime       -- secondi passati nella fase attuale
local pausedFrom      -- la fase da riprendere dopo la pausa
local held            -- tasto ←/→ tenuto premuto: { dir, t, rep }
local touch           -- trascinamento in corso (mouse o dito)
local touchSoft       -- caduta veloce dal touch
local plan, demoClock -- la demo: il piano per il pezzo e il suo ritmo
local label           -- { text, sub, t } la scritta "QUATRIS" sul pozzo
local gain            -- { value, t } il "+800" che sale vicino ai punti
local trail           -- scia della caduta secca
local flash           -- caselle appena bloccate (brillano un attimo)
local bump            -- il pozzo "sussulta" alla caduta secca
local levelFlash
local isRecord
local saving          -- false negli screenshot di prova: niente record finti

local function rng() return love.math.random() end

local function opts()
  return { cols = S.COLS, rows = S.ROWS, hidden = S.HIDDEN, level = startLevel,
           lockDelay = S.LOCK_DELAY, maxResets = S.MAX_RESETS, softStep = S.SOFT_STEP,
           linesPerLevel = S.LINES_PER_LEVEL, preview = S.NEXT_COUNT }
end

local function setPhase(p)
  phase, phaseTime = p, 0
end

-- ---------------------------------------------------------
-- Nuova partita
-- ---------------------------------------------------------
local function newGame()
  game = Logic.new(opts(), rng)
  setPhase(mode == "demo" and "run" or "ready")
  held, touch, touchSoft = nil, nil, false
  plan, demoClock = nil, 0
  label, gain, trail, flash = nil, nil, nil, nil
  bump, levelFlash = 0, 0
  isRecord = false
  print("Quatris: nuova partita (" .. mode .. ", livello " .. startLevel .. ")")
end

-- Salva il record (non in demo e non durante gli screenshot)
local function submitScore()
  if mode ~= "demo" and saving and game.score > 0 then
    return Scores.submit(game.score, game.lines, game.level)
  end
  return false
end

local function gameOver()
  setPhase("over")
  held, touch, touchSoft = nil, nil, false
  Sfx.play("q_over")
  Sfx.play("lose")
  isRecord = submitScore()
  if isRecord then Sfx.play("q_record") end
  print(string.format("Quatris: fine, %d punti, %d righe, livello %d, %d pezzi",
    game.score, game.lines, game.level, game.pieces))
end

-- ---------------------------------------------------------
-- Il pezzo si è bloccato: suoni, scritte, righe da animare.
-- res = il riassunto di Logic.lock / Logic.hardDrop
-- ---------------------------------------------------------
local function locked(res, cells, hard)
  flash = { cells = cells, t = 0 }
  Sfx.play(hard and "q_drop" or "q_lock")
  if res.lines > 0 then
    Sfx.play(res.lines == 4 and "q_quatris" or ("q_line" .. res.lines))
    local sub = nil
    if res.b2b then sub = "BACK TO BACK" elseif res.combo > 0 then sub = "COMBO " .. res.combo end
    label = { text = res.name, sub = sub, t = 0, big = res.lines == 4 }
    gain = { value = res.points, t = 0 }
    if res.levelUp then
      levelFlash = 1.4
      Sfx.play("q_level")
    end
    setPhase("clear")
  elseif res.over then
    gameOver()
  elseif not Logic.finish(game) then
    gameOver()
  end
  plan = nil
end

local function hardDrop()
  if not game.piece then return end
  local before = Logic.pieceCells(game)
  local res = Logic.hardDrop(game)
  if not res then return end
  local cells = {}
  for i, c in ipairs(before) do cells[i] = { c[1], c[2] + res.dropped } end
  trail = { cells = before, d = res.dropped, t = 0 }
  if res.dropped > 0 then bump = 1 end
  locked(res, cells, true)
end

-- Mosse del giocatore (tastiera e touch), con il loro suono
local function move(dx)
  if Logic.move(game, dx) then Sfx.play("q_move") return true end
  return false
end

local function rotate(dir)
  if Logic.rotate(game, dir) then Sfx.play("q_rotate", dir < 0 and 0.84 or 1) end
end

local function hold()
  if Logic.hold(game) then
    Sfx.play("q_hold")
    plan = nil
  else
    Sfx.play("select", 0.5)
  end
end

local function canPlay()
  return phase == "run" and mode ~= "demo" and game.piece ~= nil
end

local function togglePause()
  if phase == "pause" then
    setPhase(pausedFrom)
    Sfx.play("select")
  elseif phase == "run" or phase == "clear" or phase == "ready" then
    pausedFrom = phase
    setPhase("pause")
    held, touch, touchSoft = nil, nil, false
    Pause.open()
    Sfx.play("select", 0.75)
  end
end

-- ---------------------------------------------------------
-- Solo per gli screenshot: una partita "finta" sempre uguale.
-- ---------------------------------------------------------
local function makePreview(kind)
  local gen = love.math.newRandomGenerator(11)
  local function r() return gen:random() end
  game = Logic.new(opts(), r)
  if kind == "gameover" then
    -- pezzi messi a caso finché il pozzo non si riempie
    while not game.over do
      for _ = 1, math.floor(r() * 4) do Logic.rotate(game, 1) end
      local dx = math.floor(r() * 9) - 4
      for _ = 1, math.abs(dx) do Logic.move(game, dx > 0 and 1 or -1) end
      Logic.hardDrop(game)
      Logic.finish(game)
    end
    phase, phaseTime = "over", 10
    return
  end
  -- la demo gioca 120 pezzi, poi si lascia il pezzo a mezz'aria
  for _ = 1, 120 do
    local p = Logic.plan(game)
    local act
    repeat
      act = Logic.autoStep(game, p)
      if act == "hold" then p = Logic.plan(game) end
    until act == "drop"
    Logic.hardDrop(game)
    Logic.finish(game)
  end
  -- e un po' di "sporco" in fondo, perché si veda un pozzo vero
  if not game.hold then Logic.hold(game) end
  game.canHold = true
  Logic.rotate(game, 1)
  Logic.move(game, 1)
  game.piece.y = game.piece.y + 5
  phase, phaseTime = (kind == "pause") and "pause" or "run", 10
  pausedFrom = "run"
  if kind == "pause" then Pause.open() end
end

-- =========================================================
-- Callback dello stato
-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "marathon"
  startLevel = params.level or 1
  saving = not params.preview
  print("Entered state: quatris play (" .. mode .. ")")
  newGame()
  if params.preview then makePreview(params.preview) end
end

function M.leave()
  -- Uscendo a metà partita il punteggio conta lo stesso per il record
  if phase ~= "over" then submitScore() end
end

-- ---------------------------------------------------------
-- Dove va il pozzo. In orizzontale ci pensa core/arrange.lua
-- (colonne ai lati, o sopra/sotto). In verticale: pozzo in alto,
-- largo quasi quanto il display, e sotto lo spazio INFO_H per
-- HOLD, NEXT e i punti. lay.info = angolo di quella zona.
-- Coordinate del display (come quelle di Arrange).
-- ---------------------------------------------------------
local INFO_H = 196

local function layout()
  if not Screen.portrait then return Arrange.layout(BOARD_RECT, SIDE_W) end
  local fx, fy, fw, fh = Screen.field()
  local px, py = fx - L.FIELD_X, fy - L.FIELD_Y
  local areaH = fh - INFO_H - 24
  local z = math.min((fw - 48) / (BW + 8), areaH / (BH + 8), 3)
  local lay = { board = BOARD_RECT, zoom = z, tall = true }
  lay.bx = px + (fw - BW * z) / 2
  lay.by = py + 20 + math.max(0, (areaH - (BH + 8) * z) / 2)
  local infoY = lay.by + BH * z + 20
  lay.info = { x = px + 16, y = infoY, w = fw - 32 }
  -- le due colonne: HOLD + SCORE a sinistra, NEXT + RECORD a destra
  local cw = (lay.info.w - 16) / 2
  lay.hold = { x = lay.info.x, y = infoY + 18, w = cw, h = 60 }
  lay.next = { x = lay.info.x + cw + 16, y = infoY + 18, w = cw, h = 60 }
  return lay
end

-- Tasti tenuti premuti per ← e →
local function dirDown(dir)
  if dir < 0 then return love.keyboard.isDown("left", "a") end
  return love.keyboard.isDown("right", "d")
end

-- Ripetizione automatica di ← / → (DAS / ARR)
local function updateHeld(dt)
  if not held then return end
  if not dirDown(held.dir) then
    -- lasciato: se l'altra direzione è ancora giù, riparte quella
    if dirDown(-held.dir) then held = { dir = -held.dir, t = 0, rep = 0 } else held = nil end
    return
  end
  held.t = held.t + dt
  if held.t >= S.DAS then
    held.rep = held.rep + dt
    while held.rep >= S.ARR do
      held.rep = held.rep - S.ARR
      if not move(held.dir) then held.rep = 0 break end
    end
  end
end

-- Trascinamento: colonne in orizzontale, caduta in verticale.
-- Lavora in "caselle", così vale a qualunque ingrandimento.
local function updateTouch(dt)
  if not touch then return end
  local mx, my = Screen.mouse()
  local z = layout().zoom
  local dx, dy = (mx - touch.x) / z, (my - touch.y) / z
  touch.t = touch.t + dt
  touch.far = touch.far or (math.abs(dx) > S.TAP_MAX or math.abs(dy) > S.TAP_MAX)

  if not Screen.down() then
    -- dito alzato: tocco breve = ruota, lancio verso il basso = caduta secca
    if canPlay() then
      if not touch.far and touch.t < S.TAP_TIME then
        rotate(1)
      elseif dy > S.FLICK_MIN * C and touch.t < S.FLICK_TIME + 0.15 and touch.cols == 0 then
        hardDrop()
      end
    end
    touch, touchSoft = nil, false
    return
  end
  if not canPlay() then return end

  -- una colonna ogni CELL pixel di trascinamento
  local cols = (dx >= 0) and math.floor(dx / C) or -math.floor(-dx / C)
  while touch.cols ~= cols do
    local step = (cols > touch.cols) and 1 or -1
    if not move(step) then break end
    touch.cols = touch.cols + step
  end
  if touch.cols ~= cols then touch.cols = cols end
  -- trascinamento lento verso il basso = caduta veloce
  touchSoft = touch.t > S.FLICK_TIME and dy > 1.5 * C and math.abs(dx) < 2 * C
end

-- La demo: una mossa ogni DEMO_STEP secondi verso il piano
local function updateDemo(dt)
  demoClock = demoClock + dt
  while demoClock >= S.DEMO_STEP and phase == "run" and game.piece do
    demoClock = demoClock - S.DEMO_STEP
    if not plan then plan = Logic.plan(game) end
    local act = Logic.autoStep(game, plan)
    if act == "hold" then
      Sfx.play("q_hold")
      plan = Logic.plan(game)
    elseif act == "drop" then
      hardDrop()
      demoClock = -S.DEMO_REST         -- una pausa dopo ogni pezzo
    end
  end
end

function M.update(dt)
  phaseTime = phaseTime + dt
  levelFlash = math.max(0, levelFlash - dt)
  bump = math.max(0, bump - dt * 8)
  -- (gli effetti possono essere nil: niente ipairs, che si ferma al primo nil)
  if label then label.t = label.t + dt end
  if gain then gain.t = gain.t + dt end
  if trail then trail.t = trail.t + dt end
  if flash then flash.t = flash.t + dt end
  if label and label.t > 1.3 then label = nil end
  if trail and trail.t > 0.2 then trail = nil end
  if flash and flash.t > 0.2 then flash = nil end

  if phase == "pause" then return end
  if phase == "over" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame() end
    return
  end
  if phase == "ready" then
    if phaseTime >= S.READY_TIME then setPhase("run") end
    updateTouch(dt)
    return
  end
  if phase == "clear" then
    if phaseTime >= S.CLEAR_TIME then
      if Logic.finish(game) then setPhase("run") else gameOver() end
    end
    return
  end

  -- phase == "run"
  if mode == "demo" then
    updateDemo(dt)
    return
  end
  updateHeld(dt)
  updateTouch(dt)
  if phase ~= "run" or not game.piece then return end
  local soft = love.keyboard.isDown("down", "s") or touchSoft
  local before = Logic.pieceCells(game)
  local res = Logic.tick(game, dt, soft)
  if res then locked(res, before, false) end
end

-- ---------------------------------------------------------
-- Disegno (coordinate del display, già traslate).
-- ---------------------------------------------------------

-- Angolo in alto a sinistra della casella (x, y) del pozzo
-- (y della griglia, comprese le righe nascoste)
local function cellXY(x, y)
  return BX + (x - 1) * C, BY + (y - S.HIDDEN - 1) * C
end

local function drawWell()
  -- Bordo: le pareti del pozzo
  love.graphics.setColor(Ui.C.ink)
  love.graphics.setLineWidth(2)
  love.graphics.rectangle("line", BX - 3, BY - 3, BW + 6, BH + 6, 3)
  love.graphics.setLineWidth(1)

  -- Punti spenti del display, uno per casella
  love.graphics.setColor(Ui.C.line)
  for y = 0, S.ROWS - 1 do
    for x = 0, S.COLS - 1 do
      love.graphics.rectangle("fill", BX + x * C + C / 2 - 1, BY + y * C + C / 2 - 1, 2, 2)
    end
  end
end

local function drawStack()
  local clearing = {}
  if phase == "clear" and game.clearing then
    for _, y in ipairs(game.clearing) do clearing[y] = true end
  end
  -- Fine partita: le righe si spengono dal basso verso l'alto
  local offFrom = math.huge
  if phase == "over" then
    local k = math.min(1, phaseTime / S.OVER_TIME)
    offFrom = S.HIDDEN + S.ROWS + 1 - math.floor(k * S.ROWS)
  end
  local u = math.min(1, phaseTime / S.CLEAR_TIME)

  for y = S.HIDDEN + 1, S.HIDDEN + S.ROWS do
    local row = game.grid[y]
    for x = 1, S.COLS do
      local kind = row[x]
      if kind then
        local px, py = cellXY(x, y)
        if clearing[y] then
          -- riga piena: lampo bianco, poi si spegne dal centro ai lati
          local dist = math.abs(x - (S.COLS + 1) / 2) / (S.COLS / 2)
          if dist >= u then
            if u < 0.35 then
              love.graphics.setColor(Ui.C.accent)
              love.graphics.rectangle("fill", px + 1, py + 1, C - 2, C - 2, 2)
            else
              Tiles.cell(px, py, C, kind, 1, Ui.C.ink)
            end
          end
        elseif y >= offFrom then
          Tiles.cell(px, py, C, kind, 1, Ui.C.line)
        else
          Tiles.cell(px, py, C, kind)
        end
      end
    end
  end
end

local function drawPiece()
  local p = game.piece
  if not p or phase == "over" then return end
  -- fantasma
  local d = Logic.dropDistance(game)
  if d > 0 then
    for _, c in ipairs(Logic.pieceCells(game)) do
      if c[2] + d > S.HIDDEN then
        local x, y = cellXY(c[1], c[2] + d)
        Tiles.ghost(x, y, C)
      end
    end
  end
  -- il pezzo: appoggiato, "sbiadisce" un poco mentre scade il lock delay
  local a = 1
  if Logic.onGround(game) then a = 1 - 0.45 * math.min(1, game.lockClock / S.LOCK_DELAY) end
  for _, c in ipairs(Logic.pieceCells(game)) do
    if c[2] > S.HIDDEN then
      local x, y = cellXY(c[1], c[2])
      Tiles.cell(x, y, C, p.kind, a)
    end
  end
end

local function drawEffects()
  -- scia della caduta secca: colonne che sfumano dall'alto in basso
  if trail and trail.d > 0 then
    local a = 0.35 * (1 - trail.t / 0.2)
    local cols = {}
    for _, c in ipairs(trail.cells) do
      local col = cols[c[1]]
      if not col or c[2] < col then cols[c[1]] = c[2] end
    end
    love.graphics.setColor(Ui.alpha(Ui.C.mid, a))
    for x, top in pairs(cols) do
      local y0 = math.max(S.HIDDEN + 1, top)
      local px, py = cellXY(x, y0)
      local _, py2 = cellXY(x, top + trail.d)
      if py2 > py then love.graphics.rectangle("fill", px + 4, py, C - 8, py2 - py) end
    end
  end
  -- caselle appena bloccate: un contorno arancione che svanisce
  if flash then
    local a = 1 - flash.t / 0.2
    love.graphics.setColor(Ui.alpha(Ui.C.white, a * 0.8))
    for _, c in ipairs(flash.cells) do
      if c[2] > S.HIDDEN then
        local x, y = cellXY(c[1], c[2])
        love.graphics.rectangle("fill", x + 4, y + 4, C - 8, C - 8, 1)
      end
    end
  end
end

-- Scritte a punti sopra il pozzo
local function drawOverlay()
  local function veil(a)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, a))
    love.graphics.rectangle("fill", BX, BY, BW, BH)
  end
  local cx, cy = BX + BW / 2, BY + BH / 2

  if phase == "ready" then
    local text = (phaseTime > S.READY_TIME - 0.3) and "GO!" or "READY"
    veil(0.6)
    Dot.drawCentered(text, cx, cy - 30, 4, Ui.C.ink, Ui.C.ghost)
    Ui.text("LEVEL " .. string.format("%02d", game.level), BX, cy + 10, Ui.C.mid, Fonts.tiny, "center", BW)
  elseif phase == "over" then
    local a = math.min(1, math.max(0, (phaseTime - S.OVER_TIME * 0.8) / 0.4))
    if a <= 0 then return end
    veil(0.85 * a)
    Dot.drawCentered("END", cx, cy - 60, 6, Ui.alpha(Ui.C.ink, a))
    Ui.text(string.format("%d POINTS\n%d LINES\nLEVEL %02d", game.score, game.lines, game.level),
      BX, cy - 4, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", BW)
    if isRecord then
      Ui.text("NEW RECORD", BX, cy + 56, Ui.alpha(Ui.C.accent, a), Fonts.small, "center", BW)
    end
    if mode ~= "demo" then
      Ui.text(Platform.touch and "TAP\nNEW GAME" or "ENTER / TAP\nNEW GAME", BX, cy + 86, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BW)
    end
  end

  -- "QUATRIS!", "DOUBLE"... sul pozzo, sale e svanisce
  if label and phase ~= "over" and phase ~= "pause" then
    local a = math.min(1, (1.3 - label.t) / 0.4)
    local y = BY + 70 - label.t * 14
    local pitch = label.big and 3 or 2.5
    local color = label.big and Ui.C.accent or Ui.C.ink
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.75 * a))
    love.graphics.rectangle("fill", BX + 4, y - 6, BW - 8, label.sub and 42 or 30, 3)
    Dot.drawCentered(label.text, cx, y, pitch, Ui.alpha(color, a))
    if label.sub then
      Ui.text(label.sub, BX, y + 22, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BW)
    end
  end
  if levelFlash > 0 and phase ~= "pause" then
    local a = math.min(1, levelFlash / 0.4)
    Dot.drawCentered(string.format("LEVEL %02d", game.level), cx, BY + BH - 40, 2.5, Ui.alpha(Ui.C.accent, a))
  end
end

local function chipCentered(text, cx, y, active)
  local w = Fonts.width(Fonts.tiny, text) + 16
  Ui.chip(text, cx - w / 2, y, active)
end

-- Un riquadro con un pezzo dentro (HOLD e NEXT)
local function drawBox(b, kind, size, dim)
  love.graphics.setColor(Ui.C.white)
  love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 4)
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("line", b.x + 0.5, b.y + 0.5, b.w - 1, b.h - 1, 4)
  if kind then Tiles.piece(kind, b.x, b.y, b.w, b.h, size, dim and 0.3 or 1) end
end

-- Un contatore: etichetta, numero a punti, nota sotto
local function drawCounter(cx, y, label_, value, note)
  Ui.text(label_, cx - 90, y, Ui.C.mid, Fonts.tiny, "center", 180)
  Dot.drawCentered(value, cx, y + 20, 3, Ui.C.ink, Ui.C.ghost)
  if note then Ui.text(note, cx - 90, y + 46, Ui.C.mid, Fonts.tiny, "center", 180) end
end

local function drawLeft()
  Ui.text("HOLD", LC - 90, 16, Ui.C.mid, Fonts.tiny, "center", 180)
  drawBox(HOLD_BOX, game.hold, 14, not game.canHold)

  drawCounter(LC, 112, "SCORE", string.format("%06d", math.min(999999, game.score)))
  if gain and gain.t < 0.8 then
    local a = 1 - gain.t / 0.8
    Ui.text("+" .. gain.value, LC - 90, 160 - gain.t * 20, Ui.alpha(Ui.C.accent, a), Fonts.medium, "center", 180)
  end

  -- Livello: 10 punti, uno per riga, si accendono verso il prossimo
  Ui.text(string.format("LEVEL %02d", game.level), LC - 90, 186, Ui.C.ink, Fonts.small, "center", 180)
  local got = game.lines % S.LINES_PER_LEVEL
  for i = 1, S.LINES_PER_LEVEL do
    love.graphics.setColor(i <= got and Ui.C.accent or Ui.C.line)
    love.graphics.rectangle("fill", LC - 67 + (i - 1) * 14, 210, 8, 8, 2)
  end
  Ui.text(string.format("LINES %03d", game.lines), LC - 90, 226, Ui.C.mid, Fonts.tiny, "center", 180)

  if phase == "over" then
    chipCentered("END", LC, 250, true)
  elseif mode == "demo" then
    chipCentered("DEMO", LC, 250, false)
  elseif phase == "pause" then
    chipCentered("PAUSE", LC, 250, true)
  end

  if mode ~= "demo" then
    Ui.text(Platform.touch and "TAP THE BOX ABOVE\nTO HOLD A PIECE" or "←/→ MOVE  ↓ SOFT\n↑/X ROTATE  Z BACK\nSPACE DROP  C HOLD",
      LC - 100, H - 62, Ui.C.mid, Fonts.tiny, "center", 200)
  end
end

local function drawRight()
  Ui.text("NEXT", RC - 90, 16, Ui.C.mid, Fonts.tiny, "center", 180)
  local hidden = phase == "pause"      -- in pausa niente sbirciate
  drawBox(NEXT_BOX, not hidden and game.queue[1] or nil, 14)
  for i = 2, S.NEXT_COUNT do
    if not hidden and game.queue[i] then
      Tiles.piece(game.queue[i], RC - 40, 100 + (i - 2) * 30, 80, 26, 9, 1 - (i - 2) * 0.25)
    end
  end

  local best = Scores.best
  local beating = mode ~= "demo" and saving and game.score > best and game.score > 0
  drawCounter(RC, 170, "RECORD", string.format("%06d", math.min(999999, math.max(best, beating and game.score or 0))),
    beating and "BEATING IT!" or string.format("LINES %03d · LV %02d", Scores.lines, Scores.level))
  if isRecord then chipCentered("NEW RECORD", RC, 236, true) end

  if mode ~= "demo" then
    Ui.text(Platform.touch and "TAP ROTATE · DRAG MOVE\nFLICK DOWN  DROP\nPAUSE  TOP BAR"
      or "TAP ROTATE · DRAG MOVE\nFLICK DOWN  DROP\nP PAUSE  R NEW GAME",
      RC - 100, H - 62, Ui.C.mid, Fonts.tiny, "center", 200)
  end
end

-- ---------------------------------------------------------
-- In verticale: la zona sotto il pozzo, in coordinate del display.
--   HOLD · TAP   |  NEXT
--   [ pezzo ]    |  [ pezzo · due piccoli ]
--   SCORE        |  RECORD
--   ...e sotto, i 10 punti del livello
-- ---------------------------------------------------------
local function drawInfoTall(lay)
  local h, n = lay.hold, lay.next
  local lc, rc = h.x + h.w / 2, n.x + n.w / 2
  Ui.text(mode == "demo" and "HOLD" or "HOLD · TAP", h.x, h.y - 18, Ui.C.mid, Fonts.tiny, "center", h.w)
  drawBox(h, game.hold, 14, not game.canHold)
  Ui.text("NEXT", n.x, n.y - 18, Ui.C.mid, Fonts.tiny, "center", n.w)
  local hidden = phase == "pause"
  drawBox({ x = n.x, y = n.y, w = n.w * 0.6, h = n.h }, not hidden and game.queue[1] or nil, 14)
  love.graphics.setColor(Ui.C.white)
  love.graphics.rectangle("fill", n.x + n.w * 0.6 - 4, n.y + 0.5, n.w * 0.4 + 4, n.h - 1, 4)
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("line", n.x + 0.5, n.y + 0.5, n.w - 1, n.h - 1, 4)
  love.graphics.line(n.x + n.w * 0.6, n.y + 8, n.x + n.w * 0.6, n.y + n.h - 8)
  for i = 2, S.NEXT_COUNT do
    if not hidden and game.queue[i] then
      local sh = (n.h - 8) / (S.NEXT_COUNT - 1)
      Tiles.piece(game.queue[i], n.x + n.w * 0.6, n.y + 4 + (i - 2) * sh, n.w * 0.4, sh, 7, 1 - (i - 2) * 0.3)
    end
  end

  local cy = h.y + h.h + 12
  drawCounter(lc, cy, "SCORE", string.format("%06d", math.min(999999, game.score)))
  if gain and gain.t < 0.8 then
    local a = 1 - gain.t / 0.8
    Ui.text("+" .. gain.value, lc - 90, cy - 6 - gain.t * 20, Ui.alpha(Ui.C.accent, a), Fonts.medium, "center", 180)
  end
  local best = Scores.best
  local beating = mode ~= "demo" and saving and game.score > best and game.score > 0
  drawCounter(rc, cy, "RECORD", string.format("%06d", math.min(999999, math.max(best, beating and game.score or 0))),
    beating and "BEATING IT!" or (isRecord and "NEW RECORD" or nil))

  -- Livello: 10 punti, uno per riga, con LEVEL e LINES ai lati
  local ly = cy + 72
  local got = game.lines % S.LINES_PER_LEVEL
  local x0 = lay.info.x + lay.info.w / 2 - 67
  for i = 1, S.LINES_PER_LEVEL do
    love.graphics.setColor(i <= got and Ui.C.accent or Ui.C.line)
    love.graphics.rectangle("fill", x0 + (i - 1) * 14, ly + 4, 8, 8, 2)
  end
  Ui.text(string.format("LEVEL %02d", game.level), lay.info.x, ly, Ui.C.ink, Fonts.tiny)
  local tag = (phase == "over") and "END" or (mode == "demo" and "DEMO" or string.format("LINES %03d", game.lines))
  Ui.text(tag, lay.info.x, ly, phase == "over" and Ui.C.accent or Ui.C.mid, Fonts.tiny, "right", lay.info.w)
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or "MARATHON", true },
                  { "PAUSE", phase == "pause" } }
  Ui.header("QUATRIS", chips,
    string.format("LEVEL %02d · %03d LINES", game.level, game.lines), phase == "run")

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  if lay.tall then
    drawInfoTall(lay)
  else
    Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
    Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  end
  Arrange.push(lay, "board")
  love.graphics.translate(0, bump * 3)     -- il "sussulto" della caduta secca
  drawWell()
  if phase ~= "pause" then
    drawStack()
    drawEffects()
    drawPiece()
  end
  drawOverlay()
  Arrange.pop()
  love.graphics.pop()

  -- La pausa comune copre tutto il display
  if phase == "pause" then
    Pause.draw(string.format("QUATRIS · LEVEL %02d · %06d", game.level, math.min(999999, game.score)))
  end

  local keys
  if mode == "demo" then
    keys = { { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "←/→", "MOVE" }, { "↑", "ROTATE" }, { "SPACE", "DROP" }, { "C", "HOLD" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
  end
  local g = Logic.gravity(game.level)
  local speed = (g < 1 / 60) and "20G" or string.format("%04.1f", 1 / g)
  Ui.footer(
    { { math.min(1, (game.level - 1) / 14), "ink", "LEVEL", string.format("%02d", game.level) },
      { math.min(1, (game.level - 1) / 19), "mid", "ROWS/S", speed },
      { (game.lines % S.LINES_PER_LEVEL) / S.LINES_PER_LEVEL, "white", "LINES", string.format("%03d", game.lines) },
      Ui.volumeKnob() },
    keys, (mode ~= "demo" and phase ~= "pause") and { { "TAP", "ROTATE" }, { "DRAG", "MOVE" }, { "FLICK", "DROP" } }
      or (phase == "pause" and { { "TAP", "CHOOSE" } } or nil))
end

-- Cosa fare con la scelta della pausa comune
local function pauseAction(a)
  if a == "resume" then
    togglePause()
  elseif a == "restart" then
    submitScore()
    Sfx.play("select")
    newGame()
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
    if Platform.touch and mode ~= "demo" and (phase == "run" or phase == "clear" or phase == "ready") then togglePause() return end
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if mode == "demo" then return end

  if key == "p" then togglePause() return end
  if key == "r" then
    if phase ~= "over" then submitScore() end
    Sfx.play("select")
    newGame()
    return
  end
  if phase == "over" then
    if (key == "return" or key == "kpenter" or key == "space") and phaseTime > S.OVER_TIME then
      Sfx.play("select")
      newGame()
    end
    return
  end
  if phase == "pause" then
    pauseAction(Pause.keypressed(key))
    return
  end
  if not canPlay() then return end

  if key == "left" or key == "a" then
    move(-1)
    held = { dir = -1, t = 0, rep = 0 }
  elseif key == "right" or key == "d" then
    move(1)
    held = { dir = 1, t = 0, rep = 0 }
  elseif key == "up" or key == "w" or key == "x" then
    rotate(1)
  elseif key == "z" or key == "lctrl" or key == "rctrl" then
    rotate(-1)
  elseif key == "space" then
    hardDrop()
  elseif key == "c" or key == "lshift" or key == "rshift" then
    hold()
  end
end

function M.mousepressed(x, y, button)
  -- pillola MENU (solo in pausa): come il secondo "indietro"
  if button == 1 and Ui.chipTextAt(x, y) == "MENU" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if button ~= 1 then return end
  -- La pillola PAUSE in alto mette e toglie la pausa
  if Ui.chipAt(x, y) == 2 and mode ~= "demo" then togglePause() return end
  if mode == "demo" then return end
  if phase == "over" then
    if phaseTime > S.OVER_TIME then
      Sfx.play("select")
      newGame()
    end
    return
  end
  if phase == "pause" then
    pauseAction(Pause.mousepressed(x, y))   -- RESUME / RESTART / MENU
    return
  end
  -- Tocco sul riquadro HOLD (in orizzontale: coordinate della colonna
  -- sinistra; in verticale: coordinate del display)
  local lay = layout()
  local lx, ly, b
  if lay.tall then
    lx, ly, b = x - L.FIELD_X, y - L.FIELD_Y, lay.hold
  else
    lx, ly, b = x - L.FIELD_X - lay.left.x, y - L.FIELD_Y - lay.left.y, HOLD_BOX
  end
  if lx >= b.x and lx < b.x + b.w and ly >= b.y and ly < b.y + b.h then
    if canPlay() then hold() end
    return
  end
  touch = { x = x, y = y, t = 0, cols = 0 }  -- il resto lo decide update() mentre trascini
end

return M
