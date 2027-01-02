-- =========================================================
-- core/arcade.lua – la parte UGUALE dei giochi d'azione
-- (Skyguard, Touchdown, Skyhop...). Un gioco scrive solo:
--   logic.lua   le regole, senza love.*
--   view.lua    come si disegna il campo e quali comandi ha
-- e qui trova: menu, record, pausa, fine partita, demo, le due
-- colonne di numeri, i tasti da toccare e gli effetti.
--
-- LOGIC:
--   Logic.new(level, rnd)          -> g  (con g.score, g.stage)
--   Logic.step(g, dt, input, ev)      un passo; g.over = true quando finisce
--   Logic.bot(g, input)               la demo: scrive in input
-- input[id] = true finché il comando è giù; input.hit[id] = appena premuto.
-- Gli eventi che il gioco mette in ev:
--   { "sfx", nome, pitch }  { "toast", testo, secondi }  { "shake", secondi }
--   { "burst", x, y, quante, colore }  { "label", x, y, testo }  { "buzz", s }
--
-- VIEW:
--   W, H            misure del campo (al massimo 560 x 344)
--   portrait        true = si gioca anche col telefono dritto
--   keys            { id = { "left", "a" }, ... }
--   buttons         tasti da toccare: { { id, label, side, x, y, w, h } }
--                   (side = "left" | "right", x y dentro la colonna 152 x 360)
--   pointer(g, x, y, phase, input, touch)  dito/mouse sul campo
--                   phase = "down" | "move" | "up" | "hover"
--   draw(g, time)   il campo, da (0,0) a (W,H)
--   info(g)         { { "TITOLO", "valore", acceso }, ... } (al massimo 3)
--   help, touchHelp testo sotto i numeri
--   legend, taps    legenda in basso (tasti / gesti)
-- =========================================================

local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Platform     = require("core.platform")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Pause        = require("core.pause")
local Dot          = require("core.dotfont")
local Arrange      = require("core.arrange")
local Save         = require("core.save")

local M = {}

local W, SIDE_W = 880, 152
local DEMO_PAUSE, OVER_TIME = 3.5, 0.8

M.menus = {}          -- id -> menu, per games/<id>/states/menu.lua
M.LEVELS = { "EASY", "NORMAL", "PRO" }
local IDS = { "easy", "normal", "pro" }

-- ---------------------------------------------------------
-- Suoni comuni (prefisso a_), definiti una volta sola
-- ---------------------------------------------------------
local soundsReady
function M.sounds()
  if soundsReady then return end
  soundsReady = true
  Sfx.define("a_shoot", Sfx.pluck(440, 0.08, Sfx.square, 1.4), 440, "square")
  Sfx.define("a_boom",  Sfx.pluck(73, 0.4, Sfx.square, 2.4),   73,  "square")
  Sfx.define("a_hit",   Sfx.pluck(196, 0.08, Sfx.tri, 0.8),    196, "tri")
  Sfx.define("a_pick",  Sfx.pluck(784, 0.09, Sfx.tri, 0.4),    784, "tri")
  Sfx.define("a_jump",  Sfx.pluck(330, 0.07, Sfx.sine, -0.6),  330, "sine")
  Sfx.define("a_tick",  Sfx.pluck(988, 0.03, Sfx.sine, 0.2),   988, "sine")
  Sfx.define("a_clear", Sfx.arp({ 523, 659, 784, 1047, 1319 }, 0.06, Sfx.tri), 1047, "tri")
end

