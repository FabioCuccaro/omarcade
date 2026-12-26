-- =========================================================
-- tests/burst – prova automatica delle regole di Burst
-- Controlla che: le vicine siano reciproche; i round nascano appesi e
-- senza bolle in aria; tre uguali scoppino e chi perde l'appiglio cada;
-- la strada del tiro rimbalzi e finisca sempre in una cella libera con
-- un appiglio; la pressa scenda dopo i tiri a vuoto e la linea chiuda la
-- partita; la bomba arrivi e funzioni; la demo finisca i round; e che
-- mirare, annullare e scambiare col dito facciano la cosa giusta.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/burst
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

local Logic = require("games.burst.logic")
local S     = require("games.burst.settings")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local gen = love.math.newRandomGenerator(11)
  local function rng() return gen:random() end
  local DT = 1 / 60
  -- Un campo disegnato a mano: una stringa per fila, "." = vuoto
  local function board(...)
    local g = Logic.newGame(2, rng)
    g.grid = {}
    for r, line in ipairs({ ... }) do
      g.grid[r] = {}
      for c = 1, #line do
        local k = tonumber(line:sub(c, c))
        if k then g.grid[r][c] = { k = k } end
      end
    end
    return g
  end
  local function fire(g, angle)
    local ev = {}
    g.angle = angle
    Logic.shoot(g, ev)
    while g.phase == "fly" do Logic.update(g, DT, rng, ev) end
    local named = {}
    for _, e in ipairs(ev) do named[e[1]] = e end
    return named
  end

  -- 1) L'alveare
  for r = 1, 5 do
    for c = 1, Logic.cols(r) do
      for _, n in ipairs(Logic.neighbors(r, c)) do
        local back = false
        for _, m in ipairs(Logic.neighbors(n[1], n[2])) do back = back or (m[1] == r and m[2] == c) end
        local ax, ay = Logic.pos({ drop = 0 }, r, c)
        local bx, by = Logic.pos({ drop = 0 }, n[1], n[2])
        local d = math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
        check(back and math.abs(d - S.D) < 0.2, string.format("vicine: %d,%d e %d,%d", r, c, n[1], n[2]))
      end
    end
  end

  -- 2) I round: niente bolle in aria, spazio per giocare
  for level = 1, #S.LEVELS do
    for round = 1, 14 do
      local g = Logic.newGame(level, rng, round)
      check(#Logic.loose(g) == 0 and Logic.count(g) >= 15 and Logic.lowest(g) <= S.LAST_ROWS,
        "round " .. round .. " ben fatto")
    end
  end

  -- 3) Scoppi e cadute
  local g = board("....11....", "....2....", "....3.....")
  g.cur = 1
  -- la quarta in fila 1: si mira dritto alla colonna 7
  local x = Logic.pos(g, 1, 7)
  local ev = fire(g, math.atan2(x - S.GUN_X, S.GUN_Y - S.R))
  check(ev.pop and #ev.pop[2] == 3, "tre uguali scoppiano")
  check(ev.drop and #ev.drop[2] == 2 and ev.drop[3] == 2 * 2 * S.DROP_POINTS, "e quelle appese sotto cadono")
  check(ev.clear and g.phase == "clear", "campo vuoto: round finito")
  g = board("....12....")
  g.cur = 1
  ev = fire(g, 0)
  check(ev.stick and g.misses == 1 and Logic.count(g) == 3, "due uguali non bastano: tiro a vuoto")

  -- 4) La strada del tiro
  local bounced = 0
  for i = 1, 400 do
    local h = Logic.newGame(i % 3 + 1, rng, i % 12 + 1)
    h.drop = i % 3
    local a = (rng() * 2 - 1) * S.MAX_ANGLE
    local path = Logic.trace(h, a)
    local held = path.r == 1
    for _, n in ipairs(path.r and Logic.neighbors(path.r, path.c) or {}) do held = held or Logic.get(h, n[1], n[2]) ~= nil end
    check(path.r and not Logic.get(h, path.r, path.c) and held, "arrivo in una cella libera con un appiglio")
    if #path.points > 4 then bounced = bounced + 1 end
    for k = 1, #path.points, 2 do
      check(path.points[k] >= S.R - 0.01 and path.points[k] <= S.FIELD_W - S.R + 0.01, "la strada resta tra i lati")
    end
  end
  check(bounced > 100, "i lati fanno rimbalzare")

  -- 5) La pressa e la linea
  g = board("1212121212")
  local pressed = 0
  for i = 1, S.LEVELS[2].misses do
    g.cur = 3 + i % 2
    if fire(g, (i - 3) * 0.3).press then pressed = pressed + 1 end
  end
  check(pressed == 1 and g.drop == 1 and g.misses == 0, "dopo i tiri a vuoto la pressa scende di una fila")
  g = board("1212121212")
  g.drop = S.MAX_ROWS - 1
  g.cur = 3
  check(fire(g, 0).over and g.phase == "over", "oltre la linea è finita")

  -- 6) La bomba, e lo scambio
  g = board("1212121212", "121212121")
  g.streak = S.STREAK - 1
  g.grid[3] = { [5] = { k = 1 }, [6] = { k = 1 } }
  g.cur = 1
  ev = fire(g, 0)
  check(ev.pop and ev.bomb and g.cur == Logic.BOMB, "tanti scoppi di fila: bomba")
  check(not Logic.swap(g), "la bomba non si scambia")
  local before = Logic.count(g)
  ev = fire(g, 0)
  check(ev.blast and Logic.count(g) < before - 2, "la bomba porta via quelle attorno")
  g.cur, g.next = 1, 2
  check(Logic.swap(g) and g.cur == 2 and g.next == 1, "lo scambio")

  -- 7) La demo finisce i primi round
  for level = 1, #S.LEVELS do
    local h = Logic.newGame(level, rng)
    local shots = 0
    while h.round <= 4 and h.phase ~= "over" and shots < 300 do
      if h.phase == "aim" then
        local a, _, change = Logic.bestShot(h)
        if change then Logic.swap(h) end
        h.angle = a
        Logic.shoot(h, {})
        shots = shots + 1
      end
      Logic.update(h, DT, rng)
    end
    check(h.round == 5, S.LEVELS[level].name .. ": la demo arriva solo al round " .. h.round)
  end

  -- 8) Il dito, sullo stato vero
  local Screen, Platform, SM = require("core.screen"), require("core.platform"), require("core.state_manager")
  local L, Arrange = require("core.layout"), require("core.arrange")
  Platform.fakePhone()
  Screen.update()
  local Play = require("games.burst.states.play")
  local touches = {}
  Screen.touches = function() return touches end
  local function step(n) for _ = 1, n or 1 do Play.update(DT) end end
  SM.switch(Play, { mode = "play", level = 2 })
  Screen.update()
  -- dal campo allo schermo (il contrario di toField)
  local rect = { x = (880 - S.FIELD_W) / 2, y = 8, w = S.FIELD_W, h = S.FIELD_H }
  local lay = Arrange.layout(rect, 152)
  local function at(id, bx, by)
    return { id = id, x = L.FIELD_X + lay.bx + bx * lay.zoom, y = L.FIELD_Y + lay.by + by * lay.zoom }
  end
  local p = Play.game()
  touches = { at(1, S.GUN_X + 100, S.GUN_Y - 100) }; step(2)
  check(math.abs(p.angle - math.pi / 4) < 0.01 and p.phase == "aim", "trascinando si mira e non si spara")
  touches = { at(1, S.GUN_X + 100, S.GUN_Y + 5) }; step(2); touches = {}; step(2)
  check(p.phase == "aim" and p.shots == 0, "tornando giù il tiro si annulla")
  p.cur, p.next = 1, 2
  touches = { at(2, S.GUN_X, S.GUN_Y) }; step(2); touches = {}; step(2)
  check(p.cur == 2 and p.next == 1 and p.shots == 0, "un tocco sul lanciatore scambia")
  touches = { at(3, S.GUN_X, 100) }; step(2); touches = {}; step(2)
  check(p.shots == 1 and p.phase == "fly", "alzando il dito si spara")

  -- 9) Il mouse
  Platform.touch = false
  SM.switch(Play, { mode = "play", level = 2 })
  p = Play.game()
  p.cur, p.next = 1, 2
  local q = at(0, S.GUN_X - 100, S.GUN_Y - 100)
  Play.mousepressed(q.x, q.y, 2, false)
  check(p.cur == 2 and p.phase == "aim", "tasto destro: scambia")
  Play.mousepressed(q.x, q.y, 1, false)
  check(p.phase == "fly" and math.abs(p.angle + math.pi / 4) < 0.01, "clic: spara verso il puntatore")

  print(ok and "BURST OK" or "BURST FAIL")
  love.event.quit(ok and 0 or 1)
end
