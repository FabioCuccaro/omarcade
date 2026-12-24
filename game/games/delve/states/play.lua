-- =========================================================
-- Stato: PLAY di DELVE
-- Riceve in params:
--   mode    = "play" | "demo" (gioca bot.lua)
--   level   = 1..#S.LEVELS, oppure saved = partita da riprendere
--   preview = solo per gli screenshot (vedi init.lua)
--
-- Le regole stanno in logic.lua: qui si chiama Logic.act() e si
-- traducono i suoi "events" in suoni, scritte e animazioni. Il disegno è
-- sempre un passo indietro rispetto alle regole: il turno è già deciso,
-- le figure scivolano dalla casella di prima a quella nuova.
-- =========================================================
local Registry     = require("games.delve.registry")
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
local Dungeon      = require("core.dungeon")
local Theme        = require("core.theme")
local S            = require("games.delve.settings")
local Logic        = require("games.delve.logic")
local Bot          = require("games.delve.bot")
local Draw         = require("games.delve.draw")
local Scores       = require("games.delve.scores")
local Pad          = require("games.delve.pad")
local Run          = require("games.delve.run")

local M = { portrait = true }

local W, H = 880, 360
local CELL = S.CELL
local UP, RIGHT, DOWN, LEFT = 1, 2, 3, 4

local g, mode, levelIdx, preview
local paused, overTime, isRecord
local face                 -- dove guarda l'eroe (1..4)
local slides               -- slides[id | "hero"] = { from, t } passi in corso
local lunge                -- { dir, t } l'affondo quando si colpisce
local shake
local floats               -- numeri che salgono { at, text, color, t }
local flies                -- frecce e coltelli { from, to, t, kind }
local flash                -- { kind, t } lampo di FIRE o FREEZE
local ghosts               -- chi è appena morto, in dissolvenza { kind, at, t }
local parts                -- scintille e polvere { x, y, vx, vy, t, life, color, r }, in caselle
local fade                 -- piano nuovo: il buio si apre attorno all'eroe
local log                  -- ultime cose successe { text, hot }
local auto                 -- cammina da solo: { to = casella } | { explore = true }
local autoT, demoT
local held, heldT, swipe
local slotSel              -- oggetto della borsa scelto (per leggere cosa fa)
local perkSel
local cam                  -- angolo della vista, in caselle (per il verticale)
local perkRects, slotRects = {}, {}
local pad                  -- dito sulla croce: { dir, t } (dir = 1..4 | "mid")
local exploreRect          -- il pulsante EXPLORE del telefono

-- ---------------------------------------------------------
-- La vista: in orizzontale tutta la mappa, in verticale un pezzo che
-- segue l'eroe
-- ---------------------------------------------------------
local function view()
  local vw, vh = S.W, S.H
  if Screen.portrait then vw, vh = S.VIEW_TALL[1], S.VIEW_TALL[2] end
  local w, h = vw * CELL, vh * CELL
  return { x = (W - w) / 2, y = (H - h) / 2, w = w, h = h, cols = vw, rows = vh }
end
-- Sul telefono c'è anche la croce (pad.lua) e un pulsante EXPLORE:
--   verticale:   statistiche | croce + EXPLORE | borsa
--   orizzontale: croce sotto le statistiche, EXPLORE sotto la borsa
-- cioè sempre dove arrivano i pollici, e mai sopra la mappa.
local PAD_R = 66
local function touchPad() return Platform.touch and mode ~= "demo" end
local function layout(v)
  local lay = Arrange.layout(v or view(), S.SIDE_W, Screen.portrait and S.SIDE_H_TALL or nil)
  if touchPad() then
    if Screen.portrait then
      local fx, _, fw = Screen.field()
      fx = fx - L.FIELD_X
      lay.left.x = fx + 2
      lay.right.x = fx + fw - S.SIDE_W - 2 - (W - S.SIDE_W)
      Pad.set(fx + fw / 2, lay.left.y + 102, 90)
      exploreRect = { x = fx + fw / 2 - 90, y = lay.left.y + 208, w = 180, h = 46 }
    else
      Pad.set(lay.left.x + S.SIDE_W / 2 + 2, lay.left.y + 268, PAD_R)
      exploreRect = { x = lay.right.x + W - S.SIDE_W + 4, y = lay.right.y + 306, w = S.SIDE_W - 18, h = 40 }
    end
  end
  return lay
end

local function camTarget()
  local v = view()
  local x, y = Dungeon.xy(g.map, g.hero.at)
  return math.max(0, math.min(S.W - v.cols, x - 0.5 - v.cols / 2)),
         math.max(0, math.min(S.H - v.rows, y - 0.5 - v.rows / 2))
end