-- ---------------------------------------------------------
-- Record: una riga per livello "id punti stage partite"
-- ---------------------------------------------------------
function M.scores(file)
  local R = { stats = {} }
  local function blank()
    for _, id in ipairs(IDS) do R.stats[id] = { best = 0, stage = 0, played = 0 } end
  end
  function R.load()
    blank()
    if not love.filesystem.getInfo(file) then return end
    for line in love.filesystem.lines(file) do
      local id, b, s, p = line:match("^(%a+)%s+(%d+)%s+(%d+)%s+(%d+)")
      if id and R.stats[id] then
        R.stats[id] = { best = tonumber(b), stage = tonumber(s), played = tonumber(p) }
      end
    end
  end
  function R.submit(id, score, stage)
    local s = R.stats[id]
    local record = score > s.best
    if record then s.best = score end
    s.stage = math.max(s.stage, stage)
    s.played = s.played + 1
    local out = {}
    for _, i in ipairs(IDS) do
      local t = R.stats[i]
      out[#out + 1] = string.format("%s %d %d %d", i, t.best, t.stage, t.played)
    end
    Save.write(file, table.concat(out, "\n") .. "\n")
    return record
  end
  blank()
  return R
end

-- ---------------------------------------------------------
-- La scheda del gioco: riempie load, start e crea menu e play.
-- spec = { id, title, info, category, rules, icon, tagline, stageName,
--          logic, view, art(cx, cy, side) }
-- ---------------------------------------------------------
function M.game(spec)
  local Game = { id = spec.id, title = spec.title, info = spec.info, category = "arcade",
    rules = spec.rules, icon = spec.icon }
  local scores = M.scores(spec.id .. "-record.txt")
  local menu, play
  local stageName = spec.stageName or "WAVE"

  function Game.load()
    M.sounds()
    scores.load()
    play = M.play(spec, scores, function() return menu end)
    local function stats(level) return scores.stats[IDS[level]] end
    menu = CardMenu.new({
      title = spec.title, tagline = spec.tagline, portrait = spec.view.portrait,
      items = {
        { id = "play",  tag = "PLAY",  text = spec.playText or "Beat your best score" },
        { id = "demo",  tag = "DEMO",  text = "The computer plays by itself" },
        { id = "rules", tag = "RULES", text = "How to play · keys · scoring" },
        { id = "back",  tag = "BACK",  text = "Back to the game collection" },
      },
      modes = M.LEVELS, mode = 2, modeLabel = "LEVEL",
      art = spec.art,
      stats = function(level)
        local s = stats(level)
        return string.format("BEST %06d   TOP %s %s   PLAYED %02d", s.best, stageName,
            s.stage > 0 and string.format("%02d", s.stage) or "--", s.played),
          s.played > 0 and ("YOUR RECORD ON " .. M.LEVELS[level]) or ("NO GAMES ON " .. M.LEVELS[level] .. " YET")
      end,
      cells = function(level)
        local s = stats(level)
        return { { "BEST", s.best }, { "TOP " .. stageName, s.stage > 0 and s.stage or "--" }, { "PLAYED", s.played } }
      end,
      knob = function(level)
        local s = stats(level)
        return { math.min(1, s.stage / 10), "white", stageName, s.stage > 0 and string.format("%02d", s.stage) or "--" }
      end,
      choose = function(id, level) StateManager.switch(play, { mode = id, level = level }) end,
    })
    M.menus[spec.id] = menu
  end

  -- opts dai test: { demo = true } | { screen = "play" | "pause" | "gameover" }
  function Game.start(opts)
    opts = opts or {}
    if opts.demo then
      StateManager.switch(play, { mode = "demo" })
    elseif opts.screen == "play" or opts.screen == "pause" or opts.screen == "gameover" then
      StateManager.switch(play, { mode = "play", preview = opts.screen })
    else
      StateManager.switch(menu)
    end
  end

  return Game
end

-- ---------------------------------------------------------
-- Lo stato PLAY
-- ---------------------------------------------------------
function M.play(spec, scores, menuState)
  local Logic, View = spec.logic, spec.view
  local P = { portrait = View.portrait, landscape = not View.portrait }
  local RECT = { x = (W - View.W) / 2, y = (360 - View.H) / 2, w = View.W, h = View.H }

  local mode, level, g, input, shown   -- shown: comandi dell'ultimo passo (per i tasti accesi)
  local paused, isRecord, saving, overT
  local bits, labels, toast, shake
  local fingers, blocked
  local tapped          -- comandi premuti fra un passo e l'altro
  local lastMouse = { x = -1, y = -1 }

  local function rnd(a, b) if a then return love.math.random(a, b) end return love.math.random() end

  local function layout() return Arrange.layout(RECT, SIDE_W) end

  local function toField(lay, x, y)
    local bx, by = Arrange.toBoard(lay, x - L.FIELD_X, y - L.FIELD_Y)
    return bx - RECT.x, by - RECT.y
  end

  local function toSide(lay, side, x, y)
    local p = lay[side]
    local k = p.k or 1
    local sx, sy = (x - L.FIELD_X - p.x) / k, (y - L.FIELD_Y - p.y) / k
    if side == "right" then sx = sx - (W - SIDE_W) end
    return sx, sy
  end

  local function buttonAt(lay, x, y)
    for _, b in ipairs(View.buttons or {}) do
      local sx, sy = toSide(lay, b.side, x, y)
      if sx >= b.x - 3 and sx <= b.x + b.w + 3 and sy >= b.y - 3 and sy <= b.y + b.h + 3 then return b end
    end
  end

  local function newInput() return { hit = {} } end

  local function newGame()
    g = Logic.new(level, rnd)
    input, shown, tapped = newInput(), {}, {}
    paused, isRecord, overT = false, false, 0
    bits, labels, toast, shake = {}, {}, nil, 0
    fingers, blocked = {}, {}
    for _, t in ipairs(Screen.touches()) do blocked[t.id] = true end
  end

  local function handle(ev)
    for _, e in ipairs(ev) do
      local k = e[1]
      if k == "sfx" then Sfx.play(e[2], e[3])
      elseif k == "toast" then toast = { text = e[2], t = e[3] or 1.2 }
      elseif k == "shake" then shake = math.max(shake, e[2])
      elseif k == "buzz" then Platform.buzz(e[2])
      elseif k == "label" then labels[#labels + 1] = { x = e[2], y = e[3], text = e[4], t = 1 }
      elseif k == "burst" then
        for _ = 1, e[4] do
          local a, v = rnd() * 2 * math.pi, 30 + rnd() * 90
          local life = 0.25 + rnd() * 0.35
          bits[#bits + 1] = { x = e[2], y = e[3], vx = math.cos(a) * v, vy = math.sin(a) * v,
            t = life, life = life, color = e[5] or "accent" }
        end
      end
    end
  end

  local function finish()
    Sfx.play("lose")
    print(string.format("%s finito: %d punti, stage %d", spec.title, g.score, g.stage))
    if mode ~= "demo" and saving then
      saving = false
      isRecord = scores.submit(IDS[level], g.score, g.stage)
      if isRecord and g.score > 0 then Sfx.play("win") end
    end
  end

  -- Solo per gli screenshot: il computer gioca un po'
  local function preparePreview(kind)
    saving = false
    local gen = love.math.newRandomGenerator(spec.previewSeed or 7)
    local function random(a, b) if a then return gen:random(a, b) end return gen:random() end
    g = Logic.new(level, random)
    local ev = {}
    for _ = 1, math.floor((spec.previewTime or 12) * 60) do
      if g.over then break end
      local i = newInput()
      Logic.bot(g, i)
      Logic.step(g, L.STEP, i, ev)
    end
    if kind == "gameover" then g.over, overT = true, 5 end
    if kind == "pause" then Pause.open() end
    paused = true
    P.frozen = kind ~= "pause"
  end

  function P.enter(_, params)
    mode = params.mode or "play"
    level = params.level or 2
    saving, P.frozen = true, false
    print("Entered state: " .. spec.id .. " play (" .. mode .. ", " .. M.LEVELS[level] .. ")")
    lastMouse.x, lastMouse.y = Screen.mouse()
    newGame()
    if params.preview then preparePreview(params.preview) end
  end

  -- Le dita: sui tasti tengono premuto, sul campo vanno a View.pointer
  local function readFingers()
    local lay, seen = layout(), {}
    local fx, fy, fw, fh = Screen.field()
    for _, t in ipairs(Screen.touches()) do
      seen[t.id] = true
      local f = fingers[t.id]
      if not f and not blocked[t.id] then
        if t.x < fx or t.x > fx + fw or t.y < fy or t.y > fy + fh then
          blocked[t.id] = true
        else
          local b = buttonAt(lay, t.x, t.y)
          f = { button = b }
          fingers[t.id] = f
          if b then
            tapped[b.id] = true
          elseif View.pointer then
            f.x, f.y = toField(lay, t.x, t.y)
            View.pointer(g, f.x, f.y, "down", input, true)
          end
        end
      elseif f then
        -- col dito si può scivolare da un tasto all'altro
        if f.button then
          local b = buttonAt(lay, t.x, t.y)
          if b and b ~= f.button then f.button, tapped[b.id] = b, true end
        elseif View.pointer then
          f.x, f.y = toField(lay, t.x, t.y)
          View.pointer(g, f.x, f.y, "move", input, true)
        end
      end
      if f and f.button then input[f.button.id] = true end
    end
    for id, f in pairs(fingers) do
      if not seen[id] then
        if not f.button and View.pointer and f.x then View.pointer(g, f.x, f.y, "up", input, true) end
        fingers[id] = nil
      end
    end
    for id in pairs(blocked) do if not seen[id] then blocked[id] = nil end end
  end

  local function readHuman()
    for id, keys in pairs(View.keys or {}) do
      input[id] = love.keyboard.isDown(unpack(keys))
    end
    if Platform.touch then
      readFingers()
    elseif View.pointer then
      local mx, my = Screen.mouse()
      local x, y = toField(layout(), mx, my)
      if Screen.down() then
        View.pointer(g, x, y, "move", input, false)
      elseif mx ~= lastMouse.x or my ~= lastMouse.y then
        View.pointer(g, x, y, "hover", input, false)
      end
      lastMouse.x, lastMouse.y = mx, my
    end
    for id in pairs(tapped) do input.hit[id], input[id] = true, true end
    tapped = {}
  end

  local function togglePause()
    if g.over then return end
    paused = not paused
    if paused then Pause.open() else fingers = {} end
    Sfx.play("select", paused and 0.7 or 1)
  end

  local function toMenu()
    Sfx.play("select", 0.5)
    StateManager.switch(menuState())
  end

  local function pauseAction(a)
    if a == "resume" then togglePause()
    elseif a == "restart" then
      Sfx.play("select")
      StateManager.switch(P, { mode = mode, level = level })
    elseif a == "menu" then toMenu() end
  end

  local function animate(dt)
    shake = math.max(0, shake - dt)
    if toast then toast.t = toast.t - dt; if toast.t <= 0 then toast = nil end end
    for k = #bits, 1, -1 do
      local b = bits[k]
      b.t, b.x, b.y = b.t - dt, b.x + b.vx * dt, b.y + b.vy * dt
      if b.t <= 0 then table.remove(bits, k) end
    end
    for k = #labels, 1, -1 do
      labels[k].t = labels[k].t - dt
      if labels[k].t <= 0 then table.remove(labels, k) end
    end
  end

  function P.update(dt)
    if paused then return end
    animate(dt)
    if g.over then
      overT = overT + dt
      if mode == "demo" and overT > DEMO_PAUSE then newGame() end
      return
    end
    if mode == "demo" then
      Logic.bot(g, input)
    else
      readHuman()
    end
    local ev = {}
    Logic.step(g, dt, input, ev)
    shown, input = input, newInput()
    handle(ev)
    if g.over then finish() end
  end

  -- ---------------- disegno ----------------
  local function drawField()
    local ox = shake > 0 and math.sin(shake * 90) * math.min(3, shake * 10) or 0
    love.graphics.push()
    love.graphics.translate(RECT.x + ox, RECT.y)
    love.graphics.setColor(Ui.C.ghost)
    love.graphics.rectangle("fill", 0, 0, View.W, View.H)
    local x1, y1 = love.graphics.transformPoint(0, 0)
    local x2, y2 = love.graphics.transformPoint(View.W, View.H)
    local sx, sy, sw, sh = love.graphics.getScissor()
    love.graphics.intersectScissor(x1, y1, math.max(0, x2 - x1), math.max(0, y2 - y1))

    View.draw(g, Ui.time)
    for _, b in ipairs(bits) do
      love.graphics.setColor(Ui.alpha(Ui.C[b.color], math.min(1, 2 * b.t / b.life)))
      love.graphics.rectangle("fill", b.x - 1.5, b.y - 1.5, 3, 3)
    end
    for _, l in ipairs(labels) do
      local a = math.min(1, l.t / 0.3)
      Ui.text(l.text, l.x - 50, l.y - 24 + 14 * l.t, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", 100)
    end

    local cy = View.H / 2
    if g.over then
      local a = math.min(1, overT / 0.4)
      love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.95 * a))
      love.graphics.rectangle("fill", 0, cy - 76, View.W, 152)
      Dot.drawCentered("GAME OVER", View.W / 2, cy - 62, View.W < 300 and 3 or 4, Ui.alpha(Ui.C.ink, a))
      Ui.text(string.format("SCORE %06d", g.score), 0, cy - 18, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", View.W)
      if mode ~= "demo" then
        Ui.text(isRecord and "NEW RECORD" or string.format("BEST %06d", scores.stats[IDS[level]].best),
          0, cy + 8, Ui.alpha(isRecord and Ui.C.accent or Ui.C.mid, a), Fonts.tiny, "center", View.W)
        Ui.text(Platform.touch and "TAP  NEW GAME\nBACK  MENU" or "ENTER / CLICK  NEW GAME\nESC  MENU",
          0, cy + 34, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", View.W)
      end
    elseif toast then
      local a = math.min(1, toast.t / 0.25)
      local tw = Fonts.width(Fonts.small, toast.text) + 24
      love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.94 * a))
      love.graphics.rectangle("fill", View.W / 2 - tw / 2, cy - 30, tw, 24, 5)
      Ui.text(toast.text, 0, cy - 27, Ui.alpha(Ui.C.accent, a), Fonts.small, "center", View.W)
    end

    if sx then love.graphics.setScissor(sx, sy, sw, sh) else love.graphics.setScissor() end
    love.graphics.setColor(Ui.C.mid)
    love.graphics.setLineWidth(1)
    love.graphics.rectangle("line", -0.5, -0.5, View.W + 1, View.H + 1)
    love.graphics.pop()
  end

  local function title(text, cx, y, color) Ui.text(text, cx - 76, y, color or Ui.C.mid, Fonts.tiny, "center", 152) end

  local function drawButtons(side)
    if not Platform.touch or mode == "demo" then return end
    for _, b in ipairs(View.buttons or {}) do
      if b.side == side then
        local on = shown[b.id]
        love.graphics.setColor(on and Ui.C.accent or Ui.C.white)
        love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 10)
        love.graphics.setColor(Ui.C.line)
        love.graphics.setLineWidth(1.5)
        love.graphics.rectangle("line", b.x, b.y, b.w, b.h, 10)
        Ui.text(b.label, b.x, b.y + b.h / 2 - 9, on and Ui.C.white or Ui.C.ink, Fonts.small, "center", b.w)
      end
    end
  end

  local function hasButtons(side)
    for _, b in ipairs(View.buttons or {}) do if b.side == side then return true end end
  end

  local function drawLeft()
    local cx = SIDE_W / 2
    local best = mode == "demo" and 0 or scores.stats[IDS[level]].best
    title("SCORE", cx, 18)
    Dot.drawCentered(string.format("%06d", g.score), cx, 38, 3, Ui.C.ink, Ui.C.ghost)
    title(mode == "demo" and "DEMO" or string.format("BEST %06d", math.max(best, g.score)), cx, 68)
    if not (Platform.touch and hasButtons("left")) then
      local help = mode == "demo" and "THE COMPUTER\nIS PLAYING" or (Platform.touch and View.touchHelp or View.help)
      Ui.text(help or "", 0, 226, Ui.C.mid, Fonts.tiny, "center", SIDE_W)
    end
    drawButtons("left")
  end

  local function drawRight()
    love.graphics.push()
    love.graphics.translate(W - SIDE_W, 0)
    local cx = SIDE_W / 2
    for i, row in ipairs(View.info(g)) do
      local y = 18 + (i - 1) * 62
      title(row[1], cx, y, row[3] and Ui.C.accent)
      Dot.drawCentered(row[2], cx, y + 20, 3, row[3] and Ui.C.accent or Ui.C.ink, Ui.C.ghost)
    end
    drawButtons("right")
    love.graphics.pop()
  end

  function P.draw()
    local chips = { { mode == "demo" and "DEMO" or "PLAY", true }, { M.LEVELS[level], false },
                    { g.over and not Platform.mobile and "MENU" or "PAUSE", paused and not P.frozen } }
    local stageName = spec.stageName or "WAVE"
    local stage = string.format("%s %02d", stageName, g.stage)
    Ui.header(spec.title, chips, g.over and "GAME OVER" or stage, not g.over and not paused)
    Ui.panel()
    love.graphics.push()
    love.graphics.translate(L.FIELD_X, L.FIELD_Y)
    local lay = layout()
    Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
    Arrange.push(lay, "right"); drawRight(); Arrange.pop()
    Arrange.push(lay, "board"); drawField(); Arrange.pop()
    love.graphics.pop()
    if paused and not P.frozen then Pause.draw(spec.title .. " · " .. stage) end

    local keys = {}
    if mode ~= "demo" then for _, k in ipairs(View.legend or {}) do keys[#keys + 1] = k end end
    keys[#keys + 1] = { "P", "PAUSE" }
    keys[#keys + 1] = { "ESC", "MENU" }
    Ui.footer(
      { { math.min(1, g.stage / 10), "ink", stageName, string.format("%02d", g.stage) },
        { (level - 1) / 2, "white", "LEVEL", M.LEVELS[level]:sub(1, 4) },
        Ui.volumeKnob() },
      keys, mode ~= "demo" and View.taps or nil)
  end

  local function again()
    Sfx.play("select")
    saving = true
    newGame()
  end

  function P.keypressed(key)
    if Ui.volumeKey(key) then return end
    if key == "escape" then
      if Platform.touch and mode ~= "demo" and not paused and not g.over then togglePause() return end
      toMenu()
      return
    end
    if key == "p" then togglePause() return end
    if paused then pauseAction(Pause.keypressed(key)) return end
    if mode == "demo" then return end
    if g.over then
      if (key == "space" or key == "return" or key == "kpenter") and overT > OVER_TIME then again() end
      return
    end
    for id, keys in pairs(View.keys or {}) do
      for _, k in ipairs(keys) do if k == key then tapped[id] = true end end
    end
  end

  function P.mousepressed(x, y, button, istouch)
    if button == 1 and Ui.chipAt(x, y) == 3 then
      if g.over then toMenu() else togglePause() end
      return
    end
    if paused then
      if button == 1 then pauseAction(Pause.mousepressed(x, y)) end
      return
    end
    if mode == "demo" then return end
    if g.over then
      if button == 1 and overT > OVER_TIME then again() end
      return
    end
    if istouch or Platform.touch then return end      -- le dita: readFingers()
    local fx, fy, fw, fh = Screen.field()
    if button == 1 and View.pointer and x >= fx and x <= fx + fw and y >= fy and y <= fy + fh then
      local bx, by = toField(layout(), x, y)
      View.pointer(g, bx, by, "down", input, false)
    end
  end

  -- Solo per i test
  function P.game() return g end

  return P
end

-- I quattro tasti a croce (colonna sinistra) e un tasto grande (destra)
function M.dpad()
  return {
    { id = "up",    label = "▲", side = "left", x = 52,  y = 186, w = 50, h = 50 },
    { id = "left",  label = "◀", side = "left", x = 1,   y = 237, w = 50, h = 50 },
    { id = "right", label = "▶", side = "left", x = 103, y = 237, w = 50, h = 50 },
    { id = "down",  label = "▼", side = "left", x = 52,  y = 288, w = 50, h = 50 },
  }
end

return M
