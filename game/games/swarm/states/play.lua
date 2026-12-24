-- =========================================================
-- Stato: PLAY di SWARM
-- Riceve in params:
--   mode    = "play" | "demo" (gioca bot.lua)
--   map     = indice in S.MAPS
--   preview = solo per gli screenshot (vedi init.lua)
--
-- Come si gioca (mouse, dito e tastiera usano lo stesso cursore):
--   scegli una torre (1-4 o la sua scheda), poi la casella
--   una casella con una torre apre la sua scheda: UPGRADE, SELL
--   mouse: un clic costruisce subito, il cursore segue la freccia
--   dito:  il primo tocco (o il trascinamento) mira e fa vedere il
--          raggio, con due righe che spuntano da sotto il dito; poi
--          BUILD, o un altro tocco sulla casella, costruisce. Chi tocca
--          appena fuori da una casella libera prende quella (aimAt)
--
-- Le regole stanno in logic.lua (senza love.*): qui gli EVENTI del
-- passo diventano suoni, raggi, scoppi e monete che salgono.
-- =========================================================

local Registry     = require("games.swarm.registry")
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
local S            = require("games.swarm.settings")
local Logic        = require("games.swarm.logic")
local Bot          = require("games.swarm.bot")
local Sprites      = require("games.swarm.sprites")
local Scores       = require("games.swarm.scores")

local M = {}

M.portrait = true

local W, H = 880, 360
local CELL = S.CELL
local FW, FH = S.COLS * CELL, S.ROWS * CELL
local FX, FY = (W - FW) / 2, (H - FH) / 2
local FIELD_RECT = { x = FX, y = FY, w = FW, h = FH }
local SIDE_W = 200
local SIDE_H_TALL = 346

-- I pulsanti della colonna destra (coordinate della tela 880x360)
local RX, RW = W - SIDE_W + 8, SIDE_W - 16
local CARD_Y, CARD_H, CARD_STEP = 16, 44, 49
local BTN = {
  upgrade = { x = RX, y = 142, w = RW, h = 42 },
  sell    = { x = RX, y = 190, w = RW, h = 34 },
  close   = { x = RX, y = 230, w = RW, h = 34 },
  wave    = { x = RX, y = 292, w = RW, h = 46 },
  -- solo sul telefono: vicino al pollice, al posto dei tasti
  build   = { x = RX, y = 214, w = RW, h = 50 },
  waveTouch = { x = RX, y = 292, w = RW - 60, h = 46 },
  speed   = { x = RX + RW - 52, y = 292, w = 52, h = 46 },
}
local function waveButton() return Platform.touch and BTN.waveTouch or BTN.wave end

local mode, mapIndex
local g, bot
local paused, speedIdx, overTime, stars, isRecord, saving
local pick            -- indice della torre da costruire, o nil
local chosen          -- torre selezionata sul campo, o nil
local cursor          -- { col, row } o nil
local aiming          -- il dito è giù e sposta il cursore
local lastMouse
local effects         -- disegni brevi: { kind, t, life, ... }
local kicks           -- rinculo: torre -> 1..0
local hurt, toast
local quiet           -- suono -> secondi prima di poterlo risuonare

local function info() return S.MAPS[mapIndex] end
local function layout()
  return Arrange.layout(FIELD_RECT, SIDE_W, Screen.portrait and SIDE_H_TALL or nil)
end
local function px(c) return (c - 0.5) * CELL end

local function newGame()
  g = Logic.newGame(mapIndex)
  bot = mode == "demo" and Bot.new({ rnd = love.math.random, sloppy = 0.2 }) or nil
  paused, overTime, stars, isRecord, saving = false, 0, 0, false, mode ~= "demo"
  pick, chosen, cursor, aiming = mode ~= "demo" and 1 or nil, nil, nil, false
  effects, kicks, hurt, toast, quiet = {}, {}, 0, nil, {}
  lastMouse = { Screen.mouse() }
end

local function say(text) toast = { text = text, t = 1.6 } end

-- Tante torri sparano insieme: lo stesso suono non più di ~10 volte al secondo
local function playSoft(name, gap)
  if quiet[name] then return end
  quiet[name] = gap or 0.1
  Sfx.play(name)
end

