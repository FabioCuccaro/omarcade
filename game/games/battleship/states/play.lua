-- =========================================================
-- Stato: PLAY di BATTLESHIP
-- Riceve in params:
--   mode    = "play" | "demo" (due computer)
--   level   = 1..3 (S.LEVELS)
--   preview = solo per gli screenshot ("place" | "play" | "pause" |
--             "gameover" | "lost")
--
-- Due momenti:
--   "place"  metti le navi nel mare grande
--            Tastiera: frecce, INVIO prende e posa, R gira, S mescola,
--            SPAZIO comincia. Dito o mouse: trascina una nave, un
--            tocco la gira. Pulsanti SHUFFLE e START.
--   "fight"  il mare grande è quello nemico, il tuo è piccolo a lato.
--            Frecce + INVIO, oppure premi sul mare, scorri per mirare
--            e lascia per sparare (fuori dal mare = annulla).
-- =========================================================

local Registry     = require("games.battleship.registry")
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
local S            = require("games.battleship.settings")
local Logic        = require("games.battleship.logic")
local Scores       = require("games.battleship.scores")
local Sea          = require("games.battleship.sea")

local M = {}

M.portrait = true

local W = 880
local N, CELL = Logic.N, S.CELL
local SEA_W = N * CELL
local BX = (W - SEA_W) / 2 + S.LABEL / 2
local BY = (Arrange.SIDE_H - SEA_W) / 2 + S.LABEL / 2
local BOARD_RECT = { x = BX - S.LABEL, y = BY - S.LABEL, w = SEA_W + S.LABEL, h = SEA_W + S.LABEL }
local BUTTON = { w = 190, h = 40 }

local mode, level, conf, preview
local mine, foe                 -- i due mari: il tuo e quello nemico
local phase, phaseTime          -- "place" | "fight" | "over"
local paused, isRecord, winner
local turn, wait, target        -- chi spara (1 tu, 2 CPU); attesa; mira del CPU
local cursor, message
local held                      -- nave in mano: { i, down, dx, dy, x, y, mouse, moved }
local aiming                    -- il dito (o il mouse) è giù sul mare nemico
local splash                    -- splash[mare][casella] = 1..0
local lastMouse = { x = -1, y = -1 }

local function random(n) return love.math.random(n) end
local function rnd() return love.math.random() end

local function layout() return Arrange.layout(BOARD_RECT, S.SIDE_W, Screen.portrait and S.SIDE_H_TALL or nil) end

-- Punto della tela -> casella del mare grande (col, riga da 0), anche fuori
local function seaXY(x, y)
  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  return math.floor((bx - BX) / CELL), math.floor((by - BY) / CELL)
end

-- Punto della tela -> coordinate della colonna destra
local function rightXY(x, y)
  local r = layout().right
  local k = r.k or 1
  return (x - L.FIELD_X - r.x) / k, (y - L.FIELD_Y - r.y) / k
end

-- ---------------------------------------------------------
local function newGame()
  conf = S.LEVELS[level]
  mine, foe = Logic.shuffleFleet(random), Logic.shuffleFleet(random)
  phase, phaseTime = mode == "demo" and "fight" or "place", 0
  paused, isRecord, winner = false, false, nil
  turn, wait, target = 1, 0, nil
  cursor, held, aiming = 45, nil, false
  splash = { [mine] = {}, [foe] = {} }
  message = mode == "demo" and "TWO COMPUTERS FIGHT" or "PLACE YOUR SHIPS"
  print("Battleship: nuova partita (" .. mode .. ", " .. conf.name .. ")")
end

local function finish(who)
  winner, phase, phaseTime, aiming = who, "over", 0, false
  if mode == "play" and not preview then
    local id = conf.id
    Scores.set(id .. "-games", (Scores.best[id .. "-games"] or 0) + 1)
    if who == 1 then
      Scores.set(id .. "-wins", (Scores.best[id .. "-wins"] or 0) + 1)
      isRecord = Scores.submit(id .. "-shots", foe.fired)
    end
  end
  Sfx.play((who == 1 or mode == "demo") and "bs_win" or "bs_lose")
  if isRecord then Sfx.play("bs_record") end
  print(string.format("Battleship: vince %s, colpi %d e %d", who == 1 and "il giocatore" or "il CPU", foe.fired, mine.fired))
end

