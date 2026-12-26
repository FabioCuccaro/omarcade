-- =========================================================
-- Stato: PLAY di Burst
-- Riceve in params:
--   mode    = "play" -> giochi tu · "demo" -> il computer gioca da solo
--   level   = indice in S.LEVELS
--   preview = solo per gli screenshot ("play" | "bomb" | "pause" | "gameover")
--
-- Comandi:
--   ←/→ (o A/D)     girano il lanciatore; Spazio / Invio / ↑ spara
--   ↓ / S / X       scambia la bolla con la prossima
--   mouse           mira col puntatore, clic spara, tasto destro scambia
--   dito            si trascina per mirare, si alza per sparare; tornando
--                   giù al lanciatore si annulla. Un tocco lì scambia
--   P o la pillola PAUSE     pausa comune (RESUME / RESTART / MENU)
--
-- Le regole stanno in logic.lua (senza love.*). Lì una bolla scoppiata
-- sparisce subito: gli scoppi e le cadute che si vedono sono "fantasmi"
-- disegnati qui (pops, falls), che non contano più nulla nel gioco.
-- Il campo (260x344) lo sposta e lo ingrandisce core/arrange.lua.
-- =========================================================

local Registry     = require("games.burst.registry")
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
local S            = require("games.burst.settings")
local Logic        = require("games.burst.logic")
local Art          = require("games.burst.art")
local Scores       = require("games.burst.scores")

local M = {}

M.portrait = true       -- telefono dritto: campo in alto, colonne sotto
M.table = true          -- telefono girato: tutto lo schermo al campo

local W = 880                   -- la tela su cui sono disegnate le colonne
local FW, FH = S.FIELD_W, S.FIELD_H
local FIELD_RECT = { x = (W - FW) / 2, y = 8, w = FW, h = FH }
local SIDE_W = 152
local SIDE_H_TALL = 190
local LINE_Y = S.MAX_ROWS * S.ROW_H + 5   -- la linea da non superare