-- ---------------------------------------------------------
local function say(text, hot)
  log[#log + 1] = { text = text, hot = hot }
  if #log > 12 then table.remove(log, 1) end
end

local function resetView()
  slides, floats, flies, ghosts, parts = {}, {}, {}, {}, {}
  fade = 0
  lunge, flash, auto, held, swipe, pad = nil, nil, nil, nil, nil, nil
  autoT, shake = 0, 0
  slotSel, perkSel = nil, 1
  cam = { camTarget() }
end

local function start(params)
  g = params.saved or Logic.new({ level = S.LEVELS[params.level].id, seed = love.math.random(1, 99999) })
  for i, l in ipairs(S.LEVELS) do if l.id == g.level then levelIdx = i end end
  paused, overTime, isRecord = false, 0, false
  face, log, demoT = DOWN, {}, 0
  resetView()
  say(params.saved and "WELCOME BACK" or "FIND THE AMULET")
  print(string.format("Delve: %s, %s, seme %d, piano %d", mode, g.level, g.seed, g.depth))
end

local function save()
  if mode == "play" and not preview and not g.over then Run.save(g) end
end

local function finish()
  overTime = 0
  auto = nil
  if mode == "play" and not preview then
    Run.clear()
    isRecord = Scores.finish(g.level, Logic.score(g), g.depth, g.over == "won")
  end
  print(string.format("Delve: %s al piano %d, %d punti, %d turni", g.over, g.depth, Logic.score(g), g.turn))
end

-- ---------------------------------------------------------
-- Gli eventi delle regole diventano suoni, scritte, animazioni
-- ---------------------------------------------------------
local SHOW = {}
-- Il colore dell'allarme. Il rosso scuro di TABLE sul panno verde non si
-- legge: nei temi classici si usa la tinta rossa fatta per i testi
local function warn() return Theme.classic and Theme.hue("red") or Ui.C.mark end
local function float(at, text, color) floats[#floats + 1] = { at = at, text = text, color = color, t = 0 } end

-- Uno spruzzo di particelle dal centro di una casella
local function burst(at, n, color, speed, life, r)
  local x, y = Dungeon.xy(g.map, at)
  for _ = 1, n do
    local a, v = love.math.random() * 2 * math.pi, speed * (0.4 + love.math.random() * 0.6)
    parts[#parts + 1] = { x = x - 0.5, y = y - 0.5, vx = math.cos(a) * v, vy = math.sin(a) * v, t = 0,
      life = life * (0.6 + love.math.random() * 0.4), color = color, r = r * (0.6 + love.math.random() * 0.6) }
  end
end
function SHOW.step(e)
  burst(e.from, 2, Ui.C.mid, 0.5, 0.3, 0.05)
  slides.hero = { from = e.from, t = 0 }
  Sfx.play(e.door and "dv_door" or "dv_step", 0.9 + love.math.random() * 0.2)
end
function SHOW.swing(e) lunge = { dir = e.dir, t = 0 } end
function SHOW.walk(e) slides[e.id] = { from = e.from, t = 0 } end
function SHOW.split(e) slides[e.id] = { from = e.from, t = 0 }; say("THE SLIME SPLITS") end
function SHOW.hit(e)
  float(e.at, tostring(e.n), "ink")
  burst(e.at, e.how == "fire" and 14 or 7, Ui.C.mark, e.how == "fire" and 2 or 3, e.how == "fire" and 0.6 or 0.3, 0.07)
  if e.how == "sneak" then say("SNEAK HIT: DOUBLE") end
  Sfx.play("dv_hit", e.how == "sneak" and 1.3 or 1)
end
function SHOW.die(e)
  ghosts[#ghosts + 1] = { kind = e.kind, at = e.at, t = 0 }
  burst(e.at, 14, Draw.foeColor(e.kind), 2.4, 0.5, 0.09)
  say(S.FOES[e.kind].name .. " DOWN")
  Sfx.play("dv_kill")
end
function SHOW.hurt(e)
  float(g.hero.at, "-" .. e.n, "mark")
  shake = 0.18
  burst(g.hero.at, 8, Ui.C.mark, 2.6, 0.35, 0.07)
  auto = nil
  say("HIT BY " .. S.FOES[e.by].name .. ": " .. e.n, true)
  Sfx.play("dv_hurt")
end
function SHOW.aim() Sfx.play("dv_aim") end
function SHOW.smash(e) burst(e.at, 12, Ui.C.mid, 2.2, 0.45, 0.09); Sfx.play("dv_door", 0.7) end
function SHOW.arrow(e) flies[#flies + 1] = { from = e.from, to = e.to, t = 0, kind = "arrow" }; Sfx.play("dv_arrow") end
function SHOW.knife(e) flies[#flies + 1] = { from = e.from, to = e.to, t = 0, kind = "knife" }; Sfx.play("dv_arrow") end
function SHOW.wake(e) float(e.at, "!", "mark") end
function SHOW.pick(e)
  local it = S.ITEMS[e.kind]
  burst(g.hero.at, 6, Ui.C.accent, 1.6, 0.4, 0.05)
  if e.kind == "gold" then say("GOLD +" .. e.n); Sfx.play("dv_pick")
  elseif it.slot then say("FOUND: " .. it.name); Sfx.play("dv_pick")
  elseif e.kind ~= "amulet" then
    say(it.name .. ": " .. it.tip, true)
    Ui.toast(it.name .. ": " .. it.tip, 2.5)
    Sfx.play("dv_gear")
  end
end
function SHOW.full(e) say("BAG FULL: " .. S.ITEMS[e.kind].name) end
function SHOW.useless(e)
  Ui.toast(e.kind == "potion" and "YOU ARE NOT HURT" or "NOBODY IN SIGHT", 1.6)
  Sfx.play("nope")
end
function SHOW.heal(e) float(g.hero.at, "+" .. e.n, "ink"); if e.n > 1 then Sfx.play("dv_heal") end end
function SHOW.fire() flash = { kind = "mark", t = 0 }; Sfx.play("dv_magic", 0.7) end
function SHOW.freeze() flash = { kind = "ink", t = 0 }; Sfx.play("dv_magic", 1.4) end
function SHOW.blink(e) burst(e.from, 16, Ui.C.accent, 2, 0.5, 0.07); burst(e.to, 16, Ui.C.accent, 2, 0.5, 0.07); Sfx.play("dv_magic", 2) end
function SHOW.levelup() burst(g.hero.at, 20, Ui.C.accent, 2.6, 0.7, 0.07); auto = nil; perkSel = 1; say("LEVEL UP", true); Sfx.play("dv_level") end
function SHOW.perk(e) say("POWER: " .. S.PERKS[e.id].name, true); Sfx.play("select") end
function SHOW.descend()
  resetView()
  say("FLOOR " .. g.depth, true)
  Sfx.play("dv_down")
end
function SHOW.dead() Sfx.play("dv_dead") end
function SHOW.won() Sfx.play("dv_won") end

-- LA mossa: la usano tastiera, dito, cammino automatico e demo
local function act(a)
  if a.type == "move" then face = a.dir end
  local depth = g.depth
  local ok = Logic.act(g, a)
  for _, e in ipairs(g.events) do if SHOW[e.type] then SHOW[e.type](e) end end
  if not ok then return false end
  slotSel = nil
  if g.over then finish()
  elseif g.depth ~= depth or a.type == "perk" or g.turn % S.SAVE_EVERY == 0 then save() end
  return true
end

-- ---------------------------------------------------------
-- Camminare da soli (tocco su una casella, o E = explore). Ci si ferma
-- appena compare qualcuno: la sorpresa la deve gestire chi gioca.
-- ---------------------------------------------------------
local function seenFoes()
  local ids, awake = {}, false
  for _, f in ipairs(Logic.inSight(g)) do
    ids[f.id] = true
    if f.awake then awake = true end
  end
  return ids, awake
end

local function autoStep()
  local to, why = auto.to, nil
  if auto.explore then
    to, why = Logic.exploreTarget(g)
    if why == "stairs" and to ~= g.hero.at and not auto.stairs then
      auto.stairs = true
      say("ALL SEEN: STAIRS")
    elseif why == "amulet" then say("THE AMULET!", true) auto = nil return end
  end
  local before = seenFoes()
  local dir = to and Logic.dirTo(g, to)
  if not dir then
    if to and to ~= g.hero.at then Ui.toast("SOMEONE IS IN THE WAY", 1.6); Sfx.play("nope") end
    auto = nil
    return
  end
  local depth, bag = g.depth, #g.bag
  if not act({ type = "move", dir = dir }) then auto = nil return end
  if not auto or g.choice or g.over or g.depth ~= depth then auto = nil return end
  for id in pairs((seenFoes())) do if not before[id] then auto = nil return end end
  if not auto.explore and (g.hero.at == to or #g.bag ~= bag) then auto = nil end
end

local function explore()
  if auto then auto = nil return end
  local _, awake = seenFoes()
  if awake then Ui.toast("NOT WITH ENEMIES AROUND", 1.6); Sfx.play("nope") return end
  local to, why = Logic.exploreTarget(g)
  if why == "stairs" and to == g.hero.at then act({ type = "descend" }) return end
  auto, autoT = { explore = true }, S.AUTO_STEP
end

local function waitOrDescend()
  if not act({ type = "descend" }) then act({ type = "wait" }) end
end

local function walkTo(cell)
  local x, y = Dungeon.xy(g.map, cell)
  local hx, hy = Dungeon.xy(g.map, g.hero.at)
  local far = math.abs(x - hx) + math.abs(y - hy)
  if far == 0 then
    waitOrDescend()
    return
  end
  if far == 1 then
    act({ type = "move", dir = y < hy and UP or y > hy and DOWN or x > hx and RIGHT or LEFT })
    return
  end
  if not g.seen[cell] or not Logic.dirTo(g, cell) then Sfx.play("nope") return end
  local _, awake = seenFoes()
  if awake then act({ type = "move", dir = Logic.dirTo(g, cell) })   -- in combattimento: un passo
  else auto, autoT = { to = cell }, S.AUTO_STEP end
end

local function useSlot(i)
  if not g.bag[i] then return end
  act({ type = "use", slot = i })
end

-- Tenendo giù un tasto (o la croce) si cammina, ma non si attacca: un
-- colpo è sempre una scelta, e un nemico sveglio ferma la corsa
local function safeStep(dir)
  local _, awake = seenFoes()
  local n = Dungeon.step(g.map, g.hero.at, Dungeon.DIRS[dir])
  return not awake and not (n and Logic.foeAt(g, n))
end

local function stepOn(dir)
  if not act({ type = "move", dir = dir }) then Sfx.play("nope", 0.6) end
end

-- ---------------------------------------------------------
local function togglePause()
  if g.over then return end
  paused = not paused
  auto = nil
  if paused then Pause.open(); save() end
  Sfx.play("select", paused and 0.7 or 1)
end

local function toMenu()
  Sfx.play("select", 0.5)
  StateManager.switch(Registry.menu)
end

local function restart()
  Sfx.play("select")
  start({ level = levelIdx })
  save()
end

local function pauseAction(a)
  if a == "resume" then togglePause()
  elseif a == "restart" then restart()
  elseif a == "menu" then toMenu() end
end

-- Solo per gli screenshot: il computer gioca finché la scena è bella
local function makePreview(kind)
  local want = {
    play = function() return g.depth == 2 and #Logic.inSight(g) >= 2 and next(Logic.danger(g)) == nil end,
    deep = function() return g.depth >= 4 and #Logic.inSight(g) >= 3 and Logic.danger(g)[g.hero.at] end,
    pause = function() return g.depth == 2 end,
    levelup = function() return g.choice and g.depth >= 2 end,
    gameover = function() return g.over == "dead" and g.depth >= 3 end,
    won = function() return g.over == "won" end,
  }
  for seed = 1, 400 do
    g = Logic.new({ level = "normal", seed = seed })
    log = {}
    for _ = 1, 1500 do
      if want[kind]() or g.over then break end
      local a = Bot.think(g)
      if a.type == "move" then face = a.dir end
      Logic.act(g, a)
      for _, e in ipairs(g.events) do if SHOW[e.type] then SHOW[e.type](e) end end
    end
    if want[kind]() then break end
  end
  resetView()
  shake, overTime, fade = 0, 10, 9
  if kind == "pause" then paused = true; Pause.open() end
end

-- =========================================================
function M.enter(_, params)
  mode, preview = params.mode or "play", params.preview
  print("Entered state: delve play (" .. mode .. ")")
  start(params)
  if preview then makePreview(preview) else save() end
end

function M.leave() save() end

local DIRKEYS = { up = UP, w = UP, right = RIGHT, d = RIGHT, down = DOWN, s = DOWN, left = LEFT, a = LEFT }

-- Le liste di animazioni: avanza il tempo, togli chi ha finito
local function age(list, dt, life)
  for i = #list, 1, -1 do
    list[i].t = list[i].t + dt
    if list[i].t >= life then table.remove(list, i) end
  end
end

local function readSwipe()
  local v = view()
  local lay = layout(v)
  if Screen.down() then
    local mx, my = Screen.mouse()
    local dx, dy = mx - swipe.x, my - swipe.y
    if math.max(math.abs(dx), math.abs(dy)) >= S.SWIPE_MIN * math.max(1, lay.zoom) then
      swipe.moved = true
      swipe.x, swipe.y = mx, my
      auto = nil
      act({ type = "move", dir = math.abs(dx) > math.abs(dy) and (dx > 0 and RIGHT or LEFT) or (dy > 0 and DOWN or UP) })
    end
    return
  end
  local tap = swipe
  swipe = nil
  if tap.moved then return end
  local bx, by = Arrange.toBoard(lay, tap.x0 - L.FIELD_X, tap.y0 - L.FIELD_Y)
  if bx < v.x or by < v.y or bx >= v.x + v.w or by >= v.y + v.h then return end
  local cell = Dungeon.index(g.map, math.floor((bx - v.x) / CELL + cam[1]) + 1, math.floor((by - v.y) / CELL + cam[2]) + 1)
  if cell then walkTo(cell) end
end

function M.update(dt)
  if paused then return end
  for k, s in pairs(slides) do
    s.t = s.t + dt
    if s.t >= S.STEP_TIME then slides[k] = nil end
  end
  if lunge then lunge.t = lunge.t + dt; if lunge.t > 0.14 then lunge = nil end end
  if flash then flash.t = flash.t + dt; if flash.t > 0.35 then flash = nil end end
  shake = math.max(0, shake - dt)
  fade = fade + dt
  for i = #parts, 1, -1 do
    local q = parts[i]
    q.t = q.t + dt
    q.x, q.y = q.x + q.vx * dt, q.y + q.vy * dt
    q.vx, q.vy = q.vx * (1 - 4 * dt), q.vy * (1 - 4 * dt) + 1.5 * dt
    if q.t >= q.life then table.remove(parts, i) end
  end
  age(floats, dt, 0.8); age(flies, dt, 0.14); age(ghosts, dt, 0.3)
  local tx, ty = camTarget()
  local k = 1 - math.exp(-dt * 12)
  cam[1], cam[2] = cam[1] + (tx - cam[1]) * k, cam[2] + (ty - cam[2]) * k

  if g.over then
    overTime = overTime + dt
    if mode == "demo" and overTime > S.DEMO_PAUSE then start({ level = levelIdx }) end
    return
  end
  if preview then return end
  if mode == "demo" then
    demoT = demoT + dt
    -- con calma quando c'è qualcosa da guardare, svelto quando esplora
    local wait = g.choice and 1.6 or (#Logic.inSight(g) > 0 and S.DEMO_STEP * 2 or S.DEMO_STEP)
    if demoT >= wait then demoT = 0; act(Bot.think(g)) end
    return
  end
  if g.choice then held, swipe, pad = nil, nil, nil return end

  if auto then
    autoT = autoT + dt
    if autoT >= S.AUTO_STEP then autoT = 0; autoStep() end
  end
  -- la croce: tenuta giù ripete il passo, e il dito può scivolare da una
  -- freccia all'altra senza staccarsi
  if pad then
    if not Screen.down() then pad = nil
    else
      layout()
      local mx, my = Screen.mouse()
      local dir = Pad.at(mx - L.FIELD_X, my - L.FIELD_Y, 40)
      pad.t = pad.t + dt
      if type(dir) == "number" and dir ~= pad.dir then
        pad.dir, pad.t = dir, 0
        stepOn(dir)
      elseif type(pad.dir) == "number" and pad.t >= S.REPEAT_DELAY then
        pad.t = pad.t - S.REPEAT_STEP
        if safeStep(pad.dir) then act({ type = "move", dir = pad.dir }) end
      end
    end
  end
  if held then
    if not love.keyboard.isDown(held.key) then held = nil
    else
      heldT = heldT + dt
      if heldT >= S.REPEAT_DELAY then
        heldT = heldT - S.REPEAT_STEP
        if safeStep(held.dir) then act({ type = "move", dir = held.dir }) else held = nil end
      end
    end
  end
  if swipe then readSwipe() end
end

-- =========================================================
-- Disegno
-- =========================================================
local function cellPos(v, i)
  local x, y = Dungeon.xy(g.map, i)
  return v.x + (x - 1 - cam[1]) * CELL, v.y + (y - 1 - cam[2]) * CELL
end

-- Centro di una figura, a metà strada se sta camminando
local function figure(v, i, key)
  local x, y = cellPos(v, i)
  local s = slides[key]
  if s then
    local fx, fy = cellPos(v, s.from)
    local k = math.min(1, s.t / S.STEP_TIME)
    x, y = fx + (x - fx) * k, fy + (y - fy) * k
  end
  return x + CELL / 2, y + CELL / 2
end

local function isWall(i) return not i or g.map.cells[i] == Dungeon.WALL end

-- Una torcia ogni tanto, sui muri di cui si vede la facciata
local function hasTorch(i, h) return h % 6 == 0 and not isWall(Dungeon.step(g.map, i, Dungeon.DIRS[DOWN])) end

local function drawMap(v)
  local danger = Logic.danger(g)
  local cave = g.depth == 3 or g.depth == 5
  local salt = g.seed + g.depth * 101
  local lit, lamps, marks = {}, {}, {}
  local function wallAt(i, d) return isWall(Dungeon.step(g.map, i, Dungeon.DIRS[d])) end
  for i, c in ipairs(g.map.cells) do
    if g.seen[i] then
      local x, y = cellPos(v, i)
      if x > v.x - CELL and x < v.x + v.w and y > v.y - CELL and y < v.y + v.h then
        local a = g.vis[i] and 1 or 0.38
        local h = Draw.hash(i, salt)
        if g.vis[i] then lit[#lit + 1] = { x, y } end
        if c == Dungeon.WALL then
          -- un lato è "aperto" se di là c'è una casella che si conosce
          local function open(d)
            local n = Dungeon.step(g.map, i, Dungeon.DIRS[d])
            return n ~= nil and g.seen[n] and not isWall(n)
          end
          local down = open(DOWN)
          Draw.wall(x, y, CELL, a, { h = h, cave = cave, up = open(UP), down = down, left = open(LEFT), right = open(RIGHT) })
          if down and hasTorch(i, h) then
            Draw.torch(x, y, CELL, a, h)
            if g.vis[i] then
              lamps[#lamps + 1] = { x + CELL / 2, y + CELL * 0.8, CELL * (2.5 + 0.12 * math.sin(Ui.time * 9 + h)), 0.9 }
            end
          end
        else
          local opt = { h = h, cave = cave, up = wallAt(i, UP), left = wallAt(i, LEFT),
            prop = h % 23 == 0 and c == Dungeon.FLOOR and not Logic.itemAt(g, i) }
          if c == Dungeon.DOOR then
            Draw.door(x, y, CELL, a, i == g.hero.at or Logic.foeAt(g, i) ~= nil, wallAt(i, UP), opt)
          elseif c == Dungeon.STAIRS then Draw.stairs(x, y, CELL, a, opt)
          else Draw.floor(x, y, CELL, a, opt) end
          if danger[i] and g.vis[i] then marks[#marks + 1] = { x, y } end
        end
      end
    end
  end
  local hx, hy = figure(v, g.hero.at, "hero")
  lamps[#lamps + 1] = { hx, hy, CELL * (3.6 + 0.1 * math.sin(Ui.time * 7)), 0.75 }
  Draw.light(lit, CELL, lamps, hx, hy, CELL * (S.SIGHT + 1))
  for _, m in ipairs(marks) do Draw.danger(m[1], m[2], CELL) end
end

local function drawActors(v)
  for _, it in ipairs(g.items) do
    if g.seen[it.at] then
      local x, y = cellPos(v, it.at)
      Draw.itemOnFloor(it.kind, x + CELL / 2, y + CELL / 2, CELL * (it.kind == "amulet" and 0.9 or 0.7), it.at)
    end
  end
  for _, d in ipairs(ghosts) do
    local x, y = cellPos(v, d.at)
    local k = d.t / 0.3
    Draw.foe(d.kind, x + CELL / 2, y + CELL / 2, CELL * (0.9 + 0.5 * k), { a = 1 - k })
  end
  for _, f in ipairs(g.foes) do
    if Logic.visible(g, f) then
      local x, y = figure(v, f.at, f.id)
      Draw.foe(f.kind, x, y, CELL * 0.92, { asleep = not f.awake, frozen = (f.frozen or 0) > 0,
        hp = f.hp, max = S.FOES[f.kind].hp, phase = f.id * 0.37, aim = f.aim,
        flip = figure(v, g.hero.at, "hero") < x })
    end
  end
  local x, y = figure(v, g.hero.at, "hero")
  if lunge then
    local d, k = Dungeon.DIRS[lunge.dir], math.sin(lunge.t / 0.14 * math.pi) * CELL * 0.35
    x, y = x + d[1] * k, y + d[2] * k
  end
  if shake > 0 then x = x + math.sin(shake * 90) * 2.5 end
  Draw.hero(x, y, CELL * 0.98, face, { dead = g.over == "dead", a = g.over == "dead" and 0.6 or 1,
    atk = Logic.attack(g), def = g.hero.def, swing = lunge and lunge.t / 0.14,
    walk = slides.hero and slides.hero.t / S.STEP_TIME })
  for _, q in ipairs(parts) do
    love.graphics.setColor(Ui.alpha(q.color, 1 - q.t / q.life))
    love.graphics.circle("fill", v.x + (q.x - cam[1]) * CELL, v.y + (q.y - cam[2]) * CELL, q.r * CELL * (1 - 0.5 * q.t / q.life), 10)
  end

  for _, p in ipairs(flies) do
    local x0, y0 = cellPos(v, p.from)
    local x1, y1 = cellPos(v, p.to)
    local k, h = p.t / 0.14, CELL / 2
    local px, py = x0 + (x1 - x0) * k + h, y0 + (y1 - y0) * k + h
    local a = math.atan2(y1 - y0, x1 - x0)
    love.graphics.setColor(Ui.C.ink)
    love.graphics.push()
    love.graphics.translate(px, py)
    love.graphics.rotate(a)
    love.graphics.setLineWidth(1.6)
    love.graphics.line(-9, 0, 6, 0)
    love.graphics.polygon("fill", 5, -3, 11, 0, 5, 3)                       -- punta
    love.graphics.setColor(Ui.C.mark)
    if p.kind == "arrow" then love.graphics.line(-12, -3, -8, 0, -12, 3)     -- penne
    else love.graphics.rectangle("fill", -10, -2, 6, 4, 1) end               -- manico
    love.graphics.setLineWidth(1)
    love.graphics.pop()
  end
  for _, f in ipairs(floats) do
    local fx, fy = cellPos(v, f.at)
    local k = f.t / 0.8
    -- un'ombra del colore dello sfondo: si legge anche sopra un muro
    for _, o in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
      Ui.text(f.text, fx - 20 + o[1], fy - 10 - k * 14 + o[2], Ui.alpha(Ui.C.panel, 1 - k * k), Fonts.bold, "center", CELL + 40)
    end
    Ui.text(f.text, fx - 20, fy - 10 - k * 14, Ui.alpha(f.color == "mark" and warn() or Ui.C[f.color], 1 - k * k), Fonts.bold, "center", CELL + 40)
  end
  if flash then
    love.graphics.setColor(Ui.alpha(Ui.C[flash.kind], 0.35 * (1 - flash.t / 0.35)))
    love.graphics.rectangle("fill", v.x, v.y, v.w, v.h)
    -- un'onda che si allarga dall'eroe
    love.graphics.setColor(Ui.alpha(Ui.C[flash.kind], 0.8 * (1 - flash.t / 0.35)))
    love.graphics.setLineWidth(3)
    love.graphics.circle("line", x, y, CELL * (0.6 + S.SIGHT * flash.t / 0.35), 64)
    love.graphics.setLineWidth(1)
  end
  if fade < 0.45 then       -- si arriva su un piano nuovo: il buio si apre
    local k = fade / 0.45
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 1 - k * 0.3))
    local r0, r1 = CELL * 14 * k * k, CELL * 30
    love.graphics.setLineWidth(r1 - r0)
    love.graphics.circle("line", x, y, (r0 + r1) / 2, 72)
    love.graphics.setLineWidth(1)
  end
end

-- Un riquadro al centro della mappa
local function box(v, w, h, a)
  local x, y = v.x + (v.w - w) / 2, v.y + (v.h - h) / 2
  love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.97 * a))
  love.graphics.rectangle("fill", x, y, w, h, 6)
  love.graphics.setColor(Ui.alpha(Ui.C.line, a))
  love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 6)
  return x, y
end

local function drawPerks(v)
  local w, rowH = 322, 46
  local x, y = box(v, w, 58 + #g.choice * rowH, 1)
  Dot.drawCentered("LEVEL " .. g.rank, x + w / 2, y + 12, 3, Ui.C.accent)
  Ui.text("PICK ONE POWER", x, y + 37, Ui.C.mid, Fonts.tiny, "center", w)
  perkRects = {}
  for i, id in ipairs(g.choice) do
    local p, on = S.PERKS[id], i == perkSel
    local ry = y + 56 + (i - 1) * rowH
    love.graphics.setColor(on and Ui.C.accent or Ui.C.white)
    love.graphics.rectangle("fill", x + 8, ry, w - 16, rowH - 6, 4)
    if not on then
      love.graphics.setColor(Ui.C.line)
      love.graphics.rectangle("line", x + 8.5, ry + 0.5, w - 17, rowH - 7, 4)
    end
    Draw.perk(id, x + 28, ry + 20, 22, on and Ui.C.white or Ui.C.accent)
    Ui.text(p.name, x + 50, ry + 3, on and Ui.C.white or Ui.C.ink, Fonts.small)
    Ui.text(tostring(i), x + 8, ry + 12, on and Ui.C.white or Ui.C.mid, Fonts.tiny, "right", w - 28)
    Ui.text(p.text, x + 50, ry + 22, on and Ui.C.white or Ui.C.mid, Fonts.tiny)
    perkRects[i] = { x = x + 8, y = ry, w = w - 16, h = rowH - 6 }
  end
end

local function drawOver(v)
  local a = math.max(0, math.min(1, (overTime - 0.4) / 0.4))
  local w, h = 330, 142
  local x, y = box(v, w, h, a)
  local won = g.over == "won"
  Dot.drawCentered(won and "ESCAPED" or "YOU DIED", x + w / 2, y + 14, 4, Ui.alpha(Ui.C.accent, a))
  Ui.text(won and "THE AMULET IS YOURS" or string.format("%s ON FLOOR %d", S.FOES[g.killer].name, g.depth),
    x, y + 54, Ui.alpha(Ui.C.ink, a), Fonts.small, "center", w)
  Ui.text(string.format("%d POINTS · LEVEL %d · %d KILLS", Logic.score(g), g.rank, g.kills),
    x, y + 78, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", w)
  if isRecord then Ui.text("NEW BEST", x, y + 95, Ui.alpha(Ui.C.accent, a), Fonts.tiny, "center", w) end
  if mode ~= "demo" then
    Ui.text(Platform.touch and "TAP  NEW DUNGEON" or "ENTER  NEW DUNGEON  ·  ESC  MENU",
      x, y + 116, Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", w)
  end
end

local function drawBoard(v)
  -- la mappa non deve uscire dalla sua finestra (scissor vuole i pixel)
  local x0, y0 = love.graphics.transformPoint(v.x, v.y)
  local x1, y1 = love.graphics.transformPoint(v.x + v.w, v.y + v.h)
  love.graphics.setScissor(x0, y0, x1 - x0, y1 - y0)
  drawMap(v)
  drawActors(v)
  love.graphics.setScissor()
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("line", v.x - 0.5, v.y - 0.5, v.w + 1, v.h + 1, 2)
  if g.choice and not g.over then drawPerks(v) end
  if g.over then drawOver(v) end
end

local function bar(x, y, w, k, color)
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("fill", x, y, w, 7, 3.5)
  if k > 0 then
    love.graphics.setColor(color)
    love.graphics.rectangle("fill", x, y, math.max(7, w * math.min(1, k)), 7, 3.5)
  end
end

local PAD = 14
-- Chi si vede: vita e danno. Niente dadi, quindi basta per decidere
local function drawSight(x, y, bottom)
  if Screen.portrait then bottom = math.min(bottom, S.SIDE_H_TALL) end
  local list, seen = Logic.inSight(g), {}
  table.sort(list, function(a, b) return Logic.dist(g, a.at, g.hero.at) < Logic.dist(g, b.at, g.hero.at) end)
  if #list > 0 then Ui.text("IN SIGHT", x, y, Ui.C.mid, Fonts.tiny) y = y + 18 end
  for _, f in ipairs(list) do
    if not seen[f.kind] and y + 28 <= bottom then
      seen[f.kind] = true
      local def = S.FOES[f.kind]
      Draw.foe(f.kind, x + 9, y + 15, 19)
      Ui.text(def.name, x + 24, y, Ui.C.ink, Fonts.tiny)
      Ui.text(string.format("HP %d HITS %d", f.hp, Logic.damage(g, def.atk)), x + 24, y + 14, Ui.C.mid, Fonts.tiny)
      y = y + 32
    end
  end
end

local function drawLeft()
  local w = S.SIDE_W - PAD - 4
  Ui.text("FLOOR", PAD, 14, Ui.C.mid, Fonts.tiny)
  Dot.draw(tostring(g.depth), PAD, 32, 4, Ui.C.ink, Ui.C.ghost)
  Ui.text("OF " .. S.FLOORS, PAD + 32, 46, Ui.C.mid, Fonts.tiny)
  local h = g.hero
  local low = h.hp <= h.max / 3
  Ui.text("HEALTH", PAD, 72, Ui.C.mid, Fonts.tiny)
  Ui.text(h.hp .. "/" .. h.max, PAD, 72, low and warn() or Ui.C.ink, Fonts.tiny, "right", w)
  bar(PAD, 89, w, h.hp / h.max, low and warn() or Ui.C.accent)
  love.graphics.setColor(Ui.C.panel)          -- una tacca per ogni punto di vita
  for k = 1, h.max - 1 do love.graphics.rectangle("fill", PAD + w * k / h.max - 0.5, 89, 1, 7) end
  Ui.text("ATTACK " .. Logic.attack(g), PAD, 104, Ui.C.ink, Fonts.tiny)
  Ui.text("DEF " .. h.def, PAD, 104, Ui.C.ink, Fonts.tiny, "right", w)
  local from, to = S.XP[g.rank - 1] or 0, S.XP[g.rank]
  Ui.text("LEVEL " .. g.rank, PAD, 124, Ui.C.mid, Fonts.tiny)
  Ui.text(to and (g.xp .. "/" .. to) or "MAX", PAD, 124, Ui.C.ink, Fonts.tiny, "right", w)
  bar(PAD, 141, w, to and (g.xp - from) / (to - from) or 1, Ui.C.ink)
  Ui.text("GOLD", PAD, 154, Ui.C.mid, Fonts.tiny)
  Ui.text(tostring(g.gold), PAD, 154, Ui.C.ink, Fonts.tiny, "right", w)
  -- i poteri presi, uno per icona (due volte lo stesso = due icone)
  local n, px = 0, PAD + 7
  for _, id in ipairs(S.PERK_ORDER) do for _ = 1, g.perks[id] or 0 do n = n + 1 end end
  local gap = math.min(17, (w - 14) / math.max(1, n - 1))
  for _, id in ipairs(S.PERK_ORDER) do
    for _ = 1, g.perks[id] or 0 do Draw.perk(id, px, 181, 13, Ui.C.accent); px = px + gap end
  end
  if touchPad() and not Screen.portrait then return end   -- lì c'è la croce
  -- le ultime notizie, le più nuove in basso
  local rows = Screen.portrait and 4 or 8
  for k = 1, rows do
    local e = log[#log - rows + k]
    if e then
      Ui.text(e.text, PAD, 196 + (k - 1) * 16, Ui.alpha(e.hot and Ui.C.ink or Ui.C.mid, 0.4 + 0.6 * k / rows), Fonts.tiny)
    end
  end
end

local function drawRight()
  local x, w = W - S.SIDE_W + 4, S.SIDE_W - PAD - 4
  Ui.text("BAG", x, 14, Ui.C.mid, Fonts.tiny)
  Ui.text(#g.bag .. "/" .. Logic.bagSize(g), x, 14, Ui.C.mid, Fonts.tiny, "right", w)
  slotRects = {}
  -- in verticale le caselle sono più alte: si toccano col pollice
  local rowH = Screen.portrait and (Logic.bagSize(g) > 4 and 28 or 33) or 25
  local h = rowH - 3
  for i = 1, Logic.bagSize(g) do
    local y, kind = 32 + (i - 1) * rowH, g.bag[i]
    local ty = y + (h - 14) / 2
    local on = kind and slotSel == i
    love.graphics.setColor(kind and (on and Ui.C.accent or Ui.C.white) or Ui.C.sunken)
    love.graphics.rectangle("fill", x, y, w, h, 4)
    if kind then
      if not on then
        love.graphics.setColor(Ui.C.line)
        love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 4)
      end
      Ui.text(tostring(i), x + 6, ty, on and Ui.C.white or Ui.C.mid, Fonts.tiny)
      Draw.item(kind, x + 28, y + h / 2, 15, on and Ui.C.white or nil)
      Ui.text(S.ITEMS[kind].name, x + 42, ty, on and Ui.C.white or Ui.C.ink, Fonts.tiny)
    end
    slotRects[i] = { x = x, y = y, w = w, h = rowH }
  end
  local y = 32 + Logic.bagSize(g) * rowH + 4
  if slotSel and g.bag[slotSel] then
    Ui.text(S.ITEMS[g.bag[slotSel]].tip .. (Platform.touch and "\nTAP AGAIN: USE" or ""), x, y, Ui.C.ink, Fonts.tiny, "left", w)
    return
  end
  drawSight(x, y + 4, touchPad() and 300 or H - 8)
end

-- Croce e pulsante EXPLORE (solo telefono)
local function drawTouch()
  local onStairs = g.map.cells[g.hero.at] == Dungeon.STAIRS
  Pad.draw(pad and pad.dir, onStairs and "DOWN" or "WAIT")
  local q, on = exploreRect, auto and auto.explore
  love.graphics.setColor(0, 0, 0, 0.10)
  love.graphics.rectangle("fill", q.x, q.y + 2, q.w, q.h, 8)
  love.graphics.setColor(on and Ui.C.accent or Ui.C.white)
  love.graphics.rectangle("fill", q.x, q.y, q.w, q.h, 8)
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("line", q.x + 0.5, q.y + 0.5, q.w - 1, q.h - 1, 8)
  Ui.text(on and "STOP" or "EXPLORE", q.x, q.y + q.h / 2 - 9, on and Ui.C.white or Ui.C.ink, Fonts.small, "center", q.w)
end

function M.draw()
  local chips = { { mode == "demo" and "DEMO" or S.LEVELS[levelIdx].name, true } }
  if mode ~= "demo" and not Platform.touch then
    chips[#chips + 1] = { "EXPLORE", auto and auto.explore or false }
    chips[#chips + 1] = { "WAIT", false }
  end
  chips[#chips + 1] = { "PAUSE", paused }
  Ui.header("DELVE", chips, string.format("FLOOR %d · %d POINTS", g.depth, Logic.score(g)), not g.over and not paused)
  Ui.panel()
  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)
  local v = view()
  local lay = layout(v)
  Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
  Arrange.push(lay, "right"); drawRight(); Arrange.pop()
  Arrange.push(lay, "board"); drawBoard(v); Arrange.pop()
  if touchPad() and not g.over then drawTouch() end
  love.graphics.pop()
  if paused then Pause.draw(string.format("DELVE · FLOOR %d · DUNGEON %d", g.depth, g.seed)) end

  local onStairs = g.map.cells[g.hero.at] == Dungeon.STAIRS
  local keys
  if mode == "demo" then keys = { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "ARROWS", "MOVE" }, onStairs and { "ENTER", "GO DOWN" } or { "SPACE", "WAIT" },
             { "E", "EXPLORE" }, { "1-" .. Logic.bagSize(g), "USE" }, { "ESC", "MENU" } }
  end
  Ui.footer({
    { g.depth / S.FLOORS, "ink", "FLR", g.depth .. "/" .. S.FLOORS },
    { g.hero.hp / g.hero.max, "mid", "HP", string.format("%02d", g.hero.hp) },
    { math.min(1, #g.bag / Logic.bagSize(g)), "white", "BAG", #g.bag .. "/" .. Logic.bagSize(g) },
    Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "GO THERE" }, { "SWIPE", "STEP" } } or nil)
end

-- ---------------------------------------------------------
-- Tastiera
-- ---------------------------------------------------------
function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if paused then togglePause()
    elseif Platform.touch and mode ~= "demo" and not g.over then togglePause()
    else toMenu() end
    return
  end
  if key == "p" then togglePause() return end
  if paused then pauseAction(Pause.keypressed(key)) return end
  if mode == "demo" then return end
  local enter = key == "return" or key == "kpenter"
  if g.over then
    if (enter or key == "space") and overTime > S.OVER_TIME then restart() end
    return
  end
  if g.choice then
    local n = tonumber(key)
    if n and g.choice[n] then act({ type = "perk", pick = n })
    elseif DIRKEYS[key] == UP then perkSel = (perkSel - 2) % #g.choice + 1; Sfx.play("move")
    elseif DIRKEYS[key] == DOWN then perkSel = perkSel % #g.choice + 1; Sfx.play("move")
    elseif enter then act({ type = "perk", pick = perkSel }) end
    return
  end
  if key == "e" then explore() return end
  auto = nil
  if key == "space" then act({ type = "wait" }) return end
  if enter then
    if not act({ type = "descend" }) then Ui.toast("NO STAIRS HERE", 1.4); Sfx.play("nope") end
    return
  end
  local n = tonumber(key)
  if n then useSlot(n) return end
  local dir = DIRKEYS[key]
  if dir then
    stepOn(dir)
    held, heldT = { key = key, dir = dir }, 0
  end
end

-- ---------------------------------------------------------
-- Mouse e dita
-- ---------------------------------------------------------
local function rectAt(rects, x, y)
  for i, r in ipairs(rects) do
    if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then return i end
  end
end

function M.mousepressed(x, y, button, istouch)
  if button ~= 1 then return end
  local chip = Ui.chipTextAt(x, y)
  if chip == "PAUSE" then togglePause() return end
  if paused then pauseAction(Pause.mousepressed(x, y)) return end
  if mode == "demo" then return end
  if g.over then
    if overTime > S.OVER_TIME then restart() end
    return
  end
  local lay = layout()
  if g.choice then
    local bx, by = Arrange.toBoard(lay, x - L.FIELD_X, y - L.FIELD_Y)
    local i = rectAt(perkRects, bx, by)
    if i then
      if Ui.firstTap(istouch, i, perkSel) then perkSel = i else act({ type = "perk", pick = i }) end
    end
    return
  end
  if chip == "EXPLORE" then explore() return end
  local exploring = auto and auto.explore
  auto = nil
  if chip == "WAIT" then act({ type = "wait" }) return end
  if touchPad() then
    local px, py, q = x - L.FIELD_X, y - L.FIELD_Y, exploreRect
    if px >= q.x and px < q.x + q.w and py >= q.y - 4 and py < q.y + q.h + 4 then
      if exploring then Sfx.play("move") else explore() end
      return
    end
    local dir = Pad.at(px, py)
    if dir then
      pad = { dir = dir, t = 0 }
      if dir == "mid" then waitOrDescend() else stepOn(dir) end
      return
    end
  end
  -- la borsa: primo tocco (o clic) legge, secondo usa
  local k = lay.right.k or 1
  local i = rectAt(slotRects, (x - L.FIELD_X - lay.right.x) / k, (y - L.FIELD_Y - lay.right.y) / k)
  if i and g.bag[i] then
    if slotSel == i then useSlot(i) else slotSel = i; Sfx.play("move") end
    return
  end
  slotSel = nil
  swipe = { x = x, y = y, x0 = x, y0 = y }
end

return M
