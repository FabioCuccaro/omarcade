-- =========================================================
-- Stato: PLAY di Chess Puzzles
-- Riceve in params:
--   mode    = "play" -> risolvi tu il problema numero index
--             "demo" -> il computer risolve un problema dopo l'altro
--   index   = posto del problema in puzzles.lua
--   preview = solo per gli screenshot ("play" | "hint" | "solved" | "pause")
--
-- Come si muove (pensato anche per il tocco):
--   tocca un tuo pezzo -> si solleva e compaiono i puntini delle mosse
--   tocca una casella  -> il pezzo ci va. Se è la mossa giusta
--                         l'avversario risponde, altrimenti il pezzo
--                         torna indietro ("TRY AGAIN")
--   da tastiera: frecce + Invio fanno lo stesso, Backspace annulla.
-- A destra i pulsanti: HINT (prima il pezzo, poi anche la casella),
-- SOLUTION (il computer finisce il problema), RETRY, NEXT.
--
-- Le regole del problema stanno in logic.lua (e quelle degli scacchi
-- in core/chess.lua); qui ci sono tempi, input e disegno.
-- =========================================================

local Registry     = require("games.chesspuzzles.registry")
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
local BoardView    = require("core.boardview")
local Chess        = require("core.chess")
local Pieces       = require("core.chesspieces")
local S            = require("games.chesspuzzles.settings")
local Logic        = require("games.chesspuzzles.logic")
local Puzzles      = require("games.chesspuzzles.puzzles")
local Scores       = require("games.chesspuzzles.scores")

local M = {}

M.portrait = true

local W, H = L.FIELD_W, L.FIELD_H
local CELL = S.CELL
local BOARD_PX = 8 * CELL
local BX = (W - BOARD_PX) / 2
local BY = 14
local VIEW = BoardView.new(8, 8, CELL, BX, BY)
local BOARD_RECT = { x = BX - 26, y = 0, w = BOARD_PX + 52, h = BOARD_PX + 40 }
local SIDE_W = BX - 26

-- I pulsanti della colonna destra (coordinate della tela 880x360)
local BUTTONS = {
  { id = "hint",     label = "HINT",     key = "H" },
  { id = "solution", label = "SOLUTION", key = "S" },
  { id = "retry",    label = "RETRY",    key = "R" },
  { id = "next",     label = "NEXT",     key = "N" },
}
local BTN_W, BTN_H, BTN_Y, BTN_STEP = 170, 30, 96, 40
if Platform.mobile then BTN_W, BTN_H, BTN_Y, BTN_STEP = 210, 52, 92, 62 end   -- col dito
local BTN_X = W - SIDE_W / 2 - BTN_W / 2

local mode, index
local s                   -- il problema in corso (logic.lua)
local flip                -- scacchiera girata: risolve il Nero
local phase, phaseTime    -- "play" | "pause" | "solved"
local selected            -- casella (indice degli scacchi) del pezzo scelto
local cursor              -- casella del cursore (indice del DISPLAY)
local anim                -- il pezzo che scivola { mv, before, t, time }
local waitReply           -- secondi prima della risposta dell'avversario
local wrong               -- il pezzo che torna indietro { from, to, piece, t }
local hintLevel, helped   -- 0/1/2; true se hai usato un aiuto o sbagliato
local showing, showWait   -- SOLUTION: il computer finisce da solo
local demoWait, demoPick  -- demo: attesa prima della mossa, pezzo "scelto"
local message, messageT   -- la riga di stato nella colonna sinistra
local result              -- a fine problema: "clean" | "helped" | "shown" | "demo"
local lastMouse = { x = -1, y = -1 }