local mode, level
local g
local paused
local isRecord, saving
local finger                    -- il dito che mira { id, ok } o nil
local blocked                   -- dita già giù all'apertura: non contano
local lastMouse = { x = -1, y = -1 }
local held                      -- da quanto è giù una freccia (mira fine all'inizio)
local pops, falls, bits, labels -- fantasmi, schegge, punti che salgono
local popNotes                  -- scoppi ancora da suonare { t, pitch }
local nudge                     -- la botta: { x, y, t } fa tremare le vicine
local kick, shake, toast
local dropY                     -- la pressa scende piano: posizione disegnata (file)
local thinkT, thought           -- la demo: quando ripensa, cosa ha deciso
local guide                     -- la linea di mira già calcolata { angle, path, ... }

local function levelInfo() return S.LEVELS[level] end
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

local function toField(x, y)
  local bx, by = Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  return bx - FIELD_RECT.x, by - FIELD_RECT.y
end

local function say(text, t) toast = { text = text, t = t or 1.2 } end

local function forgetFingers()
  finger, blocked = nil, {}
  for _, t in ipairs(Screen.touches()) do blocked[t.id] = true end
end

local function newGame()
  g = Logic.newGame(level, rnd)
  paused, isRecord = false, false
  pops, falls, bits, labels, popNotes = {}, {}, {}, {}, {}
  nudge, kick, shake, toast = nil, 0, 0, nil
  dropY, held, thinkT, thought, guide = 0, 0, 0, nil, nil
  forgetFingers()
  say("ROUND 01", 1.2)
end

-- ---------------------------------------------------------
-- Gli eventi diventano suoni ed effetti
-- ---------------------------------------------------------
local function burst(x, y, n, v, color, r)
  for _ = 1, n do
    local a, k = rnd() * 2 * math.pi, (0.35 + 0.65 * rnd()) * v
    local life = 0.25 + 0.35 * rnd()
    bits[#bits + 1] = { x = x, y = y, vx = math.cos(a) * k, vy = math.sin(a) * k, t = life, life = life,
      r = r or 1.8, color = color }
  end
end

local function label(x, y, text) labels[#labels + 1] = { x = x, y = y, t = 1.1, text = text } end

local SCALE = { 0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24 }   -- pentatonica

-- Scoppiano una dopo l'altra, dalla più vicina al punto colpito
local function popAll(list, x, y)
  table.sort(list, function(a, b)
    return (a.x - x) ^ 2 + (a.y - y) ^ 2 < (b.x - x) ^ 2 + (b.y - y) ^ 2
  end)
  for i, b in ipairs(list) do
    if b.k ~= Logic.BOMB then
      pops[#pops + 1] = { x = b.x, y = b.y, k = b.k, wait = (i - 1) * 0.035, t = 0 }
    end
    if i <= #SCALE then popNotes[#popNotes + 1] = { t = (i - 1) * 0.045, pitch = 2 ^ (SCALE[i] / 12) } end
  end
end

local function handle(events)
  for _, e in ipairs(events) do
    local kind = e[1]
    if kind == "shoot" then
      Sfx.play("u_shoot")
      kick = 1
    elseif kind == "wall" then
      Sfx.play("u_wall")
    elseif kind == "stick" then
      Sfx.play("u_stick")
      nudge = { x = e[2], y = e[3], t = 0.25 }
    elseif kind == "pop" then
      local first = e[2][1]
      label(first.x, first.y, "+" .. e[3])
      popAll(e[2], first.x, first.y)
      Platform.buzz(0.02)
    elseif kind == "drop" then
      Sfx.play("u_drop")
      local x = 0
      for _, b in ipairs(e[2]) do
        x = x + b.x / #e[2]
        falls[#falls + 1] = { x = b.x, y = b.y, k = b.k, vx = (rnd() - 0.5) * 90, vy = -40 - 60 * rnd(), a = 1 }
      end
      label(x, LINE_Y - 30, "+" .. e[3])
      if #e[2] >= 6 then say(#e[2] .. " DOWN!", 1) end
    elseif kind == "blast" then
      Sfx.play("u_blast")
      Platform.buzz(0.06)
      shake = 0.35
      popAll(e[4], e[2], e[3])
      burst(e[2], e[3], 26, 190, Ui.C.accent, 2.4)
    elseif kind == "bomb" then
      Sfx.play("u_bomb")
      say("BOMB!", 1)
    elseif kind == "press" then
      Sfx.play("u_press")
      Platform.buzz(0.04)
      shake = 0.25
    elseif kind == "clear" then
      Sfx.play("u_clear")
      say(string.format("ROUND %02d CLEAR · +%d", g.round, e[2]), S.CLEAR_TIME)
    elseif kind == "round" then
      dropY = 0
      say(string.format("ROUND %02d", g.round), 1.2)
    elseif kind == "over" then
      Sfx.play("lose")
      print(string.format("Burst finito: %d punti, round %d", g.score, g.round))
      if mode ~= "demo" and saving then
        saving = false
        isRecord = Scores.submit(levelInfo().id, g.score, g.round)
        if isRecord then Sfx.play("win") end
      end
    end
  end
end

local function shoot()
  local ev = {}
  if Logic.shoot(g, ev) then handle(ev) end
end

local function swap()
  if Logic.swap(g) then Sfx.play("move") else Sfx.play("move", 0.6) end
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
    StateManager.switch(M, { mode = mode, level = level })
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

-- Solo per gli screenshot: la demo gioca finché la scena è quella giusta
local function preparePreview(kind)
  saving = false
  local gen = love.math.newRandomGenerator(kind == "bomb" and 4 or 12)
  local function random() return gen:random() end
  level = kind == "gameover" and 2 or 3
  g = Logic.newGame(level, random, kind == "gameover" and 2 or 8)
  g.score = kind == "gameover" and 4210 or 21860
  for shots = 1, 400 do
    local a, _, change = Logic.bestShot(g)
    if kind == "gameover" then a, change = (random() - 0.5) * 2, false end
    if change then Logic.swap(g) end
    g.angle = a
    if kind == "bomb" and g.cur == Logic.BOMB then break end
    if (kind == "play" or kind == "pause") and shots > 7 and g.drop >= 1 and math.abs(a) > 0.5 then break end
    Logic.shoot(g, {})
    while g.phase == "fly" or g.phase == "clear" do Logic.update(g, 1 / 60, random) end
    if g.phase == "over" then break end
  end
  dropY, toast, g.phaseT = g.drop, nil, 5
  if kind == "pause" then Pause.open() end
  paused = true
  M.frozen = kind ~= "pause"
end

-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  level = params.level or S.DEFAULT_LEVEL
  saving = true
  M.frozen = false
  print("Entered state: burst play (" .. mode .. ", " .. levelInfo().name .. ")")
  lastMouse.x, lastMouse.y = Screen.mouse()
  newGame()
  if params.preview then preparePreview(params.preview) end
end

-- Mira verso un punto del campo
local function aimAt(x, y)
  local dx, dy = x - S.GUN_X, S.GUN_Y - y
  g.angle = Logic.clampAngle(math.atan2(dx, math.max(dy, 1)))
end

-- Il lanciatore e la bolla in attesa: un tocco qui le scambia
local function onGun(x, y)
  return y > S.GUN_Y - 24 and y < FH + 14 and x > S.NEXT_X - 24 and x < S.GUN_X + 30
end

local function readFingers()
  local seen = {}
  local fx, fy, fw, fh = Screen.field()
  for _, t in ipairs(Screen.touches()) do
    seen[t.id] = true
    local x, y = toField(t.x, t.y)
    if not finger and not blocked[t.id] then
      local inside = t.x >= fx and t.x <= fx + fw and t.y >= fy and t.y <= fy + fh
      if not inside then
        blocked[t.id] = true
      else
        finger = { id = t.id, gun = onGun(x, y) }
      end
    end
    if finger and finger.id == t.id then
      finger.ok = y < S.CANCEL_Y
      if finger.ok then
        finger.gun = false
        aimAt(x, y)
      end
    end
  end
  for id in pairs(blocked) do if not seen[id] then blocked[id] = nil end end
  if finger and not seen[finger.id] then
    if finger.gun then swap() elseif finger.ok then shoot() end
    finger = nil
  end
end

local function humanAim(dt)
  local down = love.keyboard.isDown
  local turn = 0
  if down("left", "a") then turn = turn - 1 end
  if down("right", "d") then turn = turn + 1 end
  if turn ~= 0 then
    held = held + dt
    local v = held < S.TURN_EASE and S.TURN_SLOW + (S.TURN - S.TURN_SLOW) * held / S.TURN_EASE or S.TURN
    g.angle = Logic.clampAngle(g.angle + turn * v * dt)
  else
    held = 0
  end
  if Platform.touch then
    readFingers()
  else
    local mx, my = Screen.mouse()
    if mx ~= lastMouse.x or my ~= lastMouse.y then
      lastMouse.x, lastMouse.y = mx, my
      aimAt(toField(mx, my))
    end
  end
end

-- La demo sceglie, gira la canna verso l'angolo scelto e poi spara
local function demoPlay(dt)
  if g.phase ~= "aim" then thought, thinkT = nil, S.DEMO_THINK return end
  if not thought then
    local a, _, change = Logic.bestShot(g)
    if change then swap() end
    thought = Logic.clampAngle(a + (rnd() - 0.5) * 2 * S.DEMO_ERROR)
  end
  g.angle = g.angle + (thought - g.angle) * (1 - math.exp(-dt * 12))
  thinkT = thinkT - dt
  if thinkT <= 0 then
    g.angle = thought
    shoot()
  end
end

local function age(list, dt)
  for k = #list, 1, -1 do
    local b = list[k]
    b.t = b.t - dt
    if b.vx then b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt end
    if b.t <= 0 then table.remove(list, k) end
  end
end

local function animate(dt)
  shake = math.max(0, shake - dt)
  kick = math.max(0, kick - dt * 6)
  dropY = dropY + (g.drop - dropY) * (1 - math.exp(-dt * 14))
  if nudge then nudge.t = nudge.t - dt; if nudge.t <= 0 then nudge = nil end end
  if toast then toast.t = toast.t - dt; if toast.t <= 0 then toast = nil end end
  age(bits, dt)
  age(labels, dt)
  for k = #popNotes, 1, -1 do
    local n = popNotes[k]
    n.t = n.t - dt
    if n.t <= 0 then Sfx.play("u_pop", n.pitch); table.remove(popNotes, k) end
  end
  for k = #pops, 1, -1 do
    local b = pops[k]
    if b.wait > 0 then
      b.wait = b.wait - dt
      if b.wait <= 0 then burst(b.x, b.y, 7, 85, Art.color(b.k), 2) end
    else
      b.t = b.t + dt
      if b.t > 0.16 then table.remove(pops, k) end
    end
  end
  -- chi cade: gravità, un rimbalzo sui lati, e via sotto il bordo
  for k = #falls, 1, -1 do
    local b = falls[k]
    b.vy = b.vy + 900 * dt
    b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
    if b.x < S.R or b.x > FW - S.R then b.vx = -b.vx end
    if b.y > FH + S.R then table.remove(falls, k) end
  end
end

function M.update(dt)
  if paused then return end
  animate(dt)
  if g.phase == "over" then
    g.phaseT = g.phaseT + dt
    if mode == "demo" and g.phaseT > S.DEMO_PAUSE then newGame() end
    return
  end
  if mode == "demo" then demoPlay(dt) else humanAim(dt) end
  handle(Logic.update(g, dt, rnd))
end

-- =========================================================
-- Disegno
-- =========================================================

-- La linea di mira: pallini che scorrono, e dove si fermerà
local function drawGuide()
  if g.phase ~= "aim" or (finger and not finger.ok and not finger.gun) then return end
  -- la strada si ricalcola solo se è cambiato qualcosa
  if not guide or guide.angle ~= g.angle or guide.shots ~= g.shots or guide.round ~= g.round or guide.g ~= g then
    guide = { angle = g.angle, shots = g.shots, round = g.round, g = g, path = Logic.trace(g, g.angle) }
  end
  local path = guide.path
  local reach = math.min(levelInfo().guide, path.len)
  local step = 13
  for d = 30 + (Ui.time * 26) % step, reach - 6, step do
    local x, y = Logic.along(path, d)
    love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.85 * math.min(1, (reach - d) / 60 + 0.25)))
    love.graphics.circle("fill", x, y, 1.9, 10)
  end
  if reach >= path.len and path.r then
    local x, y = Logic.pos(g, path.r, path.c)
    love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.8))
    love.graphics.setLineWidth(1.4)
    love.graphics.circle("line", x, y, S.R - 1.5, 28)
  end
