-- =========================================================
-- Stato: PLAY di Leap
-- Riceve in params:
--   mode    = "play" -> giochi tu · "demo" -> il computer gioca da solo
--   speed   = indice in S.SPEEDS
--   preview = solo per gli screenshot ("play" | "river" | "pause" | "gameover")
--
-- Comandi:
--   frecce / WASD   un salto per ogni pressione
--   clic            un salto verso il puntatore
--   dito            tocco ovunque = avanti; trascinare = salto da quella
--                   parte. Ogni dito conta per sé: si può tamburellare
--                   con due pollici
--   P o la pillola PAUSE     pausa comune (RESUME / RESTART / MENU)
--
-- Regole e urti stanno in logic.lua (senza love.*). update() dà gli
-- EVENTI del passo: qui diventano suoni, spruzzi e scosse.
-- Il campo (390x338) lo sposta e lo ingrandisce core/arrange.lua.
-- =========================================================

local Registry     = require("games.leap.registry")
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
local S            = require("games.leap.settings")
local Logic        = require("games.leap.logic")
local Art          = require("games.leap.art")
local Scores       = require("games.leap.scores")

local M = {}

M.portrait = true       -- telefono dritto: campo in alto, colonne sotto
M.table = true          -- telefono girato: tutto lo schermo al campo

local W = 880                   -- la tela su cui sono disegnate le colonne
local CELL = S.CELL
local FW, FH = S.COLS * CELL, S.ROWS * CELL
local FIELD_RECT = { x = (W - FW) / 2, y = 11, w = FW, h = FH }
local SIDE_W = 152
local SIDE_H_TALL = 190

local mode, speed
local g
local paused, wasTall
local isRecord, saving
local wantDir                   -- il salto chiesto in questo passo
local fingers                   -- le dita giù: [id] = { x, y, used }
local bits, rings, labels       -- particelle, cerchi nell'acqua, punti che salgono
local shake, toast, tick

local function speedInfo() return S.SPEEDS[speed] end
local function rnd() return love.math.random() end

-- Le colonne sono disegnate per una tela larga 880: a tutto schermo
-- (L.TABLE) il display è più largo, e la destra va spostata
local function layout()
  local lay = Arrange.layout(FIELD_RECT, SIDE_W, Screen.portrait and SIDE_H_TALL or nil)
  if L.TABLE then
    lay.left.y, lay.right.y = lay.left.y + 50, lay.right.y + 50
    lay.left.x, lay.right.x = lay.left.x + 14, lay.right.x + L.FIELD_W - W - 14
  end
  return lay
end

local function say(text, t, color) toast = { text = text, t = t or 1.2, color = color } end
local function stageName() return string.format("STAGE %02d · %s", g.stage, g.name) end

-- Le dita già giù non contano finché non si rialzano
local function forgetFingers()
  fingers = {}
  for _, t in ipairs(Screen.touches()) do fingers[t.id] = { x = t.x, y = t.y, used = true } end
end

local function newGame()
  g = Logic.newGame(speed)
  paused, isRecord = false, false
  bits, rings, labels = {}, {}, {}
  shake, toast, tick, wantDir = 0, nil, 0, nil
  wasTall = Screen.portrait
  forgetFingers()
  say(stageName(), 1.6)
end

-- ---------------------------------------------------------
-- Gli eventi diventano suoni ed effetti (posizioni in caselle)
-- ---------------------------------------------------------
local function px(x, row) return x * CELL, (row - 0.5) * CELL end

local function burst(x, y, n, v, color, r)
  for _ = 1, n do
    local a, k = rnd() * 2 * math.pi, (0.3 + 0.7 * rnd()) * v
    local life = 0.3 + 0.4 * rnd()
    bits[#bits + 1] = { x = x, y = y, vx = math.cos(a) * k, vy = math.sin(a) * k, t = life, life = life,
      r = r or 1.8, color = color }
  end
end