-- who spara nella casella c del mare dell'altro
local function fire(who, c)
  local sea = who == 1 and foe or mine
  local result, ship = Logic.fire(sea, c)
  if not result then Sfx.play("nope") return false end
  splash[sea][c] = 1
  Sfx.play("bs_" .. result)
  local name = mode == "demo" and (who == 1 and "CPU A" or "CPU B") or (who == 1 and "YOU" or "CPU")
  if result == "sunk" then message = string.format("%s SANK THE %s", name, Logic.FLEET[ship].name)
  else message = string.format("%s %s · %s", name, Logic.name(c), result == "hit" and "HIT" or "MISS") end
  if result ~= "miss" and mode == "play" then Platform.buzz() end
  turn, wait, target = 3 - who, 0, nil
  if Logic.afloat(sea) == 0 then finish(who) end
  return true
end

local function shoot(c)
  if phase == "fight" and turn == 1 and mode == "play" and not paused then fire(1, c) end
end

-- ---------------------------------------------------------
-- Mettere le navi
-- ---------------------------------------------------------
-- Dove cadrebbe la nave in mano, spinta dentro il mare
local function heldSpot()
  local size = Logic.FLEET[held.i].size
  local x = math.max(0, math.min(N - (held.down and 1 or size), held.x))
  local y = math.max(0, math.min(N - (held.down and size or 1), held.y))
  return x, y, Logic.fits(mine, held.i, x, y, held.down) ~= nil
end

local function pickUp(c)
  local i = mine.at[c]
  if not i then return false end
  local s = mine.ships[i]
  local x, y = Logic.xy(c)
  held = { i = i, down = s.down, x = s.x, y = s.y, dx = x - s.x, dy = y - s.y }
  return true
end

-- Posa la nave in mano; se lì non ci sta torna dov'era
local function drop()
  local x, y, fits = heldSpot()
  if fits then
    Logic.place(mine, held.i, x, y, held.down)
    Sfx.play("bs_place")
  else
    Sfx.play("nope")
    Ui.toast("NO ROOM THERE")
  end
  held = nil
end

local function rotate(i)
  if held then
    held.down = not held.down
    held.dx, held.dy = held.dy, held.dx
    if not held.mouse then
      local x, y = Logic.xy(cursor)
      held.x, held.y = x - held.dx, y - held.dy
    end
    Sfx.play("bs_turn")
  elseif i then
    local ok = Logic.rotate(mine, i)
    Sfx.play(ok and "bs_turn" or "nope")
    if not ok then Ui.toast("NO ROOM TO ROTATE") end
  end
end

local function shuffle()
  mine = Logic.shuffleFleet(random)
  splash[mine] = {}
  held = nil
  Sfx.play("bs_shuffle")
end

local function startFight()
  if held then drop() end
  phase, phaseTime, wait = "fight", 0, 0
  cursor, message = 45, "YOUR TURN · FIRE"
  Sfx.play("select")
end

-- ---------------------------------------------------------
local function togglePause()
  if phase == "over" then return end
  paused = not paused
  aiming = false
  if held and held.mouse then held = nil end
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

-- Screenshot: sempre la stessa battaglia, a metà o finita
local function makePreview(kind)
  local seed = love.math.newRandomGenerator(kind == "lost" and 4 or 21)
  local function sRandom(n) return seed:random(n) end
  local function sRnd() return seed:random() end
  mine, foe = Logic.shuffleFleet(sRandom), Logic.shuffleFleet(sRandom)
  splash = { [mine] = {}, [foe] = {} }
  if kind == "place" then cursor = mine.ships[2].cells[1] return end
  local good, bad = "hard", "easy"
  if kind == "lost" then good, bad = bad, good end
  phase, message = "fight", "YOU SANK THE CRUISER"
  for shot = 1, 200 do
    if kind ~= "gameover" and kind ~= "lost" and shot > 24 then break end
    Logic.fire(foe, Logic.choose(Logic.view(foe), good, sRnd))
    if Logic.afloat(foe) == 0 then winner = 1 break end
    Logic.fire(mine, Logic.choose(Logic.view(mine), bad, sRnd))
    if Logic.afloat(mine) == 0 then winner = 2 break end
  end
  if winner then phase, phaseTime, isRecord = "over", 10, winner == 1 end
  if winner then message = winner == 1 and "THE ENEMY FLEET IS SUNK" or "YOUR FLEET IS SUNK" end
  cursor = Logic.choose(Logic.view(foe), "hard", sRnd) or 45
  if kind == "pause" then paused = true; Pause.open() end
end

-- =========================================================

