-- =========================================================
-- Stato: PLAY di Mill (il Mulino, Nine Men's Morris)
-- Riceve in params:
--   mode    = "cpu"  -> tu sei DARK (muovi per primo), il computer LIGHT
--             "2p"   -> due giocatori a turno, stessa tastiera/mouse
--             "demo" -> computer contro computer, lento e leggibile
--   level   = indice in S.LEVELS (quanto è bravo il computer)
--   preview = solo per gli screenshot di prova ("play" | "pause" | "gameover")
--
-- Come si gioca (pensato anche per il tocco):
--   POSA:  un tocco su un punto libero mette una pedina
--   MUOVI: un tocco su una tua pedina la sceglie, un tocco su un
--          punto acceso la sposta (vicino, o ovunque quando VOLA)
--   MULINO: se la mossa chiude 3 in fila, le pedine avversarie che
--          si possono togliere si accendono: un tocco ne toglie una
-- Da tastiera: frecce = cursore, Invio = come un tocco, Tab = il
-- prossimo punto utile.
--
-- Concetti chiave:
--   - le regole stanno in logic.lua; qui input, tempi e disegno
--   - una mossa con cattura è UNA mossa per logic.lua: qui la si
--     costruisce in due passi (dove vado, poi chi tolgo)
--   - il computer pensa dentro una COROUTINE, un pezzo per frame
--     (core/minimax.lua cede il passo): la finestra non si blocca
-- =========================================================

local Registry     = require("games.mill.registry")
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
local S            = require("games.mill.settings")
local Logic        = require("games.mill.logic")
local Scores       = require("games.mill.scores")
local Discs        = require("games.reversi.discs")   -- le stesse pedine di Reversi

local M = {}

-- Anche in verticale: core/arrange.lua mette il tavoliere in alto
-- e le due colonne sotto
M.portrait = true

local W, H = L.FIELD_W, L.FIELD_H
local DARK, LIGHT = Logic.DARK, Logic.LIGHT

local BOARD_PX = 6 * S.STEP + 2 * S.MARGIN
local BX = (W - BOARD_PX) / 2
local BY = (H - BOARD_PX) / 2
local BOARD_RECT = { x = BX - 26, y = 0, w = BOARD_PX + 52, h = H }
local SIDE_W = BX - 26

local mode, level
local game                -- lo stato di logic.lua
local moves               -- le mosse legali di chi muove adesso
local phase, phaseTime    -- "play" | "pause" | "over"
local result              -- { winner, dark, light }
local cursor              -- punto del cursore (tastiera e mouse)
local sel                 -- MUOVI/VOLA: la pedina scelta
local taking              -- MULINO: { from, to, list = mosse con take }
local anim                -- la pedina che si sposta (vedi applyMove)
local think, thinkDelay, thought
local hint                -- lampeggio dei punti utili dopo un tocco sbagliato
local isRecord, saving
local lastMouse = { x = -1, y = -1 }

-- ---------------------------------------------------------
-- Chi è chi
-- ---------------------------------------------------------
local function isHuman(side)
  if mode == "2p" then return true end
  if mode == "cpu" then return side == DARK end
  return false
end

local function sideName(side)
  if mode == "2p" then return side == DARK and "P1" or "P2" end
  if mode == "cpu" then return side == DARK and "YOU" or "CPU" end
  return side == DARK and "DARK" or "LIGHT"
end

local function cpuLevel()
  return S.LEVELS[mode == "demo" and S.DEMO_LEVEL or level]
end

local function layout() return Arrange.layout(BOARD_RECT, SIDE_W) end

local function center(i)
  local p = Logic.POS[i]
  return BX + S.MARGIN + p[1] * S.STEP, BY + S.MARGIN + p[2] * S.STEP
end

-- Il punto più vicino a (x, y) della tela del tavoliere, se abbastanza vicino
local function pointNear(bx, by)
  local best, bd = nil, (S.STEP * 0.45) ^ 2
  for i = 1, Logic.POINTS do
    local cx, cy = center(i)
    local d = (cx - bx) ^ 2 + (cy - by) ^ 2
    if d < bd then best, bd = i, d end
  end
  return best
end

local function mouseToPoint(x, y)
  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  return pointNear(bx, by)
end

local function busy() return anim ~= nil end
local function humanTurn() return phase == "play" and isHuman(game.turn) and not busy() end

-- ---------------------------------------------------------
-- I punti "utili" adesso: dove ha senso toccare
-- ---------------------------------------------------------
local function targets()
  local set = {}
  if taking then
    for _, mv in ipairs(taking.list) do set[mv.take] = true end
  elseif Logic.phase(game) == "place" then
    for _, mv in ipairs(moves) do set[mv.to] = true end
  elseif sel then
    for _, mv in ipairs(moves) do if mv.from == sel then set[mv.to] = true end end
  else
    for _, mv in ipairs(moves) do set[mv.from] = true end
  end
  return set
end

-- Le pedine che possono muoversi (per riconoscere un cambio di scelta)
local function movable(i)
  for _, mv in ipairs(moves) do if mv.from == i then return true end end
  return false
end

-- ---------------------------------------------------------
-- Inizio di un turno: mosse legali, fine partita?, computer?
-- ---------------------------------------------------------
local function finish(winner)
  phase, phaseTime = "over", 0
  local d, l = Logic.total(game, DARK), Logic.total(game, LIGHT)
  result = { winner = winner, dark = d, light = l }
  print(string.format("Mill finito: %s, %d-%d dopo %d mezze mosse",
    winner == 0 and "patta" or sideName(winner), d, l, game.ply))
  if winner == 0 then
    Sfx.play("m_draw")
  elseif mode == "cpu" and winner ~= DARK then
    Sfx.play("lose")
  else
    Sfx.play("win")
  end
  if mode == "cpu" and saving then
    local outcome = winner == 0 and "draw" or (winner == DARK and "win" or "loss")
    isRecord = Scores.submit(cpuLevel().id, outcome, d - l)
  end
end

local function startTurn()
  moves = Logic.moves(game)
  sel, taking, think, thought = nil, nil, nil, nil
  local winner = Logic.result(game, moves)
  if winner then finish(winner) return end

  if isHuman(game.turn) then
    local t = targets()
    if not (cursor and t[cursor]) then
      for i = 1, Logic.POINTS do if t[i] then cursor = i break end end
    end
  else
    thinkDelay = mode == "demo" and S.DEMO_DELAY or S.CPU_DELAY
    local state, lv = game, cpuLevel()
    think = coroutine.create(function()
      return Logic.cpuMove(state, lv, love.math.random, S.YIELD_EVERY)
    end)
  end
end

local function newGame()
  game = Logic.newGame()
  phase, phaseTime, result = "play", 0, nil
  anim, think, hint = nil, nil, 0
  isRecord = false
  cursor = nil
  startTurn()
end

-- ---------------------------------------------------------
-- Una mossa: lo stato cambia subito, l'animazione parte.
--   la pedina scivola (o scende dalla mano), poi, se c'è un mulino,
--   le sue linee si accendono e la pedina presa si spegne
-- ---------------------------------------------------------
local function applyMove(mv)
  local side = game.turn
  print(string.format("%3d. %s %s", math.floor(game.ply / 2) + 1, side == DARK and "DARK " or "LIGHT", Logic.notation(mv)))
  local wait = (mv.take and not isHuman(side)) and S.TAKE_PAUSE or 0
  game = Logic.play(game, mv)
  local slide = S.SLIDE_TIME * (mode == "demo" and 1.6 or 1)
  anim = { mv = mv, side = side, t = 0, slide = slide, takeAt = slide + wait,
    total = slide + (mv.take and (wait + S.TAKE_TIME) or 0.05), took = false }
  Sfx.play(mv.from and "m_slide" or (side == DARK and "m_placeD" or "m_placeL"))
  if mv.take then Sfx.play("m_mill") end
  sel, taking = nil, nil
end

local function nope()
  hint = 1.0
  Sfx.play("m_nope")
end

-- Ho scelto dove andare (from può essere nil): mulino o mossa semplice?
local function chooseTo(from, to)
  local list = {}
  for _, mv in ipairs(moves) do
    if mv.from == from and mv.to == to then list[#list + 1] = mv end
  end
  if #list == 0 then nope() return end
  if list[1].take then
    taking = { from = from, to = to, list = list }
    Sfx.play("m_mill")
    -- il cursore va sulla prima pedina che si può togliere
    cursor = list[1].take
  else
    applyMove(list[1])
  end
end

-- Tocco / Invio su un punto
local function touchPoint(i)
  if not humanTurn() then return end
  if taking then
    for _, mv in ipairs(taking.list) do
      if mv.take == i then applyMove(mv) return end
    end
    nope()
    return
  end
  if Logic.phase(game) == "place" then chooseTo(nil, i) return end
  if movable(i) then
    if sel == i then sel = nil else sel = i end
    Sfx.play("move")
    return
  end
  if sel then chooseTo(sel, i) else nope() end
end

-- Tab: il prossimo punto utile (in ordine di numero)
local function nextTarget(dir)
  local list = {}
  for i in pairs(targets()) do list[#list + 1] = i end
  if #list == 0 then return end
  table.sort(list)
  local pick = dir > 0 and list[1] or list[#list]
  for k = 1, #list do
    local i = dir > 0 and list[k] or list[#list - k + 1]
    if (dir > 0 and i > (cursor or 0)) or (dir < 0 and i < (cursor or 0)) then pick = i; break end
  end
  cursor = pick
  Sfx.play("move")
end

-- Frecce: il punto più vicino in quella direzione
local function moveCursor(dc, dr)
  cursor = cursor or 1
  local p = Logic.POS[cursor]
  local best, bs
  for i = 1, Logic.POINTS do
    local q = Logic.POS[i]
    local along = (q[1] - p[1]) * dc + (q[2] - p[2]) * dr
    local across = math.abs((q[1] - p[1]) * dr) + math.abs((q[2] - p[2]) * dc)
    if along > 0 then
      local s = along + across * 2
      if not bs or s < bs then best, bs = i, s end
    end
  end
  if best then cursor = best; Sfx.play("move") end
end

local function togglePause()
  if phase == "play" then
    phase = "pause"
  elseif phase == "pause" then
    phase = "play"
  else
    return
  end
  if phase == "pause" then Pause.open() end
  Sfx.play("select", phase == "pause" and 0.7 or 1)
end

local function pauseAction(a)
  if a == "resume" then
    togglePause()
  elseif a == "restart" then
    Sfx.play("select")
    StateManager.switch(M, { mode = mode, level = level })
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

-- =========================================================
-- Solo per gli screenshot: posizioni preparate
-- =========================================================
local function preparePreview(kind)
  saving = false
  love.math.setRandomSeed(7)
  local strong, weak = S.LEVELS[2], S.LEVELS[1]
  local limit = kind == "gameover" and 400 or 22
  for _ = 1, limit do
    if Logic.result(game) then break end
    game = Logic.play(game, Logic.cpuMove(game, game.turn == DARK and strong or weak, love.math.random))
  end
  if kind ~= "gameover" and game.turn ~= DARK then
    game = Logic.play(game, Logic.cpuMove(game, weak, love.math.random))
  end
  startTurn()
  if kind == "gameover" then phaseTime = 5 return end
  -- una pedina scelta, così si vedono i punti dove può andare
  for _, mv in ipairs(moves) do if mv.from then sel = mv.from; cursor = mv.to break end end
  if kind == "pause" then phase = "pause" end
end

-- =========================================================
-- Callback dello stato
-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "cpu"
  level = params.level or S.DEFAULT_LEVEL
  saving = true
  print("Entered state: mill play (" .. mode .. ", " .. S.LEVELS[level].name .. ")")
  lastMouse.x, lastMouse.y = Screen.mouse()
  newGame()
  if params.preview then preparePreview(params.preview) end
end

function M.update(dt)
  if phase == "pause" then return end
  phaseTime = phaseTime + dt
  hint = math.max(0, (hint or 0) - dt)

  if phase == "over" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame() end
    return
  end

  if anim then
    anim.t = anim.t + dt
    if anim.mv.take and not anim.took and anim.t >= anim.takeAt then
      anim.took = true
      Sfx.play("m_take")
    end
    if anim.t >= anim.total then
      anim = nil
      startTurn()
    end
    return
  end

  if not isHuman(game.turn) then
    thinkDelay = thinkDelay - dt
    if think and coroutine.status(think) ~= "dead" then
      local ok, mv = coroutine.resume(think)
      if not ok then error(mv) end
      if coroutine.status(think) == "dead" then thought = mv end
    end
    if thought and thinkDelay <= 0 then
      local mv = thought
      think, thought = nil, nil
      applyMove(mv)
    end
    return
  end

  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local i = mouseToPoint(mx, my)
    if i then cursor = i end
  end
end

-- =========================================================
-- Disegno
-- =========================================================

local function smooth(k) return k * k * (3 - 2 * k) end

-- Una linea tra due punti (per il tavoliere e per i mulini)
local function segment(a, b)
  local ax, ay = center(a)
  local bx, by = center(b)
  love.graphics.line(ax, ay, bx, by)
end

-- I mulini che passano per p con le pedine di side (in uno stato)
local function millsAt(cells, p, side)
  local out = {}
  for _, m in ipairs(Logic.MILLS_OF[p]) do
    if cells[m[1]] == side and cells[m[2]] == side and cells[m[3]] == side then out[#out + 1] = m end
  end
  return out
end

local function drawBoard()
  -- le linee: tre quadrati e quattro raggi
  love.graphics.setColor(Ui.C.square)
  love.graphics.setLineWidth(4)
  for r = 0, 2 do
    for k = 0, 7 do segment(r * 8 + k + 1, r * 8 + (k + 1) % 8 + 1) end
  end
  for k = 1, 7, 2 do segment(k + 1, 16 + k + 1) end
  love.graphics.setLineWidth(1)

  -- l'ultima mossa: il punto in arancio chiaro (e da dove veniva)
  local last = game.last
  if last then
    for _, p in ipairs({ last.from, last.to }) do
      local cx, cy = center(p)
      love.graphics.setColor(Ui.C.trail)
      love.graphics.circle("fill", cx, cy, S.PIECE_R + 5, 32)
    end
  end
  -- i punti: un dischetto incavato
  for i = 1, Logic.POINTS do
    local cx, cy = center(i)
    love.graphics.setColor(Ui.C.square)
    love.graphics.circle("fill", cx, cy, 6, 20)
    love.graphics.setColor(Ui.C.squareDot)
    love.graphics.circle("fill", cx, cy, 3, 16)
  end

  -- il mulino appena chiuso: le sue linee in arancio
  local mill = (taking and { side = game.turn, cells = nil, p = taking.to })
    or (last and last.take and { side = -game.turn, p = last.to })
  if mill then
    local cells = game.cells
    if taking then
      cells = {}
      for i = 1, Logic.POINTS do cells[i] = game.cells[i] end
      if taking.from then cells[taking.from] = nil end
      cells[taking.to] = game.turn
    end
    local pulse = 0.65 + 0.35 * math.sin(Ui.time * 8)
    love.graphics.setColor(Ui.alpha(Ui.C.accent, taking and pulse or 1))
    love.graphics.setLineWidth(5)
    for _, m in ipairs(millsAt(cells, mill.p, mill.side)) do
      segment(m[1], m[2]); segment(m[2], m[3])
    end
    love.graphics.setLineWidth(1)
  end
end

local function drawPieces()
  local cells = game.cells
  local loser = phase == "over" and result.winner ~= 0 and -result.winner
  for i = 1, Logic.POINTS do
    local v = cells[i]
    local moving = anim and i == anim.mv.to
    local lifted = taking and taking.from == i
    if v and not moving and not lifted then
      local cx, cy = center(i)
      local alpha = (loser and v == loser) and 0.35 or 1
      Discs.draw(v, cx, cy, S.PIECE_R, alpha)
    end
  end
  -- MULINO in attesa: la pedina già sul punto nuovo
  if taking then
    local cx, cy = center(taking.to)
    Discs.draw(game.turn, cx, cy, S.PIECE_R, 1)
  end
  if anim then
    local mv = anim.mv
    local k = smooth(math.min(1, anim.t / anim.slide))
    local tx, ty = center(mv.to)
    if mv.from then
      local fx, fy = center(mv.from)
      Discs.draw(anim.side, fx + (tx - fx) * k, fy + (ty - fy) * k, S.PIECE_R, 1, 1, math.sin(k * math.pi) * 0.8)
    else
      Discs.draw(anim.side, tx, ty, S.PIECE_R * (1.2 - 0.2 * k), 0.4 + 0.6 * k, 1, 1 - k)
    end
    -- la pedina presa: resta finché non tocca a lei, poi si spegne
    if mv.take then
      local cx, cy = center(mv.take)
      local a = 1
      if anim.t >= anim.takeAt then a = 1 - math.min(1, (anim.t - anim.takeAt) / S.TAKE_TIME) end
      if a > 0 then
        Discs.draw(-anim.side, cx, cy, S.PIECE_R * (1 + (1 - a) * 0.3), a)
        love.graphics.setColor(Ui.alpha(Ui.C.accent, a))
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", cx, cy, S.PIECE_R + 4, 32)
        love.graphics.setLineWidth(1)
      end
    end
  end
end

-- Punti utili, pedina scelta, cursore
local function drawHelp()
  if not humanTurn() then return end
  local pulse = 0.5 + 0.5 * math.sin(Ui.time * 10)
  local t = targets()
  for i in pairs(t) do
    local cx, cy = center(i)
    local c = hint > 0 and Ui.alpha(Ui.C.accent, 0.4 + 0.6 * pulse) or Ui.C.mid
    if taking or (Logic.phase(game) ~= "place" and not sel) then
      -- una pedina da prendere / da scegliere: un anello
      love.graphics.setColor(taking and Ui.alpha(Ui.C.accent, 0.5 + 0.5 * pulse) or c)
      love.graphics.setLineWidth(2)
      love.graphics.circle("line", cx, cy, S.PIECE_R + 4, 32)
      love.graphics.setLineWidth(1)
    else
      love.graphics.setColor(c)
      love.graphics.circle("fill", cx, cy, 4.5, 16)
    end
  end
  if sel then
    local cx, cy = center(sel)
    love.graphics.setColor(Ui.C.accent)
    love.graphics.setLineWidth(3)
    love.graphics.circle("line", cx, cy, S.PIECE_R + 4, 32)
    love.graphics.setLineWidth(1)
  end
  if cursor then
    local cx, cy = center(cursor)
    -- un fantasma della pedina dove andrebbe
    if not taking and t[cursor] and (Logic.phase(game) == "place" or sel) then
      Discs.draw(game.turn, cx, cy, S.PIECE_R, 0.35)
    end
    love.graphics.setColor(t[cursor] and Ui.C.accent or Ui.C.mid)
    love.graphics.setLineWidth(2)
    local s = S.PIECE_R + 9
    love.graphics.rectangle("line", cx - s, cy - s, 2 * s, 2 * s, 4)
    love.graphics.setLineWidth(1)
  end
end

local function drawOverlay()
  if phase ~= "over" then return end
  local a = math.min(1, phaseTime / 0.4)
  love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.94 * a))
  love.graphics.rectangle("fill", BX, BY + 94, BOARD_PX, 140)
  local title
  if result.winner == 0 then
    title = "DRAW"
  elseif mode == "cpu" then
    title = result.winner == DARK and "YOU WIN" or "CPU WINS"
  else
    title = sideName(result.winner) .. " WINS"
  end
  local cx = BX + BOARD_PX / 2
  Dot.drawCentered(title, cx, BY + 108, 4, Ui.alpha(Ui.C.ink, a))
  local why = result.winner == 0 and string.format("%d MOVES WITHOUT A MILL", S.DRAW_PLIES)
    or (math.min(result.dark, result.light) < 3 and "DOWN TO TWO MEN" or "NO MOVES LEFT")
  Ui.text(string.format("DARK %d  ·  LIGHT %d  ·  %s", result.dark, result.light, why),
    BX, BY + 148, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BOARD_PX)
  if mode == "cpu" then
    local st = Scores.stats[cpuLevel().id]
    Ui.text(string.format("VS %s  ·  W %02d  L %02d  D %02d", cpuLevel().name, st.wins, st.losses, st.draws),
      BX, BY + 168, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", BOARD_PX)
    if isRecord then
      Ui.text(string.format("BEST WIN · +%d MEN", result.dark - result.light), BX, BY + 190,
        Ui.alpha(Ui.C.accent, a), Fonts.tiny, "center", BOARD_PX)
    end
  end
  if mode ~= "demo" then
    Ui.text("ENTER / TAP  NEW GAME  ·  ESC  MENU", BX, BY + 210, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", BOARD_PX)
  end
end

local function chipCentered(text, cx, y, active)
  local w = Fonts.width(Fonts.tiny, text) + 16
  Ui.chip(text, cx - w / 2, y, active)
end

local PHASE_NAME = { place = "PLACING", move = "MOVING", fly = "FLYING" }

-- La colonna di un giocatore: pedina, nome, pedine in tutto, in mano, fase
local function drawSide(side)
  local cx = side == DARK and SIDE_W / 2 or W - SIDE_W / 2
  local active = phase == "play" and game.turn == side

  local lit = active or (phase == "over" and result.winner == side)
  Discs.draw(side, cx, 52, 20, lit and 1 or 0.45)
  if active and not busy() then
    love.graphics.setColor(Ui.C.accent)
    love.graphics.setLineWidth(2)
    love.graphics.circle("line", cx, 52, 25, 40)
    love.graphics.setLineWidth(1)
  end
  Ui.text(sideName(side), cx - 90, 84, active and Ui.C.ink or Ui.C.mid, Fonts.bold, "center", 180)
  local sub = side == DARK and "DARK · MOVES FIRST" or "LIGHT"
  if mode == "demo" then sub = "CPU · " .. cpuLevel().name end
  Ui.text(sub, cx - 90, 108, Ui.C.mid, Fonts.tiny, "center", 180)

  Dot.drawCentered(string.format("%d", Logic.total(game, side)), cx, 134, 6, Ui.C.ink, Ui.C.ghost)
  Ui.text("MEN", cx - 90, 182, Ui.C.mid, Fonts.tiny, "center", 180)

  -- Le pedine ancora in mano: 9 tacche, piene finché non le hai posate
  local hand = game.hand[side]
  local gap = 15
  local x0 = cx - (S.PIECES - 1) * gap / 2
  for k = 1, S.PIECES do
    local on = k <= hand
    if on then
      Discs.draw(side, x0 + (k - 1) * gap, 210, 5.5, 1)
    else
      love.graphics.setColor(Ui.C.line)
      love.graphics.circle("fill", x0 + (k - 1) * gap, 210, 2, 10)
    end
  end
  Ui.text(hand > 0 and string.format("%d IN HAND", hand) or PHASE_NAME[Logic.phase(game, side)],
    cx - 90, 222, Ui.C.mid, Fonts.tiny, "center", 180)

  if phase == "over" then
    if result.winner == side then chipCentered("WINNER", cx, 258, true) end
    if result.winner == 0 then chipCentered("DRAW", cx, 258, false) end
  elseif active and not busy() then
    if isHuman(side) then
      local label = taking and "TAKE A MAN" or (mode == "2p" and "TO PLAY" or "YOUR TURN")
      chipCentered(label, cx, 258, true)
    else
      for k = 0, 2 do
        local on = math.floor(Ui.time * 6) % 3 == k
        love.graphics.setColor(on and Ui.C.accent or Ui.C.line)
        love.graphics.rectangle("fill", cx - 14 + k * 12, 264, 6, 6, 1)
      end
    end
  end

  -- Aiuto in basso, solo per chi gioca con le mani
  if isHuman(side) and (side == DARK or mode == "2p") then
    local help
    if side == DARK then
      help = Platform.touch and "TAP A POINT TO PLACE\nTAP A MAN, THEN WHERE"
        or "CLICK A POINT TO PLACE\nCLICK A MAN, THEN WHERE"
    else
      help = "3 IN A ROW = MILL\nTAKE ONE OF THEIR MEN"
    end
    Ui.text(help, cx - 110, H - 46, Ui.C.mid, Fonts.tiny, "center", 220)
  end
end

local function pauseChipIndex()
  return mode == "2p" and 2 or 3
end

local function statusLine()
  if phase == "over" then return "GAME OVER" end
  local who = game.turn == DARK and "DARK" or "LIGHT"
  if taking then return "MILL!  ·  " .. who .. " TAKES A MAN" end
  return string.format("MOVE %02d  ·  %s %s", math.floor(game.ply / 2) + 1, who, PHASE_NAME[Logic.phase(game)])
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or (mode == "2p" and "2P" or "CPU"), true } }
  if mode ~= "2p" then chips[#chips + 1] = { cpuLevel().name, false } end
  chips[#chips + 1] = { "PAUSE", phase == "pause" }
  Ui.header("MILL", chips, statusLine(), phase == "play")

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawSide(DARK);  Arrange.pop()
  Arrange.push(lay, "right"); drawSide(LIGHT); Arrange.pop()
  Arrange.push(lay, "board")
  drawBoard()
  if phase ~= "pause" then
    drawPieces()
    drawHelp()
  end
  drawOverlay()
  Arrange.pop()
  love.graphics.pop()
  if phase == "pause" then Pause.draw(string.format("MILL · MOVE %02d", math.floor(game.ply / 2) + 1)) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "ARROWS", "MOVE" }, { "ENTER", "PICK" }, { "TAB", "NEXT" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
  end
  local nd, nl = Logic.total(game, DARK), Logic.total(game, LIGHT)
  Ui.footer(
    { { nd / S.PIECES, "stoneDark", "DARK", string.format("%02d", nd) },
      { nl / S.PIECES, "stoneLight", "LIGHT", string.format("%02d", nl) },
      { mode == "2p" and 0 or (cpuLevel().depth - 1) / (S.LEVELS[#S.LEVELS].depth - 1), "white", "LVL",
        mode == "2p" and "---" or cpuLevel().name:sub(1, 3) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "PLACE / PICK" }, { "TAP", "MOVE" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera e tocco
-- ---------------------------------------------------------
function M.keypressed(key)
  if Ui.volumeKey(key) then return end

  if key == "escape" then
    if Platform.touch and mode ~= "demo" and phase == "play" then togglePause() return end
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if key == "p" then togglePause() return end
  if phase == "pause" then
    pauseAction(Pause.keypressed(key))
    return
  end
  if phase == "over" then
    if mode ~= "demo" and (key == "return" or key == "kpenter" or key == "space") and phaseTime > S.OVER_TIME then
      Sfx.play("select")
      newGame()
    end
    return
  end
  if not humanTurn() then return end

  if key == "left" or key == "a" then moveCursor(-1, 0)
  elseif key == "right" or key == "d" then moveCursor(1, 0)
  elseif key == "up" or key == "w" then moveCursor(0, -1)
  elseif key == "down" or key == "s" then moveCursor(0, 1)
  elseif key == "return" or key == "kpenter" or key == "space" then
    if cursor then touchPoint(cursor) end
  elseif key == "tab" then nextTarget(love.keyboard.isDown("lshift", "rshift") and -1 or 1)
  elseif key == "backspace" and sel and not taking then sel = nil; Sfx.play("move")
  end
end

function M.mousepressed(x, y, button, istouch)
  if button == 1 and Ui.chipTextAt(x, y) == "MENU" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if button == 1 and Ui.chipAt(x, y) == pauseChipIndex() then togglePause() return end
  if phase == "pause" then
    if button == 1 then pauseAction(Pause.mousepressed(x, y)) end
    return
  end
  if phase == "over" then
    if button == 1 and mode ~= "demo" and phaseTime > S.OVER_TIME then
      Sfx.play("select")
      newGame()
    end
    return
  end
  if button ~= 1 then return end
  local i = mouseToPoint(x, y)
  if i then
    cursor = i
    touchPoint(i)
  end
end

return M