end

local function drawBubbles()
  local offset = (dropY - g.drop) * S.ROW_H
  local low = Logic.lowest(g)
  local danger = g.phase ~= "over" and low >= S.MAX_ROWS - 1
  Logic.each(g, function(r, c, b)
    local x, y = Logic.pos(g, r, c)
    y = y + offset
    if nudge then
      -- le vicine al colpo si scostano e tornano
      local dx, dy = x - nudge.x, y - nudge.y
      local d = math.sqrt(dx * dx + dy * dy)
      if d > 1 and d < S.D * 2.3 then
        local k = 2.6 * math.sin(nudge.t / 0.25 * math.pi) * (1 - d / (S.D * 2.3))
        x, y = x + dx / d * k, y + dy / d * k
      end
    end
    -- poco posto, o soffitto che sta per scendere: tremano
    if danger or (g.misses == levelInfo().misses - 1 and g.phase == "aim") then
      x = x + 0.55 * math.sin(Ui.time * 38 + r * 2 + c)
    end
    Art.bubble(b.k, x, y, S.R)
  end)
end

local function drawField()
  local ox = shake > 0 and math.sin(shake * 90) * math.min(2.5, shake * 10) or 0
  love.graphics.push()
  love.graphics.translate(FIELD_RECT.x + ox, FIELD_RECT.y)
  love.graphics.setColor(Ui.C.dark[1] > 0.5 and Ui.C.sunken or Ui.C.ghost)
  love.graphics.rectangle("fill", 0, 0, FW, FH)

  -- ritaglio: quello che esce dal bordo non si vede
  local wx, wy = love.graphics.transformPoint(0, 0)
  local wx2, wy2 = love.graphics.transformPoint(FW, FH)
  local sx, sy, sw, sh = love.graphics.getScissor()
  love.graphics.intersectScissor(wx, wy, math.max(0, wx2 - wx), math.max(0, wy2 - wy))

  -- la linea da non superare
  local hot = Logic.lowest(g) >= S.MAX_ROWS - 1
  love.graphics.setColor(hot and Ui.C.accent or Ui.C.mid)
  for k = 0, math.floor(FW / 10) do love.graphics.rectangle("fill", k * 10 + 2, LINE_Y, 5, 1.5) end

  Art.press(FW, dropY * S.ROW_H)
  drawGuide()
  drawBubbles()
  for _, b in ipairs(falls) do Art.bubble(b.k, b.x, b.y, S.R) end
  for _, b in ipairs(pops) do
    local k = b.t / 0.16
    Art.bubble(b.k, b.x, b.y, S.R * (1 + 0.35 * k), 1 - k)
  end
  for _, b in ipairs(bits) do
    love.graphics.setColor(Ui.alpha(b.color, math.min(1, 2 * b.t / b.life)))
    love.graphics.circle("fill", b.x, b.y, b.r, 10)
  end

  Art.gun(S.GUN_X, S.GUN_Y, g.angle, kick)
  if g.cur then Art.bubble(g.cur, S.GUN_X, S.GUN_Y + kick * 3, S.R) end
  Art.bubble(g.next, S.NEXT_X, S.GUN_Y + 8, S.R * 0.78)
  Ui.text("NEXT", S.NEXT_X - 56, S.GUN_Y + 1, Ui.C.mid, Fonts.tiny, "right", 40)
  if g.shot then
    local x, y = Logic.along(g.shot.path, g.shot.d)
    Art.bubble(g.shot.k, x, y, S.R)
  end

  -- i tiri a vuoto prima che il soffitto scenda: tacche a destra
  local n = levelInfo().misses
  for k = 1, n do
    local on = k > g.misses
    love.graphics.setColor(on and (n - g.misses == 1 and Ui.C.accent or Ui.C.ink) or Ui.C.line)
    love.graphics.rectangle("fill", FW - 12 - (k - 1) * 8, S.GUN_Y + 3, 5, 10, 1.5)
  end

  for _, l in ipairs(labels) do
    local a = math.min(1, l.t / 0.3)
    local lw = Fonts.width(Fonts.small, l.text) + 10
    local lx = math.max(2, math.min(FW - lw - 2, l.x - lw / 2))
    local ly = math.max(2, l.y - 26 + 16 * l.t)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.88 * a))
    love.graphics.rectangle("fill", lx, ly, lw, 19, 4)
    Ui.text(l.text, lx, ly, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", lw)
  end

  if g.phase == "over" then
    local a = math.min(1, g.phaseT / 0.4)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.95 * a))
    love.graphics.rectangle("fill", 0, 96, FW, 150)
    Dot.drawCentered("GAME OVER", FW / 2, 110, 4, Ui.alpha(Ui.C.ink, a))
    Ui.text(string.format("SCORE %06d  ·  ROUND %02d", g.score, g.round),
      0, 154, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", FW)
    if mode ~= "demo" then
      Ui.text(isRecord and "NEW RECORD" or string.format("BEST %06d", Scores.stats[levelInfo().id].best),
        0, 180, Ui.alpha(isRecord and Ui.C.accent or Ui.C.mid, a), Fonts.tiny, "center", FW)
      Ui.text(Platform.touch and "TAP  NEW GAME\nBACK  MENU" or "ENTER / CLICK  NEW GAME\nESC  MENU",
        0, 204, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", FW)
    end
  elseif toast then
    local a = math.min(1, toast.t / 0.25)
    local tw = Fonts.width(Fonts.small, toast.text) + 24
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.94 * a))
    love.graphics.rectangle("fill", FW / 2 - tw / 2, 238, tw, 24, 5)
    Ui.text(toast.text, 0, 241, Ui.alpha(Ui.C.accent, a), Fonts.small, "center", FW)
  end

  if sx then love.graphics.setScissor(sx, sy, sw, sh) else love.graphics.setScissor() end
  love.graphics.setColor(Ui.C.mid)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", -0.5, -0.5, FW + 1, FH + 1)
  love.graphics.pop()