local function ring(x, y, r, life, color)
  rings[#rings + 1] = { x = x, y = y, r = r, t = life, life = life, color = color }
end

local function label(x, y, text) labels[#labels + 1] = { x = x, y = y, t = 1.1, text = text } end

local WHY = { car = "HIT!", water = "SPLASH!", jaws = "CHOMP!", edge = "SWEPT AWAY!", time = "OUT OF TIME!" }

local function handle(events)
  local p = Art.palette()
  for _, e in ipairs(events) do
    local kind = e[1]
    if kind == "hop" then
      Sfx.play("l_hop", 1 + 0.03 * (S.START_ROW - g.frog.row))     -- più su, più acuto
    elseif kind == "land" then
      local x, y = px(e[2], e[3])
      if Logic.isRiver(e[3]) then
        ring(x, y, 17, 0.4, p.wave)
      elseif not Logic.isRoad(e[3]) then
        burst(x, y + 4, 4, 30, p.tuft, 1.3)
      end
    elseif kind == "bonk" then
      Sfx.play("l_bonk")
    elseif kind == "dead" then
      local x, y = px(e[3], e[4])
      Platform.buzz(0.08)
      shake = 0.35
      if e[2] == "car" or e[2] == "time" then
        Sfx.play("l_crash")
        burst(x, y, 18, 90, p.frog, 2.4)
        burst(x, y, 10, 60, Ui.C.ink, 1.6)
      else
        Sfx.play("l_splash")
        burst(x, y, 22, 80, p.wave, 2.2)
        for k = 1, 3 do ring(x, y, 12 + 11 * k, 0.45 + 0.2 * k, p.wave) end
      end
      say(WHY[e[2]] or "", S.DEAD_TIME)
    elseif kind == "home" then
      Sfx.play("l_home")
      Platform.buzz(0.03)
      local x, y = px(S.HOMES[e[2]], 1)
      burst(x, y, 14, 70, p.fly, 1.8)
      label(x, y + 24, "+" .. e[3])
      if e[4] then Sfx.play("l_fly") end
      if e[5] then Sfx.play("l_baby") end
    elseif kind == "clear" then
      Sfx.play("l_clear")
      for _, h in ipairs(S.HOMES) do
        local x, y = px(h, 1)
        burst(x, y, 12, 110, p.fly, 2)
      end
      say(string.format("STAGE %02d CLEAR · +%d", g.stage, S.CLEAR_POINTS), S.CLEAR_TIME)
    elseif kind == "stage" then
      say(stageName(), 1.6)
    elseif kind == "baby" then
      Sfx.play("l_baby")
      local x, y = px(g.frog.x, g.frog.row)
      label(x, y - 6, "TAKE ME HOME")
    elseif kind == "extra" then
      Sfx.play("l_extra")
      say("EXTRA LIFE", 1.4)
    elseif kind == "hurry" then
      say("HURRY!", 1)
    elseif kind == "over" then
      Sfx.play("lose")
      print(string.format("Leap finito: %d punti, percorso %d", g.score, g.stage))
      if mode ~= "demo" and saving then
        saving = false
        isRecord = Scores.submit(speedInfo().id, g.score, g.stage)
        if isRecord then Sfx.play("win") end
      end
    end
  end
end

-- ---------------------------------------------------------
-- Pausa comune (core/pause.lua)
-- ---------------------------------------------------------
local function togglePause()
  if g.phase == "over" then return end
  paused = not paused
  if paused then Pause.open() else forgetFingers() end
  Sfx.play("select", paused and 0.7 or 1)
end

local function pauseAction(a)
  if a == "resume" then
    togglePause()
  elseif a == "restart" then
    Sfx.play("select")
    StateManager.switch(M, { mode = mode, speed = speed })
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

-- Solo per gli screenshot: la demo gioca finché la scena è bella
local function preparePreview(kind)
  saving = false
  local gen = love.math.newRandomGenerator(7)
  local function random() return gen:random() end
  if kind == "river" then g.stage = 3; Logic.buildStage(g) end
  for frame = 1, 60 * 600 do
    local dir
    if kind ~= "gameover" or g.stage < 2 then dir = Logic.demoInput(g, random) end
    Logic.update(g, 1 / 60, { dir = dir }, random)
    local f, homes = g.frog, 0
    for _, full in ipairs(g.homes) do if full then homes = homes + 1 end end
    if kind == "gameover" then
      if g.phase == "over" then break end
    elseif g.phase == "play" and homes >= 2 and frame > 60 * 9 then
      if kind == "river" and f.row <= 4 and f.hop and (g.baby or g.fly) then break end
      if kind ~= "river" and f.row <= 10 and f.row >= 9 and f.hop and g.fly then break end
    end
  end
  toast = nil
  g.phaseT = 5
  if kind == "pause" then Pause.open() end
  paused = true
  M.frozen = kind ~= "pause"
end

-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  speed = params.speed or S.DEFAULT_SPEED
  saving = true
  M.frozen = false
  print("Entered state: leap play (" .. mode .. ", " .. speedInfo().name .. ")")
  newGame()
  if params.preview then preparePreview(params.preview) end
end

local function swipeDir(dx, dy)
  if math.abs(dx) > math.abs(dy) then return dx > 0 and "right" or "left" end
  return dy > 0 and "down" or "up"
end

-- Le dita: il trascinamento salta appena è chiaro dove va, il tocco
-- quando il dito si alza (prima non si sa se diventerà uno swipe)
local function readFingers()
  local seen = {}
  local fx, fy, fw, fh = Screen.field()
  for _, t in ipairs(Screen.touches()) do
    seen[t.id] = true
    local f = fingers[t.id]
    if not f then
      -- solo i tocchi nati sul display (non su PAUSE, BACK o VOL)
      local inside = t.x >= fx and t.x <= fx + fw and t.y >= fy and t.y <= fy + fh
      fingers[t.id] = { x = t.x, y = t.y, used = not inside }
    elseif not f.used then
      local dx, dy = t.x - f.x, t.y - f.y
      if dx * dx + dy * dy > S.SWIPE ^ 2 then
        f.used = true
        wantDir = swipeDir(dx, dy)
      end
    end
  end
  for id, f in pairs(fingers) do
    if not seen[id] then
      if not f.used then wantDir = "up" end
      fingers[id] = nil
    end
  end
end

local function age(list, dt, move)
  for k = #list, 1, -1 do
    local b = list[k]
    b.t = b.t - dt
    if move then
      b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
      b.vx, b.vy = b.vx * 0.96, b.vy * 0.96
    end
    if b.t <= 0 then table.remove(list, k) end
  end
end

function M.update(dt)
  -- telefono girato a metà partita: pausa, per orientarsi
  if wasTall ~= Screen.portrait then
    wasTall = Screen.portrait
    if mode ~= "demo" and not paused then togglePause() end
  end
  if paused then return end
  shake = math.max(0, shake - dt)
  age(bits, dt, true)
  age(rings, dt)
  age(labels, dt)
  if toast then
    toast.t = toast.t - dt
    if toast.t <= 0 then toast = nil end
  end
  if g.phase == "over" and mode == "demo" and g.phaseT > S.DEMO_PAUSE then newGame() return end

  if mode == "demo" then
    wantDir = Logic.demoInput(g, rnd, S.DEMO_SLIP)
  elseif Platform.touch then
    readFingers()
  end
  local dir = wantDir
  wantDir = nil
  handle(Logic.update(g, dt, { dir = dir }, rnd))

  -- gli ultimi secondi si sentono
  if g.phase == "play" and g.time < S.HURRY then
    local n = math.ceil(g.time)
    if n ~= tick then tick = n; Sfx.play("l_tick") end
  end
end

-- =========================================================
-- Disegno
-- =========================================================
local function drawFrog()
  local f = g.frog
  local x, row, k = Logic.frogPos(g)
  local cx, cy = px(x, row)
  if g.phase == "play" then
    Art.frog(cx, cy, f.dir, k, 1, 1, f.baby)
  elseif g.phase == "dead" and g.phaseT < 0.35 then
    Art.frog(cx, cy, f.dir, 0, 1 - g.phaseT / 0.35, 1 - g.phaseT / 0.35)
  end
end

local function drawField()
  local ox = shake > 0 and math.sin(shake * 90) * math.min(2.5, shake * 10) or 0
  love.graphics.push()
  love.graphics.translate(FIELD_RECT.x + ox, FIELD_RECT.y)

  -- ritaglio: quello che esce dal bordo non si vede
  local wx, wy = love.graphics.transformPoint(0, 0)
  local wx2, wy2 = love.graphics.transformPoint(FW, FH)
  local sx, sy, sw, sh = love.graphics.getScissor()
  love.graphics.intersectScissor(wx, wy, math.max(0, wx2 - wx), math.max(0, wy2 - wy))

  local t = g.clock
  Art.ground(g, t)
  -- prima chi è sott'acqua o galleggia, poi la sponda, poi la strada
  for row = S.HOME_ROW + 1, S.START_ROW - 1 do
    local lane = g.lanes[row]
    if row ~= S.ISLAND then
      for i, it in ipairs(lane.items) do
        local x = Logic.itemX(lane, it, t)
        if x < S.COLS and x + it.len > 0 then
          Art.item(it, x * CELL, row, lane.v, t, Logic.depth(it, t), i)
        end
      end
    end
  end
  Art.bank(g, t)
  if g.baby then
    local x, y = px(Logic.babyX(g), g.baby.row)
    Art.glow(x, y, 15, Art.palette().belly, 0.5)
    Art.babyFrog(x, y - math.abs(math.sin(t * 6)) * 2, "down", 1)
  end
  for _, r in ipairs(rings) do
    local k = r.t / r.life
    love.graphics.setColor(Ui.alpha(r.color, 0.9 * k))
    love.graphics.setLineWidth(0.6 + 1.6 * k)
    love.graphics.circle("line", r.x, r.y, r.r * (1 - k * k * 0.8), 28)
  end
  drawFrog()
  for _, b in ipairs(bits) do
    love.graphics.setColor(Ui.alpha(b.color, math.min(1, 2 * b.t / b.life)))
    love.graphics.circle("fill", b.x, b.y, b.r, 10)
  end

  for _, l in ipairs(labels) do
    local a = math.min(1, l.t / 0.3)
    local lw = Fonts.width(Fonts.tiny, l.text) + 10
    local lx = math.max(2, math.min(FW - lw - 2, l.x - lw / 2))
    local ly = math.max(2, l.y - 28 + 14 * l.t)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.9 * a))
    love.graphics.rectangle("fill", lx, ly - 1, lw, 16, 4)
    Ui.text(l.text, lx, ly, Ui.alpha(Ui.C.ink, a), Fonts.tiny, "center", lw)
  end

  if g.phase == "over" then
    local a = math.min(1, g.phaseT / 0.4)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.95 * a))
    love.graphics.rectangle("fill", 0, 101, FW, 136)
    Dot.drawCentered("GAME OVER", FW / 2, 113, 4, Ui.alpha(Ui.C.ink, a))
    Ui.text(string.format("SCORE %06d  ·  STAGE %02d", g.score, g.stage),
      0, 155, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", FW)
    if mode ~= "demo" then
      Ui.text(isRecord and "NEW RECORD" or string.format("BEST %06d", Scores.stats[speedInfo().id].best),
        0, 179, Ui.alpha(isRecord and Ui.C.accent or Ui.C.mid, a), Fonts.tiny, "center", FW)
      Ui.text(Platform.touch and "TAP  NEW GAME  ·  BACK  MENU" or "ENTER / CLICK  NEW GAME  ·  ESC  MENU",
        0, 207, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", FW)
    end
  elseif toast then
    -- la scritta sta sull'isola, dove non copre nulla di pericoloso
    local a = math.min(1, toast.t / 0.25)
    local tw = Fonts.width(Fonts.small, toast.text) + 24
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.94 * a))
    love.graphics.rectangle("fill", FW / 2 - tw / 2, 6 * CELL + 2, tw, CELL - 4, 5)
    Ui.text(toast.text, 0, 6 * CELL + 4, Ui.alpha(Ui.C.accent, a), Fonts.small, "center", FW)
  end

  if sx then love.graphics.setScissor(sx, sy, sw, sh) else love.graphics.setScissor() end
  love.graphics.setColor(Ui.C.mid)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", -0.5, -0.5, FW + 1, FH + 1)
  love.graphics.pop()
