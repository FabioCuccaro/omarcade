-- =========================================================
-- Stato: PLAY di SUDOKU
-- Riceve in params:
--   mode    = "play" | "demo" (il computer risolve e spiega)
--   level   = 1..3 (S.LEVELS)
--   saved   = lo schema da riprendere (Scores.loadGame), facoltativo
--   preview = solo per gli screenshot ("play" | "notes" | "pause" | "gameover")
--
--   Tastiera: frecce/WASD cursore, 1-9 scrive, 0/BACKSPACE/CANC
--   cancella, N appunti, INVIO cifra dopo (per il gamepad), U/Z UNDO,
--   Y REDO, H aiuto, P pausa.
--   Dito o mouse: tocco su una casella, poi sul tastierino.
--
-- Lo schema nasce in una coroutine, un pezzetto per frame: sul
-- telefono può volerci un attimo e lo schermo non si deve bloccare.
-- Uscendo (o chiudendo) lo schema resta salvato: GO ON nel menu.
-- =========================================================

local Registry     = require("games.sudoku.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Platform     = require("core.platform")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local Theme        = require("core.theme")
local Arrange      = require("core.arrange")
local Pause        = require("core.pause")
local History      = require("core.history")
local S            = require("games.sudoku.settings")
local Logic        = require("games.sudoku.logic")
local Scores       = require("games.sudoku.scores")

local M = {}

M.portrait = true

local W = 880
local CELL = S.CELL
local BW = 9 * CELL
local BX, BY = (W - BW) / 2, (Arrange.SIDE_H - BW) / 2
local BOARD_RECT = { x = BX, y = BY, w = BW, h = BW }

local mode, level, conf, preview
local maker                     -- la coroutine che crea lo schema, o nil
local g, hist, clash            -- partita, storia, caselle in contrasto
local phase, phaseTime          -- "make" | "play" | "won"
local paused, isRecord
local time, hints
local cursor, notesOn, pop      -- pop[i] = 1..0, la cifra appena scritta
local message                   -- il perché dell'ultimo aiuto
local demoT

local function clock(t) return string.format("%d:%02d", math.floor(t / 60), math.floor(t % 60)) end
local function layout() return Arrange.layout(BOARD_RECT, S.SIDE_W, Screen.portrait and (Platform.mobile and S.SIDE_H_PHONE or S.SIDE_H_TALL) or nil) end

local function filled()
  return 81 - Logic.count(g.s.cells, 0)
end

-- ---------------------------------------------------------
local function begin(game, t, h)
  g = game
  hist = History.new(g.s, Logic.copyState)
  clash = Logic.conflicts(g.s.cells)
  time, hints = t or 0, h or 0
  phase, phaseTime, maker, demoT = "play", 0, nil, 0
  cursor = 41
  print(string.format("Sudoku: schema %s, %d indizi", conf.name, filled()))
end

local function newGame()
  conf = S.LEVELS[level]
  phase, phaseTime, paused, isRecord = "make", 0, false, false
  g, notesOn, pop, message = nil, false, {}, nil
  time, hints = 0, 0
  maker = coroutine.create(function()
    return Logic.generate(level, function(n) return love.math.random(n) end, coroutine.yield)
  end)
end

local function make()
  local start = love.timer.getTime()
  repeat
    local ok, puzzle, solution = coroutine.resume(maker)
    if not ok then error(puzzle) end
    if puzzle then begin(Logic.new(puzzle, solution)) return end
  until love.timer.getTime() - start > S.MAKE_TIME
end

local function save()
  if mode ~= "play" or preview or phase ~= "play" then return end
  -- uno schema mai toccato non prende il posto di quello salvato
  if hist:size() > 1 or hints > 0 then Scores.saveGame(g, level, time, hints) end
end

local function finish()
  phase, phaseTime = "won", 0
  if mode == "play" and not preview then
    Scores.set(conf.id .. "-solved", (Scores.best[conf.id .. "-solved"] or 0) + 1)
    if hints == 0 then isRecord = Scores.submit(conf.id .. "-time", math.floor(time)) end
    Scores.clearGame()
  end
  Sfx.play("sd_won")
  if isRecord then Sfx.play("sd_record") end
  print(string.format("Sudoku: %s risolto in %s, %d aiuti", conf.name, clock(time), hints))
end

local function canEdit() return phase == "play" and not paused end

-- Dopo ogni cambiamento
local function changed()
  hist:push(g.s)
  clash = Logic.conflicts(g.s.cells)
  save()
end

-- La casella i ha appena completato una riga, una colonna o un riquadro?
local function unitDone(i)
  for _, u in ipairs({ Logic.row(i), 9 + Logic.col(i), 18 + Logic.box(i) }) do
    local ok = true
    for _, j in ipairs(Logic.UNITS[u]) do
      if g.s.cells[j] == 0 or clash[j] then ok = false break end
    end
    if ok then return true end
  end
  return false
end

local function write(i, d)
  if not canEdit() then return end
  if not Logic.write(g, i, d) then
    if g.given[i] then Sfx.play("nope") end
    return
  end
  cursor, message = i, nil
  changed()
  if d == 0 then Sfx.play("sd_erase") return end
  pop[i] = 1
  if clash[i] then Sfx.play("sd_clash")
  elseif Logic.solved(g) then finish()
  else Sfx.play(unitDone(i) and "sd_unit" or "sd_put") end
end

-- Una cifra dal tastierino o dalla tastiera
local function digit(d)
  if not canEdit() then return end
  if notesOn and d ~= 0 then
    if Logic.note(g, cursor, d) then
      changed()
      Sfx.play("sd_note")
    else Sfx.play("nope") end
  elseif d ~= 0 and g.s.cells[cursor] == d then
    write(cursor, 0)              -- la stessa cifra di nuovo: la toglie
  else
    write(cursor, d)
  end
end

local function restore(s, sound)
  if not s then Sfx.play("nope") return end
  g.s = s
  clash = Logic.conflicts(g.s.cells)
  message = nil
  Sfx.play(sound)
  save()
end

local function undo() if mode ~= "demo" and canEdit() then restore(hist:undo(), "sd_undo") end end
local function redo() if mode ~= "demo" and canEdit() then restore(hist:redo(), "sd_redo") end end

local WHERE = { BOX = "IN THIS BOX", ROW = "IN THIS ROW", COLUMN = "IN THIS COLUMN" }

-- Aiuto: prima un errore, se c'è; altrimenti la prossima cifra e il perché
local function hint()
  if not canEdit() then return end
  local text
  local wrong = Logic.mistake(g)
  if wrong then
    cursor = wrong
    text = string.format("THIS %d IS WRONG", g.s.cells[wrong])
  else
    local i, d, why = Logic.hint(g.s.cells, g.solution)
    if not i then return end
    write(i, d)
    if WHERE[why] then text = string.format("%d HAS ONLY ONE PLACE\n%s", d, WHERE[why])
    elseif why == "CELL" then text = string.format("ONLY %d FITS HERE:\nTHE OTHERS ARE TAKEN", d)
    else text = string.format("%d, BY CROSSING OUT\nPAIRS AND ALIGNED DIGITS", d) end
  end
  if mode ~= "demo" then
    hints = hints + 1
    save()
    Sfx.play("sd_hint")
  end
  message = text
end

local function toggleNotes()
  if mode == "demo" or not canEdit() then return end
  notesOn = not notesOn
  Sfx.play("select", notesOn and 1.2 or 0.9)
end

local function togglePause()
  if phase ~= "play" then return end
  paused = not paused
  if paused then Pause.open({ newGame = true }); save() end
  Sfx.play("select", paused and 0.7 or 1)
end

local function toMenu()
  Sfx.play("select", 0.5)
  StateManager.switch(Registry.menu)
end

local function pauseAction(a)
  if a == "resume" then togglePause()
  elseif a == "restart" then
    -- lo stesso schema da capo; il tempo e gli aiuti restano
    paused = false
    if hist:canUndo() and mode ~= "demo" then
      restore(hist:reset(), "sd_undo")
      Ui.toast("CLEARED · UNDO BRINGS IT BACK", 2)
    end
  elseif a == "new" then
    save()               -- finché non tocchi il nuovo, CONTINUE riapre questo
    Sfx.play("select")
    newGame()
  elseif a == "menu" then toMenu()
  end
end

-- Screenshot: sempre lo stesso schema, a metà o finito
local function makePreview(kind)
  local seed = love.math.newRandomGenerator(9)
  begin(Logic.new(Logic.generate(level, function(n) return seed:random(n) end)))
  time = 247
  local steps = kind == "gameover" and 81 or 14
  for _ = 1, steps do
    local i, d = Logic.hint(g.s.cells, g.solution)
    if not i then break end
    Logic.write(g, i, d)
    hist:push(g.s)
    cursor = i
  end
  if kind == "gameover" then phase, phaseTime, isRecord = "won", 10, true return end
  if kind == "notes" then
    -- appunti ovunque, e una cifra in contrasto
    notesOn = true
    local cand = Logic.candidates(g.s.cells)
    for i = 1, 81 do g.s.notes[i] = cand[i] end
    for i = 1, 81 do
      if g.s.cells[i] == 0 then
        for _, j in ipairs(Logic.UNITS[Logic.row(i)]) do
          if g.given[j] then Logic.write(g, i, g.s.cells[j]); cursor = i break end
        end
        break
      end
    end
  end
  clash = Logic.conflicts(g.s.cells)
  if kind == "pause" then paused = true; Pause.open({ newGame = true }) end
end

-- =========================================================

function M.enter(previousState, params)
  mode, level, preview = params.mode or "play", params.level or S.DEFAULT_LEVEL, params.preview
  print("Entered state: sudoku play (" .. mode .. ")")
  newGame()
  if preview then makePreview(preview)
  elseif params.saved then begin(params.saved.g, params.saved.time, params.saved.hints) end
end

function M.leave() save() end

function M.update(dt)
  if paused then return end
  phaseTime = phaseTime + dt
  if phase == "make" then make() return end
  for i, t in pairs(pop) do
    t = t - dt / S.POP_TIME
    pop[i] = t > 0 and t or nil
  end
  if phase == "won" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then
      level = level % #S.LEVELS + 1
      newGame()
    end
    return
  end
  if not preview then time = time + dt end
  if mode == "demo" then
    demoT = demoT + dt
    if demoT >= S.DEMO_STEP then demoT = 0; hint() end
  end
end

-- =========================================================
-- Disegno
-- =========================================================

local function cellXY(i) return BX + (Logic.col(i) - 1) * CELL, BY + (Logic.row(i) - 1) * CELL end

local function drawOver()
  local a = math.min(1, phaseTime / 0.4)
  local bw, bh = 300, 124
  local x0, y0 = BX + BW / 2 - bw / 2, BY + BW / 2 - bh / 2
  love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.96 * a))
  love.graphics.rectangle("fill", x0, y0, bw, bh, 6)
  love.graphics.setColor(Ui.alpha(Ui.C.line, a))
  love.graphics.rectangle("line", x0 + 0.5, y0 + 0.5, bw - 1, bh - 1, 6)
  Dot.drawCentered("SOLVED", x0 + bw / 2, y0 + 14, 4, Ui.alpha(Ui.C.accent, a))
  Ui.text(clock(time) .. (hints > 0 and string.format(" · %d %s", hints, hints == 1 and "HINT" or "HINTS") or ""),
    x0, y0 + 52, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", bw)
  if isRecord then Ui.text("BEST TIME", x0, y0 + 74, Ui.alpha(Ui.C.accent, a), Fonts.tiny, "center", bw) end
  if mode ~= "demo" then
    Ui.text(Platform.touch and "TAP  NEW PUZZLE" or "ENTER  NEW PUZZLE  ·  ESC  MENU",
      x0, y0 + 98, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", bw)
  end
end

local function drawBoard()
  love.graphics.setColor(Ui.C.white)
  love.graphics.rectangle("fill", BX, BY, BW, BW)
  local same = g and g.s.cells[cursor] or 0

  -- fondi: chi è nella riga, colonna o riquadro del cursore; le cifre
  -- uguali a quella scelta; i contrasti
  for i = 1, g and phase == "play" and 81 or 0 do
    local x, y = cellXY(i)
    local color
    if clash[i] and not g.given[i] then color = Ui.C.mark
    elseif same ~= 0 and g.s.cells[i] == same then color = Ui.C.trail
    elseif Logic.row(i) == Logic.row(cursor) or Logic.col(i) == Logic.col(cursor) or Logic.box(i) == Logic.box(cursor) then
      color = Ui.C.sunken
    end
    if color then
      love.graphics.setColor(color)
      love.graphics.rectangle("fill", x, y, CELL, CELL)
    end
  end

  -- linee: sottili tra le caselle, spesse tra i riquadri
  love.graphics.setColor(Ui.C.line)
  love.graphics.setLineWidth(1)
  for k = 1, 8 do
    if k % 3 ~= 0 then
      love.graphics.line(BX + k * CELL, BY, BX + k * CELL, BY + BW)
      love.graphics.line(BX, BY + k * CELL, BX + BW, BY + k * CELL)
    end
  end
  love.graphics.setColor(Ui.C.ink)
  love.graphics.setLineWidth(2)
  for k = 0, 9, 3 do
    love.graphics.line(BX + k * CELL, BY - 1, BX + k * CELL, BY + BW + 1)
    love.graphics.line(BX - 1, BY + k * CELL, BX + BW + 1, BY + k * CELL)
  end
  love.graphics.setLineWidth(1)

  if phase == "make" then
    Ui.text("MAKING A PUZZLE" .. ("."):rep(math.floor(Ui.time * 3) % 4), BX, BY + BW / 2 - 10, Ui.C.mid, Fonts.small, "center", BW)
    return
  end

  -- cifre e appunti. Sui fondi colorati la cifra dev'essere sempre
  -- leggibile: nei temi classici la sceglie Theme.onHue (sull'oro di
  -- TABLE serve scura, sul rosso chiara)
  local onTrail = Theme.classic and Theme.onHue(Ui.C.trail) or Ui.C.ink
  local onMark = Theme.classic and Theme.onHue(Ui.C.mark) or Ui.C.white
  for i = 1, 81 do
    local x, y = cellXY(i)
    local d = g.s.cells[i]
    if d ~= 0 then
      local bad = clash[i] and phase == "play"
      local color = g.given[i] and Ui.C.ink or bad and onMark or Ui.C.accent
      if phase == "play" and d == same and (g.given[i] or not bad) then color = onTrail end
      local p = 3
      Dot.drawCentered(tostring(d), x + CELL / 2 + 0.5, y + (CELL - 7 * p) / 2 + 0.5 - (pop[i] or 0) * 4, p, color)
      -- un indizio in contrasto: sottolineato
      if bad and g.given[i] then
        love.graphics.setColor(Ui.C.mark)
        love.graphics.rectangle("fill", x + 6, y + CELL - 6, CELL - 12, 3)
      end
    elseif g.s.notes[i] ~= 0 then
      for k = 1, 9 do
        if Logic.hasNote(g, i, k) then
          Ui.text(tostring(k), x + 1 + ((k - 1) % 3) * 11, y - 1 + math.floor((k - 1) / 3) * 11,
            k == same and Ui.C.accent or Ui.C.mid, Fonts.tiny, "center", 12)
        end
      end
    end
  end

  if phase == "play" then
    local x, y = cellXY(cursor)
    love.graphics.setColor(clash[cursor] and not g.given[cursor] and Ui.C.ink or Ui.C.accent)
    love.graphics.setLineWidth(3)
    love.graphics.rectangle("line", x + 1, y + 1, CELL - 2, CELL - 2, 3)
    love.graphics.setLineWidth(1)
  else
    drawOver()
  end
end

local function drawLeft()
  local cx = S.SIDE_W / 2
  Ui.text("TIME", cx - 110, 18, Ui.C.mid, Fonts.tiny, "center", 220)
  Dot.drawCentered(clock(time), cx, 40, 4, Ui.C.ink, Ui.C.ghost)
  local best = Scores.best[conf.id .. "-time"]
  Ui.text(mode == "demo" and "DEMO · NO RECORDS" or conf.name .. " · BEST " .. (best and clock(best) or "--"),
    cx - 110, 78, Ui.C.mid, Fonts.tiny, "center", 220)
  local n = g and filled() or 0
  Ui.text(string.format("%d OF 81", n), cx - 110, 112, Ui.C.ink, Fonts.small, "center", 220)
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("fill", cx - 80, 138, 160, 4, 2)
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", cx - 80, 138, 160 * n / 81, 4, 2)
  if hints > 0 then
    Ui.text(string.format("%d %s USED", hints, hints == 1 and "HINT" or "HINTS"), cx - 110, 154, Ui.C.mid, Fonts.tiny, "center", 220)
  end
  if message then Ui.text(message, cx - 112, 182, Ui.C.accent, Fonts.tiny, "center", 224) end
  if not Screen.portrait then
    Ui.text(mode == "demo" and Ui.demoHelp()
      or Platform.touch and "TAP A CELL, THEN A DIGIT\nLEAVING SAVES THE PUZZLE"
      or "ARROWS + 1-9 · 0 ERASE\nN NOTES · U UNDO · H HINT\nLEAVING SAVES THE PUZZLE",
      cx - 112, 296, Ui.C.mid, Fonts.tiny, "center", 224)
  end
end

-- ---------------------------------------------------------
-- Il tastierino: 9 cifre (con quante ne mancano), NOTES, ERASE
-- ---------------------------------------------------------
local PAD, KEY_H               -- le caselle dei tasti e la loro altezza

local function placePad()
  local kw, kh, PAD_Y = S.KEY_W, S.KEY_H, 24
  if Platform.mobile then
    local q = Screen.portrait and S.KEY_TALL or S.KEY_PHONE
    kw, kh, PAD_Y = q.w, q.h, 12
  end
  KEY_H = kh
  local PAD_X = W - S.SIDE_W / 2 - (3 * kw + 2 * S.KEY_GAP) / 2
  local WIDE = (3 * kw + S.KEY_GAP) / 2
  local keys = {}
  for d = 1, 9 do
    keys[d] = { d = d, x = PAD_X + (d - 1) % 3 * (kw + S.KEY_GAP),
                y = PAD_Y + math.floor((d - 1) / 3) * (kh + S.KEY_GAP), w = kw }
  end
  local y = PAD_Y + 3 * (kh + S.KEY_GAP) + 4
  keys[10] = { notes = true, x = PAD_X, y = y, w = WIDE }
  keys[11] = { d = 0, x = PAD_X + WIDE + S.KEY_GAP, y = y, w = WIDE }
  PAD = keys
end

local function drawRight()
  placePad()
  local big = Platform.mobile
  local f, dy = big and Fonts.small or Fonts.tiny, KEY_H / 2 - (big and 9 or 7)
  for _, k in ipairs(PAD) do
    local on = k.notes and notesOn
    love.graphics.setColor(on and Ui.C.accent or Ui.C.white)
    love.graphics.rectangle("fill", k.x, k.y, k.w, KEY_H, 5)
    if not on then
      love.graphics.setColor(Ui.C.line)
      love.graphics.rectangle("line", k.x + 0.5, k.y + 0.5, k.w - 1, KEY_H - 1, 5)
    end
    if k.notes then
      Ui.text(notesOn and "NOTES ON" or "NOTES", k.x, k.y + dy, on and Ui.C.white or Ui.C.ink, f, "center", k.w)
    elseif k.d == 0 then
      Ui.text("ERASE", k.x, k.y + dy, Ui.C.ink, f, "center", k.w)
    else
      local left = g and 9 - Logic.count(g.s.cells, k.d) or 9
      Dot.drawCentered(tostring(k.d), k.x + k.w / 2 - 8, k.y + KEY_H / 2 - (big and 14 or 10), big and 4 or 3, left > 0 and Ui.C.ink or Ui.C.line)
      if left > 0 then Ui.text(tostring(left), k.x + k.w - 24, k.y + 4, Ui.C.mid, Fonts.tiny, "right", 18) end
    end
  end
  if not Screen.portrait and not big then
    Ui.text("THE SMALL NUMBER IS\nHOW MANY ARE LEFT", W - S.SIDE_W + 1, 252, Ui.C.mid, Fonts.tiny, "center", 228)
  end
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or "PLAY", true } }
  if mode ~= "demo" then
    for _, c in ipairs({ "UNDO", "REDO", "HINT" }) do chips[#chips + 1] = { c, false } end
  end
  chips[#chips + 1] = { "PAUSE", paused }
  local left = g and 81 - filled() or 0
  Ui.header("SUDOKU", chips, phase == "won" and "SOLVED" or phase == "make" and "ONE MOMENT" or string.format("%d TO GO", left),
    phase == "play" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board"); drawBoard(); Arrange.pop()
  love.graphics.pop()
  if paused then Pause.draw(string.format("SUDOKU · %s · %s", conf.name, clock(time))) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "1-9", "WRITE" }, { "N", "NOTES" }, { "H", "HINT" }, { "ESC", "MENU" } }
  end
  Ui.footer(
    { { (level - 1) / (#S.LEVELS - 1), "ink", "LEVEL", conf.name:sub(1, 4) },
      { (81 - left) / 81, "mid", "FULL", string.format("%02d", 81 - left) },
      { math.min(1, hints / 10), "white", "HINTS", string.format("%02d", hints) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "CELL, THEN DIGIT" } } or nil)
end

-- ---------------------------------------------------------
-- Comandi
-- ---------------------------------------------------------
local function again()
  if mode == "demo" or phaseTime < S.OVER_TIME then return end
  Sfx.play("select")
  newGame()
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then toMenu() return end      -- niente da perdere: resta salvato
  if key == "p" then togglePause() return end
  if paused then pauseAction(Pause.keypressed(key)) return end
  if mode == "demo" or phase == "make" then return end
  local enter = key == "return" or key == "kpenter"
  if phase == "won" then
    if enter or key == "space" then again() end
    return
  end
  local d = tonumber(key:match("^kp(%d)$") or key:match("^%d$"))
  if d then digit(d) return end
  if key == "backspace" or key == "delete" then digit(0) return end
  if key == "u" or key == "z" then undo() return end
  if key == "y" then redo() return end
  if key == "h" then hint() return end
  if key == "n" or key == "space" then toggleNotes() return end
  if enter then
    if not g.given[cursor] then write(cursor, (g.s.cells[cursor] + 1) % 10) else Sfx.play("nope") end
    return
  end
  local x, y = Logic.col(cursor) - 1, Logic.row(cursor) - 1
  if key == "left" or key == "a" then x = (x - 1) % 9
  elseif key == "right" or key == "d" then x = (x + 1) % 9
  elseif key == "up" or key == "w" then y = (y - 1) % 9
  elseif key == "down" or key == "s" then y = (y + 1) % 9
  else return end
  cursor = y * 9 + x + 1
  Sfx.play("move")
end

function M.mousepressed(x, y, button)
  if button ~= 1 then return end
  local chip = Ui.chipTextAt(x, y)
  if chip == "PAUSE" then togglePause() return end
  if paused then pauseAction(Pause.mousepressed(x, y)) return end
  if mode == "demo" or phase == "make" then return end
  if phase == "won" then again() return end
  if chip == "UNDO" then undo() return end
  if chip == "REDO" then redo() return end
  if chip == "HINT" then hint() return end
  local lay = layout()
  local px, py = x - L.FIELD_X, y - L.FIELD_Y
  local bx, by = Arrange.toBoard(lay, px, py)
  local cx, cy = math.floor((bx - BX) / CELL), math.floor((by - BY) / CELL)
  if cx >= 0 and cx < 9 and cy >= 0 and cy < 9 then
    cursor = cy * 9 + cx + 1
    Sfx.play("move")
    return
  end
  local k = lay.right.k or 1
  local rx, ry = (px - lay.right.x) / k, (py - lay.right.y) / k
  placePad()
  for _, key in ipairs(PAD) do
    if rx >= key.x and rx < key.x + key.w and ry >= key.y and ry < key.y + KEY_H then
      if key.notes then toggleNotes() else digit(key.d) end
      return
    end
  end
end

return M
