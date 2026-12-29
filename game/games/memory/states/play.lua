-- =========================================================
-- Stato: PLAY di MEMORY
-- Riceve in params:
--   mode    = "play" (da soli) | "cpu" | "two" | "demo"
--   level   = 1..3 (S.LEVELS)
--   preview = solo per gli screenshot ("play" | "versus" | "pause" | "gameover")
--
--   Tastiera: frecce/WASD cursore, INVIO/SPAZIO gira, P pausa.
--   Dito o mouse: tocco su una carta. Pillola PAUSE.
-- Con due carte diverse scoperte un tasto o un tocco le ricopre
-- subito, senza aspettare.
-- =========================================================

local Registry     = require("games.memory.registry")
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
local Cards        = require("core.cards")
local S            = require("games.memory.settings")
local Logic        = require("games.memory.logic")
local Scores       = require("games.memory.scores")

local M = {}

M.portrait = true

local W = 880
local LABEL = { play = "SOLO", cpu = "VS CPU", two = "2 PLAYERS", demo = "DEMO" }

local mode, level, conf, g, mind
local phase, phaseTime          -- "play" | "won"
local paused, records, preview
local time, wait                -- secondi di gioco; attesa (carte da ricoprire, CPU)
local cursor, turned            -- turned[i] = 0 coperta .. 1 scoperta (animazione)
local lastMouse = { x = -1, y = -1 }

local function random(n) return love.math.random(n) end
local function rnd() return love.math.random() end

local function cpuTurn() return mode == "demo" or (mode == "cpu" and g.turn == 2) end
local function clock(t) return string.format("%d:%02d", math.floor(t / 60), math.floor(t % 60)) end

-- ---------------------------------------------------------
-- La griglia: tra tutti i modi di mettere le carte in righe e
-- colonne, quello con le carte più grandi per il display di adesso
-- ---------------------------------------------------------
local function grid()
  local n = #g.cards
  local aw, ah = S.AREA_W, S.AREA_H
  if Screen.portrait then
    local _, _, fw, fh = Screen.field()
    aw, ah = fw - 2 * Arrange.pad(), fh - S.SIDE_H_TALL - 2 * Arrange.pad()
  end
  local best
  for cols = 2, n / 2 do
    if n % cols == 0 then
      local rows = n / cols
      local h = math.min(ah / rows - S.GAP, (aw / cols - S.GAP) / S.RATIO)
      if not best or h > best.h then best = { cols = cols, rows = rows, h = h } end
    end
  end
  best.h = math.floor(best.h)
  best.w = math.floor(best.h * S.RATIO)
  best.bw = best.cols * (best.w + S.GAP) - S.GAP
  best.bh = best.rows * (best.h + S.GAP) - S.GAP
  best.x, best.y = (W - best.bw) / 2, (Arrange.SIDE_H - best.bh) / 2
  return best
end

local function layout(gr)
  return Arrange.layout({ x = gr.x, y = gr.y, w = gr.bw, h = gr.bh }, S.SIDE_W, Screen.portrait and S.SIDE_H_TALL or nil)
end

local function cardXY(gr, i)
  return gr.x + ((i - 1) % gr.cols) * (gr.w + S.GAP), gr.y + math.floor((i - 1) / gr.cols) * (gr.h + S.GAP)
end

local function cardAt(x, y)
  local gr = grid()
  local bx, by = Arrange.toBoard(layout(gr), x - L.FIELD_X, y - L.FIELD_Y)
  local c = math.floor((bx - gr.x + S.GAP / 2) / (gr.w + S.GAP))
  local r = math.floor((by - gr.y + S.GAP / 2) / (gr.h + S.GAP))
  if c < 0 or r < 0 or c >= gr.cols or r >= gr.rows then return nil end
  return r * gr.cols + c + 1
end