end

local function title(text, cx, y, color) Ui.text(text, cx - 76, y, color or Ui.C.mid, Fonts.tiny, "center", 152) end

-- Colonna sinistra: punti, record, la bomba che si carica
local function drawLeft()
  local cx = SIDE_W / 2
  title("SCORE", cx, 18)
  Dot.drawCentered(string.format("%06d", g.score), cx, 38, 3, Ui.C.ink, Ui.C.ghost)
  local best = mode == "demo" and 0 or Scores.stats[levelInfo().id].best
  title(mode == "demo" and "DEMO" or string.format("BEST %06d", math.max(best, g.score)), cx, 68)

  local ready = g.cur == Logic.BOMB
  title(ready and "BOMB READY" or "BOMB", cx, 102, ready and Ui.C.accent)
  for k = 1, S.STREAK do
    local on = ready or k <= g.streak
    love.graphics.setColor(on and Ui.C.accent or Ui.C.line)
    love.graphics.setLineWidth(1.4)
    love.graphics.circle(on and "fill" or "line", cx + (k - (S.STREAK + 1) / 2) * 24, 132, 7, 24)
  end
  title("4 BURSTS IN A ROW", cx, 148)
  if not Screen.portrait then
    Ui.text(mode == "demo" and "THE COMPUTER\nIS PLAYING"
        or (Platform.touch and "DRAG TO AIM\nLIFT TO SHOOT\nTAP LAUNCHER: SWAP" or "←/→ AIM\nSPACE SHOOT\n↓ SWAP"),
      0, 226, Ui.C.mid, Fonts.tiny, "center", SIDE_W)
  end
