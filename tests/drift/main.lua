-- =========================================================
-- tests/drift – prova automatica delle regole di Drift
-- Controlla che: girarsi non cambi la direzione in cui si va (inerzia);
-- chi esce da un lato rientri dall'altro e le distanze passino dal bordo;
-- un colpo veloce non salti una roccia piccola; le rocce si dividano in
-- due e il minerale non si perda; i cristalli facciano salire catena e
-- carica, e la catena riparta se uno si spegne; l'onda spinga via, rompa
-- le piccole e si scarichi; il ladro rubi e, colpito, restituisca; un urto
-- tolga una navetta e a zero sia finita; le ondate crescano; le rocce non
-- nascano addosso alla navetta; e che la demo giochi davvero (anche con i
-- soli tasti destra/sinistra), meglio di chi sta fermo a sparare.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/drift
package.path = "./game/?.lua;" .. package.path
local Logic = require("games.drift.logic")
local S     = require("games.drift.settings")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local gen = love.math.newRandomGenerator(11)
  local function rng() return gen:random() end
  local DT = 1 / 60
  local function near(a, b, e) return math.abs(a - b) < (e or 1e-6) end
  local function has(ev, name)
    for _, e in ipairs(ev) do if e[1] == name then return e end end
    return nil
  end
  -- Una partita con una sola roccia ferma, lontana da tutto
  local function quiet()
    local g = Logic.newGame(2, rng)
    g.rocks, g.raiderT, g.ship.safe = {}, 1e9, 0
    local far = Logic.newRock(g, 3, 40, 40, 0, 0, rng)
    far.vx, far.vy = 0, 0
    return g
  end
  local function put(g, size, x, y, ore)
    local r = Logic.newRock(g, size, x, y, 0, ore, rng)
    r.vx, r.vy = 0, 0
    return r
  end

  -- 1) L'inerzia
  local g = quiet()
  g.ship.a = 0
  for _ = 1, 30 do Logic.update(g, DT, { thrust = true }, rng) end
  local v = g.ship.vx
  check(v > 60 and near(g.ship.vy, 0), "il motore spinge dove guarda la prua")
  Logic.update(g, DT, { turn = 1 }, rng)
  check(g.ship.a > 0 and near(g.ship.vy, 0) and g.ship.vx > v * 0.98, "girarsi non cambia la velocità")
  for _ = 1, 600 do Logic.update(g, DT, { heading = 0, thrust = true }, rng) end
  check(g.ship.vx <= S.MAX_SPEED + 0.01, "velocità massima")

  -- 2) Il bordo
  local dx, dy = Logic.delta(5, 5, S.FIELD_W - 5, S.FIELD_H - 5)
  check(near(dx, -10) and near(dy, -10), "la distanza passa dal bordo")
  g = quiet()
  g.ship.x, g.ship.vx = S.FIELD_W - 1, 100
  Logic.update(g, DT, {}, rng)
  check(g.ship.x < 5, "si rientra dall'altro lato")

  -- 3) Il colpo veloce contro la roccia piccola, anche oltre il bordo
  check(Logic.sweep({ x = 100, y = 100, vx = 6000, vy = 0 }, { x = 150, y = 100, vx = 0, vy = 0 }, 9, DT), "non salta la roccia")
  check(Logic.sweep({ x = S.FIELD_W - 10, y = 100, vx = 3000, vy = 0 }, { x = 15, y = 100, vx = 0, vy = 0 }, 9, DT), "nemmeno sul bordo")
  check(not Logic.sweep({ x = 100, y = 100, vx = 6000, vy = 0 }, { x = 150, y = 112, vx = 0, vy = 0 }, 9, DT), "se passa accanto non prende")

  -- 4) Le rocce si dividono e il minerale non si perde
  g = quiet()
  put(g, 3, 300, 170, 2)
  local ev = {}
  Logic.breakRock(g, 2, ev, rng)
  check(#g.rocks == 3 and g.rocks[2].size == 2 and g.rocks[3].size == 2, "una grande = due medie")
  check(g.rocks[2].ore + g.rocks[3].ore == 2 and g.score == 20, "minerale diviso, 20 punti")
  while #g.rocks > 1 do Logic.breakRock(g, 2, ev, rng) end
  check(#g.gems == 2 and g.score == 20 + 2 * 50 + 4 * 100, "due cristalli, 520 punti in tutto")

  -- 5) Catena e carica
  g = quiet()
  local function gem(life) g.gems[#g.gems + 1] = { x = g.ship.x, y = g.ship.y, vx = 0, vy = 0, t = life or 5 } end
  gem(); ev = Logic.update(g, DT, {}, rng)
  check(has(ev, "gem") and g.score == 50 and g.chain == 2 and g.charge == 1, "primo cristallo 50")
  gem(); Logic.update(g, DT, {}, rng)
  check(g.score == 150, "il secondo vale il doppio")
  g.gems[1] = { x = 40, y = 300, vx = 0, vy = 0, t = 0.001 }
  ev = Logic.update(g, DT, {}, rng)
  check(has(ev, "lost") and g.chain == 1 and g.charge == 2, "uno spento: catena a 1, carica intatta")
  ev = Logic.update(g, DT, { pulse = true }, rng)
  check(not has(ev, "pulse"), "a metà carica l'onda non parte")

  -- 6) L'onda
  g.charge = S.PULSE_COST
  local small, big, out = put(g, 1, g.ship.x + 60, g.ship.y), put(g, 3, g.ship.x - 80, g.ship.y), put(g, 3, g.ship.x + 230, g.ship.y)
  Logic.update(g, DT, { pulse = true }, rng)
  for _ = 1, 30 do Logic.update(g, DT, {}, rng) end
  local left = {}
  for _, r in ipairs(g.rocks) do left[r] = true end
  check(g.charge == 0 and not g.pulse, "onda scarica e finita")
  check(not left[small] and left[big] and big.vx < -50, "la piccola si rompe, la grande vola via")
  check(out.vx == 0, "fuori dal raggio non succede nulla")

  -- 7) Il ladro
  g = quiet()
  g.raider = { x = 400, y = 100, vx = 0, vy = 0, dir = 1, t = 0, shotT = 1e9, loot = 0 }
  g.gems[1] = { x = 440, y = 100, vx = 0, vy = 0, t = 6 }
  for _ = 1, 90 do Logic.update(g, DT, {}, rng) end
  check(g.raider and g.raider.loot == 1 and #g.gems == 0, "ruba il cristallo")
  g.shots[1] = { x = g.raider.x, y = g.raider.y, vx = 0, vy = 0, t = 1 }
  ev = Logic.update(g, DT, {}, rng)
  check(has(ev, "raider") and not g.raider and #g.gems == 1 and g.score == S.RAIDER_POINTS, "colpito, lo restituisce")

  -- 8) Gli urti
  g = quiet()
  put(g, 3, g.ship.x, g.ship.y)
  g.ship.safe = 1
  Logic.update(g, DT, {}, rng)
  check(g.phase == "play", "appena rientrata è protetta")
  g.ship.safe = 0
  ev = Logic.update(g, DT, {}, rng)
  check(has(ev, "dead") and g.lives == S.LIVES - 1 and g.phase == "dead", "l'urto toglie una navetta")
  g.lives, g.timer = 0, S.DEAD_TIME
  ev = Logic.update(g, DT, {}, rng)
  check(has(ev, "over") and g.phase == "over", "a zero è finita")

  -- 9) Navette in più: una per ogni soglia
  g = quiet()
  g.score = S.EXTRA_EVERY - 10
  put(g, 3, 300, 170)
  Logic.breakRock(g, 2, {}, rng)
  check(g.lives == S.LIVES + 1 and g.nextExtra == 2 * S.EXTRA_EVERY, "navetta in più")

  -- 10) Le ondate
  g = quiet()
  g.rocks = {}
  ev = Logic.update(g, DT, {}, rng)
  check(has(ev, "clear"), "senza rocce l'ondata è finita")
  for _ = 1, 60 * 3 do Logic.update(g, DT, {}, rng) end
  check(g.wave == 2 and #g.rocks >= Logic.rocksInWave(2), "arriva la seconda")
  check(Logic.rocksInWave(100) == S.MAX_ROCKS, "c'è un massimo")
  for _ = 1, 50 do
    g = Logic.newGame(3, rng)
    for _, r in ipairs(g.rocks) do
      local ax, ay = Logic.delta(r.x, r.y, g.ship.x, g.ship.y)
      check(ax * ax + ay * ay >= S.CLEAR_OF_SHIP ^ 2 * 0.99, "roccia nata addosso")
    end
  end

  -- 11) Il campo in piedi, e il telefono girato a metà partita
  g = quiet()
  put(g, 2, 500, 300)
  local ax, ay = Logic.delta(g.ship.x, g.ship.y, 500, 300)
  Logic.turnWorld(g, true)
  local w, h = Logic.field()
  check(w == S.FIELD_H and h == S.FIELD_W, "campo in piedi")
  local bx, by = Logic.delta(g.ship.x, g.ship.y, g.rocks[2].x, g.rocks[2].y)
  check(near(ax * ax + ay * ay, bx * bx + by * by, 0.001), "stesse distanze dopo la rotazione")
  check(g.rocks[2].x >= 0 and g.rocks[2].x <= w and g.rocks[2].y >= 0 and g.rocks[2].y <= h, "tutto dentro")
  local tall = Logic.newGame(2, rng)
  for _ = 1, 60 * 30 do Logic.update(tall, DT, Logic.demoInput(tall), rng) end
  check(tall.score > 500, "si gioca anche in piedi")
  Logic.setField(false)

  -- 12) Partite intere: la demo, la demo con i soli tasti, e chi sta fermo
  local function match(opts, keys)
    local m = Logic.newGame(2, rng)
    for _ = 1, 60 * 240 do
      local input = Logic.demoInput(m, opts)
      if keys and input.heading then
        local d = Logic.angleTo(m.ship.a, input.heading)
        input.turn = math.abs(d) < 0.05 and 0 or (d > 0 and 1 or -1)
        input.heading = nil
      end
      Logic.update(m, DT, input, rng)
      check(m.ship.x == m.ship.x and m.ship.x >= 0 and m.ship.x < S.FIELD_W, "navetta nel campo")
      if m.phase == "over" then break end
    end
    return m.score
  end
  local demo, keys, still = 0, 0, 0
  for _ = 1, 4 do
    demo, keys, still = demo + match({}) / 4, keys + match({}, true) / 4, still + match({ still = true }) / 4
  end
  print(string.format("punti medi in 4 minuti: demo %d, solo tasti %d, ferma %d", demo, keys, still))
  check(demo > 8000 and keys > 8000, "la demo gioca davvero")
  check(demo > still, "muoversi rende più che stare fermi")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