-- ---------------------------------------------------------
-- Casella del display <-> casella degli scacchi
-- (girata: in basso a sinistra c'è h8)
-- ---------------------------------------------------------
local function toSq(d) return flip and 65 - d or d end
local function toDisp(i) return flip and 65 - i or i end

local function layout() return Arrange.layout(BOARD_RECT, SIDE_W) end

local function mouseToSq(x, y)
  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  local d = VIEW:cellAt(bx, by)
  return d and toSq(d), d
end

local function buttonAt(x, y)
  local r = layout().right
  local k = r.k or 1
  local rx, ry = (x - L.FIELD_X - r.x) / k, (y - L.FIELD_Y - r.y) / k
  for b, btn in ipairs(BUTTONS) do
    local by = BTN_Y + (b - 1) * BTN_STEP
    if rx >= BTN_X and rx <= BTN_X + BTN_W and ry >= by - 4 and ry <= by + BTN_H + 4 then return btn.id end
  end
  return nil
end

local function say(text) message, messageT = text, 0 end

-- Le caselle dove può andare il pezzo scelto
local function targets()
  local set = {}
  if not selected then return set end
  for _, mv in ipairs(Chess.moves(s.pos)) do
    if mv.from == selected then set[mv.to] = true end
  end
  return set
end

local function busy() return anim ~= nil or waitReply ~= nil or wrong ~= nil end

-- =========================================================
-- Il problema
-- =========================================================
local function load(i)
  index = (i - 1) % #Puzzles + 1
  s = Logic.new(Puzzles[index])
  flip = s.side == "b"
  phase, phaseTime = "play", 0
  selected, anim, waitReply, wrong = nil, nil, nil, nil
  hintLevel, helped = 0, false
  showing, showWait = false, 0
  demoWait, demoPick = S.DEMO_THINK, nil
  result = nil
  cursor = toDisp(Chess.index(flip and "e8" or "e1"))
  say((s.side == "w" and "WHITE" or "BLACK") .. " TO MOVE")
  print(string.format("Chess Puzzles: %s (mate in %d)", s.puzzle.name, s.puzzle.n))
end

local function finish()
  phase, phaseTime = "solved", 0
  selected = nil
  Sfx.play("cp_mate")
  if mode == "demo" then
    result = "demo"
  elseif showing then
    result = "shown"
    Scores.submit(s.puzzle.id, Scores.SEEN)
  else
    result = helped and "helped" or "clean"
    Scores.submit(s.puzzle.id, helped and Scores.HELPED or Scores.CLEAN)
  end
  say("CHECKMATE")
end

-- Un pezzo comincia a scivolare (la mossa è già nello stato s)
local function slide(before, mv)
  anim = { mv = mv, before = before, t = 0, time = mode == "demo" and S.DEMO_SLIDE or S.SLIDE }
end

local function moveSound(mv)
  if Chess.inCheck(s.pos) then Sfx.play("cp_check")
  elseif mv.capture then Sfx.play("cp_take")
  else Sfx.play("cp_move") end
end

-- Chi risolve prova a giocare from -> to
local function attempt(from, to)
  local before = s.pos
  local res, mv = Logic.try(s, from, to)
  selected = nil
  if res == "illegal" then return false end
  if res == "wrong" then
    helped = true
    wrong = { from = from, to = to, piece = before.board[from], t = 0 }
    Sfx.play("cp_wrong")
    say(Logic.remaining(s) == 1 and "NOT MATE · TRY AGAIN" or "NOT FORCING · TRY AGAIN")
    return true
  end
  hintLevel = 0
  slide(before, mv)
  if res == "ok" then say("GOOD · " .. s.history[#s.history]) end
  return true
end

-- La mossa giusta, giocata dal computer (demo e SOLUTION)
local function autoMove()
  local mv = Logic.hint(s)
  if mv then attempt(mv.from, mv.to) end
end

-- Tocco / Invio su una casella
local function touch(i)
  if phase ~= "play" or busy() or showing or mode == "demo" or not Logic.myTurn(s) then return end
  local p = s.pos.board[i]
  if selected and targets()[i] then
    attempt(selected, i)
  elseif p and Chess.color(p) == s.side then
    if selected ~= i then Sfx.play("cp_pick") end
    selected = i
  elseif selected then
    selected = nil
    Sfx.play("move")
  end
end

local function hint()
  if phase ~= "play" or showing or mode == "demo" or not Logic.myTurn(s) or busy() then return end
  hintLevel = math.min(2, hintLevel + 1)
  helped = true
  Sfx.play("cp_hint")
  local mv = Logic.hint(s)
  if hintLevel == 1 then
    say("MOVE THE " .. (({ p = "PAWN", n = "KNIGHT", b = "BISHOP", r = "ROOK", q = "QUEEN", k = "KING" })[mv.piece:lower()]))
  else
    say("HINT · " .. Chess.san(s.pos, mv))
  end
end

local function solution()
  if phase ~= "play" or showing or mode == "demo" then return end
  showing, showWait = true, 0.3
  selected = nil
  Sfx.play("select")
  say("SOLUTION")
end

local function nextPuzzle()
  Sfx.play("select")
  load(index + 1)
end

local function retry()
  Sfx.play("select")
  load(index)
end

local function togglePause()
  if phase == "play" then phase = "pause"
  elseif phase == "pause" then phase = "play"
  else return end
  if phase == "pause" then Pause.open() end
  Sfx.play("select", phase == "pause" and 0.7 or 1)
end

local function toMenu()
  Sfx.play("select", 0.5)
  StateManager.switch(Registry.menu, { focus = index })
end

local function pauseAction(a)
  if a == "resume" then togglePause()
  elseif a == "restart" then retry()
  elseif a == "menu" then toMenu() end
end

local function pressButton(id)
  if phase == "solved" and id ~= "retry" and id ~= "next" then return end
  if id == "hint" then hint()
  elseif id == "solution" then solution()
  elseif id == "retry" then retry()
  elseif id == "next" then nextPuzzle() end
end

-- =========================================================
-- Callback dello stato
-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  print("Entered state: chesspuzzles play (" .. mode .. ")")
  lastMouse.x, lastMouse.y = Screen.mouse()
  if mode == "demo" then
    love.math.setRandomSeed(os.time())
    load(love.math.random(#Puzzles))
  else
    load(params.index or 1)
  end
  -- Solo per gli screenshot
  if params.preview == "play" then
    selected = Chess.index("a7")
    cursor = toDisp(Chess.index("a8"))
  elseif params.preview == "hint" then
    hintLevel, helped = 2, true
    say("HINT · " .. Chess.san(s.pos, Logic.hint(s)))
  elseif params.preview == "pause" then
    phase = "pause"
  elseif params.preview == "solved" then
    while not s.done do
      Logic.apply(s, Logic.myTurn(s) and Logic.hint(s) or Logic.reply(s))
    end
    helped = false
    phase, phaseTime, result = "solved", 5, "clean"
    say("CHECKMATE")
  end
end

function M.update(dt)
  messageT = messageT + dt
  if phase == "pause" then return end
  phaseTime = phaseTime + dt

  if phase == "solved" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then load(index + 1) end
    return
  end

  -- Il pezzo sbagliato che trema e torna
  if wrong then
    wrong.t = wrong.t + dt
    if wrong.t >= S.WRONG_TIME then wrong = nil end
    return
  end

  -- Il pezzo che scivola
  if anim then
    anim.t = anim.t + dt / anim.time
    if anim.t >= 1 then
      local mv = anim.mv
      anim = nil
      moveSound(mv)
      if s.done then finish() return end
      if not Logic.myTurn(s) then waitReply = S.REPLY_DELAY end
    end
    return
  end

  -- L'avversario risponde
  if waitReply then
    waitReply = waitReply - dt
    if waitReply <= 0 then
      waitReply = nil
      local before = s.pos
      local r = Logic.reply(s)
      Logic.apply(s, r)
      slide(before, r)
      if mode == "play" and not showing then say("YOUR MOVE · " .. Logic.remaining(s) .. " TO MATE") end
    end
    return
  end

  -- Il computer finisce il problema (SOLUTION) o lo risolve (demo)
  if showing then
    showWait = showWait - dt
    if showWait <= 0 then
      showWait = S.SHOW_STEP
      autoMove()
    end
    return
  end
  if mode == "demo" then
    demoWait = demoWait - dt
    if not demoPick and demoWait < S.DEMO_THINK * 0.45 then
      demoPick = Logic.hint(s)
      selected = demoPick.from
      cursor = toDisp(demoPick.to)
      Sfx.play("cp_pick")
    end
    if demoWait <= 0 then
      demoWait, demoPick = S.DEMO_THINK, nil
      autoMove()
    end
    return
  end

  -- Il mouse che si muove sposta il cursore
  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local _, d = mouseToSq(mx, my)
    if d then cursor = d end
  end
end

-- =========================================================
-- Disegno
-- =========================================================

local function smooth(k) return k * k * (3 - 2 * k) end

local function drawBoard()
  VIEW:drawSquares(true, function(d)
    local c, r = (d - 1) % 8, math.floor((d - 1) / 8)
    return (c + r) % 2 == 1
  end)
  VIEW:drawLabels(flip)

  -- L'ultima mossa in arancio chiaro
  local last = s.pos.last
  if last and not anim then
    VIEW:fill(toDisp(last.from), BoardView.TRAIL, 0.75)
    VIEW:fill(toDisp(last.to), BoardView.TRAIL, 0.75)
  end
  -- Re sotto scacco (o matto): la sua casella in arancione
  if not anim and Chess.inCheck(s.pos) then
    local k = s.pos.kings[s.pos.turn]
    local a = phase == "solved" and 0.55 + 0.2 * math.sin(Ui.time * 6) or 0.35
    VIEW:fill(toDisp(k), Ui.C.mark, a)
  end
end

local function drawPieces()
  local board = anim and anim.before.board or s.pos.board
  local pulse = 0.5 + 0.5 * math.sin(Ui.time * 7)
  local hintMv = hintLevel > 0 and Logic.myTurn(s) and not busy() and Logic.hint(s) or nil

  for i = 1, 64 do
    local p = board[i]
    local skip = (anim and i == anim.mv.from) or (wrong and i == wrong.from)
    if p and not skip then
      local cx, cy = VIEW:center(toDisp(i))
      local alpha = 1
      if anim and i == anim.mv.to then alpha = 1 - smooth(anim.t) end   -- il pezzo mangiato svanisce
      if anim and anim.mv.flag == "ep" and i == anim.mv.to + (Chess.color(anim.mv.piece) == "w" and 8 or -8) then
        alpha = 1 - smooth(anim.t)
      end
      Pieces.draw(p, cx, cy, CELL, alpha, i == selected and 1 or 0)
    end
  end

  -- Suggerimento: il pezzo da muovere (e poi la casella)
  if hintMv then
    local d = toDisp(hintMv.from)
    VIEW:outline(d, Ui.alpha(Ui.C.mark, 0.5 + 0.5 * pulse), 3, 2)
    if hintLevel >= 2 then
      VIEW:outline(toDisp(hintMv.to), Ui.alpha(Ui.C.mark, 0.5 + 0.5 * pulse), 3, 2)
      local fx, fy = VIEW:center(d)
      local tx, ty = VIEW:center(toDisp(hintMv.to))
      love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.5))
      love.graphics.setLineWidth(2)
      love.graphics.line(fx, fy, tx, ty)
      love.graphics.setLineWidth(1)
    end
  end

  -- Il pezzo che scivola, sopra tutti
  if anim then
    local fx, fy = VIEW:center(toDisp(anim.mv.from))
    local tx, ty = VIEW:center(toDisp(anim.mv.to))
    local e = smooth(math.min(1, anim.t))
    local p = anim.mv.promo and anim.t > 0.6 and (anim.mv.piece == "P" and anim.mv.promo:upper() or anim.mv.promo) or anim.mv.piece
    Pieces.draw(p, fx + (tx - fx) * e, fy + (ty - fy) * e, CELL, 1, math.sin(e * math.pi))
  end

  -- La mossa sbagliata: il pezzo va verso la casella, trema e torna
  if wrong then
    local fx, fy = VIEW:center(toDisp(wrong.from))
    local tx, ty = VIEW:center(toDisp(wrong.to))
    local k = wrong.t / S.WRONG_TIME
    local reach = math.sin(math.min(1, k * 1.4) * math.pi) * 0.45
    local shake = math.sin(wrong.t * 60) * 3 * (1 - k)
    Pieces.draw(wrong.piece, fx + (tx - fx) * reach + shake, fy + (ty - fy) * reach, CELL, 1, 0.5)
    VIEW:outline(toDisp(wrong.to), Ui.C.mid, 2, 3)
  end
end

local function drawHelp()
  if phase ~= "play" or busy() or showing then return end
  for i in pairs(targets()) do
    VIEW:dot(toDisp(i), Ui.alpha(Ui.C.mark, mode == "demo" and 0.6 or 1), s.pos.board[i] and 7 or 5.5)
  end
  if cursor and (mode ~= "demo" or selected) then VIEW:cursor(cursor, Ui.C.mark) end
end

-- La colonna sinistra: il problema, chi muove, le mosse giocate
local function drawLeft()
  local cx = SIDE_W / 2
  local p = s.puzzle
  local grp = 0
  local total = 0
  for _, q in ipairs(Puzzles) do
    if q.n == p.n then
      total = total + 1
      if q == p then grp = total end
    end
  end
  Ui.text(string.format("MATE IN %d · %02d / %02d", p.n, grp, total), 0, 14, Ui.C.mid, Fonts.tiny, "center", SIDE_W)
  Ui.text(p.name, 0, 34, Ui.C.ink, Fonts.bold, "center", SIDE_W)

  -- Chi muove: il re del suo colore, che "respira" quando tocca a lui
  local mine = s.side == "w" and "K" or "k"
  local myTurn = phase == "play" and Logic.myTurn(s) and not anim
  Pieces.draw(mine, cx - 60, 86, 34, myTurn and 1 or 0.5, myTurn and 0.5 + 0.5 * math.sin(Ui.time * 3) or 0)
  Ui.text(s.side == "w" and "WHITE" or "BLACK", cx - 36, 72, Ui.C.ink, Fonts.small)
  Ui.text("TO PLAY AND MATE", cx - 36, 92, Ui.C.mid, Fonts.tiny)

  -- Le mosse: tue in nero, risposte in grigio
  local y = 124
  local n = 1
  for k = 1, #s.history, 2 do
    local a, b = s.history[k], s.history[k + 1]
    Ui.text(string.format("%d.", n), cx - 92, y, Ui.C.mid, Fonts.small, "right", 26)
    Ui.text(a, cx - 56, y, Ui.C.ink, Fonts.small)
    if b then Ui.text(b, cx + 22, y, Ui.C.mid, Fonts.small) end
    y, n = y + 22, n + 1
  end
  for k = n, p.n do
    Ui.text(string.format("%d.", k), cx - 92, y, Ui.C.line, Fonts.small, "right", 26)
    Ui.text("...", cx - 56, y, Ui.C.line, Fonts.small)
    y = y + 22
  end

  -- Messaggio / risultato
  if phase == "solved" then
    Dot.drawCentered("MATE", cx, 214, 4, Ui.C.accent, Ui.C.ghost)
    local why = ({ clean = "SOLVED · FIRST TRY", helped = "SOLVED WITH HELP",
                   shown = "SOLUTION SHOWN", demo = "DEMO" })[result] or ""
    Ui.text(why, 0, 252, Ui.C.ink, Fonts.tiny, "center", SIDE_W)
    if mode ~= "demo" then
      Ui.text(Platform.touch and "TAP  NEXT PUZZLE" or "ENTER / TAP  NEXT PUZZLE", 0, 272, Ui.C.mid, Fonts.tiny, "center", SIDE_W)
    end
  elseif message then
    local hot = messageT < 1.2 and (message:find("TRY AGAIN") or message:find("HINT") or message:find("MOVE THE"))
    Ui.text(message, 0, 230, hot and Ui.C.accent or Ui.C.mid, Fonts.tiny, "center", SIDE_W)
  end
  if mode == "demo" then
    Ui.text(Platform.touch and "THE COMPUTER SOLVES" or "THE COMPUTER SOLVES\nP PAUSE · ESC MENU", cx - 110, H - 46, Ui.C.mid, Fonts.tiny, "center", 220)
  end
end

-- La colonna destra: i pulsanti grandi
local function drawRight()
  local cx = W - SIDE_W / 2
  if mode == "demo" then
    Ui.text("DEMO", cx - 90, 40, Ui.C.ink, Fonts.bold, "center", 180)
    Ui.text(Platform.touch and "GO BACK TO TRY\nTHE PUZZLES YOURSELF" or "PRESS ESC TO TRY\nTHE PUZZLES YOURSELF", cx - 110, 70, Ui.C.mid, Fonts.tiny, "center", 220)
    return
  end
  local solved = Scores.solved(Puzzles)
  Ui.text(string.format("SOLVED %02d / %02d", solved, #Puzzles), cx - 110, 40, Ui.C.mid, Fonts.tiny, "center", 220)
  Ui.text(string.format("MISTAKES %02d", s.mistakes), cx - 110, 60, s.mistakes > 0 and Ui.C.ink or Ui.C.mid, Fonts.tiny, "center", 220)
  for b, btn in ipairs(BUTTONS) do
    local y = BTN_Y + (b - 1) * BTN_STEP
    local live = phase ~= "solved" or btn.id == "retry" or btn.id == "next"
    if btn.id == "next" and phase == "solved" then
      love.graphics.setColor(Ui.C.accent)
    else
      love.graphics.setColor(live and Ui.C.white or Ui.C.ghost)
    end
    love.graphics.rectangle("fill", BTN_X, y, BTN_W, BTN_H, BTN_H / 2)
    love.graphics.setColor(live and Ui.C.line or Ui.C.ghost)
    love.graphics.rectangle("line", BTN_X + 0.5, y + 0.5, BTN_W - 1, BTN_H - 1, BTN_H / 2)
    local hot = btn.id == "next" and phase == "solved"
    local ink = hot and Ui.C.white or (live and Ui.C.ink or Ui.C.line)
    if Platform.mobile then
      Ui.text(btn.label, BTN_X, y + BTN_H / 2 - 11, ink, Fonts.bold, "center", BTN_W)
    else
      Ui.text(btn.label, BTN_X + 18, y + 8, ink, Fonts.tiny)
      Ui.text(btn.key, BTN_X + BTN_W - 34, y + 8, hot and Ui.C.white or Ui.C.mid, Fonts.tiny, "center", 16)
    end
  end
  if not Platform.touch then
    Ui.text("ARROWS + ENTER · BACKSPACE UNDO", cx - 120, H - 40, Ui.C.mid, Fonts.tiny, "center", 240)
  end
end

local function pauseChipIndex() return 3 end

function M.draw()
  local p = s.puzzle
  local chips = { { mode == "demo" and "DEMO" or ("MATE IN " .. p.n), true },
                  { mode == "demo" and ("MATE IN " .. p.n) or string.format("%02d/%02d", index, #Puzzles), false },
                  { "PAUSE", phase == "pause" } }
  local status
  if phase == "solved" then status = "CHECKMATE"
  elseif Logic.myTurn(s) then status = (s.side == "w" and "WHITE" or "BLACK") .. " TO MOVE"
  else status = "REPLY..." end
  Ui.header("CHESS PUZZLES", chips, status, phase == "play")

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board")
  drawBoard()
  if phase ~= "pause" then
    drawPieces()
    drawHelp()
  end
  Arrange.pop()
  love.graphics.pop()
  if phase == "pause" then Pause.draw("CHESS PUZZLES · " .. p.name) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "ARROWS", "MOVE" }, { "ENTER", "PICK" }, { "H", "HINT" }, { "N", "NEXT" }, { "ESC", "MENU" } }
  end
  local solved = Scores.solved(Puzzles)
  Ui.footer(
    { { s.step / p.n, "ink", "MOVE", string.format("%d/%d", math.min(p.n, s.step + (s.done and 0 or 1)), p.n) },
      { math.min(1, s.mistakes / 3), "mid", "MISS", string.format("%02d", s.mistakes) },
      { solved / #Puzzles, "white", "DONE", string.format("%02d", solved) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "PIECE" }, { "TAP", "SQUARE" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera
-- ---------------------------------------------------------
local function moveCursor(dc, dr)
  local c, r = (cursor - 1) % 8, math.floor((cursor - 1) / 8)
  c, r = (c + dc) % 8, (r + dr) % 8
  cursor = r * 8 + c + 1
  Sfx.play("move")
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and phase == "play" then togglePause() return end
    toMenu()
    return
  end
  if key == "p" then togglePause() return end
  if phase == "pause" then pauseAction(Pause.keypressed(key)) return end
  if mode == "demo" then return end
  if phase == "solved" then
    if (key == "return" or key == "kpenter" or key == "space" or key == "n") and phaseTime > S.OVER_TIME then nextPuzzle()
    elseif key == "r" then retry() end
    return
  end
  if key == "left" then moveCursor(-1, 0)
  elseif key == "right" then moveCursor(1, 0)
  elseif key == "up" then moveCursor(0, -1)
  elseif key == "down" then moveCursor(0, 1)
  elseif key == "return" or key == "kpenter" or key == "space" then touch(toSq(cursor))
  elseif key == "backspace" or key == "delete" then
    if selected then selected = nil; Sfx.play("move") end
  elseif key == "h" then hint()
  elseif key == "s" then solution()
  elseif key == "r" then retry()
  elseif key == "n" then nextPuzzle()
  end
end

function M.mousepressed(x, y, button)
  if button == 1 and Ui.chipTextAt(x, y) == "MENU" then toMenu() return end
  if button == 1 and Ui.chipAt(x, y) == pauseChipIndex() then togglePause() return end
  if phase == "pause" then
    if button == 1 then pauseAction(Pause.mousepressed(x, y)) end
    return
  end
  if mode == "demo" then return end
  if button == 2 then selected = nil return end
  if button ~= 1 then return end
  local b = buttonAt(x, y)
  if b then
    pressButton(b)
    return
  end
  if phase == "solved" then
    if phaseTime > S.OVER_TIME and mouseToSq(x, y) then nextPuzzle() end
    return
  end
  local i, d = mouseToSq(x, y)
  if i then
    cursor = d
    touch(i)
  end
end

return M
