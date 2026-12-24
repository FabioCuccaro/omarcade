-- =========================================================
-- Stato: PLAY di Haunt
-- Riceve in params:
--   mode    = "play" -> giochi tu
--             "demo" -> il computer gioca da solo
--   speed   = indice in S.SPEEDS (velocità dei fantasmi)
--   preview = solo per gli screenshot
--             ("play" | "power" | "pause" | "clear" | "gameover")
--
-- Comandi:
--   frecce o WASD         girano (anche in anticipo: la svolta resta
--                         in memoria fino al prossimo incrocio)
--   swipe (o trascinare)  lo stesso, senza staccare il dito
--   P o la pillola PAUSE  pausa comune (RESUME / RESTART / MENU)
--
-- Regole e fantasmi stanno in logic.lua (senza love.*). update() dà
-- gli EVENTI del passo: qui diventano suoni, scritte e scosse.
-- Il campo lo sposta e lo ingrandisce core/arrange.lua.
-- =========================================================

local Registry     = require("games.haunt.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Platform     = require("core.platform")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Theme        = require("core.theme")
local Ui           = require("core.ui")
local Pause        = require("core.pause")
local Dot          = require("core.dotfont")
local Arrange      = require("core.arrange")
local S            = require("games.haunt.settings")
local Logic        = require("games.haunt.logic")
local Sprites      = require("games.haunt.sprites")
local Scores       = require("games.haunt.scores")

local M = {}

M.portrait = true

local W, H = 880, 360
local FW, FH, CELL = S.FIELD_W, S.FIELD_H, S.CELL
local FX, FY = (W - FW) / 2, (H - FH) / 2
local FIELD_RECT = { x = FX - 4, y = FY - 4, w = FW + 8, h = FH + 8 }
local SIDE_W = 232              -- colonne strette: resta più posto per il campo
local SIDE_H_TALL = 216
local GHOST_SIZE, ROBOT_SIZE = 15, 14

local mode, speed
local g
local phaseTime
local paused
local isRecord, saving
local want            -- la direzione chiesta da tastiera o swipe
local swipe           -- punto di partenza del trascinamento
local floats          -- punti che salgono { x, y, t, text }
local shake
local toast
local sparkNote

local KEYS = { up = "up", w = "up", down = "down", s = "down",
               left = "left", a = "left", right = "right", d = "right" }

local function speedIdx() return mode == "demo" and S.DEMO_SPEED or speed end
local function speedInfo() return S.SPEEDS[speedIdx()] end

local function layout()
  return Arrange.layout(FIELD_RECT, SIDE_W, Screen.portrait and SIDE_H_TALL or nil)
end

-- Il centro di una casella (anche frazionaria) in pixel del campo
local function px(c) return (c - 0.5) * CELL end

local function newGame()
  g = Logic.newGame(speedIdx())
  phaseTime, paused, isRecord = 0, false, false
  floats, shake, toast, want, swipe, sparkNote = {}, 0, nil, nil, nil, 1
  Sfx.play("hn_start")
end

-- ---------------------------------------------------------
-- Gli eventi diventano suoni ed effetti
-- ---------------------------------------------------------
local function float(points, x, y)
  floats[#floats + 1] = { x = px(x), y = px(y), t = 0, text = tostring(points) }
end

local function handle(events)
  for _, e in ipairs(events) do
    local kind = e[1]
    if kind == "spark" then
      sparkNote = 3 - sparkNote
      Sfx.play("hn_spark" .. sparkNote)
    elseif kind == "battery" then
      Sfx.play("hn_battery")
    elseif kind == "calm" then
      Sfx.play("hn_calm")
    elseif kind == "catch" then
      Sfx.play("hn_catch", 1 + (g.chain - 1) * 0.15)
      float(e[2], e[3], e[4])
    elseif kind == "gem_on" then
      Sfx.play("hn_gem_on")
    elseif kind == "gem" then
      Sfx.play("hn_gem")
      float(e[2], e[3], e[4])
    elseif kind == "extra" then
      Sfx.play("hn_extra")
      toast = { text = "EXTRA LIFE", t = 1.4 }
    elseif kind == "hit" then
      Sfx.play("hn_hit")
      shake, want = 0.35, nil
    elseif kind == "clear" then
      Sfx.play("hn_clear")
      want = nil
    elseif kind == "over" then
      phaseTime = 0
      Sfx.play("lose")
      print(string.format("Haunt finito: %d punti, casa %d", g.score, g.stage))
      if mode ~= "demo" and saving then
        saving = false
        isRecord = Scores.submit(speedInfo().id, g.score, g.stage)
        if isRecord then Sfx.play("win") end
      end
    end
  end
end

-- ---------------------------------------------------------
-- Pausa comune (core/pause.lua): RESUME / RESTART / MENU.
-- ---------------------------------------------------------
local function togglePause()
  if g.phase == "over" then return end
  paused = not paused
  swipe = nil
  if paused then Pause.open() end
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

-- Solo per gli screenshot: partite preparate, giocate dalla demo
local function preparePreview(kind)
  saving = false
  local gen = love.math.newRandomGenerator(7)
  local function rnd() return gen:random() end
  local function run(seconds, stop)
    for _ = 1, seconds * 60 do
      local ev = Logic.update(g, 1 / 60, Logic.demoDir(g), rnd)
      if stop(ev) then return end
    end
  end
  if kind == "clear" then
    run(600, function() return g.phase == "clear" and g.timer > 0.6 end)
  elseif kind == "gameover" then
    run(1800, function() return g.phase == "over" end)
    phaseTime = 5
  elseif kind == "power" then
    run(300, function() return g.power > 0 and g.chain == 1 and g.freeze <= 0 end)
  else
    run(17, function() return false end)
  end
  if kind == "pause" then paused = true; Pause.open() end
end

-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "play"
  speed = params.speed or S.DEFAULT_SPEED
  saving = true
  print("Entered state: haunt play (" .. mode .. ", " .. speedInfo().name .. ")")
  newGame()
  if params.preview then preparePreview(params.preview) end
end

-- Swipe: oltre SWIPE_MIN pixel è una svolta, e il punto di partenza si
-- sposta lì: si possono fare più svolte senza staccare il dito
local function readSwipe()
  if not swipe then return end
  if not Screen.down() then swipe = nil return end
  local mx, my = Screen.mouse()
  local dx, dy = mx - swipe.x, my - swipe.y
  if math.max(math.abs(dx), math.abs(dy)) < S.SWIPE_MIN then return end
  if math.abs(dx) > math.abs(dy) then
    want = dx > 0 and "right" or "left"
  else
    want = dy > 0 and "down" or "up"
  end
  swipe.x, swipe.y = mx, my
end

function M.update(dt)
  if paused then return end
  phaseTime = phaseTime + dt
  for k = #floats, 1, -1 do
    floats[k].t = floats[k].t + dt
    if floats[k].t > 1 then table.remove(floats, k) end
  end
  shake = math.max(0, shake - dt)
  if toast then
    toast.t = toast.t - dt
    if toast.t <= 0 then toast = nil end
  end

  if g.phase == "over" then
    if mode == "demo" and phaseTime > S.DEMO_PAUSE then newGame() end
    return
  end

  local dir
  if mode == "demo" then
    dir = Logic.demoDir(g)
  else
    readSwipe()
    dir, want = want, nil
  end
  local before = g.phase
  handle(Logic.update(g, dt, dir, love.math.random))
  if before == "clear" and g.phase == "ready" then Sfx.play("hn_start") end
end

-- =========================================================
-- Disegno
-- =========================================================

-- ---------------------------------------------------------
-- I muri sono blocchi in rilievo, come i tasti dello strumento:
-- ombra sotto, bordo, superficie. In LIGHT e DARK grigi, in PAPER e
-- TABLE di legno. Il pavimento è la superficie incavata.
-- ---------------------------------------------------------
local function floorColor() return Ui.C.sunken end

local function mix(a, b, k)
  return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k, 1 }
end

local function wallColors()
  if Theme.classic then
    -- legno: ombra e bordo più scuri, sopra un po' più chiaro
    return mix(Ui.C.square, Ui.C.stoneDark, 0.62), mix(Ui.C.square, Ui.C.stoneDark, 0.3),
           mix(Ui.C.square, Ui.C.boardLight, 0.18)
  elseif Theme.dark then
    return Ui.C.stoneDark, mix(Ui.C.absent, Ui.C.mid, 0.35), Ui.C.line
  end
  return mix(Ui.C.line, Ui.C.mid, 0.6), Ui.C.line, Ui.C.white
end

-- Una passata su tutti i muri. Ogni casella è un quadretto rientrato di
-- "inset", unito con dei ponti ai muri vicini: rifacendolo più piccolo e
-- di un altro colore viene fuori il bordo, sempre dello stesso spessore.
local function wallLayer(m, color, inset, dy)
  love.graphics.setColor(color)
  local function wall(x, y)
    if y < 1 or y > S.ROWS or x < 1 or x > S.COLS then return false end
    local k = Logic.key(x, y)
    return not m.open[k] and not m.room[k]
  end
  local a, b = inset, CELL - 2 * inset
  local r = math.max(1, 6 - inset)
  for y = 1, S.ROWS do
    for x = 1, S.COLS do
      if wall(x, y) then
        local ox, oy = (x - 1) * CELL, (y - 1) * CELL + dy
        love.graphics.rectangle("fill", ox + a, oy + a, b, b, r, r)
        local right, down = wall(x + 1, y), wall(x, y + 1)
        if right then love.graphics.rectangle("fill", ox + CELL / 2, oy + a, CELL, b) end
        if down then love.graphics.rectangle("fill", ox + a, oy + CELL / 2, b, CELL) end
        if right and down and wall(x + 1, y + 1) then
          love.graphics.rectangle("fill", ox + CELL / 2, oy + CELL / 2, CELL, CELL)
        end
      end
    end
  end
end

local INSET, EDGE = 3, 1.1
local function drawWalls(m, lit)
  local shadow, edge, top = wallColors()
  wallLayer(m, shadow, INSET, 2)
  wallLayer(m, lit and Ui.C.accent or edge, INSET, 0)
  wallLayer(m, top, INSET + EDGE, 0)
  -- La porta della stanza: ci passano solo i fantasmi
  love.graphics.setColor(Ui.C.accent)
  for k = 0, 3 do
    love.graphics.rectangle("fill", (Logic.DOOR_X - 1) * CELL + k * 4.4 - 0.1, px(Logic.DOOR_Y) - 1.2, 3, 2.4, 1)
  end
end

-- Il passaggio segreto: chi esce da un lato si vede già dall'altro
local function twice(x, draw)
  draw(px(x))
  if x < 1 then draw(px(x + S.COLS)) elseif x > S.COLS then draw(px(x - S.COLS)) end
end

local function drawPlayer()
  local p = g.player
  local x, y = Logic.position(p)
  local size, alpha = ROBOT_SIZE, 1
  if g.phase == "hit" then
    -- la luce si spegne: il robot si rimpicciolisce
    local k = math.max(0, 1 - g.timer / (S.HIT_TIME * 0.7))
    size, alpha = ROBOT_SIZE * k, k
  elseif g.phase == "over" then
    return
  end
  if size > 0.5 then
    twice(x, function(sx) Sprites.robot(sx, px(y), size, p.face, alpha) end)
  end
end

-- La luce sta SOTTO i muri: così non li attraversa
local function drawLight()
  if g.phase == "hit" or g.phase == "over" then return end
  local p = g.player
  local x, y = Logic.position(p)
  twice(x, function(sx)
    if g.power > 0 then
      local warn = g.power < S.POWER_WARN and math.floor(g.power * 6) % 2 == 0
      local r = CELL * (2 + 1.8 * math.min(1, g.power / S.POWER_WARN))
      Sprites.halo(sx, px(y), r, warn and 0.45 or 1)
    end
    Sprites.beam(sx, px(y), CELL * 3.6, p.face, 1)
  end)
end

local function drawGhosts()
  for _, gh in ipairs(g.ghosts) do
    local x, y = Logic.position(gh)
    if gh.state == "wait" then y = y + math.sin(Ui.time * 5 + gh.kind) * 0.12 end
    local look = gh.state == "eyes" and "eyes" or nil
    if gh.scared and g.power > 0 then
      look = (g.power < S.POWER_WARN and math.floor(g.power * 6) % 2 == 0) and "warn" or "scared"
    end
    twice(x, function(sx) Sprites.ghost(gh.id, sx, px(y), GHOST_SIZE, gh.face, look, floorColor()) end)
  end
end

local function banner(y, h, a)
  love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.95 * a))
  love.graphics.rectangle("fill", 0, y, FW, h)