end

-- Colonna destra: round, bolle rimaste, quanto manca alla pressa
local function drawRight()
  local cx = W - SIDE_W / 2
  title("ROUND", cx, 18)
  Dot.drawCentered(string.format("%02d", g.round), cx, 38, 3, Ui.C.ink, Ui.C.ghost)
  local left = Logic.count(g)
  title(string.format("%02d %s LEFT", left, left == 1 and "BUBBLE" or "BUBBLES"), cx, 68)

  local n = levelInfo().misses - g.misses
  title("PRESS DROPS IN", cx, 102, n == 1 and Ui.C.accent)
  Dot.drawCentered(tostring(n), cx, 120, 3, n == 1 and Ui.C.accent or Ui.C.ink)
  title(n == 1 and "MISS" or "MISSES", cx, 148)
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or "PLAY", true }, { levelInfo().name, false },
                  { g.phase == "over" and "MENU" or "PAUSE", paused and not M.frozen } }
  local status = g.phase == "over" and "GAME OVER"
    or string.format("ROUND %02d  ·  %d SHOTS", g.round, g.shots)
  Ui.header("BURST", chips, status, g.phase == "aim" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board"); drawField(); Arrange.pop()
  love.graphics.pop()
  if paused and not M.frozen then Pause.draw(string.format("BURST · ROUND %02d", g.round)) end

  local keys = { { "←/→", "AIM" }, { "SPACE", "SHOOT" }, { "↓", "SWAP" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
  if mode == "demo" then keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } } end
  local misses = levelInfo().misses
  Ui.footer(
    { { math.min(1, (g.round - 1) / 10), "ink", "ROUND", string.format("%02d", g.round) },
      { (misses - g.misses) / misses, "mid", "PRESS", tostring(misses - g.misses) },
      { (level - 1) / (#S.LEVELS - 1), "white", "LEVEL", levelInfo().name:sub(1, 4) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "DRAG", "AIM" }, { "LIFT", "SHOOT" } } or nil)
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

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and not paused and g.phase ~= "over" then togglePause() return end
    toMenu()
    return
  end
  if key == "p" then togglePause() return end
  if paused then pauseAction(Pause.keypressed(key)) return end
  if mode == "demo" then return end
  local fire = key == "space" or key == "return" or key == "kpenter"
  if g.phase == "over" then
    if fire and g.phaseT > S.OVER_TIME then again() end
    return
  end
  if fire or key == "up" or key == "w" then
    shoot()
  elseif key == "down" or key == "s" or key == "x" then
    swap()
  end
end

function M.mousepressed(x, y, button, istouch)
  if button == 1 and Ui.chipAt(x, y) == 3 then
    if g.phase == "over" then toMenu() else togglePause() end
    return
  end
  if paused then
    if button == 1 then pauseAction(Pause.mousepressed(x, y)) end
    return
  end
  if mode == "demo" then return end
  if g.phase == "over" then
    if button == 1 and g.phaseT > S.OVER_TIME then again() end
    return
  end
  if istouch or Platform.touch then return end      -- le dita: readFingers()
  if button == 2 then swap() return end
  local fx, fy, fw, fh = Screen.field()
  if button == 1 and x >= fx and x <= fx + fw and y >= fy and y <= fy + fh then
    local bx, by = toField(x, y)
    if onGun(bx, by) then swap() return end
    aimAt(bx, by)
    shoot()
  end
end

-- Solo per i test (tests/burst): la partita in corso
function M.game() return g end

return M