end

local function title(text, cx, y, color) Ui.text(text, cx - 76, y, color or Ui.C.mid, Fonts.tiny, "center", 152) end

-- Colonna sinistra: punti, record, vite
local function drawLeft()
  local cx = SIDE_W / 2
  title("SCORE", cx, 18)
  Dot.drawCentered(string.format("%06d", g.score), cx, 38, 3, Ui.C.ink, Ui.C.ghost)
  local best = mode == "demo" and 0 or Scores.stats[speedInfo().id].best
  title(mode == "demo" and "DEMO" or string.format("BEST %06d", math.max(best, g.score)), cx, 68)
  title("LIVES", cx, 102)
  for k = 1, S.MAX_LIVES do
    Art.frog(cx + (k - (S.MAX_LIVES + 1) / 2) * 25, 133, "up", 0, 0.85, k <= g.lives and 1 or 0.13)
  end
  if not Screen.portrait then
    Ui.text(mode == "demo" and "THE COMPUTER\nIS PLAYING"
        or (Platform.touch and "TAP TO HOP\nSWIPE TO TURN" or "ARROWS OR WASD\nONE PRESS, ONE HOP"),
      0, 226, Ui.C.mid, Fonts.tiny, "center", SIDE_W)
  end
end

-- Colonna destra: percorso, tempo, tane
local function drawRight()
  local cx = W - SIDE_W / 2
  title("STAGE", cx, 18)
  Dot.drawCentered(string.format("%02d", g.stage), cx, 38, 3, Ui.C.ink, Ui.C.ghost)
  title(g.name, cx, 68)

  local hurry = g.time < S.HURRY and g.phase == "play"
  title("TIME", cx, 102, hurry and Ui.C.accent)
  Dot.drawCentered(string.format("%02d", math.max(0, math.ceil(g.time))), cx, 120, 3, hurry and Ui.C.accent or Ui.C.ink)
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("fill", cx - 60, 150, 120, 5, 2.5)
  love.graphics.setColor(hurry and math.floor(g.time * 6) % 2 == 0 and Ui.C.ink or Ui.C.accent)
  love.graphics.rectangle("fill", cx - 60, 150, 120 * math.max(0, g.time / speedInfo().time), 5, 2.5)

  if not Screen.portrait then
    local n = 0
    for _, full in ipairs(g.homes) do if full then n = n + 1 end end
    title("HOME " .. n .. " / 5", cx, 184)
    for k = 1, 5 do
      local x = cx + (k - 3) * 22
      love.graphics.setColor(g.homes[k] and Ui.C.accent or Ui.C.line)
      love.graphics.circle(g.homes[k] and "fill" or "line", x, 212, 6, 24)
    end
    if g.frog.baby then title("BABY ON BOARD", cx, 234, Ui.C.accent) end
  end
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or "PLAY", true }, { speedInfo().name, false },
                  { g.phase == "over" and "MENU" or "PAUSE", paused and not M.frozen } }
  local status = g.phase == "over" and "GAME OVER"
    or string.format("STAGE %02d  ·  %d %s", g.stage, g.lives, g.lives == 1 and "LIFE" or "LIVES")
  Ui.header("LEAP", chips, status, g.phase == "play" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board"); drawField(); Arrange.pop()
  love.graphics.pop()
  if paused and not M.frozen then Pause.draw("LEAP · " .. stageName()) end

  local keys = { { "ARROWS", "HOP" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
  if mode == "demo" then keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } } end
  Ui.footer(
    { { math.min(1, (g.stage - 1) / 10), "ink", "STAGE", string.format("%02d", g.stage) },
      { math.max(0, g.time / speedInfo().time), "mid", "TIME", string.format("%02d", math.max(0, math.ceil(g.time))) },
      { (speed - 1) / (#S.SPEEDS - 1), "white", "SPEED", speedInfo().name:sub(1, 3) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "HOP" }, { "SWIPE", "TURN" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera, clic e tocchi
-- ---------------------------------------------------------
local function again()
  Sfx.play("select")
  saving = true
  newGame()
end

local function toMenu()
  Sfx.play("select", 0.5)
  StateManager.switch(Registry.menu)
end

local KEYS = { up = "up", w = "up", down = "down", s = "down", left = "left", a = "left", right = "right", d = "right" }

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and not paused and g.phase ~= "over" then togglePause() return end
    toMenu()
    return
  end
  if key == "p" then togglePause() return end
  if paused then pauseAction(Pause.keypressed(key)) return end
  if g.phase == "over" then
    if mode ~= "demo" and (key == "return" or key == "kpenter" or key == "space") and g.phaseT > S.OVER_TIME then
      again()
    end
    return
  end
  if mode ~= "demo" and KEYS[key] then wantDir = KEYS[key] end
end

function M.mousepressed(x, y, button, istouch)
  if button ~= 1 then return end
  if Ui.chipAt(x, y) == 3 then
    if g.phase == "over" then toMenu() else togglePause() end
    return
  end
  if paused then pauseAction(Pause.mousepressed(x, y)) return end
  if g.phase == "over" then
    if mode ~= "demo" and g.phaseT > S.OVER_TIME then again() end
    return
  end
  if mode == "demo" or istouch or Platform.touch then return end   -- le dita: readFingers()
  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  local fx, row = Logic.frogPos(g)
  local cx, cy = px(fx, row)
  local dx, dy = bx - FIELD_RECT.x - cx, by - FIELD_RECT.y - cy
  if dx * dx + dy * dy > 36 then wantDir = swipeDir(dx, dy) end
end

-- Solo per i test (tests/leap): la partita in corso
function M.game() return g end

return M
