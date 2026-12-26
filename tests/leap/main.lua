-- =========================================================
-- tests/leap – prova automatica delle regole di Leap
-- Controlla che: ogni percorso, a ogni velocità, si possa attraversare
-- (lo fa la demo, senza perdere una rana); auto, acqua, fauci, corrente e
-- tempo tolgano una vita; i tronchi portino la rana con sé; tane,
-- lucciola e piccolo diano i punti giusti; e che tocco, swipe e due
-- pollici insieme facciano saltare dalla parte giusta.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/leap
package.path = "./game/?.lua;" .. package.path
-- I font stanno in game/assets: la cartella del test non li vede,
-- quindi li leggiamo dal disco e li passiamo a LÖVE come FileData
local realNew = love.filesystem.newFileData
love.filesystem.newFileData = function(path, ...)
  local f = io.open("game/" .. path, "rb")
  if f then
    local data = f:read("*a"); f:close()
    return realNew(data, path)
  end
  return realNew(path, ...)
end

local Logic = require("games.leap.logic")
local S     = require("games.leap.settings")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local gen = love.math.newRandomGenerator(11)
  local function rng() return gen:random() end
  local DT = 1 / 60
  local function near(a, b) return math.abs(a - b) < 1e-6 end
  local function run(g, dir, frames)
    local all = {}
    for k = 1, frames or 9 do
      for _, e in ipairs(Logic.update(g, DT, { dir = k == 1 and dir or nil }, rng)) do all[e[1]] = e end
    end
    return all
  end
  local function put(g, x, row) g.frog.x, g.frog.row, g.frog.hop, g.frog.best = x, row, nil, row end
  -- Un campo senza niente in giro; poi si aggiunge quello che serve
  local function empty()
    local g = Logic.newGame(2)
    for _, lane in pairs(g.lanes) do lane.items, lane.v = {}, 0 end
    return g
  end
  -- (con v = 0 un oggetto con x = S.PAD + n comincia alla casella n)
  local function item(g, row, kind, at, len)
    table.insert(g.lanes[row].items, { kind = kind, x = S.PAD + at, len = len })
  end

  -- 1) I percorsi: posizioni valide, e si attraversano tutti
  for i, stage in ipairs(S.STAGES) do
    check(#stage.river == 5 and #stage.road == 5, "percorso " .. i .. ": cinque righe di fiume e cinque di strada")
  end
  for speed = 1, #S.SPEEDS do
    local g = Logic.newGame(speed)
    local dead, frames, last = 0, 0, #S.STAGES * 2
    while g.stage <= last and g.phase ~= "over" and frames < 60 * 60 * 15 do
      frames = frames + 1
      for _, e in ipairs(Logic.update(g, DT, { dir = Logic.demoInput(g, rng) }, rng)) do
        if e[1] == "dead" then dead = dead + 1 end
      end
    end
    check(g.stage == last + 1 and dead == 0, string.format("%s: percorsi attraversati %d su %d, rane perse %d",
      S.SPEEDS[speed].name, g.stage - 1, last, dead))
  end

  -- 2) Il salto
  local g = empty()
  local ev = run(g, "up", 8)
  check(g.frog.row == 12 and not g.frog.hop and ev.land, "un salto dura 8 passi e porta avanti di una riga")
  check(g.score == S.ROW_POINTS, "una riga nuova dà punti")
  run(g, "down"); run(g, "up")
  check(g.score == S.ROW_POINTS, "la stessa riga non li dà due volte")
  put(g, 0.5, 13)
  check(run(g, "left").bonk and near(g.frog.x, 0.5), "a terra non si esce dal campo")
  Logic.update(g, DT, { dir = "up" }, rng)
  Logic.update(g, DT, { dir = "right" }, rng)
  run(g, nil, 20)
  check(g.frog.row == 12 and near(g.frog.x, 1.5), "un salto chiesto in volo si fa appena atterrati")

  -- 3) La strada
  g = empty(); item(g, 12, "car", 7, 1.4)
  check(run(g, "up").dead and g.lives == S.LIVES - 1, "saltare su un'auto toglie una vita")
  run(g, nil, 70)
  check(g.phase == "play" and g.frog.row == S.START_ROW, "poi si riparte dal prato")

  -- 4) Il fiume
  g = empty(); put(g, 7.5, 7)
  ev = run(g, "up")
  check(ev.dead and ev.dead[2] == "water", "senza tronco si finisce in acqua")
  g = empty(); put(g, 7.5, 7); item(g, 6, "log", 6, 4); g.lanes[6].v = 1
  run(g, "up", 8)
  local x = g.frog.x
  run(g, nil, 60)
  check(g.phase == "play" and near(g.frog.x, x + 1), "il tronco porta la rana con sé")
  ev = run(g, nil, 60 * 9)
  check(ev.dead and ev.dead[2] == "edge", "restarci sopra fino al bordo la porta via")
  g = empty(); put(g, 7.5, 7); item(g, 6, "gator", 7, 4); g.lanes[6].v = -1e-9
  ev = run(g, "up")
  check(ev.dead and ev.dead[2] == "jaws", "sulle fauci del coccodrillo no")
  g = empty(); put(g, 9.5, 7); item(g, 6, "gator", 7, 4); g.lanes[6].v = -1e-9
  check(not run(g, "up").dead, "sulla schiena sì")
  g = empty(); put(g, 7.5, 7); item(g, 6, "turtle", 6, 3); g.lanes[6].items[1].dive = 0
  check(not run(g, "up").dead, "le tartarughe a galla reggono")
  ev = run(g, nil, 60 * 5)
  check(ev.dead and ev.dead[2] == "water", "quando si immergono no")

  -- 5) Le tane
  g = empty(); put(g, 3, 2); item(g, 2, "log", 0, 15)
  check(run(g, "up", 4).bonk and g.frog.row == 2, "tra una tana e l'altra c'è la sponda")
  put(g, 4.9, 2); g.time = 20.5; g.score = 0; g.fly = { home = 2, t = 5 }; g.frog.baby = true
  ev = run(g, "up")
  check(ev.home and g.homes[2] and g.score == 10 + 50 + 200 + S.FLY_POINTS + S.BABY_POINTS,
    "tana: 50, più 10 al secondo, più lucciola e piccolo (" .. g.score .. ")")
  run(g, nil, 40); put(g, 4.5, 2)
  check(run(g, "up", 4).bonk, "una tana piena non si prende più")
  g.homes = { true, true, false, true, true }; put(g, 7.5, 2)
  ev = run(g, "up")
  check(ev.clear and g.phase == "clear", "la quinta rana finisce il percorso")
  run(g, nil, 120)
  check(g.stage == 2 and g.phase == "play", "e si passa al successivo")

  -- 6) Il tempo e la fine
  g = empty(); g.time, g.lives = 0.05, 1
  ev = run(g, nil, 90)
  check(ev.dead[2] == "time" and ev.over and g.phase == "over", "tempo scaduto con l'ultima vita: finita")

  -- 7) Le dita, sullo stato vero
  local Screen, Platform, SM = require("core.screen"), require("core.platform"), require("core.state_manager")
  Platform.fakePhone()
  Screen.update()
  local Play = require("games.leap.states.play")
  local touches = {}
  Screen.touches = function() return touches end
  local function step(n) for _ = 1, n or 1 do Play.update(DT) end end
  SM.switch(Play, { mode = "play", speed = 2 })
  Screen.update()
  local fx, fy, fw, fh = Screen.field()
  local cx, cy = fx + fw / 2, fy + fh / 2
  local function clearRoad() for _, lane in pairs(Play.game().lanes) do lane.items = {} end end
  clearRoad()
  touches = { { id = 1, x = cx, y = cy } }; step(3)
  check(Play.game().frog.row == 13, "dito appoggiato: ancora niente")
  touches = {}; step(9)
  check(Play.game().frog.row == 12, "tocco: un salto avanti")
  local x0 = Play.game().frog.x
  touches = { { id = 2, x = cx, y = cy } }; step()
  touches = { { id = 2, x = cx - 30, y = cy + 4 } }; step(10)
  check(near(Play.game().frog.x, x0 - 1), "swipe a sinistra: salta senza aspettare che il dito si alzi")
  touches = { { id = 2, x = cx - 120, y = cy } }; step(10); touches = {}; step(10)
  check(near(Play.game().frog.x, x0 - 1) and Play.game().frog.row == 12, "uno swipe = un salto solo")
  touches = { { id = 3, x = cx - 200, y = cy } }; step(2)
  touches = { { id = 3, x = cx - 200, y = cy }, { id = 4, x = cx + 200, y = cy } }; step(2)
  touches = { { id = 4, x = cx + 200, y = cy } }; step(9)
  touches = {}; step(9)
  check(Play.game().frog.row == 10, "due pollici: ognuno fa il suo salto")
  touches = { { id = 5, x = cx, y = fy - 20 } }; step(2); touches = {}; step(9)
  check(Play.game().frog.row == 10, "un tocco sulla barra in alto non fa saltare")

  -- 8) Il mouse: un clic salta verso il puntatore
  Platform.touch = false
  SM.switch(Play, { mode = "play", speed = 2 })
  clearRoad()
  Play.mousepressed(cx, fy + 5, 1, false); step(9)
  check(Play.game().frog.row == 12, "clic in alto: avanti")
  x0 = Play.game().frog.x
  Play.mousepressed(fx + fw - 5, fy + fh * 0.85, 1, false); step(9)
  check(near(Play.game().frog.x, x0 + 1), "clic a destra: a destra")

  print(ok and "LEAP OK" or "LEAP FAIL")
  love.event.quit(ok and 0 or 1)
end
