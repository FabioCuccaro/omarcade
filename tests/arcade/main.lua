-- =========================================================
-- tests/arcade – prova automatica dei giochi d'azione fatti su
-- core/arcade.lua: la demo gioca a lungo senza errori, fa punti,
-- avanza, e le regole di base tengono.
-- Avvio dalla cartella della repo:  love tests/arcade
-- =========================================================
package.path = "./game/?.lua;" .. package.path

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local gen = love.math.newRandomGenerator(5)
  local function rnd(a, b) if a then return gen:random(a, b) end return gen:random() end
  local DT = 1 / 60

  -- La demo gioca per `seconds`; restituisce il punteggio e lo stage più alti
  local function play(id, level, seconds)
    local Logic = require("games." .. id .. ".logic")
    local g = Logic.new(level, rnd)
    local best, stage, games = 0, 1, 1
    for _ = 1, seconds * 60 do
      local input = { hit = {} }
      Logic.bot(g, input)
      Logic.step(g, DT, input, {})
      best, stage = math.max(best, g.score), math.max(stage, g.stage)
      if g.over then g, games = Logic.new(level, rnd), games + 1 end
    end
    print(string.format("%-10s level %d: best %d, stage %d, games %d", id, level, best, stage, games))
    return best, stage, games
  end

  -- minimo richiesto: { punti, stage } al livello NORMAL
  local WANT = {
    skyguard = { 500, 2 }, touchdown = { 150, 2 }, skyhop = { 600, 1 },
    crawler = { 500, 2 }, fuse = { 800, 1 }, burrow = { 800, 1 }, trails = { 500, 2 }, pinball = { 2000, 1 },
  }
  for id, want in pairs(WANT) do
    for level = 1, 3 do
      local best, stage = play(id, level, 180)
      if level == 2 then check(best >= want[1] and stage >= want[2], id .. ": la demo va poco avanti") end
    end
  end

  -- Le regole che la demo non mette alla prova di sicuro
  do
    local L = require("games.touchdown.logic")
    local g = L.new(2, rnd)
    local pad = g.pads[1]
    g.ship = { x = pad.x + pad.w / 2, y = pad.y - L.S.R - 0.1, vx = 0, vy = 90, a = 0 }
    L.step(g, DT, { hit = {} }, {})
    check(g.state == "crash" and g.ships == L.S.SHIPS - 1, "touchdown: troppo veloce = schianto")
  end
  do
    local L = require("games.fuse.logic")
    local g = L.new(2, rnd)
    g.enemies, g.crates[g.exit] = {}, nil
    local x, y = g.exit % 100, math.floor(g.exit / 100)
    g.p = { x = x, y = y, fx = x, fy = y, t = 1, face = { 0, 1 } }
    L.step(g, DT, { hit = {} }, {})
    check(g.clearT, "fuse: sull'uscita aperta si finisce lo schema")
    for _ = 1, 200 do L.step(g, DT, { hit = {} }, {}) end
    check(g.stage == 2, "fuse: e si passa al successivo")
    g.bombs = {}
    L.drop(g, {})
    for _ = 1, 150 do L.step(g, DT, { hit = {} }, {}) end
    check(g.lives == L.S.LIVES - 1, "fuse: la propria fiamma brucia")
  end

  -- Flipper: la palla non attraversa mai i muri
  do
    local L = require("games.pinball.logic")
    local g, out = L.new(2, rnd), 0
    for _ = 1, 60 * 240 do
      local input = { hit = {} }
      L.bot(g, input)
      L.step(g, DT, input, {})
      local b = g.ball
      if b.x < 6 or b.x > 234 or b.y < 5 then out = out + 1 end
      if g.over then g = L.new(2, rnd) end
    end
    check(out == 0, "pinball: palla fuori dal tavolo " .. out .. " volte")
  end

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