function M.enter(previousState, params)
  mode, level, preview = params.mode or "play", params.level or S.DEFAULT_LEVEL, params.preview
  print("Entered state: battleship play (" .. mode .. ")")
  lastMouse.x, lastMouse.y = Screen.mouse()
  newGame()
  if preview then makePreview(preview) end
end

-- Il mouse o il dito: trascina la nave, sposta il mirino, e quando si
-- alza posa o spara
local function followPointer()
  local mx, my = Screen.mouse()
  local moved = mx ~= lastMouse.x or my ~= lastMouse.y
  lastMouse.x, lastMouse.y = mx, my
  local x, y = seaXY(mx, my)
  local c = Logic.cell(x, y)
  if held and held.mouse then
    if x - held.dx ~= held.x or y - held.dy ~= held.y then
      held.x, held.y, held.moved = x - held.dx, y - held.dy, true
    end
    if not Screen.down() then
      local i, wasMoved = held.i, held.moved
      if wasMoved then drop() else held = nil; rotate(i) end
    end
  elseif aiming then
    if c then cursor = c end
    if not Screen.down() then
      aiming = false
      if c then shoot(c) end
    end
  elseif moved and c and not held and not Platform.touch and mode == "play" then
    cursor = c
  end
end

function M.update(dt)
  if paused then return end
  phaseTime = phaseTime + dt
  for _, list in pairs(splash) do
    for c, t in pairs(list) do
      t = t - dt / S.SPLASH
      list[c] = t > 0 and t or nil
    end
  end
  if phase == "over" then
    if mode == "demo" and phaseTime > S.OVER_DELAY + S.DEMO_PAUSE then newGame() end
    return
  end
  followPointer()
  if phase ~= "fight" or preview then return end

  if turn == 2 or mode == "demo" then
    wait = wait + dt
    if not target and wait >= S.TURN_PAUSE then
      -- nella demo il CPU A gioca sempre bene, il B secondo il livello
      local sea = turn == 1 and foe or mine
      target = Logic.choose(Logic.view(sea), turn == 1 and "hard" or conf.id, rnd)
      if turn == 1 then cursor = target end
    elseif target and wait >= S.TURN_PAUSE + S.CPU_AIM then
      fire(turn, target)
    end
  end
end

-- =========================================================
-- Disegno
-- =========================================================

