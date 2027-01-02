-- =========================================================
-- core/tablegame.lua – il "tavolo" comune dei giochi a turni
-- (Backgammon, Gomoku, Dots, Mancala, Yacht, Domino, Go)
--
-- Qui c'è tutto quello che è uguale: menu, turni, il computer che
-- pensa a fette, UNDO, pausa, fine partita, salvataggio, record,
-- demo, tasti e dita. Un gioco porta solo le sue regole e il disegno.
--
--   return TableGame.new({
--     id, title, info, tagline, rules,
--     names = { "BLACK", "WHITE" },  -- i due giocatori; contro il computer tu sei il primo
--     art = function(cx, cy, side) end,   -- per il menu (80x60)
--     icon = function(x, y, w, h) end,    -- cartuccia del launcher
--     draw = function(s, v) end,          -- il tavolo (vedi sotto)
--     mark = function(p, cx, cy, r) end,  -- facoltativo: il pezzo del giocatore p
--     noUndo, hidden,   -- niente UNDO; in due si copre il tavolo a ogni cambio
--     confirm,          -- col dito: primo tocco anteprima, secondo gioca
--     delay,            -- secondi prima che il computer muova
--     logic = Logic,
--   })
--
--   Logic.new(mode) -> s          s.turn = 1 | 2, solo numeri/stringhe/tabelle
--   Logic.play(s, mv) -> s nuovo  (quello vecchio resta: così c'è UNDO)
--   Logic.result(s) -> nil | { winner = 1 | 2 | 0, why = "..." }
--   Logic.ai(s, level) -> mv      level 1..3; chiama Logic.breathe() nei cicli lunghi
--   Logic.score(s) -> a, b        facoltativo
--   Logic.undoable(prima, ora)    facoltativo: si può tornare a "prima"?
--
-- draw(s, v): v.x v.y v.w v.h il posto del tavolo. Per rendere toccabile
-- qualcosa: v.spot(x, y, w, h, azione [, chiave]); l'azione di solito
-- chiama v.play(mossa). Le frecce della tastiera girano tra gli stessi
-- punti. v.button(testo, azione, forte) aggiunge un pulsante a destra.
--   v.human  tocca a una persona     v.sel   scelta in corso (si azzera a ogni mossa)
--   v.age    secondi dall'ultima mossa    v.preview  chiave dell'anteprima
--   v.me     il giocatore "in basso" (1 contro il computer; in due chi muove)
-- =========================================================

local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Pause        = require("core.pause")
local Platform     = require("core.platform")
local Screen       = require("core.screen")
local Serial       = require("core.serial")
local Save         = require("core.save")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Theme        = require("core.theme")
local L            = require("core.layout")
local Dot          = require("core.dotfont")
local Text         = require("core.phonemenu").text

local g = love.graphics
local M = {}

local LEVELS = { "EASY", "MEDIUM", "HARD" }
local SIDE_W = 176

-- Il computer pensa dentro una coroutine: nei cicli lunghi le logiche
-- chiamano M.breathe(), che cede il passo dopo una fetta di tempo
local sliceEnd = 0
function M.breathe()
  if coroutine.running() and love.timer and love.timer.getTime() > sliceEnd then coroutine.yield() end
end

local soundsDone = false
local function sounds()
  if soundsDone then return end
  soundsDone = true
  Sfx.define("tb_one",  Sfx.pluck(262, 0.09, Sfx.sine, 0.8),   262, "sine")
  Sfx.define("tb_two",  Sfx.pluck(196, 0.09, Sfx.sine, 0.8),   196, "sine")
  Sfx.define("tb_pick", Sfx.pluck(880, 0.04, Sfx.tri, 0.3),    880, "tri")
  Sfx.define("tb_nope", Sfx.pluck(110, 0.08, Sfx.square, 0.0), 110, "square")
  Sfx.define("tb_undo", Sfx.pluck(392, 0.07, Sfx.tri, -0.3),   392, "tri")
  Sfx.define("tb_win",  Sfx.arp({ 392, 523, 659, 784, 1047 }, 0.08, Sfx.tri), 1047, "tri")
  Sfx.define("tb_end",  Sfx.bell(262, 0.6),                    262, "fm")
end

-- Il segno sopra il tavolo chiaro (righe, numeri): nei due temi classici
-- il tavolo è di legno chiaro anche dove il testo è color crema
function M.line(a)
  local c = Theme.classic and Ui.C.stoneDark or Ui.C.ink
  g.setColor(c[1], c[2], c[3], a or 1)
end
function M.ink() return Theme.classic and Ui.C.stoneDark or Ui.C.ink end

-- La pedina del giocatore p (1 scura, 2 chiara) e un dado: li usano più tavoli
function M.stone(p, cx, cy, r, alpha)
  local body = p == 1 and Ui.C.stoneDark or Ui.C.stoneLight
  local ring = p == 1 and Ui.C.stoneEdge or Ui.C.stoneRing
  g.setColor(body[1], body[2], body[3], alpha or 1)
  g.circle("fill", cx, cy, r, 32)
  g.setColor(ring[1], ring[2], ring[3], (ring[4] or 1) * (alpha or 1))
  g.setLineWidth(1.5)
  g.circle("line", cx, cy, r - 0.5, 32)
  g.circle("line", cx, cy, r * 0.55, 24)
  g.setLineWidth(1)
end

local PIPS = { { 5 }, { 1, 9 }, { 1, 5, 9 }, { 1, 3, 7, 9 }, { 1, 3, 5, 7, 9 }, { 1, 3, 4, 6, 7, 9 } }
function M.die(x, y, size, n, used, held)
  g.setColor(held and Ui.C.trail or Ui.C.white)
  g.rectangle("fill", x, y, size, size, size * 0.18)
  g.setColor(held and Ui.C.accent or Ui.C.line)
  g.setLineWidth(held and 3 or 1.5)
  g.rectangle("line", x, y, size, size, size * 0.18)
  g.setLineWidth(1)
  g.setColor(used and Ui.C.line or held and Ui.C.stoneDark or Ui.C.ink)
  for _, i in ipairs(PIPS[n] or {}) do
    g.circle("fill", x + size * (0.25 + 0.25 * ((i - 1) % 3)), y + size * (0.25 + 0.25 * math.floor((i - 1) / 3)), size * 0.085, 16)
  end
end

function M.new(spec)
  local Logic = spec.logic
  local NAMES = spec.names or { "PLAYER 1", "PLAYER 2" }
  local runFile, recFile = spec.id .. "-run.txt", spec.id .. "-record.txt"
  local record = { won = 0, lost = 0, drawn = 0, two = 0, level = 2 }
  local Menu, Play

  -- ------------------------------------------------- dischi
  local function loadRecord()
    if not love.filesystem.getInfo(recFile) then return end
    for line in love.filesystem.lines(recFile) do
      local k, n = line:match("^(%a+)%s+(%d+)$")
      if k and record[k] then record[k] = tonumber(n) end
    end
    if not LEVELS[record.level] then record.level = 2 end
  end
  local function saveRecord()
    local out = {}
    for _, k in ipairs({ "won", "lost", "drawn", "two", "level" }) do out[#out + 1] = k .. " " .. record[k] end
    Save.write(recFile, table.concat(out, "\n") .. "\n")
  end
  local function clearRun()
    if love.filesystem.getInfo(runFile) then love.filesystem.remove(runFile) end
  end
  local function loadRun()
    if not love.filesystem.getInfo(runFile) then return nil end
    local run = Serial.decode((love.filesystem.read(runFile)))
    if type(run) ~= "table" or type(run.s) ~= "table" or (run.mode ~= "cpu" and run.mode ~= "2p")
      or not LEVELS[run.level] or not pcall(Logic.result, run.s) then
      clearRun()
      return nil
    end
    return run
  end

  -- ------------------------------------------------- la partita
  local mode, level, s, hist, result
  local phase, age, sel, preview, think, curtain, spots, buttons, focus, kb, saving
  local mouse = { x = 0, y = 0 }

  local function cpuTurn() return mode == "demo" or (mode == "cpu" and s.turn == 2) end
  local function me() return mode == "2p" and s.turn or 1 end

  local function persist()
    if not saving or mode == "demo" then return end
    if result or #hist == 0 then clearRun() return end
    Save.write(runFile, Serial.encode({ mode = mode, level = level, s = s }))
  end

  local function finish(silent)
    phase, age, curtain, think = "over", 0, false, nil
    if silent then return end
    local w = result.winner
    Sfx.play((w == 0 or (mode == "cpu" and w == 2)) and "tb_end" or "tb_win")
    if saving and mode ~= "demo" then
      if mode == "2p" then record.two = record.two + 1
      elseif w == 1 then record.won = record.won + 1
      elseif w == 2 then record.lost = record.lost + 1
      else record.drawn = record.drawn + 1 end
      saveRecord()
    end
    persist()
  end

  local function play(mv)
    if phase ~= "play" or not mv then return end
    local before = s
    s = Logic.play(before, mv)
    hist[#hist + 1] = before
    if #hist > 400 then table.remove(hist, 1) end
    age, sel, preview, think = 0, nil, nil, nil
    spots = {}          -- i punti del disegno vecchio non valgono più
    Sfx.play(before.turn == 1 and "tb_one" or "tb_two")
    result = Logic.result(s)
    if result then finish() return end
    if spec.hidden and mode == "2p" and s.turn ~= before.turn then curtain = true end
    persist()
  end

  local function newGame(saved)
    s = saved or Logic.new(mode)
    hist, result = {}, Logic.result(s)
    phase, age, sel, preview, think, focus = "play", 0, nil, nil, nil, 1
    curtain = spec.hidden and mode == "2p" or false
    spots, buttons = {}, {}
  end

  -- Fin dove si può tornare: l'ultima posizione in cui toccava a una persona
  local function undoIndex()
    if spec.noUndo or mode == "demo" or phase == "pause" or (phase == "over" and mode == "cpu") then return nil end
    for i = #hist, 1, -1 do
      if mode == "2p" or hist[i].turn == 1 then
        if Logic.undoable and not Logic.undoable(hist[i], s) then return nil end
        return i
      end
    end
    return nil
  end

  local function undo()
    local i = undoIndex()
    if not i or phase ~= "play" then Sfx.play("tb_nope") return end
    s = hist[i]
    for k = #hist, i, -1 do hist[k] = nil end
    age, sel, preview, think, result = 10, nil, nil, nil, nil
    spots = {}
    Sfx.play("tb_undo")
    persist()
  end

  local function toMenu()
    Sfx.play("select", 0.5)
    StateManager.switch(Menu)
  end

  local function togglePause()
    if phase == "pause" then phase = "play"
    elseif phase == "play" then phase = "pause"; Pause.open()
    else return end
    Sfx.play("select")
  end

  local function pauseAction(a)
    if a == "resume" then togglePause()
    elseif a == "restart" then newGame(); clearRun()
    elseif a == "menu" then toMenu() end
  end

  -- ------------------------------------------------- stato PLAY
  Play = { table = true, landscape = true }

  function Play.enter(prev, params)
    mode = params.mode or "cpu"
    level = params.level or 2
    saving = not params.preview
    kb = false
    mouse.x, mouse.y = Screen.mouse()
    newGame(params.saved)
    if params.preview then
      -- qualche mossa del computer, per avere un tavolo "vissuto"
      for _ = 1, params.preview == "gameover" and 1500 or 8 do
        if Logic.result(s) then break end
        local before = s
        s = Logic.play(s, Logic.ai(s, 1))
        hist[#hist + 1] = before
      end
      result, curtain = Logic.result(s), false
      if result then finish(true); age = 5 end
      if params.preview == "pause" then togglePause() end
    end
  end

  function Play.update(dt)
    if phase == "pause" then return end
    age = age + dt
    if phase == "over" then
      if mode == "demo" and age > 5 then newGame() end
      return
    end
    if not cpuTurn() then
      local mx, my = Screen.mouse()
      if mx ~= mouse.x or my ~= mouse.y then mouse.x, mouse.y, kb = mx, my, false end
      return
    end
    if not think then
      local state, lv = s, mode == "demo" and 2 or level
      think = { t = 0, co = coroutine.create(function() return Logic.ai(state, lv) end) }
    end
    think.t = think.t + dt
    if not think.mv then
      sliceEnd = love.timer.getTime() + 0.010
      local ok, mv = coroutine.resume(think.co)
      if not ok then error(mv) end
      if coroutine.status(think.co) == "dead" then think.mv = mv end
    end
    if think.mv and think.t >= (mode == "demo" and 0.9 or spec.delay or 0.6) then play(think.mv) end
  end

  -- ------------------------------------------------- disegno
  local function button(label, x, y, w, h, action, hot, dim)
    g.setColor(hot and Ui.C.accent or Ui.C.white)
    g.rectangle("fill", x, y, w, h, 8)
    if not hot then
      g.setColor(Ui.C.line)
      g.setLineWidth(1.5)
      g.rectangle("line", x, y, w, h, 8)
      g.setLineWidth(1)
    end
    local px = L.PHONE and 18 or 15
    Text(label, x, y + h / 2 - px * 0.62, px, hot and Ui.C.white or dim and Ui.C.mid or Ui.C.ink,
      { bold = true, align = "center", w = w, max = w - 8 })
    if action then spots[#spots + 1] = { x = x, y = y, w = w, h = h, action = action } end
  end

  local function playerName(p)
    if mode == "cpu" then return p == 1 and "YOU" or "CPU " .. LEVELS[level] end
    if mode == "demo" then return "CPU " .. p end
    return NAMES[p]
  end

  local function card(p, x, y, w, h)
    local turn = phase ~= "over" and s.turn == p
    local won = result and result.winner == p
    g.setColor(Ui.C.white)
    g.rectangle("fill", x, y, w, h, 8)
    g.setColor((turn or won) and Ui.C.accent or Ui.C.line)
    g.setLineWidth((turn or won) and 3 or 1.5)
    g.rectangle("line", x, y, w, h, 8)
    g.setLineWidth(1)
    local tx = x + 10
    if spec.mark then
      spec.mark(p, x + 20, y + h / 2, 11)
      tx = x + 38
    end
    local score
    if Logic.score then score = select(p, Logic.score(s)) end
    local max = x + w - tx - (score and 42 or 8)
    Text(playerName(p), tx, y + h / 2 - 20, 15, Ui.C.ink, { bold = true, max = max })
    local state = "WAITING"
    if phase == "over" then state = won and "WINNER" or (result.winner == 0 and "DRAW" or "")
    elseif turn then state = cpuTurn() and "THINKING" .. string.rep(".", math.floor(Ui.time * 3) % 4) or "TO MOVE" end
    Text(state, tx, y + h / 2 + 3, 13, (turn or won) and Ui.C.accent or Ui.C.mid, { max = max })
    if score then Text(tostring(score), x + w - 48, y + h / 2 - 14, 22, Ui.C.ink, { bold = true, align = "center", w = 42 }) end
  end

  local function drawBanner(x, y, w, h)
    local title = result.winner == 0 and "DRAW"
      or mode == "cpu" and (result.winner == 1 and "YOU WIN" or "CPU WINS")
      or NAMES[result.winner] .. " WINS"
    local pitch = math.min(5, (w * 0.8) / (#title * 6))
    local bw, bh = math.min(w, math.max(260, Dot.width(title, pitch) + 40)), Dot.height(pitch) + 48
    local bx, by = x + (w - bw) / 2, y + (h - bh) / 2
    g.setColor(Ui.alpha(Ui.C.panel, 0.93))
    g.rectangle("fill", bx, by, bw, bh, 10)
    g.setColor(Ui.C.accent)
    g.setLineWidth(2)
    g.rectangle("line", bx, by, bw, bh, 10)
    g.setLineWidth(1)
    Dot.drawCentered(title, bx + bw / 2, by + 12, pitch, Ui.C.accent, Ui.C.ghost)
    Text(result.why or "", bx, by + bh - 27, 15, Ui.C.ink, { align = "center", w = bw, max = bw - 12 })
  end

  function Play.draw()
    local chips = { { mode == "demo" and "DEMO" or mode == "2p" and "2P" or "CPU", true }, { "PAUSE", phase == "pause" } }
    if L.TABLE then chips[#chips + 1] = { "MENU", false } end
    local status = phase == "over" and (result.why or "GAME OVER") or (playerName(s.turn) .. (playerName(s.turn) == "YOU" and "R TURN" or " TO MOVE"))
    Ui.header(spec.title, chips, status, phase == "play")
    Ui.panel()
    spots, buttons = {}, {}

    if phase == "pause" then
      Pause.draw(spec.title)
    else
      local fx, fy, fw, fh = Screen.field()
      local x, y, w, h = fx + 10, fy + 10, fw - SIDE_W - 28, fh - 20
      local human = phase == "play" and not cpuTurn() and not curtain
      local v = { x = x, y = y, w = w, h = h, sel = sel, human = human, age = age, preview = preview, me = me(),
                  over = phase == "over" }
      function v.spot(sx, sy, sw, sh, action, key)
        if human then spots[#spots + 1] = { x = sx, y = sy, w = sw, h = sh, action = action, key = key } end
      end
      function v.button(label, action, hot)
        buttons[#buttons + 1] = { label = label, action = action, hot = hot }
      end
      function v.play(mv) play(mv) end
      function v.select(value) sel = value; v.sel = value; Sfx.play("tb_pick") end
      function v.nope(text) Sfx.play("tb_nope"); if text then Ui.toast(text) end end

      if curtain then
        Dot.drawCentered("PASS", x + w / 2, y + h / 2 - 70, 7, Ui.C.ink, Ui.C.ghost)
        Text(NAMES[s.turn] .. ", YOUR TURN. NO PEEKING!", x, y + h / 2, 17, Ui.C.mid, { align = "center", w = w })
        button("SHOW MY TILES", x + w / 2 - 110, y + h / 2 + 40, 220, 54, function() curtain = false end, true)
      else
        spec.draw(s, v)
        g.setColor(1, 1, 1, 1)
      end

      local sx = fx + fw - SIDE_W - 8
      card(2, sx, y, SIDE_W, 62)
      card(1, sx, y + 70, SIDE_W, 62)

      local by = y + h - 44
      local half = (SIDE_W - 8) / 2
      if phase == "over" then
        button("NEW GAME", sx, by - 58, SIDE_W, 50, function() if age > 0.6 then newGame() end end, true)
        button("MENU", sx, by, SIDE_W, 44, toMenu)
      elseif mode ~= "demo" then
        if spec.noUndo then
          button("NEW", sx, by, SIDE_W, 44, function() newGame(); clearRun() end)
        else
          button("UNDO", sx, by, half, 44, undo, false, not undoIndex())
          button("NEW", sx + half + 8, by, half, 44, function() newGame(); clearRun() end)
        end
        local yy = by - 56
        for i = #buttons, 1, -1 do
          local b = buttons[i]
          button(b.label, sx, yy, SIDE_W, 48, human and b.action or nil, b.hot and human, not human)
          yy = yy - 54
        end
      end
      if phase == "over" then drawBanner(x, y, w, h) end

      if kb and #spots > 0 then
        if focus > #spots then focus = #spots end
        local p = spots[focus]
        g.setColor(Ui.C.mark)
        g.setLineWidth(3)
        g.rectangle("line", p.x - 2, p.y - 2, p.w + 4, p.h + 4, 5)
        g.setLineWidth(1)
      end
    end

    local a, b = 0, 0
    if Logic.score then a, b = Logic.score(s) end
    Ui.footer(
      { { s.turn == 1 and 1 or 0, "ink", "TURN", "P" .. s.turn },
        { math.max(0, math.min(1, 0.5 + (a - b) / 40)), "mid", "P1", tostring(a) },
        { math.max(0, math.min(1, 0.5 + (b - a) / 40)), "white", "P2", tostring(b) },
        Ui.volumeKnob() },
      { { "ARROWS", "MOVE" }, { "ENTER", "PICK" }, { "Z", "UNDO" }, { "P", "PAUSE" }, { "ESC", "MENU" } },
      { { "TAP", "PLAY" } })
  end

  -- ------------------------------------------------- tasti e dita
  -- Il punto più vicino in quella direzione
  local function step(dx, dy)
    if not kb then kb = true return end
    local from = spots[focus]
    if not from then focus = 1 return end
    local cx, cy = from.x + from.w / 2, from.y + from.h / 2
    local best, bestD
    for i, p in ipairs(spots) do
      local ex, ey = p.x + p.w / 2 - cx, p.y + p.h / 2 - cy
      local along, across = ex * dx + ey * dy, math.abs(ex * dy) + math.abs(ey * dx)
      local d = along + across * 2.5
      if i ~= focus and along > 1 and (not bestD or d < bestD) then best, bestD = i, d end
    end
    if best then focus = best; Sfx.play("move") end
  end

  function Play.keypressed(key)
    if Ui.volumeKey(key) then return end
    if key == "escape" then
      if Platform.touch and phase == "play" and mode ~= "demo" then togglePause() else toMenu() end
      return
    end
    if key == "p" then togglePause() return end
    if phase == "pause" then pauseAction(Pause.keypressed(key)) return end
    if key == "z" or key == "u" then undo() return end
    if key == "left" then step(-1, 0)
    elseif key == "right" then step(1, 0)
    elseif key == "up" then step(0, -1)
    elseif key == "down" then step(0, 1)
    elseif key == "return" or key == "kpenter" or key == "space" then
      kb = true
      local p = spots[math.min(focus, #spots)]
      if p then p.action() end
    end
  end

  function Play.mousepressed(x, y, btn, istouch)
    if btn ~= 1 then sel, preview = nil, nil return end
    local chip = Ui.chipTextAt(x, y)
    if chip == "MENU" then toMenu() return end
    if chip == "PAUSE" then togglePause() return end
    if phase == "pause" then pauseAction(Pause.mousepressed(x, y)) return end
    kb = false
    -- il punto che contiene il dito; tra più, quello col centro più vicino
    local best, bestD
    for i, p in ipairs(spots) do
      if x >= p.x - 3 and x <= p.x + p.w + 3 and y >= p.y - 3 and y <= p.y + p.h + 3 then
        local d = (x - p.x - p.w / 2) ^ 2 + (y - p.y - p.h / 2) ^ 2
        if not bestD or d < bestD then best, bestD = i, d end
      end
    end
    if not best then sel, preview = nil, nil return end
    local p = spots[best]
    focus = best
    if spec.confirm and istouch and p.key and preview ~= p.key then
      preview = p.key
      Sfx.play("tb_pick")
      return
    end
    p.action()
  end

  -- per i test
  function Play.debug() return { s = s, phase = phase, spots = spots, result = result, curtain = curtain } end

  -- ------------------------------------------------- menu
  local saved
  local items = {
    { id = "cpu",      tag = "CPU",   text = "A new game against the computer" },
    { id = "2p",       tag = "2P",    text = "A new game for two, on one screen" },
    { id = "continue", tag = "GO ON", text = "" },
    { id = "demo",     tag = "DEMO",  text = "Watch the computer play itself" },
    { id = "rules",    tag = "RULES", text = "How to play · keys · scoring" },
    { id = "back",     tag = "BACK",  text = "Back to the game collection" },
  }
  local cfg
  cfg = {
    title = spec.title, tagline = spec.tagline, portrait = true, items = items,
    modes = LEVELS, mode = 2, modeLabel = "CPU", art = spec.art,
    enter = function()
      cfg.mode = record.level
      saved = loadRun()
      items[3].text = saved and (saved.mode == "cpu" and "Your game against the computer" or "Your game for two")
        or "No game in progress"
    end,
    stats = function()
      return string.format("WON %02d   LOST %02d   DRAWN %02d", record.won, record.lost, record.drawn),
        string.format("TWO PLAYER GAMES %02d", record.two)
    end,
    cells = function() return { { "WON", record.won }, { "LOST", record.lost }, { "DRAWN", record.drawn }, { "2P GAMES", record.two } } end,
    saved = function() return saved end,
    knob = function()
      local n = record.won + record.lost + record.drawn
      return { n > 0 and record.won / n or 0, "white", "WON", string.format("%02d", record.won) }
    end,
    choose = function(id, lv)
      if lv ~= record.level then record.level = lv; saveRecord() end
      if id == "continue" then
        if not saved then Sfx.play("tb_nope"); Ui.toast("NO GAME IN PROGRESS") return end
        StateManager.switch(Play, { mode = saved.mode, level = saved.level, saved = saved.s })
      else
        StateManager.switch(Play, { mode = id, level = lv })
      end
    end,
  }

  local Game = { id = spec.id, title = spec.title, info = spec.info, category = "board",
                 rules = spec.rules, icon = spec.icon, Play = Play, logic = Logic }

  function Game.menu() return Menu end      -- per i test

  function Game.load()
    sounds()
    loadRecord()
    Menu = CardMenu.new(cfg)
  end

  function Game.start(opts)
    opts = opts or {}
    if opts.demo then StateManager.switch(Play, { mode = "demo" })
    elseif opts.screen == "play" or opts.screen == "pause" or opts.screen == "gameover" then
      StateManager.switch(Play, { mode = "cpu", level = 1, preview = opts.screen })
    else StateManager.switch(Menu) end
  end

  return Game
end

return M