local function effect(e) e.t = 0; effects[#effects + 1] = e end

-- ---------------------------------------------------------
-- Comandi
-- ---------------------------------------------------------
local function nextWave()
  local called, early = Logic.nextWave(g)
  if not called then
    Sfx.play("sw_no")
    say(g.wave == #S.WAVES and "LAST WAVE" or "WAVE STILL COMING IN")
    return
  end
  Sfx.play("sw_wave")
  say(early > 0 and string.format("WAVE %02d  ·  EARLY +%d", g.wave, early) or string.format("WAVE %02d", g.wave))
end

local function select(index)
  Sfx.play("move")
  chosen = nil
  pick = pick ~= index and index or nil
end

local function upgrade()
  if not chosen then return end
  local done, why = Logic.upgrade(g, chosen)
  Sfx.play(done and "sw_up" or "sw_no")
  if not done then say(why == "max" and "TOP LEVEL ALREADY" or "NOT ENOUGH MONEY") end
end

local function sell()
  if not chosen then return end
  if Logic.sell(g, chosen) then
    Sfx.play("sw_sell")
    chosen = nil
  end
end

local function cycleSpeed()
  speedIdx = speedIdx % #S.SPEEDS + 1
  Sfx.play("select", 0.8 + 0.2 * speedIdx)
end

-- La casella sotto il cursore: apre una torre o ne costruisce una
local function act(col, row)
  local t = g.grid[Logic.key(col, row)]
  if t then
    chosen = chosen ~= t and t or nil
    Sfx.play("move")
  elseif chosen then
    chosen = nil           -- un clic fuori chiude la scheda
    Sfx.play("move", 0.8)
  elseif pick then
    local done, why = Logic.build(g, S.TOWERS[pick].id, col, row)
    Sfx.play(done and "sw_build" or "sw_no")
    if not done then say(why == "money" and "NOT ENOUGH MONEY" or "CAN'T BUILD HERE") end
  end
end

local function cellAt(x, y)
  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  local col, row = math.floor((bx - FX) / CELL) + 1, math.floor((by - FY) / CELL) + 1
  if col >= 1 and col <= S.COLS and row >= 1 and row <= S.ROWS then return col, row end
end

-- Col dito: la casella toccata o, se lì non si può costruire, quella
-- libera più vicina, purché il dito fosse quasi sopra (mezza casella).
-- Sul telefono una casella è larga meno di un polpastrello.
local SNAP = 0.5
local function aimAt(x, y)
  local col, row = cellAt(x, y)
  if not col or Logic.canPlace(g, col, row) or g.grid[Logic.key(col, row)] then return col, row end
  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  local fx, fy = (bx - FX) / CELL - (col - 1), (by - FY) / CELL - (row - 1)   -- 0..1 nella casella
  local best, near = nil, SNAP
  for _, n in ipairs({ { -1, 0, fx }, { 1, 0, 1 - fx }, { 0, -1, fy }, { 0, 1, 1 - fy } }) do
    if n[3] < near and Logic.canPlace(g, col + n[1], row + n[2]) then best, near = n, n[3] end
  end
  if best then return col + best[1], row + best[2] end
  return col, row
end

-- C'è una casella mirata col dito che aspetta la conferma?
local function canConfirm()
  return Platform.touch and pick and not chosen and cursor and mode ~= "demo"
    and Logic.canPlace(g, cursor[1], cursor[2])
end

-- ---------------------------------------------------------
-- Gli eventi della logica diventano suoni ed effetti
-- ---------------------------------------------------------
local function finish(won)
  overTime, chosen, pick = 0, nil, nil
  stars = Logic.stars(g)
  Sfx.play(won and "win" or "lose")
  print(string.format("Swarm finito: %s, ondata %d, vite %d", g.phase, g.wave, g.lives))
  if not saving then return end
  saving = false
  local id = info().id
  local function best(what) return Scores.best[id .. "-" .. what] or 0 end
  isRecord = won and stars > best("stars") or (not won and g.wave > best("wave"))
  Scores.set(id .. "-games", best("games") + 1)
  if won then Scores.set(id .. "-wins", best("wins") + 1) end
  Scores.set(id .. "-wave", math.max(best("wave"), g.wave))
  Scores.set(id .. "-stars", math.max(best("stars"), stars))
end

local function handle(events)
  for _, e in ipairs(events) do
    local kind = e[1]
    if kind == "fire" then
      local t = e[2]
      kicks[t] = 1
      playSoft("sw_" .. t.info.id, t.info.id == "dart" and 0.12 or 0.2)
      if t.info.slow then
        effect({ kind = "pulse", life = 0.45, x = t.col, y = t.row, r = t.info.range[t.level] })
      elseif not t.info.speed then
        effect({ kind = "ray", life = 0.22, x = t.col, y = t.row, tx = e[3], ty = e[4] })
      end
    elseif kind == "boom" then
      effect({ kind = "boom", life = 0.45, x = e[2], y = e[3], r = e[4] })
    elseif kind == "kill" then
      if e[2].kind == "queen" then Sfx.play("sw_queen") else playSoft("sw_kill", 0.06) end
      effect({ kind = "squash", life = 0.4, bug = e[2] })
      effect({ kind = "coin", life = 0.8, x = e[2].x, y = e[2].y, text = "+" .. e[3] })
    elseif kind == "leak" then
      hurt = 1
      playSoft("sw_leak", 0.15)
    elseif kind == "clear" then
      Sfx.play("sw_clear")
      say(e[3] > 0 and string.format("CLEAR +%d  ·  SAVINGS +%d", e[2], e[3]) or string.format("CLEAR +%d", e[2]))
    elseif kind == "won" or kind == "lost" then
      finish(kind == "won")
    end
  end
end

-- ---------------------------------------------------------
-- Pausa comune (core/pause.lua)
-- ---------------------------------------------------------
local function togglePause()
  if Logic.over(g) then return end
  paused = not paused
  aiming = false
  if paused then Pause.open() end
  Sfx.play("select", paused and 0.7 or 1)
end

local function toMenu()
  Sfx.play("select", 0.5)
  StateManager.switch(Registry.menu)
end

local function pauseAction(a)
  if a == "resume" then
    togglePause()
  elseif a == "restart" then
    Sfx.play("select")
    newGame()
  elseif a == "menu" then
    toMenu()
  end
end

-- Solo per gli screenshot: partite preparate, giocate dal computer
local function preparePreview(kind)
  saving = false
  local gen = love.math.newRandomGenerator(5)
  local player = Bot.new({ rnd = function() return gen:random() end, sloppy = 0.3,
                           only = kind == "lost" and { dart = true } or nil })
  local stop = ({ play = 12, tower = 7, pause = 5, gates = 10 })[kind]
  while not Logic.over(g) do
    Bot.update(player, g, 1 / 60)
    local events = Logic.update(g, 1 / 60)
    if Logic.over(g) then handle(events) end
    if stop and g.wave == stop and #g.groups <= 1 and #g.bugs >= 6 then break end
  end
  overTime = 5
  if kind == "tower" then
    pick, chosen = nil, g.towers[1]
  elseif stop then
    g.money = math.max(g.money, 95)
    cursor = { 7, 7 }
    lastMouse = { Screen.mouse() }
  end
  if kind == "pause" then paused = true; Pause.open() end
end

-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  mapIndex = params.map or S.DEFAULT_MAP
  speedIdx = 1
  print("Entered state: swarm play (" .. mode .. ", " .. info().name .. ")")
  newGame()
  if params.preview then preparePreview(params.preview) end
end

-- Il cursore segue il mouse quando si muove, e il dito finché è giù
local function follow()
  local mx, my = Screen.mouse()
  local moved = mx ~= lastMouse[1] or my ~= lastMouse[2]
  lastMouse[1], lastMouse[2] = mx, my
  if aiming and not Screen.down() then aiming = false end
  if not moved or (Platform.touch and not aiming) then return end
  local col, row = (Platform.touch and aimAt or cellAt)(mx, my)
  if col then cursor = { col, row } elseif not Platform.touch then cursor = nil end
end

function M.update(dt)
  -- Una chiamata o una notifica a metà ondata: si va in pausa da soli
  if Platform.mobile and not paused and g.phase == "wave" and not love.window.hasFocus() then togglePause() end
  if paused then return end
  hurt = math.max(0, hurt - dt * 2.5)
  for k, v in pairs(quiet) do quiet[k] = v > dt and v - dt or nil end
  for t, v in pairs(kicks) do kicks[t] = v > dt * 6 and v - dt * 6 or nil end
  for i = #effects, 1, -1 do
    effects[i].t = effects[i].t + dt
    if effects[i].t >= effects[i].life then table.remove(effects, i) end
  end
  if toast then
    toast.t = toast.t - dt
    if toast.t <= 0 then toast = nil end
  end

  if Logic.over(g) then
    overTime = overTime + dt
    if mode == "demo" and overTime > S.DEMO_PAUSE then
      mapIndex = mapIndex % #S.MAPS + 1
      newGame()
    end
    return
  end

  if mode ~= "demo" then follow() end
  for _ = 1, S.SPEEDS[speedIdx] do
    if bot then
      local did = Bot.update(bot, g, dt)
      if did then Sfx.play(did.kind == "build" and "sw_build" or did.kind == "upgrade" and "sw_up" or "sw_wave") end
    end
    handle(Logic.update(g, dt))
    if Logic.over(g) then break end
  end
end

-- =========================================================
-- Disegno del campo
-- =========================================================
-- Una passata di sentiero: linee spesse con gli angoli tondi
local function roadLayer(color, half, dy)
  love.graphics.setColor(color)
  for _, path in ipairs(g.map.paths) do
    for i = 2, #path.points do
      local a, b = path.points[i - 1], path.points[i]
      local x1, x2 = px(math.min(a[1], b[1])), px(math.max(a[1], b[1]))
      local y1, y2 = px(math.min(a[2], b[2])), px(math.max(a[2], b[2]))
      love.graphics.rectangle("fill", x1 - half, y1 - half + dy, x2 - x1 + 2 * half, y2 - y1 + 2 * half, half * 0.6)
    end
  end
end

local function drawGround()
  local c = Sprites.colors()
  love.graphics.setColor(c.groundEdge)
  love.graphics.rectangle("fill", 0, 0, FW, FH, 6)
  love.graphics.setColor(c.ground)
  love.graphics.rectangle("fill", 1.5, 1.5, FW - 3, FH - 3, 5)
  -- una piazzola per ogni casella libera (qui si costruisce), con
  -- qualche decorazione dove non c'è ancora una torre
  for row = 1, S.ROWS do
    for col = 1, S.COLS do
      local k = Logic.key(col, row)
      if not g.map.cell[k] and not g.grid[k] then
        love.graphics.setColor(c.plot)
        love.graphics.rectangle("fill", (col - 1) * CELL + 3, (row - 1) * CELL + 3, CELL - 6, CELL - 6, 5)
        Sprites.decor(px(col), px(row), CELL, k)
      end
    end
  end

  -- Il sentiero a strati: ombra, bordo, strada, e la fascia battuta
  roadLayer(c.groundEdge, CELL * 0.43, 2)
  roadLayer(c.edge, CELL * 0.42, 0)
  roadLayer(c.road, CELL * 0.42 - 1.8, 0)
  roadLayer(c.rut, CELL * 0.24, 0)
  roadLayer(c.road, CELL * 0.19, 0)
  -- ghiaia: due sassolini per casella, sempre negli stessi punti
  love.graphics.setColor(c.rut)
  for _, path in ipairs(g.map.paths) do
    for d = 1, path.length do
      local x, y, a = Logic.pointAt(path, d + (d * 0.37) % 0.6)
      local side = (d * 5) % 2 == 0 and 1 or -1
      local out = 0.29 + (d * 3 % 4) * 0.015
      love.graphics.circle("fill", px(x - math.sin(a) * side * out), px(y + math.cos(a) * side * out), 1.7, 10)
      love.graphics.circle("fill", px(x + math.sin(a) * side * 0.3), px(y - math.cos(a) * side * 0.3), 1.1, 8)
    end
  end
  for i, k in ipairs(g.map.info.rocks) do Sprites.rock(px(k[1]), px(k[2]), CELL, i) end
  -- Le frecce scorrono verso il core
  love.graphics.setColor(c.arrow)
  love.graphics.setLineWidth(1.5)
  for _, path in ipairs(g.map.paths) do
    for d = 0.7 + (Ui.time * 0.4) % 2, path.length - 0.8, 2 do
      local x, y, a = Logic.pointAt(path, d)
      if x > 0.6 then
        love.graphics.push()
        love.graphics.translate(px(x), px(y))
        love.graphics.rotate(a)
        love.graphics.line(-2, -4, 2, 0, -2, 4)
        love.graphics.pop()
      end
    end
  end
  love.graphics.setLineWidth(1)
  for _, path in ipairs(g.map.paths) do Sprites.burrow(1, px(path.points[1][2]), CELL) end
end

local function drawRange(col, row, r, good)
  local color = good and Ui.C.accent or Ui.C.mid
  love.graphics.setColor(Ui.alpha(color, 0.12))
  love.graphics.circle("fill", px(col), px(row), r * CELL, 64)
  love.graphics.setColor(Ui.alpha(color, 0.8))
  love.graphics.circle("line", px(col), px(row), r * CELL, 64)
end

local function drawBugs()
  -- prima chi cammina, poi chi vola (sopra a tutto)
  for pass = 1, 2 do
    for _, b in ipairs(g.bugs) do
      if (b.info.flies and 2 or 1) == pass then
        local size = b.info.size * CELL
        local x, y = px(b.x), px(b.y)
        Sprites.bug(b.kind, x, y, size, b.angle, b.d, b.slowTime > 0)
        if b.hp < b.max then
          local w = math.max(12, size * 0.9)
          love.graphics.setColor(Sprites.colors().bug.base)
          love.graphics.rectangle("fill", x - w / 2 - 1, y - size * 0.55 - 5, w + 2, 4, 1)
          love.graphics.setColor(Ui.C.mark)
          love.graphics.rectangle("fill", x - w / 2, y - size * 0.55 - 4, w * math.max(0, b.hp / b.max), 2)
        end
      end
    end
  end
end

local function drawEffects()
  local c = Sprites.colors()
  for _, e in ipairs(effects) do
    local k = e.t / e.life
    if e.kind == "squash" then
      Sprites.squash(e.bug.kind, px(e.bug.x), px(e.bug.y), e.bug.info.size * CELL, e.bug.angle, k)
    elseif e.kind == "pulse" then
      -- un anello di brina che si allarga, con le schegge sul bordo
      local x, y, r = px(e.x), px(e.y), e.r * CELL * (1 - (1 - k) * (1 - k))
      love.graphics.setColor(Ui.alpha(c.chill, 0.1 * (1 - k)))
      love.graphics.circle("fill", x, y, r, 48)
      love.graphics.setColor(Ui.alpha(c.chill, 0.7 * (1 - k)))
      love.graphics.setLineWidth(1.5)
      love.graphics.circle("line", x, y, r, 48)
      for i = 1, 12 do
        local a = i * math.pi / 6
        love.graphics.line(x + math.cos(a) * (r - 5), y + math.sin(a) * (r - 5), x + math.cos(a) * r, y + math.sin(a) * r)
      end
    elseif e.kind == "ray" then
      -- il raggio: alone, colore, cuore bianco, e la scintilla sul bersaglio
      local x1, y1, x2, y2 = px(e.x), px(e.y), px(e.tx), px(e.ty)
      local fade = 1 - k
      for _, l in ipairs({ { 8, 0.18 }, { 3.5, 0.9 } }) do
        love.graphics.setColor(Ui.alpha(Ui.C.mark, l[2] * fade))
        love.graphics.setLineWidth(l[1] * fade + 0.3)
        love.graphics.line(x1, y1, x2, y2)
      end
      love.graphics.setColor(1, 1, 1, 0.9 * fade)
      love.graphics.setLineWidth(1.2 * fade + 0.1)
      love.graphics.line(x1, y1, x2, y2)
      love.graphics.setColor(Ui.alpha(Ui.C.mark, fade))
      love.graphics.setLineWidth(1.5)
      for i = 1, 6 do
        local a = i * math.pi / 3 + 0.3
        love.graphics.line(x2 + math.cos(a) * 5, y2 + math.sin(a) * 5, x2 + math.cos(a) * (7 + 9 * k), y2 + math.sin(a) * (7 + 9 * k))
      end
    elseif e.kind == "boom" then
      -- lo scoppio: lampo, onda d'urto, sbuffi di fumo e schegge
      local x, y, r, fade = px(e.x), px(e.y), e.r * CELL, 1 - k
      for i = 1, 6 do
        local a = i * 1.047 + e.x
        love.graphics.setColor(Ui.alpha(c.steel.base, 0.45 * fade))
        love.graphics.circle("fill", x + math.cos(a) * r * 0.65 * k, y + math.sin(a) * r * 0.65 * k - 5 * k, r * (0.2 + 0.12 * k), 16)
      end
      love.graphics.setColor(Ui.alpha(Ui.C.mark, 0.6 * fade * fade))
      love.graphics.circle("fill", x, y, r * (0.3 + 0.25 * k), 24)
      love.graphics.setColor(1, 1, 1, 0.8 * math.max(0, 1 - 3 * k))
      love.graphics.circle("fill", x, y, r * 0.22, 20)
      love.graphics.setColor(Ui.alpha(Ui.C.mark, fade))
      love.graphics.setLineWidth(2 * fade + 0.3)
      love.graphics.circle("line", x, y, r * (0.4 + 0.6 * k), 32)
      for i = 1, 8 do
        local a, d = i * 0.785 + e.y, r * (0.4 + 0.7 * k)
        love.graphics.line(x + math.cos(a) * d, y + math.sin(a) * d, x + math.cos(a) * (d + 4 * fade), y + math.sin(a) * (d + 4 * fade))
      end
    elseif e.kind == "coin" then
      Ui.text(e.text, px(e.x) - 30, px(e.y) - 20 - k * 14, Ui.alpha(Ui.C.ink, 1 - k), Fonts.tiny, "center", 60)
    end
  end
  love.graphics.setLineWidth(1)
end

local function banner(y, h, a)
  love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.95 * a))
  love.graphics.rectangle("fill", 0, y, FW, h)