-- ---------------------------------------------------------
local function newGame()
  conf = S.LEVELS[level]
  g = Logic.new(conf.pairs, (mode == "cpu" or mode == "two") and 2 or 1, random)
  -- la demo gioca con la memoria migliore
  local m = mode == "demo" and S.LEVELS[#S.LEVELS] or conf
  mind = Logic.newMind(m.recall, m.slip)
  phase, phaseTime, paused, records = "play", 0, false, {}
  time, wait, cursor, turned = 0, 0, 1, {}
  for i = 1, #g.cards do turned[i] = 0 end
  print(string.format("Memory: %d coppie (%s, %s)", conf.pairs, conf.name, mode))
end

local function finish()
  phase, phaseTime = "won", 0
  local won = Logic.winner(g)
  if not preview then
    if mode == "play" then
      records.tries = Scores.submit(conf.id .. "-tries", g.tries)
      records.time = Scores.submit(conf.id .. "-time", math.floor(time))
    elseif mode == "cpu" then
      Scores.set(conf.id .. "-games", (Scores.best[conf.id .. "-games"] or 0) + 1)
      if won == 1 then Scores.set(conf.id .. "-wins", (Scores.best[conf.id .. "-wins"] or 0) + 1) end
    end
  end
  Sfx.play((mode == "cpu" and won ~= 1) and "mm_lose" or "mm_win")
  if records.tries or records.time then Sfx.play("mm_record") end
  print(string.format("Memory: finita in %d tentativi, %s, punti %d-%d", g.tries, clock(time), g.score[1], g.score[2]))
end

local function cover()
  if not Logic.cover(g) then return end
  if mode == "cpu" then Logic.fade(mind, g, rnd) end
  wait = 0
  Sfx.play("mm_cover")
end

local function flip(i)
  local r = Logic.flip(g, i)
  if not r then Sfx.play("nope") return end
  Logic.watch(mind, g, i, rnd)
  cursor, wait = i, 0
  Sfx.play("mm_flip")
  if r == "match" then
    Sfx.play("mm_pair")
    if not cpuTurn() then Platform.buzz() end
    if Logic.over(g) then finish() end
  elseif r == "miss" then
    Sfx.play("mm_miss")
  end
end

-- La mossa di chi gioca con le mani (tasto o tocco)
local function act(i)
  if phase ~= "play" or paused or cpuTurn() then return end
  if #g.open == 2 then
    -- ricopre subito; se poi tocca ancora a te, gira anche la carta
    cover()
    if cpuTurn() or not Logic.canFlip(g, i) then return end
  end
  flip(i)
end

local function togglePause()
  if phase ~= "play" then return end
  paused = not paused
  if paused then Pause.open() end
  Sfx.play("select", paused and 0.7 or 1)
end

local function toMenu()
  Sfx.play("select", 0.5)
  StateManager.switch(Registry.menu)
end

local function pauseAction(a)
  if a == "resume" then togglePause()
  elseif a == "restart" then Sfx.play("select"); newGame()
  elseif a == "menu" then toMenu()
  end
end

-- Screenshot: qualche coppia già trovata, sempre la stessa partita
local function makePreview(kind)
  local seed = love.math.newRandomGenerator(5)
  g.cards = Logic.deal(conf.pairs, function(n) return seed:random(n) end)
  local mate, first = {}, {}
  for i, c in ipairs(g.cards) do
    local k = Logic.key(c)
    if first[k] then mate[#mate + 1] = { first[k], i } else first[k] = i end
  end
  local upto = kind == "gameover" and #mate or 5
  for k = 1, upto do
    if g.players == 2 then g.turn = k % 2 + 1 end
    Logic.flip(g, mate[k][1]); Logic.flip(g, mate[k][2])
  end
  g.turn, time, g.tries = 1, 83, kind == "gameover" and 21 or 9
  if kind == "gameover" then
    phase, phaseTime = "won", 10
    records.tries = true
  else
    Logic.flip(g, mate[7][1])
    cursor = mate[8][2]
  end
  if kind == "pause" then paused = true; Pause.open() end
  for i = 1, #g.cards do turned[i] = (g.owner[i] or g.open[1] == i) and 1 or 0 end
end

-- =========================================================

function M.enter(previousState, params)
  mode, level, preview = params.mode or "play", params.level or S.DEFAULT_LEVEL, params.preview
  print("Entered state: memory play (" .. mode .. ")")
  lastMouse.x, lastMouse.y = Screen.mouse()
  newGame()
  if preview then makePreview(preview) end
end

function M.update(dt)
  if paused then return end
  for i = 1, #g.cards do
    local up = g.owner[i] or g.open[1] == i or g.open[2] == i
    local step = dt / S.FLIP_TIME
    turned[i] = up and math.min(1, turned[i] + step) or math.max(0, turned[i] - step)
  end
  phaseTime = phaseTime + dt
  if phase == "won" then
    if mode == "demo" and phaseTime > S.OVER_DELAY + S.DEMO_PAUSE then newGame() end
    return
  end
  -- il tempo parte con la prima carta
  if g.tries > 0 or #g.open > 0 then time = time + dt end

  -- il mouse che si muove porta con sé il cursore
  local mx, my = Screen.mouse()
  if not Platform.touch and not cpuTurn() and (mx ~= lastMouse.x or my ~= lastMouse.y) then
    cursor = cardAt(mx, my) or cursor
  end
  lastMouse.x, lastMouse.y = mx, my

  if preview then return end
  wait = wait + dt
  if #g.open == 2 then
    if wait >= S.SHOW_TIME then cover() end
  elseif cpuTurn() and wait >= (#g.open == 0 and S.CPU_FIRST or S.CPU_SECOND) then
    flip(Logic.choose(mind, g, rnd))
  end
end

-- =========================================================
-- Disegno
-- =========================================================

-- Di chi è la coppia: un bollino rosso (1) o nero (2), sempre sopra
-- il colore della carta, così si legge in tutti i temi
local function badge(who, x, y, r)
  love.graphics.setColor(who == 1 and Ui.C.cardRed or Ui.C.cardInk)
  love.graphics.circle("fill", x, y, r, 20)
end

local function drawOver(gr)
  local a = math.max(0, math.min(1, (phaseTime - S.OVER_DELAY) / 0.3))
  if a == 0 then return end
  local bw, bh = 340, 128
  local x0, y0 = gr.x + gr.bw / 2 - bw / 2, gr.y + gr.bh / 2 - bh / 2
  love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.96 * a))
  love.graphics.rectangle("fill", x0, y0, bw, bh, 6)
  love.graphics.setColor(Ui.alpha(Ui.C.line, a))
  love.graphics.rectangle("line", x0 + 0.5, y0 + 0.5, bw - 1, bh - 1, 6)
  local won = Logic.winner(g)
  local title, line
  if g.players == 2 then
    if won == 0 then title = "DRAW"
    elseif mode == "cpu" then title = won == 1 and "YOU WIN" or "CPU WINS"
    else title = "P" .. won .. " WINS" end
    line = string.format("%d - %d PAIRS", g.score[1], g.score[2])
  else
    title = "ALL FOUND"
    line = string.format("%d TRIES · %s", g.tries, clock(time))
  end
  Dot.drawCentered(title, x0 + bw / 2, y0 + 14, 4, Ui.alpha(Ui.C.accent, a))
  Ui.text(line, x0, y0 + 54, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", bw)
  if records.tries or records.time then
    Ui.text(records.tries and records.time and "FEWEST TRIES AND BEST TIME" or records.tries and "FEWEST TRIES" or "BEST TIME",
      x0, y0 + 76, Ui.alpha(Ui.C.accent, a), Fonts.tiny, "center", bw)
  end
  if mode ~= "demo" then
    Ui.text(Platform.touch and "TAP  PLAY AGAIN" or "ENTER  PLAY AGAIN  ·  ESC  MENU",
      x0, y0 + 100, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", bw)
  end
end

local function drawBoard(gr)
  for i, c in ipairs(g.cards) do
    local x, y = cardXY(gr, i)
    -- la carta si stringe fino al taglio e si riapre dall'altra parte
    local t = turned[i]
    local k = math.max(0.02, math.abs(math.cos(t * math.pi)))
    love.graphics.push()
    love.graphics.translate(x + gr.w / 2, y)
    love.graphics.scale(k, 1)
    if t > 0.5 then
      Cards.face(c, -gr.w / 2, 0, gr.w, gr.h, g.owner[i] and 0.45 or 1)
      if g.owner[i] and g.players == 2 then badge(g.owner[i], 0, gr.h - 9, 4) end
    else
      Cards.back(-gr.w / 2, 0, gr.w, gr.h)
    end
    love.graphics.pop()
    if t > 0.5 and (g.open[1] == i or g.open[2] == i) then
      love.graphics.setColor(Ui.C.accent)
      love.graphics.setLineWidth(2)
      love.graphics.rectangle("line", x - 1, y - 1, gr.w + 2, gr.h + 2, 6)
      love.graphics.setLineWidth(1)
    end
  end
  if phase == "play" and (not Platform.touch or cpuTurn()) then
    local x, y = cardXY(gr, cursor)
    love.graphics.setColor(Ui.C.ink)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x - 3, y - 3, gr.w + 6, gr.h + 6, 7)
    love.graphics.setLineWidth(1)
  end
  if phase == "won" then drawOver(gr) end
end

local function column(cx, title, value, line, color)
  Ui.text(title, cx - 85, 18, Ui.C.mid, Fonts.tiny, "center", 170)
  Dot.drawCentered(value, cx, 40, 4, color or Ui.C.ink, Ui.C.ghost)
  if line then Ui.text(line, cx - 85, 78, Ui.C.mid, Fonts.tiny, "center", 170) end
end

-- Colonna di un giocatore (due giocatori o CPU)
local function player(cx, who, name)
  local mine = g.turn == who and phase == "play"
  column(cx, name, string.format("%02d", g.score[who]), "PAIRS", mine and Ui.C.accent or Ui.C.ink)
  local size = 24
  love.graphics.setColor(Ui.C.cardFace)
  love.graphics.rectangle("fill", cx - size / 2, 102, size, size, 4)
  love.graphics.setColor(Ui.C.cardLine)
  love.graphics.rectangle("line", cx - size / 2 + 0.5, 102.5, size - 1, size - 1, 4)
  badge(who, cx, 114, 6)
  if mine then
    Ui.text(cpuTurn() and "THINKING" or "YOUR TURN", cx - 85, 134, Ui.C.accent, Fonts.tiny, "center", 170)
  end
end

local function drawLeft()
  local cx = S.SIDE_W / 2
  if g.players == 2 then
    player(cx, 1, mode == "cpu" and "YOU" or "PLAYER 1")
  else
    column(cx, "TRIES", string.format("%02d", g.tries),
      mode == "demo" and "NO RECORDS" or Scores.best[conf.id .. "-tries"] and ("BEST " .. Scores.best[conf.id .. "-tries"]) or "BEST --")
    Ui.text(string.format("%s · %d OF %d", conf.name, conf.pairs - g.left, conf.pairs), cx - 85, 110, Ui.C.ink, Fonts.tiny, "center", 170)
    -- una barretta per coppia trovata
    local w = 150 / conf.pairs
    for i = 1, conf.pairs do
      love.graphics.setColor(i <= conf.pairs - g.left and Ui.C.accent or Ui.C.line)
      love.graphics.rectangle("fill", cx - 75 + (i - 1) * w, 132, w - 2, 10, 1)
    end
  end
  if not Screen.portrait then
    Ui.text(mode == "demo" and "THE COMPUTER PLAYS\nP PAUSE · ESC MENU"
      or Platform.touch and "TAP A CARD\nTO TURN IT" or "ARROWS + ENTER\nOR CLICK A CARD",
      cx - 85, 312, Ui.C.mid, Fonts.tiny, "center", 170)
  end
end

local function drawRight()
  local cx = W - S.SIDE_W / 2
  if g.players == 2 then
    player(cx, 2, mode == "cpu" and "CPU " .. conf.name or "PLAYER 2")
  else
    local best = Scores.best[conf.id .. "-time"]
    column(cx, "TIME", clock(time), mode == "demo" and "" or best and ("BEST " .. clock(best)) or "BEST --")
  end
end

function M.draw()
  local status
  if phase == "won" then status = "FINISHED"
  elseif g.players == 2 then status = mode == "cpu" and (g.turn == 1 and "YOUR TURN" or "CPU'S TURN") or "PLAYER " .. g.turn
  else status = string.format("%d PAIRS LEFT", g.left) end
  Ui.header("MEMORY", { { LABEL[mode], true }, { "PAUSE", paused } }, status, phase == "play" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local gr = grid()
  local lay = layout(gr)
  Arrange.push(lay, "left");  drawLeft();    Arrange.pop()
  Arrange.push(lay, "right"); drawRight();   Arrange.pop()
  Arrange.push(lay, "board"); drawBoard(gr); Arrange.pop()
  love.graphics.pop()
  if paused then Pause.draw(string.format("MEMORY · %s · %d PAIRS LEFT", conf.name, g.left)) end

  local found = conf.pairs - g.left
  Ui.footer(
    { { (level - 1) / (#S.LEVELS - 1), "ink", "LEVEL", conf.name:sub(1, 4) },
      { found / conf.pairs, "mid", "PAIRS", string.format("%02d", found) },
      { math.min(1, g.tries / (conf.pairs * 3)), "white", "TRIES", string.format("%02d", g.tries) },
      Ui.volumeKnob() },
    mode == "demo" and { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
      or { { "ENTER", "TURN" }, { "P", "PAUSE" }, { "ESC", "MENU" } },
    mode ~= "demo" and { { "TAP", "TURN A CARD" } } or nil)
end

-- ---------------------------------------------------------
-- Comandi
-- ---------------------------------------------------------
local function again()
  if mode == "demo" or phaseTime < S.OVER_DELAY + S.OVER_TIME then return end
  Sfx.play("select")
  newGame()
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and not paused and phase == "play" and time > 0 then togglePause() return end
    toMenu()
    return
  end
  if key == "p" then togglePause() return end
  if paused then pauseAction(Pause.keypressed(key)) return end
  if mode == "demo" then return end
  local enter = key == "return" or key == "kpenter" or key == "space"
  if phase == "won" then
    if enter then again() end
    return
  end
  if enter then act(cursor) return end
  local gr = grid()
  local x, y = (cursor - 1) % gr.cols, math.floor((cursor - 1) / gr.cols)
  if key == "left" or key == "a" then x = (x - 1) % gr.cols
  elseif key == "right" or key == "d" then x = (x + 1) % gr.cols
  elseif key == "up" or key == "w" then y = (y - 1) % gr.rows
  elseif key == "down" or key == "s" then y = (y + 1) % gr.rows
  else return end
  if cpuTurn() then return end
  cursor = y * gr.cols + x + 1
  Sfx.play("move")
end

function M.mousepressed(x, y, button)
  if button ~= 1 then return end
  if Ui.chipTextAt(x, y) == "PAUSE" then togglePause() return end
  if paused then pauseAction(Pause.mousepressed(x, y)) return end
  if phase == "won" then again() return end
  local i = cardAt(x, y)
  if i then act(i) end
end

return M