end

local function drawField()
  local ox = shake > 0 and math.sin(shake * 90) * 2 or 0
  love.graphics.push()
  love.graphics.translate(FX + ox, FY)

  love.graphics.setColor(floorColor())
  -- (il pavimento sta dentro i muri esterni; solo il passaggio segreto
  -- arriva fino all'orlo)
  love.graphics.rectangle("fill", 6, 6, FW - 12, FH - 12)
  love.graphics.rectangle("fill", INSET, (Logic.HOME_Y - 1) * CELL - 1, FW - 2 * INSET, CELL + 2)

  -- La luce e chi attraversa il passaggio segreto non devono uscire dai
  -- muri esterni (in basso 2 px in più: è la loro ombra)
  local x1, y1 = love.graphics.transformPoint(INSET, INSET)
  local x2, y2 = love.graphics.transformPoint(FW - INSET, FH - INSET + 2)
  local sx, sy, sw, sh = love.graphics.getScissor()
  love.graphics.intersectScissor(x1, y1, math.max(0, x2 - x1), math.max(0, y2 - y1))

  drawLight()
  local blink = g.phase == "clear" and math.floor(g.timer * 6) % 2 == 0
  drawWalls(g.maze, blink)

  love.graphics.setColor(Ui.C.ink)
  for _, c in ipairs(g.maze.cells) do
    if g.sparks[Logic.key(c[1], c[2])] then
      -- brillano a turno, come un'onda che attraversa la casa
      Sprites.spark(px(c[1]), px(c[2]), math.max(0, math.sin(Ui.time * 2.5 - (c[1] + c[2]) * 0.45)))
    end
  end
  local pulse = 0.95 + 0.07 * math.sin(Ui.time * 6)
  for k in pairs(g.batteries) do
    local bx, by = px((k - 1) % S.COLS + 1), px(math.floor((k - 1) / S.COLS) + 1)
    Sprites.battery(bx, by, pulse)
  end
  if g.gem and (g.gem > 2 or math.floor(g.gem * 6) % 2 == 0) then
    Sprites.gem(px(Logic.GEM_X), px(Logic.GEM_Y), 7)
  end

  drawPlayer()
  if g.phase ~= "clear" and g.phase ~= "over" then drawGhosts() end
  love.graphics.setScissor(sx, sy, sw, sh)

  for _, f in ipairs(floats) do
    Ui.text(f.text, f.x - 30, f.y - 8 - f.t * 14, Ui.alpha(Ui.C.ink, 1 - math.max(0, f.t - 0.6) / 0.4),
      Fonts.small, "center", 60)
  end

  -- Scritte al centro
  if g.phase == "ready" then
    banner(186, 24, 1)
    Ui.text(string.format("HOUSE %02d · %s", g.stage, g.maze.name), 0, 190, Ui.C.ink, Fonts.small, "center", FW)
  elseif g.phase == "clear" then
    local a = math.min(1, g.timer / 0.2)
    banner(130, 76, a)
    Dot.drawCentered("CLEAR", FW / 2, 142, 4, Ui.alpha(Ui.C.ink, a))
    Ui.text(string.format("HOUSE %02d IS LIT  ·  THE NEXT IS FASTER", g.stage),
      0, 182, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", FW)
  elseif g.phase == "over" then
    local a = math.min(1, phaseTime / 0.4)
    banner(100, 136, a)
    Dot.drawCentered("GAME OVER", FW / 2, 112, 4, Ui.alpha(Ui.C.ink, a))
    Ui.text(string.format("SCORE %06d  ·  HOUSE %02d", g.score, g.stage),
      0, 154, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", FW)
    if mode ~= "demo" then
      local st = Scores.stats[speedInfo().id]
      Ui.text(isRecord and "NEW RECORD" or string.format("BEST %06d", st.best),
        0, 178, Ui.alpha(isRecord and Ui.C.accent or Ui.C.mid, a), Fonts.tiny, "center", FW)
      Ui.text(Platform.touch and "TAP  NEW GAME  ·  BACK  MENU" or "ENTER / TAP  NEW GAME  ·  ESC  MENU",
        0, 206, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", FW)
    end
  elseif toast then
    local a = math.min(1, toast.t / 0.25)
    banner(186, 24, a)
    Ui.text(toast.text, 0, 190, Ui.alpha(Ui.C.accent, a), Fonts.small, "center", FW)
  end

  love.graphics.pop()
end

-- Colonna sinistra: punti, record, vite, scintille rimaste
local function drawLeft()
  local cx = SIDE_W / 2
  Ui.text("SCORE", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  Dot.drawCentered(string.format("%06d", g.score), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  local best = mode == "demo" and 0 or Scores.stats[speedInfo().id].best
  Ui.text(mode == "demo" and "DEMO · NO RECORDS" or string.format("BEST %06d", math.max(best, g.score)),
    cx - 100, 74, Ui.C.mid, Fonts.tiny, "center", 200)

  Ui.text("LIVES", cx - 100, 104, Ui.C.mid, Fonts.tiny, "center", 200)
  for k = 1, S.MAX_LIVES do
    local x = cx + (k - (S.MAX_LIVES + 1) / 2) * 22
    if k <= g.lives then
      Sprites.robot(x, 130, 15, "right")
    else
      love.graphics.setColor(Ui.C.line)
      love.graphics.rectangle("line", x - 6.5, 123.5, 13, 13, 4)
    end
  end
  Ui.text(g.extraGiven and "EXTRA LIFE TAKEN" or string.format("EXTRA LIFE AT %d", S.EXTRA_AT),
    cx - 100, 146, Ui.C.mid, Fonts.tiny, "center", 200)

  Ui.text(string.format("%d SPARKS LEFT", g.left), cx - 100, 170, Ui.C.ink, Fonts.tiny, "center", 200)
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("fill", cx - 60, 188, 120, 5, 2)
  love.graphics.setColor(Ui.C.ink)
  local done = 120 * (1 - g.left / g.maze.total)
  if done >= 2 then love.graphics.rectangle("fill", cx - 60, 188, done, 5, 2) end

  if not Screen.portrait then
    local help = mode == "demo" and "THE COMPUTER IS PLAYING\nP PAUSE · ESC MENU"
      or (Platform.touch and "SWIPE TO TURN" or "ARROWS OR WASD TURN\nP PAUSE · ESC MENU")
    Ui.text(help, cx - 115, H - 46, Ui.C.mid, Fonts.tiny, "center", 230)
  end
end

-- Colonna destra: la casa, i quattro fantasmi, la batteria
local WHAT = { hunter = "FOLLOWS YOU", sly = "CUTS YOU OFF", twin = "OTHER SIDE", guard = "BATTERIES" }
local function drawRight()
  local cx = W - SIDE_W / 2
  Ui.text("HOUSE", cx - 100, 18, Ui.C.mid, Fonts.tiny, "center", 200)
  Dot.drawCentered(string.format("%02d", g.stage), cx, 38, 4, Ui.C.ink, Ui.C.ghost)
  Ui.text(g.maze.name, cx - 100, 74, Ui.C.mid, Fonts.tiny, "center", 200)

  local y = 98
  for _, info in ipairs(Logic.GHOSTS) do
    Sprites.ghost(info.id, cx - 84, y + 7, 15, "right")
    Ui.text(info.name, cx - 68, y, Ui.C.ink, Fonts.tiny)
    Ui.text(WHAT[info.id], cx - 2, y, Ui.C.mid, Fonts.tiny)
    y = y + 19
  end

  local k = g.power / Logic.powerTime(g.stage)
  Ui.text(g.power > 0 and "GHOSTS ARE SCARED" or "LIGHT", cx - 100, y + 1,
    g.power > 0 and Ui.C.ink or Ui.C.mid, Fonts.tiny, "center", 200)
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("fill", cx - 60, y + 19, 120, 5, 2)
  love.graphics.setColor(Ui.C.accent)
  if k > 0.02 then love.graphics.rectangle("fill", cx - 60, y + 19, 120 * math.min(1, k), 5, 2) end
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or "PLAY", true }, { speedInfo().name, false },
                  { "PAUSE", paused } }
  local status = g.phase == "over" and "GAME OVER"
    or string.format("HOUSE %02d  ·  %d %s", g.stage, g.lives, g.lives == 1 and "LIFE" or "LIVES")
  Ui.header("HAUNT", chips, status, g.phase == "play" and not paused)

  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local lay = layout()
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board"); drawField(); Arrange.pop()
  love.graphics.pop()
  if paused then Pause.draw(string.format("HAUNT · HOUSE %02d", g.stage)) end

  local keys
  if mode == "demo" then
    keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "ARROWS", "TURN" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
  end
  Ui.footer(
    { { math.min(1, (g.stage - 1) / 10), "ink", "HOUSE", string.format("%02d", g.stage) },
      { g.lives / S.MAX_LIVES, "mid", "LIVES", string.format("%02d", g.lives) },
      { (speedIdx() - 1) / (#S.SPEEDS - 1), "white", "SPEED", speedInfo().name:sub(1, 3) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "SWIPE", "TURN" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera e tocchi
-- ---------------------------------------------------------
local function again()
  Sfx.play("select")
  saving = true
  newGame()
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and not paused and g.phase ~= "over" then togglePause() return end
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if key == "p" then togglePause() return end
  if paused then
    pauseAction(Pause.keypressed(key))
    return
  end
  if g.phase == "over" then
    if mode ~= "demo" and (key == "return" or key == "kpenter" or key == "space") and phaseTime > S.OVER_TIME then
      again()
    end
    return
  end
  if KEYS[key] then want = KEYS[key] end
end

function M.mousepressed(x, y, button)
  if button ~= 1 then return end
  if Ui.chipTextAt(x, y) == "MENU" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if Ui.chipAt(x, y) == 3 then togglePause() return end
  if paused then
    pauseAction(Pause.mousepressed(x, y))
    return
  end
  if g.phase == "over" then
    if mode ~= "demo" and phaseTime > S.OVER_TIME then again() end
    return
  end
  swipe = { x = x, y = y }
end

return M