end

local function drawOver()
  local a = math.min(1, overTime / 0.4)
  local won = g.phase == "won"
  banner(84, 140, a)
  Dot.drawCentered(won and "CORE SAFE" or "OVERRUN", FW / 2, 98, 5, Ui.alpha(Ui.C.ink, a))
  if won then
    for i = 1, 3 do
      love.graphics.setColor(Ui.alpha(i <= stars and Ui.C.accent or Ui.C.line, a))
      love.graphics.circle("fill", FW / 2 + (i - 2) * 24, 150, 7)
    end
  else
    Ui.text(string.format("WAVE %02d OF %d", g.wave, #S.WAVES), 0, 142, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", FW)
  end
  Ui.text(string.format("%s%d LIVES LEFT  ·  %d BUGS STOPPED", isRecord and (won and "NEW RECORD  ·  " or "BEST WAVE  ·  ") or "", g.lives, g.kills),
    0, 170, Ui.alpha(isRecord and Ui.C.accent or Ui.C.mid, a), Fonts.tiny, "center", FW)
  if mode ~= "demo" then
    Ui.text(Platform.touch and "TAP  NEW GAME  ·  BACK  MENU" or "ENTER / CLICK  NEW GAME  ·  ESC  MENU",
      0, 196, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", FW)
  end
end

local function drawField()
  love.graphics.push()
  love.graphics.translate(FX, FY)
  -- niente esce dal campo: né il sentiero né chi sta entrando
  local x1, y1 = love.graphics.transformPoint(0, 0)
  local x2, y2 = love.graphics.transformPoint(FW, FH)
  local sx, sy, sw, sh = love.graphics.getScissor()
  love.graphics.intersectScissor(x1, y1, math.max(0, x2 - x1), math.max(0, y2 - y1))

  drawGround()
  if chosen then drawRange(chosen.col, chosen.row, chosen.info.range[chosen.level], true) end
  Sprites.core(px(g.map.core[1]), px(g.map.core[2]), CELL, g.lives, S.START_LIVES, hurt)
  for _, t in ipairs(g.towers) do
    Sprites.tower(t.info.id, px(t.col), px(t.row), CELL, t.level, t.angle, kicks[t])
  end
  drawBugs()

  for _, s in ipairs(g.shots) do
    local gone = math.sqrt((s.x - s.tower.col) ^ 2 + (s.y - s.tower.row) ^ 2)
    if gone < 0.45 then
      -- è ancora dentro la canna
    elseif s.splash then
      -- la bomba fa un arco: più in alto a metà strada
      local left = math.sqrt((s.tx - s.x) ^ 2 + (s.ty - s.y) ^ 2)
      Sprites.bomb(px(s.x), px(s.y), 17 * gone * left / (gone + left))
    else
      Sprites.bolt(px(s.x), px(s.y), math.atan2(s.ty - s.y, s.tx - s.x))
    end
  end
  drawEffects()

  -- Il cursore, con la torre in anteprima se lì si può costruire
  if cursor and not Logic.over(g) then
    local col, row = cursor[1], cursor[2]
    local free = Logic.canPlace(g, col, row)
    if aiming then
      -- righe fino ai bordi: la casella si legge anche sotto il dito
      love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.35))
      love.graphics.rectangle("fill", px(col) - 1, 0, 2, FH)
      love.graphics.rectangle("fill", 0, px(row) - 1, FW, 2)
    end
    if pick and free then
      local t = S.TOWERS[pick]
      drawRange(col, row, t.range[1], g.money >= t.cost[1])
      Sprites.tower(t.id, px(col), px(row), CELL, 1, nil, 0, 0.6)
    end
    love.graphics.setColor((free or g.grid[Logic.key(col, row)]) and Ui.C.accent or Ui.C.mid)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", (col - 1) * CELL + 1, (row - 1) * CELL + 1, CELL - 2, CELL - 2, 5)
    love.graphics.setLineWidth(1)
  end
  love.graphics.setScissor(sx, sy, sw, sh)

  if Logic.over(g) then
    drawOver()
  elseif toast then
    local a = math.min(1, toast.t / 0.25)
    banner(FH - 20, 20, a)
    Ui.text(toast.text, 0, FH - 17, Ui.alpha(Ui.C.ink, a), Fonts.tiny, "center", FW)
  end
  love.graphics.pop()
end

-- =========================================================
-- Colonne
-- =========================================================
-- Sinistra: soldi, ondata, vite e chi arriva dopo
local function drawLeft()
  local cx = SIDE_W / 2
  Ui.text("MONEY", 0, 14, Ui.C.mid, Fonts.tiny, "center", SIDE_W)
  Dot.drawCentered(string.format("%04d", g.money), cx, 32, 5, Ui.C.ink, Ui.C.ghost)
  Ui.text(Logic.over(g) and "" or string.format("SAVINGS +%d AT WAVE END", Logic.interest(g)), 0, 74, Ui.C.mid, Fonts.tiny, "center", SIDE_W)

  Ui.text("WAVE", 0, 104, Ui.C.mid, Fonts.tiny, "center", cx)
  Dot.drawCentered(string.format("%02d", g.wave), cx / 2, 122, 4, Ui.C.ink, Ui.C.ghost)
  Ui.text("OF " .. #S.WAVES, 0, 156, Ui.C.mid, Fonts.tiny, "center", cx)
  Ui.text("LIVES", cx, 104, Ui.C.mid, Fonts.tiny, "center", cx)
  Dot.drawCentered(string.format("%02d", g.lives), cx * 1.5, 122, 4,
    (hurt > 0 or g.lives <= 5) and Ui.C.accent or Ui.C.ink, Ui.C.ghost)
  Ui.text("OF " .. S.START_LIVES, cx, 156, Ui.C.mid, Fonts.tiny, "center", cx)

  love.graphics.setColor(Ui.C.line)
  love.graphics.line(16, 182, SIDE_W - 16, 182)
  local nextUp = S.WAVES[g.wave + 1]
  Ui.text(nextUp and "NEXT WAVE" or "LAST WAVE", 0, 192, Ui.C.mid, Fonts.tiny, "center", SIDE_W)
  for i, group in ipairs(nextUp or {}) do
    local y = 222 + (i - 1) * 27
    local bug = S.BUGS[group[1]]
    -- un fondo chiaro come la strada: gli insetti scuri si vedono in ogni tema
    love.graphics.setColor(Sprites.colors().road)
    love.graphics.rectangle("fill", 20, y - 12, 36, 24, 4)
    Sprites.bug(group[1], 38, y, math.min(24, 14 + bug.size * 14), 0, Ui.time * 0.3)
    Ui.text(string.format("%d %s", group[2], bug.name), 64, y - 7, Ui.C.ink, Fonts.tiny)
    Ui.text(bug.armor > 0 and "ARMOR" or bug.flies and "FLIES" or bug.speed > 2 and "FAST" or "",
      SIDE_W - 76, y - 7, Ui.C.mid, Fonts.tiny, "right", 64)
  end
end

local function button(r, label, note, on, enabled)
  love.graphics.setColor(on and Ui.C.accent or Ui.C.white)
  love.graphics.rectangle("fill", r.x, r.y, r.w, r.h, 6)
  if not on then
    love.graphics.setColor(Ui.C.line)
    love.graphics.rectangle("line", r.x + 0.5, r.y + 0.5, r.w - 1, r.h - 1, 6)
  end
  local color = on and Ui.C.white or enabled and Ui.C.ink or Ui.C.mid
  local y = r.y + r.h / 2 - 7
  Ui.text(label, r.x + 12, y, color, Fonts.tiny)
  if note then Ui.text(note, r.x, y, color, Fonts.tiny, "right", r.w - 12) end
end

local function drawShop()
  for i, t in ipairs(S.TOWERS) do
    local y = CARD_Y + (i - 1) * CARD_STEP
    local on, can = i == pick, g.money >= t.cost[1]
    love.graphics.setColor(on and Ui.C.accent or Ui.C.white)
    love.graphics.rectangle("fill", RX, y, RW, CARD_H, 6)
    if not on then
      love.graphics.setColor(Ui.C.line)
      love.graphics.rectangle("line", RX + 0.5, y + 0.5, RW - 1, CARD_H - 1, 6)
    end
    local main = on and Ui.C.white or can and Ui.C.ink or Ui.C.mid
    Sprites.tower(t.id, RX + 24, y + CARD_H / 2, 36, nil, -0.6, 0, can and 1 or 0.45)
    Ui.text(t.name, RX + 50, y + 13, main, Fonts.small)
    Ui.text(tostring(t.cost[1]), RX, y + 13, main, Fonts.small, "right", RW - 12)
  end
  local y = CARD_Y + 4 * CARD_STEP + 4
  if mode == "demo" then
    Ui.text("THE COMPUTER IS PLAYING", RX, y, Ui.C.mid, Fonts.tiny, "center", RW)
  elseif canConfirm() then
    local cost = S.TOWERS[pick].cost[1]
    button(BTN.build, "BUILD " .. S.TOWERS[pick].name, tostring(cost), g.money >= cost, false)
  elseif pick then
    local t = S.TOWERS[pick]
    Ui.text(t.about, RX - 6, y, Ui.C.ink, Fonts.tiny, "center", RW + 12)
    Ui.text(string.format("DAMAGE %d · EVERY %.1fs", t.damage[1], t.every), RX - 6, y + 18, Ui.C.mid, Fonts.tiny, "center", RW + 12)
  else
    Ui.text("PICK A TOWER TO BUILD\nOR ONE ON THE FIELD", RX, y, Ui.C.mid, Fonts.tiny, "center", RW)
  end
end

-- La scheda di una torre: com'è ora e cosa cambia al livello dopo
local function drawTower()
  local t, i = chosen, chosen.info
  local cost = Logic.upgradeCost(t)
  Sprites.tower(i.id, RX + 22, 38, 40, t.level, -0.6)
  Ui.text(i.name, RX + 52, 18, Ui.C.ink, Fonts.bold)
  Ui.text("LEVEL " .. t.level .. " OF 3", RX + 52, 42, Ui.C.mid, Fonts.tiny)
  local function row(n, label, list, format)
    local y = 68 + (n - 1) * 17
    Ui.text(label, RX, y, Ui.C.mid, Fonts.tiny)
    local text = string.format(format, list[t.level])
    if cost and list[t.level + 1] ~= list[t.level] then text = text .. " > " .. string.format(format, list[t.level + 1]) end
    Ui.text(text, RX, y, Ui.C.ink, Fonts.tiny, "right", RW)
  end
  row(1, "DAMAGE", i.damage, "%d")
  row(2, "RANGE", i.range, "%.1f")
  if i.slow then
    row(3, "SLOWS", { i.slow[1] * 100, i.slow[2] * 100, i.slow[3] * 100 }, "%d%%")
  else
    row(3, "EVERY", { i.every, i.every, i.every }, "%.1fs")
  end
  Ui.text("DEALT SO FAR", RX, 119, Ui.C.mid, Fonts.tiny)
  Ui.text(string.format("%d", t.dealt), RX, 119, Ui.C.ink, Fonts.tiny, "right", RW)
  if cost then
    button(BTN.upgrade, Platform.touch and "UPGRADE" or "U  UPGRADE", tostring(cost), g.money >= cost, false)
  else
    button(BTN.upgrade, "TOP LEVEL", nil, false, false)
  end
  button(BTN.sell, Platform.touch and "SELL" or "X  SELL", "+" .. Logic.sellValue(t), false, true)
  button(BTN.close, "CLOSE", nil, false, true)
end

local function drawRight()
  if chosen then drawTower() else drawShop() end
  if Logic.over(g) then return end
  local can = Logic.canCall(g)
  local early = can and g.phase == "wave"
  if can then
    button(waveButton(), (Platform.touch and "" or "N  ") .. (g.wave == 0 and "START" or "NEXT WAVE"),
      early and "+" .. S.EARLY_BONUS or string.format("%02d", g.wave + 1), g.phase == "build", true)
  else
    button(waveButton(), g.wave == #S.WAVES and "LAST WAVE" or "COMING IN...", nil, false, false)
  end
  if Platform.touch then button(BTN.speed, "x" .. S.SPEEDS[speedIdx], nil, speedIdx > 1, true) end
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or "PLAY", true }, { info().name, false },
                  { "SPEED x" .. S.SPEEDS[speedIdx], speedIdx > 1 }, { "PAUSE", paused } }
  local status = Logic.over(g) and (g.phase == "won" and "CORE SAFE" or "OVERRUN")
    or string.format("WAVE %02d  ·  %d %s", g.wave, g.lives, g.lives == 1 and "LIFE" or "LIVES")
  Ui.header("SWARM", chips, status, g.phase == "wave" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board"); drawField(); Arrange.pop()
  love.graphics.pop()
  if paused then Pause.draw(string.format("SWARM · %s · WAVE %02d", info().name, g.wave)) end

  local keys = mode == "demo" and { { "F", "SPEED" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
    or chosen and { { "U", "UPGRADE" }, { "X", "SELL" }, { "ESC", "CLOSE" } }
    or { { "1-4", "TOWER" }, { "ENTER", "BUILD" }, { "N", "WAVE" }, { "F", "SPEED" }, { "ESC", "PAUSE" } }
  Ui.footer(
    { { g.wave / #S.WAVES, "ink", "WAVE", string.format("%02d", g.wave) },
      { g.lives / S.START_LIVES, "mid", "LIVES", string.format("%02d", g.lives) },
      { math.min(1, g.money / 500), "white", "MONEY", tostring(g.money) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "DRAG", "AIM" }, { "BUILD", "PLACE" } } or nil)
end

-- =========================================================
-- Tastiera e tocchi
-- =========================================================
local MOVES = { up = { 0, -1 }, w = { 0, -1 }, down = { 0, 1 }, s = { 0, 1 },
                left = { -1, 0 }, a = { -1, 0 }, right = { 1, 0 }, d = { 1, 0 } }

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if Logic.over(g) then
    if key == "escape" then
      toMenu()
    elseif mode ~= "demo" and (key == "return" or key == "kpenter" or key == "space") and overTime > S.OVER_TIME then
      Sfx.play("select")
      newGame()
    end
    return
  end
  if key == "escape" then
    -- Prima chiude la scheda, poi mette in pausa, poi esce: una partita
    -- dura 7 minuti, un ESC di troppo non deve buttarla via
    if chosen then
      chosen = nil
      Sfx.play("move", 0.8)
    elseif paused or mode == "demo" then
      toMenu()
    else
      togglePause()
    end
    return
  end
  if key == "p" then togglePause() return end
  if paused then pauseAction(Pause.keypressed(key)) return end
  if key == "f" then cycleSpeed() return end
  if mode == "demo" then return end

  if MOVES[key] then
    local m = MOVES[key]
    cursor = cursor or { math.ceil(S.COLS / 2), math.ceil(S.ROWS / 2) }
    cursor = { math.max(1, math.min(S.COLS, cursor[1] + m[1])), math.max(1, math.min(S.ROWS, cursor[2] + m[2])) }
    Sfx.play("move")
  elseif S.TOWERS[tonumber(key:match("^k?p?(%d)$") or 0)] then
    select(tonumber(key:match("(%d)$")))
  elseif key == "return" or key == "kpenter" or key == "space" then
    if cursor then act(cursor[1], cursor[2]) end
  elseif key == "n" then
    nextWave()
  elseif key == "u" then
    upgrade()
  elseif key == "x" or key == "delete" or key == "backspace" then
    sell()
  end
end

local function inside(r, x, y) return x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h end

-- La colonna destra: restituisce true se il tocco era su un pulsante
local function tapRight(x, y)
  local at = layout().right
  local k = at.k or 1
  x, y = (x - L.FIELD_X - at.x) / k, (y - L.FIELD_Y - at.y) / k
  if Platform.touch and inside(BTN.speed, x, y) then cycleSpeed() return true end
  if mode == "demo" then return true end
  if inside(waveButton(), x, y) then nextWave() return true end
  if canConfirm() and inside(BTN.build, x, y) then act(cursor[1], cursor[2]) return true end
  if chosen then
    if inside(BTN.upgrade, x, y) then upgrade() return true end
    if inside(BTN.sell, x, y) then sell() return true end
    if inside(BTN.close, x, y) then chosen = nil; Sfx.play("move", 0.8) return true end
    return false
  end
  for i in ipairs(S.TOWERS) do
    if inside({ x = RX, y = CARD_Y + (i - 1) * CARD_STEP, w = RW, h = CARD_H }, x, y) then select(i) return true end
  end
  return false
end

function M.mousepressed(x, y, button, istouch)
  -- tasto destro: annulla la scelta
  if button == 2 and not paused then chosen, pick = nil, nil return end
  if button ~= 1 then return end
  local chip = Ui.chipAt(x, y)
  if chip == 4 then togglePause() return end
  if paused then pauseAction(Pause.mousepressed(x, y)) return end
  if chip == 3 then cycleSpeed() return end
  if Logic.over(g) then
    if mode ~= "demo" and overTime > S.OVER_TIME then
      Sfx.play("select")
      newGame()
    end
    return
  end
  if tapRight(x, y) or mode == "demo" then return end

  local col, row = (istouch and aimAt or cellAt)(x, y)
  if not col then return end
  local again = cursor and cursor[1] == col and cursor[2] == row
  cursor = { col, row }
  -- Col dito, su una casella vuota, il primo tocco mira soltanto
  if istouch and pick and not chosen and not again and not g.grid[Logic.key(col, row)] then
    aiming = true
    lastMouse = { x, y }
    Sfx.play("move")
    return
  end
  act(col, row)
end

return M