local function drawOver()
  local a = math.max(0, math.min(1, (phaseTime - S.OVER_DELAY) / 0.3))
  if a == 0 then return end
  local bw, bh = 290, 124
  local x0, y0 = BX + SEA_W / 2 - bw / 2, BY + SEA_W / 2 - bh / 2
  love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.96 * a))
  love.graphics.rectangle("fill", x0, y0, bw, bh, 6)
  love.graphics.setColor(Ui.alpha(Ui.C.line, a))
  love.graphics.rectangle("line", x0 + 0.5, y0 + 0.5, bw - 1, bh - 1, 6)
  local title = mode == "demo" and (winner == 1 and "CPU A WINS" or "CPU B WINS") or (winner == 1 and "VICTORY" or "DEFEAT")
  Dot.drawCentered(title, x0 + bw / 2, y0 + 14, 4, Ui.alpha(Ui.C.accent, a))
  Ui.text(string.format("%d SHOTS", winner == 1 and foe.fired or mine.fired) .. (isRecord and " · NEW BEST" or ""),
    x0, y0 + 54, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", bw)
  if mode ~= "demo" then
    Ui.text(Platform.touch and "TAP  NEW BATTLE" or "ENTER  NEW BATTLE  ·  ESC  MENU",
      x0, y0 + 92, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", bw)
  end
end

local function drawBoard()
  if phase == "place" then
    Sea.draw(mine, BX, BY, CELL, { ships = "all", labels = true, hide = held and held.i })
    if held then
      local x, y, fits = heldSpot()
      local size = Logic.FLEET[held.i].size
      Sea.ship(BX + x * CELL, BY + y * CELL, size, held.down, CELL, fits and 1 or 0.35)
      love.graphics.setColor(fits and Sea.colors().cursor or Sea.colors().hit)
      love.graphics.setLineWidth(2)
      love.graphics.rectangle("line", BX + x * CELL, BY + y * CELL, held.down and CELL or size * CELL, held.down and size * CELL or CELL, 6)
      love.graphics.setLineWidth(1)
    elseif not Platform.touch then
      Sea.aim(BX, BY, CELL, cursor)
    end
    return
  end
  Sea.draw(foe, BX, BY, CELL, { ships = phase == "over" and "left" or "none", labels = true, splash = splash[foe] })
  local mineTurn = phase == "fight" and turn == 1
  if mineTurn and (aiming or not Platform.touch or (mode == "demo" and target)) then
    Sea.aim(BX, BY, CELL, cursor, aiming and Ui.C.accent or nil)
  end
  if phase == "over" then drawOver() end
end

-- La flotta di qualcuno: una fila per nave, piena quando è affondata
local function fleetList(sea, cx, y)
  local c = Sea.colors()
  for i, ship in ipairs(Logic.FLEET) do
    local sunk = Logic.sunk(sea, i)
    Ui.text(ship.name, cx - 100, y, sunk and Ui.C.mid or Ui.C.ink, Fonts.tiny)
    for k = 1, ship.size do
      local x = cx + 100 - (ship.size - k + 1) * 16
      love.graphics.setColor(sunk and c.hit or Ui.C.line)
      love.graphics.rectangle(sunk and "fill" or "line", x + 0.5, y + 1.5, 13, 11, 2)
    end
    y = y + 21
  end
end

local function button(y, label, main)
  local x = W - S.SIDE_W / 2 - BUTTON.w / 2
  love.graphics.setColor(main and Ui.C.accent or Ui.C.white)
  love.graphics.rectangle("fill", x, y, BUTTON.w, BUTTON.h, 6)
  if not main then
    love.graphics.setColor(Ui.C.line)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, BUTTON.w - 1, BUTTON.h - 1, 6)
  end
  Ui.text(label, x, y + 10, main and Ui.C.white or Ui.C.ink, Fonts.small, "center", BUTTON.w)
end

local BUTTONS = { { id = "start", y = 150, label = "START", main = true }, { id = "shuffle", y = 200, label = "SHUFFLE" } }

local function drawLeft()
  local cx = S.SIDE_W / 2
  if phase == "place" then
    Ui.text("YOUR FLEET", cx - 110, 18, Ui.C.mid, Fonts.tiny, "center", 220)
    fleetList(mine, cx, 44)
    Ui.text(Platform.touch and "DRAG A SHIP TO MOVE IT\nTAP IT TO ROTATE IT"
      or "DRAG A SHIP TO MOVE IT\nCLICK IT TO ROTATE IT\n\nKEYS: ENTER PICK / DROP\nR ROTATE · S SHUFFLE",
      cx - 110, 168, Ui.C.mid, Fonts.tiny, "center", 220)
    return
  end
  Ui.text(mode == "demo" and "CPU A FLEET" or "YOUR FLEET", cx - 110, 18, Ui.C.mid, Fonts.tiny, "center", 220)
  local w = N * S.SMALL
  Sea.draw(mine, cx - w / 2, 38, S.SMALL, { ships = "all", splash = splash[mine] })
  if phase == "fight" and turn == 2 and target then Sea.aim(cx - w / 2, 38, S.SMALL, target) end
  Ui.text(string.format("%d AFLOAT · %d SHOTS TAKEN", Logic.afloat(mine), mine.fired), cx - 110, 38 + w + 10,
    Ui.C.mid, Fonts.tiny, "center", 220)
end

local function drawRight()
  local cx = W - S.SIDE_W / 2
  if phase == "place" then
    Ui.text("CPU", cx - 110, 18, Ui.C.mid, Fonts.tiny, "center", 220)
    Dot.drawCentered(conf.name, cx, 40, 4, Ui.C.ink, Ui.C.ghost)
    Ui.text("PLACE YOUR SHIPS,\nTHEN START THE BATTLE", cx - 110, 92, Ui.C.mid, Fonts.tiny, "center", 220)
    for _, b in ipairs(BUTTONS) do button(b.y, b.label, b.main) end
    return
  end
  Ui.text("SHOTS", cx - 110, 18, Ui.C.mid, Fonts.tiny, "center", 220)
  Dot.drawCentered(string.format("%02d", foe.fired), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  local hits = Logic.hits(foe)
  Ui.text(string.format("%d %s · %d%%", hits, hits == 1 and "HIT" or "HITS", foe.fired > 0 and math.floor(100 * hits / foe.fired + 0.5) or 0),
    cx - 110, 74, Ui.C.mid, Fonts.tiny, "center", 220)
  Ui.text(mode == "demo" and "CPU B FLEET" or "ENEMY FLEET", cx - 110, 104, Ui.C.mid, Fonts.tiny, "center", 220)
  fleetList(foe, cx, 126)
  Ui.text(message, cx - 114, 240, Ui.C.accent, Fonts.tiny, "center", 228)
  if not Screen.portrait and phase == "fight" and mode == "play" then
    local best = Scores.best[conf.id .. "-shots"]
    Ui.text(string.format("CPU %s · BEST %s", conf.name, best or "--"), cx - 110, 312, Ui.C.mid, Fonts.tiny, "center", 220)
  end
end

function M.draw()
  local status
  if phase == "place" then status = "PLACE YOUR SHIPS"
  elseif phase == "over" then status = "BATTLE OVER"
  elseif mode == "demo" then status = turn == 1 and "CPU A FIRES" or "CPU B FIRES"
  else status = turn == 1 and "YOUR TURN" or "CPU'S TURN" end
  Ui.header("BATTLESHIP", { { mode == "demo" and "DEMO" or phase == "place" and "SETUP" or "PLAY", true }, { "PAUSE", paused } },
    status, phase == "fight" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board"); drawBoard(); Arrange.pop()
  love.graphics.pop()
  if paused then Pause.draw(string.format("BATTLESHIP · CPU %s · %d SHOTS", conf.name, foe.fired)) end

  local keys, taps
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  elseif phase == "place" then
    keys = { { "ENTER", held and "DROP" or "PICK" }, { "R", "ROTATE" }, { "SPACE", "START" }, { "ESC", "MENU" } }
    taps = { { "DRAG", "MOVE" }, { "TAP", "ROTATE" } }
  else
    keys = { { "ENTER", "FIRE" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
    taps = { { "PRESS", "AIM" }, { "LIFT", "FIRE" } }
  end
  local left, sunk = Logic.afloat(mine), #Logic.FLEET - Logic.afloat(foe)
  Ui.footer(
    { { (level - 1) / (#S.LEVELS - 1), "ink", "CPU", conf.name:sub(1, 4) },
      { left / #Logic.FLEET, "mid", "SHIPS", string.format("%02d", left) },
      { sunk / #Logic.FLEET, "white", "SUNK", string.format("%02d", sunk) },
      Ui.volumeKnob() }, keys, taps)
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
    if held and not paused then held = nil; Sfx.play("move") return end
    if Platform.touch and mode ~= "demo" and not paused and phase == "fight" then togglePause() return end
    toMenu()
    return
  end
  if key == "p" then togglePause() return end
  if paused then pauseAction(Pause.keypressed(key)) return end
  if mode == "demo" then return end
  local enter = key == "return" or key == "kpenter"
  if phase == "over" then
    if enter or key == "space" then again() end
    return
  end
  if held and held.mouse then
    if key == "r" or key == "z" then rotate() end
    return
  end

  if phase == "place" then
    if key == "space" then startFight() return end
    if key == "s" or key == "h" then shuffle() return end
    if key == "r" or key == "z" then rotate(mine.at[cursor]) return end
    if enter then
      if held then drop()
      elseif pickUp(cursor) then Sfx.play("move")
      else Sfx.play("nope") end
      return
    end
  elseif enter or key == "space" then
    if turn == 1 then shoot(cursor) end
    return
  end

  local x, y = Logic.xy(cursor)
  if key == "left" or key == "a" then x = (x - 1) % N
  elseif key == "right" or key == "d" then x = (x + 1) % N
  elseif key == "up" or key == "w" then y = (y - 1) % N
  elseif key == "down" or key == "s" then y = (y + 1) % N
  else return end
  cursor = Logic.cell(x, y)
  if held then held.x, held.y = x - held.dx, y - held.dy end
  Sfx.play("move")
end

function M.mousepressed(x, y, button)
  if button ~= 1 then return end
  if Ui.chipTextAt(x, y) == "PAUSE" then togglePause() return end
  if paused then pauseAction(Pause.mousepressed(x, y)) return end
  if mode == "demo" then return end
  if phase == "over" then again() return end
  local c = Logic.cell(seaXY(x, y))
  if phase == "place" then
    if c then
      cursor = c
      if held then drop()                 -- presa con la tastiera
      elseif pickUp(c) then held.mouse = true end
      return
    end
    local rx, ry = rightXY(x, y)
    if math.abs(rx - (W - S.SIDE_W / 2)) <= BUTTON.w / 2 then
      for _, b in ipairs(BUTTONS) do
        if ry >= b.y and ry <= b.y + BUTTON.h then
          if b.id == "start" then startFight() else shuffle() end
          return
        end
      end
    end
  elseif c and turn == 1 then
    aiming, cursor = true, c
  end
end

return M
