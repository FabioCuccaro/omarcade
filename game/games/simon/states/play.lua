-- =========================================================
-- Stato: PLAY di Simon
-- Riceve in params:
--   mode    = "classic" -> ripeti la sequenza, che cresce di un pad a round
--             "free"    -> free play: suoni i pad, un piccolo sequencer
--                          ripete in loop gli ultimi 16 passi
--             "demo"    -> il computer gioca da solo, piano
--   speed   = 1..3 (S.SPEEDS: SLOW, NORMAL, FAST)
--   preview = solo per gli screenshot ("play" | "pause" | "gameover" | "free")
--
-- Concetti chiave:
--   - le regole stanno in logic.lua; qui ci sono tempo, input, suoni e disegno
--   - una partita è un giro di fasi:
--       "ready" (aspetta il primo pad) -> "show" (il gioco suona la
--       sequenza) -> "input" (la ripeti, con un tempo per ogni pad)
--       -> "good" (breve pausa) -> "show" ... finché sbagli: "over"
--     più "pause" (core/pause.lua) e "free" per il free play
--   - tastiera, clic, dita e demo chiamano tutti press(pad)
-- =========================================================

local Registry     = require("games.simon.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Platform     = require("core.platform")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local Arrange      = require("core.arrange")
local Pause        = require("core.pause")
local S            = require("games.simon.settings")
local Logic        = require("games.simon.logic")
local Scores       = require("games.simon.scores")
local Pads         = require("games.simon.pads")

local M = {}

-- Anche in verticale: i pad in alto, ingranditi, le colonne sotto
M.portrait = true

-- Le misure di disegno sono quelle della tela orizzontale (880x360):
-- in verticale core/arrange.lua sposta e ingrandisce i pezzi.
local W, H = 880, 360

-- I pad a croce, centrati nel display
local SPAN = 3 * S.PAD + 2 * S.GAP
local BW, BH = SPAN, SPAN
local BX = math.floor((W - BW) / 2)
local BY = math.floor((H - BH) / 2)
local BOARD_RECT = { x = BX, y = BY, w = BW, h = BH }
local SIDE_W = BX
local SIDE_H = 250           -- in verticale le colonne usano solo questi px
local CX, CY = BX + BW / 2, BY + BH / 2

-- Angolo in alto a sinistra di ogni pad: su, destra, giù, sinistra
local PAD_POS = {
  { CX - S.PAD / 2,              BY },
  { BX + BW - S.PAD,             CY - S.PAD / 2 },
  { CX - S.PAD / 2,              BY + BH - S.PAD },
  { BX,                          CY - S.PAD / 2 },
}

local mode, speedIdx, speed
local game
local phase, phaseTime
local pausedFrom
local showIdx, showTime, showStarted   -- dove è arrivata la sequenza mostrata
local inputTime                         -- secondi dall'ultimo pad premuto
local lit, glow                         -- per pad: secondi di luce rimasti, alone che sfuma
local demoTime, demoFailAt
local isRecord, saving
local pattern, playing, playStep, playClock   -- free play
local failPad                           -- il pad giusto, che lampeggia a fine partita

local function rng() return love.math.random() end

local function layout() return Arrange.layout(BOARD_RECT, SIDE_W, SIDE_H) end

local function setPhase(p)
  phase, phaseTime = p, 0
end

-- Accende un pad (luce e nota)
local function light(pad, seconds)
  lit[pad] = seconds
  glow[pad] = 1
  Sfx.play("sm_pad" .. pad)
end

local function tempo()
  return Logic.tempo(speed, math.max(1, #game.seq), S.SPEEDUP)
end

-- ---------------------------------------------------------
-- Nuova partita
-- ---------------------------------------------------------
local function newGame()
  game = Logic.new()
  lit, glow = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
  isRecord, failPad = false, nil
  demoTime = 0
  demoFailAt = math.random(S.DEMO_FAIL[1], S.DEMO_FAIL[2])
  pattern, playing, playStep, playClock = {}, false, 0, 0
  if mode == "free" then
    setPhase("free")
  else
    setPhase("ready")
  end
  print("Simon: nuova partita (" .. mode .. ", " .. speed.id .. ")")
end

-- Il gioco aggiunge un pad e comincia a mostrare la sequenza
local function startShow()
  showIdx, showTime, showStarted = 1, -S.LEAD, false
  setPhase("show")
end

local function nextRound()
  Logic.extend(game, rng, S.MAX_REPEAT)
  startShow()
end

-- Salva il record (non in demo, non negli screenshot)
local function submitScore()
  if mode == "classic" and saving and game.done > 0 then
    return Scores.submit(speed.id, game.done)
  end
  return false
end

-- Tempo scaduto: il pad che aspettavamo lampeggia
local function timeUp()
  failPad = Logic.expected(game)
  Logic.timeout(game)
  setPhase("over")
  Sfx.play("sm_err")
  Platform.buzz(0.12)
  isRecord = submitScore()
  if isRecord then Sfx.play("sm_record") end
  print(string.format("Simon: tempo scaduto, sequenza più lunga %d", game.done))
end

-- ---------------------------------------------------------
-- Un pad premuto (tasto, clic, dito o demo)
-- ---------------------------------------------------------
local function press(pad)
  if phase == "free" then
    light(pad, S.PRESS_LIGHT)
    Logic.record(pattern, pad, S.PATTERN)
    return
  end
  if phase == "ready" then
    Sfx.play("select")
    nextRound()
    return
  end
  if phase ~= "input" then return end

  inputTime = 0
  local res = Logic.press(game, pad)
  if res == "wrong" then
    -- Logic.press ha già chiuso la partita: il pad giusto era seq[pos]
    failPad = game.seq[game.pos]
    lit[pad], glow[pad] = S.PRESS_LIGHT, 1
    setPhase("over")
    Sfx.play("sm_err")
    Platform.buzz(0.12)
    isRecord = submitScore()
    if isRecord then Sfx.play("sm_record") end
    print(string.format("Simon: errore, sequenza più lunga %d", game.done))
    return
  end
  light(pad, S.PRESS_LIGHT)
  if res == "round" then
    setPhase("good")
  end
end

-- ---------------------------------------------------------
-- Free play: il loop
-- ---------------------------------------------------------
local function togglePlay()
  if #pattern == 0 then playing = false; Sfx.play("move") return end
  playing = not playing
  playStep, playClock = 0, S.STEP_TIME   -- parte subito dal primo passo
  Sfx.play("select", playing and 1 or 0.7)
end

local function clearPattern()
  pattern, playing, playStep = {}, false, 0
  Sfx.play("select", 0.5)
end

-- ---------------------------------------------------------
-- Pausa (core/pause.lua): RESUME / RESTART / MENU
-- ---------------------------------------------------------
local PAUSABLE = { ready = true, show = true, input = true, good = true }

local function togglePause()
  if phase == "pause" then
    -- Riprendendo, la sequenza si rivede da capo e il tempo riparte:
    -- la pausa copre il display, sarebbe ingiusto il contrario
    if pausedFrom == "show" or pausedFrom == "good" then
      startShow()
      if pausedFrom == "good" then
        -- il round era riuscito: si passa al successivo
        Logic.extend(game, rng, S.MAX_REPEAT)
      end
    else
      setPhase(pausedFrom)
      inputTime = 0
    end
    Sfx.play("select")
  elseif PAUSABLE[phase] then
    pausedFrom = phase
    setPhase("pause")
    Pause.open()
    Sfx.play("select", 0.7)
  end
end

local function pauseAction(a)
  if a == "resume" then
    togglePause()
  elseif a == "restart" then
    Sfx.play("select")
    submitScore()
    StateManager.switch(M, { mode = mode, speed = speedIdx })
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Solo per gli screenshot: partite "finte" sempre uguali.
-- ---------------------------------------------------------
local function makePreview(kind)
  local gen = love.math.newRandomGenerator(11)
  local function r() return gen:random() end
  if kind == "free" then
    for _, p in ipairs({ 1, 3, 2, 3, 4, 3, 2, 1, 1, 3, 2, 4 }) do Logic.record(pattern, p, S.PATTERN) end
    playing, playStep = true, 6
    lit[pattern[6]], glow[pattern[6]] = 1, 1
    return
  end
  for _ = 1, 8 do Logic.extend(game, r, S.MAX_REPEAT) end
  game.done = 7
  for _ = 1, 4 do Logic.press(game, Logic.expected(game)) end
  if kind == "gameover" then
    local right = Logic.expected(game)
    local wrong = right % 4 + 1
    Logic.press(game, wrong)
    failPad = right
    lit[wrong], glow[wrong] = 0, 0
    phase, phaseTime = "over", 10
  elseif kind == "pause" then
    pausedFrom = "input"
    phase, phaseTime = "pause", 10
    Pause.open()
  else
    phase, phaseTime = "input", 10
    inputTime = speed.answer * 0.35
    local last = game.seq[game.pos - 1]
    lit[last], glow[last] = 1, 1
  end
end

-- =========================================================
-- Callback dello stato
-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "classic"
  speedIdx = (mode == "demo") and S.DEMO_SPEED or (params.speed or S.DEFAULT_SPEED)
  speed = S.SPEEDS[speedIdx]
  saving = not params.preview
  inputTime = 0
  print("Entered state: simon play (" .. mode .. ")")
  newGame()
  if params.preview then makePreview(params.preview) end
end

function M.leave()
  -- Uscendo a metà partita la sequenza già fatta conta per il record
  if phase ~= "over" then submitScore() end
end

function M.update(dt)
  if phase == "pause" then return end
  phaseTime = phaseTime + dt
  for i = 1, 4 do
    if lit[i] > 0 then
      lit[i] = lit[i] - dt
      glow[i] = 1
    else
      glow[i] = glow[i] * math.exp(-dt * 14)
    end
  end

  if phase == "ready" then
    if mode == "demo" and phaseTime > 1.0 then nextRound() end

  elseif phase == "show" then
    -- Una nota ogni on + gap secondi: accesa per "on", poi spenta
    local on, gap = tempo()
    showTime = showTime + dt
    if showTime >= 0 and not showStarted then
      showStarted = true
      light(game.seq[showIdx], on)
    end
    if showTime >= on + gap then
      showIdx, showTime, showStarted = showIdx + 1, showTime - (on + gap), false
      if showIdx > #game.seq then
        setPhase("input")
        inputTime, demoTime = 0, 0
      end
    end

  elseif phase == "input" then
    inputTime = inputTime + dt
    if mode == "demo" then
      demoTime = demoTime + dt
      if demoTime >= S.DEMO_PRESS then
        demoTime = 0
        local pad = Logic.expected(game)
        -- a un certo round la demo sbaglia apposta, così si vede la fine
        if #game.seq >= demoFailAt and game.pos == math.ceil(#game.seq / 2) then
          pad = pad % 4 + 1
        end
        press(pad)
      end
    elseif inputTime > speed.answer then
      timeUp()
    end

  elseif phase == "good" then
    if phaseTime >= S.GOOD_TIME then
      Sfx.play("sm_good")
      nextRound()
    end

  elseif phase == "over" then
    if mode == "demo" and phaseTime > S.FAIL_TIME + S.DEMO_PAUSE then newGame() end

  elseif phase == "free" and playing and #pattern > 0 then
    playClock = playClock + dt
    while playClock >= S.STEP_TIME do
      playClock = playClock - S.STEP_TIME
      playStep = Logic.nextStep(playStep, #pattern)
      light(pattern[playStep], S.STEP_TIME * 0.7)
    end
  end
end

-- ---------------------------------------------------------
-- Disegno (coordinate del display 880x360, già traslate)
-- ---------------------------------------------------------

local function padLevel(i)
  local v = glow[i]
  -- a partita finita il pad giusto lampeggia
  if phase == "over" and failPad == i and phaseTime < S.FAIL_TIME + 0.6 then
    v = (phaseTime % 0.3 < 0.18) and 1 or 0
  elseif phase == "over" and failPad == i then
    v = 1      -- poi resta acceso: è quello giusto
  end
  -- in attesa del primo pad i quattro si accendono piano, a giro
  if phase == "ready" and mode ~= "demo" then
    local k = math.floor(Ui.time / 0.4) % 4 + 1
    if k == i then v = math.max(v, 0.35) end
  end
  return math.min(1, v)
end

local function drawHub()
  local r = S.HUB
  love.graphics.setColor(Ui.C.white)
  love.graphics.circle("fill", CX, CY, r, 48)
  love.graphics.setColor(Ui.C.line)
  love.graphics.setLineWidth(1)
  love.graphics.circle("line", CX, CY, r, 48)

  -- Tempo per rispondere: un arco arancione che si consuma
  if phase == "input" and mode ~= "demo" then
    local u = math.max(0, 1 - inputTime / speed.answer)
    love.graphics.setColor(u < 0.3 and Ui.C.accent or Ui.C.ink)
    love.graphics.setLineWidth(3)
    local a0 = -math.pi / 2
    if u > 0.01 then love.graphics.arc("line", "open", CX, CY, r - 5, a0, a0 + 2 * math.pi * u, 48) end
    love.graphics.setLineWidth(1)
  end

  local big, small
  if phase == "free" then
    big = string.format("%02d", #pattern)
    small = playing and "PLAYING" or (#pattern > 0 and "TAP: LOOP" or "FREE")
  else
    big = string.format("%02d", math.max(1, #game.seq))
    if phase == "ready" then big, small = "GO", mode == "demo" and "DEMO" or "START"
    elseif phase == "show" then small = "WATCH"
    elseif phase == "input" then small = mode == "demo" and "DEMO" or "YOU"
    elseif phase == "good" then small = "GOOD"
    elseif phase == "over" then small = "END"
    else small = "" end
  end
  Dot.drawCentered(big, CX, CY - 20, 4, (phase == "good" or phase == "over") and Ui.C.accent or Ui.C.ink, Ui.C.ghost)
  Ui.text(small, CX - r, CY + 14, Ui.C.mid, Fonts.tiny, "center", 2 * r)
end

local function drawPads()
  local labels = not Platform.touch
  for i = 1, 4 do
    local p = PAD_POS[i]
    Pads.draw(i, p[1], p[2], S.PAD, padLevel(i),
      labels and (Pads.KEYS[i] .. " " .. Pads.ARROWS[i]) or nil, Fonts.tiny)
  end
  -- Il pad sbagliato a fine partita: una crocetta arancione sopra
  if phase == "over" and game.wrong and game.wrong ~= failPad then
    local p = PAD_POS[game.wrong]
    love.graphics.setColor(Ui.C.accent)
    love.graphics.setLineWidth(4)
    local m = 14
    love.graphics.line(p[1] + m, p[2] + m, p[1] + S.PAD - m, p[2] + S.PAD - m)
    love.graphics.line(p[1] + S.PAD - m, p[2] + m, p[1] + m, p[2] + S.PAD - m)
    love.graphics.setLineWidth(1)
  end
end

local function drawOverlay()
  if phase ~= "over" then return end
  local a = math.min(1, math.max(0, (phaseTime - S.FAIL_TIME) / 0.4))
  if a <= 0 then return end
  love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.9 * a))
  love.graphics.rectangle("fill", BX - 20, BY - 10, BW + 40, BH + 20, 6)
  Dot.drawCentered("END", CX, CY - 70, 7, Ui.alpha(isRecord and Ui.C.accent or Ui.C.ink, a))
  Ui.text(string.format("LONGEST SEQUENCE  %02d", game.done), BX - 20, CY + 6,
    Ui.alpha(Ui.C.ink, a), Fonts.small, "center", BW + 40)
  Ui.text(game.wrong and "WRONG PAD · THE LIT ONE WAS RIGHT" or "TOO SLOW",
    BX - 20, CY + 30, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BW + 40)
  if isRecord then
    Ui.text("NEW RECORD", BX - 20, CY + 50, Ui.alpha(Ui.C.accent, a), Fonts.tiny, "center", BW + 40)
  end
  if mode ~= "demo" then
    Ui.text(Platform.touch and "TAP NEW GAME · BACK MENU" or "ENTER / TAP NEW GAME · ESC MENU",
      BX - 20, CY + 72, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BW + 40)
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

-- Una fila di "led" da sequencer: n caselle, 8 per riga
--   state(i) -> "done" | "now" | "todo" | pad (numero) ; ritorna l'altezza
local function drawSteps(cx, y, n, state)
  local cell, gap = 16, 6
  local perRow = 8
  local rowW = perRow * cell + (perRow - 1) * gap
  for i = 1, n do
    local col, row = (i - 1) % perRow, math.floor((i - 1) / perRow)
    local x = cx - rowW / 2 + col * (cell + gap)
    local yy = y + row * (cell + gap)
    local s = state(i)
    if type(s) == "number" then
      Pads.draw(s, x, yy, cell, 0)
    elseif s == "play" then
      love.graphics.setColor(Ui.C.accent)
      love.graphics.rectangle("fill", x - 2, yy - 2, cell + 4, cell + 4, 3)
    elseif s == "done" then
      love.graphics.setColor(Ui.C.ink)
      love.graphics.rectangle("fill", x, yy, cell, cell, 2)
    elseif s == "now" then
      love.graphics.setColor(Ui.C.accent)
      love.graphics.setLineWidth(2)
      love.graphics.rectangle("line", x + 1, yy + 1, cell - 2, cell - 2, 2)
      love.graphics.setLineWidth(1)
    else
      love.graphics.setColor(Ui.C.line)
      love.graphics.rectangle("line", x + 0.5, yy + 0.5, cell - 1, cell - 1, 2)
    end
  end
  return math.ceil(n / perRow) * (cell + gap)
end

local left, right = BX / 2, W - BX / 2

local function drawLeft()
  if mode == "free" then
    drawCounter(left, 30, "PATTERN", string.format("%02d", #pattern),
      string.format("OF %d STEPS", S.PATTERN))
    -- il pattern come una fila di passi: segno del pad, arancio = suona ora
    drawSteps(left, 120, S.PATTERN, function(i)
      if not pattern[i] then return "todo" end
      if playing and i == playStep then return "play" end
      return pattern[i]
    end)
    if playing then
      for i = 1, #pattern do
        if i == playStep then
          local col, row = (i - 1) % 8, math.floor((i - 1) / 8)
          Pads.draw(pattern[i], left - (8 * 16 + 7 * 6) / 2 + col * 22, 120 + row * 22, 16, 1)
        end
      end
    end
    chipCentered(playing and "PLAYING" or "STOPPED", left, 180, playing)
    return
  end

  drawCounter(left, 30, "LENGTH", string.format("%02d", #game.seq),
    phase == "input" and string.format("STEP %02d OF %02d", math.min(game.pos, #game.seq), #game.seq)
      or string.format("DONE %02d", game.done))
  -- la sequenza come una fila di led: fatti, quello da premere, da fare
  local n = math.min(32, math.max(8, #game.seq))
  drawSteps(left, 118, n, function(i)
    if i > #game.seq then return "off" end
    if phase == "input" then
      if i < game.pos then return "done" end
      if i == game.pos then return "now" end
      return "todo"
    elseif phase == "show" then
      if i < showIdx then return "done" end
      if i == showIdx then return "now" end
      return "todo"
    elseif phase == "over" then
      return i < game.pos and "done" or (i == game.pos and "now" or "todo")
    end
    return "done"
  end)

  if phase == "over" then
    chipCentered("END", left, 214, true)
  elseif mode == "demo" then
    chipCentered("DEMO", left, 214, false)
  elseif phase == "show" then
    chipCentered("WATCH", left, 214, false)
  elseif phase == "input" then
    chipCentered("YOUR TURN", left, 214, true)
  end

  if not Screen.portrait and mode ~= "demo" then
    local help = Platform.touch and "TAP THE PADS" or "1-4 / ARROWS  PADS\nP / SPACE  PAUSE"
    Ui.text(help, left - 90, H - 56, Ui.C.mid, Fonts.tiny, "center", 180)
  end
end

local function drawRight()
  if mode == "free" then
    Ui.text("TEMPO", right - 90, 30, Ui.C.mid, Fonts.tiny, "center", 180)
    Dot.drawCentered(tostring(S.BPM), right, 52, 4, Ui.C.ink, Ui.C.ghost)
    Ui.text("BPM · 1/8 NOTES", right - 90, 90, Ui.C.mid, Fonts.tiny, "center", 180)
    local help = Platform.touch and "TAP THE PADS TO RECORD\nTAP THE CENTRE: PLAY / STOP\nCLEAR  TOP BAR"
      or "PADS RECORD THE LAST 16\nENTER  PLAY / STOP\nC / BACKSPACE  CLEAR"
    Ui.text(help, right - 110, 130, Ui.C.mid, Fonts.tiny, "center", 220)
    return
  end

  local best = Scores.best[speed.id]
  local beating = mode == "classic" and saving and game.done > best
  drawCounter(right, 30, "RECORD", string.format("%02d", math.max(best, beating and game.done or 0)),
    beating and "BEATING IT!" or ("BEST · " .. speed.name))
  if isRecord then chipCentered("NEW RECORD", right, 112, true) end

  local rate = Logic.rate(speed, math.max(1, #game.seq), S.SPEEDUP)
  Ui.text("SPEED", right - 90, 144, Ui.C.mid, Fonts.tiny, "center", 180)
  Ui.text(string.format("%s · %.1f NOTE/S", speed.name, rate), right - 110, 160, Ui.C.ink, Fonts.small, "center", 220)
  if mode ~= "demo" then
    Ui.text(string.format("%.0f S FOR EACH PAD", speed.answer), right - 90, 190, Ui.C.mid, Fonts.tiny, "center", 180)
  end

  if not Screen.portrait and mode ~= "demo" then
    Ui.text(Platform.touch and "PAUSE  TOP BAR" or "R  NEW GAME", right - 90, H - 56, Ui.C.mid, Fonts.tiny, "center", 180)
  end
end

-- Le pillole in alto (alcune si toccano: PAUSE, PLAY, CLEAR)
local function chips()
  if mode == "free" then
    return { { "FREE", true }, { playing and "STOP" or "PLAY", playing }, { "CLEAR", false } }
  end
  return { { mode == "demo" and "DEMO" or "CLASSIC", true }, { speed.name, false },
           { "PAUSE", phase == "pause" } }
end

function M.draw()
  local status
  if mode == "free" then
    status = string.format("PATTERN %02d · %d BPM", #pattern, S.BPM)
  elseif phase == "over" then
    status = "GAME OVER"
  else
    status = string.format("LENGTH %02d · BEST %02d", #game.seq, Scores.best[speed.id])
  end
  Ui.header("SIMON", chips(), status, phase == "input" or (phase == "free" and playing))

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board")
  drawPads()
  drawHub()
  drawOverlay()
  Arrange.pop()
  love.graphics.pop()
  if phase == "pause" then
    Pause.draw(string.format("SIMON · %s · LENGTH %02d", speed.name, #game.seq))
  end

  local keys, taps
  if mode == "free" then
    keys = { { "1-4", "PADS" }, { "ENTER", "PLAY" }, { "C", "CLEAR" }, { "ESC", "MENU" } }
    taps = { { "TAP", "PAD" }, { "TAP CENTRE", "PLAY" } }
  elseif mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "1-4/ARROWS", "PADS" }, { "P", "PAUSE" }, { "R", "NEW" }, { "ESC", "MENU" } }
    taps = { { "TAP", "PAD" } }
  end
  local len = mode == "free" and #pattern or #game.seq
  Ui.footer(
    { { math.min(1, len / (mode == "free" and S.PATTERN or 30)), "ink", mode == "free" and "STEPS" or "LEN",
        string.format("%02d", len) },
      { (speedIdx - 1) / (#S.SPEEDS - 1), "mid", "SPD", mode == "free" and "BPM" or speed.name:sub(1, 3) },
      { mode == "free" and (playing and 1 or 0) or math.min(1, Scores.best[speed.id] / 30), "white",
        mode == "free" and "LOOP" or "BEST",
        mode == "free" and (playing and "ON" or "OFF") or string.format("%02d", Scores.best[speed.id]) },
      Ui.volumeKnob() },
    keys, taps)
end

-- ---------------------------------------------------------
-- Tastiera
-- ---------------------------------------------------------
local KEY_PAD = {
  ["1"] = 1, kp1 = 1, up = 1, w = 1,
  ["2"] = 2, kp2 = 2, right = 2, d = 2,
  ["3"] = 3, kp3 = 3, down = 3, s = 3,
  ["4"] = 4, kp4 = 4, left = 4, a = 4,
}

local function inProgress()
  return phase == "show" or phase == "input" or phase == "good"
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end

  if key == "escape" then
    -- Telefono: "indietro" a metà partita prima mette in pausa,
    -- il secondo torna al menu; nel free play chiede conferma
    if Platform.touch and mode == "classic" and inProgress() then togglePause() return end
    if mode == "free" and not Ui.backAgain(#pattern > 0) then return end
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end

  if phase == "pause" then
    if key == "p" then togglePause() return end
    pauseAction(Pause.keypressed(key))
    return
  end

  if mode == "free" then
    if KEY_PAD[key] then press(KEY_PAD[key])
    elseif key == "return" or key == "kpenter" or key == "space" then togglePlay()
    elseif key == "c" or key == "backspace" or key == "delete" then clearPattern()
    end
    return
  end

  if key == "p" or (key == "space" and phase ~= "ready" and phase ~= "over") then
    togglePause()
    return
  end
  if phase == "over" then
    if mode ~= "demo" and (key == "return" or key == "kpenter" or key == "space")
        and phaseTime > S.FAIL_TIME then
      Sfx.play("select")
      newGame()
    end
    return
  end
  if mode == "demo" then return end

  if key == "r" then
    submitScore()
    Sfx.play("select")
    newGame()
  elseif phase == "ready" and (key == "return" or key == "kpenter" or key == "space") then
    press(1)
  elseif KEY_PAD[key] then
    press(KEY_PAD[key])
  end
end

-- ---------------------------------------------------------
-- Mouse e dita: un tocco su un pad lo preme; il centro (free play)
-- fa partire e fermare il loop
-- ---------------------------------------------------------
local function hitAt(x, y)
  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  local m = S.GAP / 2          -- un po' di margine: il dito è grosso
  for i, p in ipairs(PAD_POS) do
    if bx >= p[1] - m and bx <= p[1] + S.PAD + m and by >= p[2] - m and by <= p[2] + S.PAD + m then
      return i
    end
  end
  if (bx - CX) ^ 2 + (by - CY) ^ 2 <= (S.HUB + 6) ^ 2 then return "hub" end
  return nil
end

function M.mousepressed(x, y, button)
  if button ~= 1 then return end
  local chip = Ui.chipTextAt(x, y)
  if chip == "PAUSE" then togglePause() return end
  if chip == "PLAY" or chip == "STOP" then togglePlay() return end
  if chip == "CLEAR" then clearPattern() return end

  if phase == "pause" then
    pauseAction(Pause.mousepressed(x, y))
    return
  end
  if phase == "over" then
    if mode ~= "demo" and phaseTime > S.FAIL_TIME then
      Sfx.play("select")
      newGame()
    end
    return
  end
  if mode == "demo" then return end

  local hit = hitAt(x, y)
  if hit == "hub" then
    if phase == "free" then togglePlay() elseif phase == "ready" then press(1) end
  elseif hit then
    press(hit)
  end
end

return M
