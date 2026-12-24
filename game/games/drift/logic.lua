-- =========================================================
-- games/drift/logic.lua – le regole di Drift, senza grafica
-- né suoni: nessuna chiamata a love.*
--
-- Il campo è S.FIELD_W x S.FIELD_H (y verso il basso) ed è "chiuso ad
-- anello": chi esce da un lato rientra dall'altro. Per questo le
-- distanze si misurano SEMPRE con M.delta, che sceglie la strada più
-- corta anche attraverso il bordo.
--
-- Lo stato:
--   ship    { x, y, vx, vy, a (angolo: 0 = destra), thrust, safe }
--   shots   { x, y, vx, vy, t }          i tuoi colpi
--   rocks   { x, y, vx, vy, size 1..3, r, a, spin, ore, shape }
--   gems    { x, y, vx, vy, t }          i cristalli liberi
--   raider  { x, y, vx, vy, t, ... , loot } o nil; bolts = i suoi colpi
--   pulse   { x, y, t, hit } o nil;  charge = cristalli per la prossima
--   phase   "play" | "dead" | "over"
--   score, lives, wave, chain (il prossimo cristallo vale GEM_POINTS x chain)
--
-- update(g, dt, input, rng) restituisce gli EVENTI del passo:
--   { "shot" } { "rock", rock } { "gem", punti, x, y } { "lost", x, y }
--   { "drop", x, y } { "ready" } { "pulse" } { "raider_on" }
--   { "bolt" } { "stolen", x, y } { "raider", x, y } { "dead", x, y }
--   { "extra" } { "clear" } { "wave" } { "over" }
-- input = { turn = -1..1, heading = angolo | nil, thrust, fire, pulse }
--
-- L'INERZIA sta in quattro righe (moveShip): il motore cambia la
-- velocità, la velocità cambia la posizione, e girarsi non cambia né
-- l'una né l'altra. Tutto il gioco nasce da lì.
-- =========================================================

local S = require("games.drift.settings")

local M = {}

local FW, FH = S.FIELD_W, S.FIELD_H   -- cambiano con M.setField
local PI, TAU = math.pi, 2 * math.pi
local sin, cos, sqrt, abs, max, min = math.sin, math.cos, math.sqrt, math.abs, math.max, math.min
local atan2 = math.atan2 or math.atan

-- Il campo in piedi (telefono in verticale) o sdraiato
function M.setField(tall)
  if tall then FW, FH = S.FIELD_H, S.FIELD_W else FW, FH = S.FIELD_W, S.FIELD_H end
end
function M.field() return FW, FH end

local function between(rng, a, b) return a + (b - a) * rng() end

-- Il vettore più corto da (ax, ay) a (bx, by), anche passando dal bordo
function M.delta(ax, ay, bx, by)
  local dx = (bx - ax + FW / 2) % FW - FW / 2
  local dy = (by - ay + FH / 2) % FH - FH / 2
  return dx, dy
end
local delta = M.delta

-- La differenza tra due angoli, tra -PI e PI
function M.angleTo(from, to) return (to - from + PI) % TAU - PI end
local angleTo = M.angleTo

local function move(o, dt)
  o.x, o.y = (o.x + o.vx * dt) % FW, (o.y + o.vy * dt) % FH
end

-- ---------------------------------------------------------
-- Urto "sul tratto": due cerchi che si muovono, visti uno dall'altro,
-- sono un punto che percorre un segmento e un cerchio fermo. Così un
-- colpo veloce non salta mai una roccia piccola tra un passo e l'altro.
-- (a e b sono nella posizione di INIZIO passo)
-- ---------------------------------------------------------
function M.sweep(a, b, r, dt)
  local dx, dy = delta(b.x, b.y, a.x, a.y)
  local vx, vy = (a.vx - b.vx) * dt, (a.vy - b.vy) * dt
  local vv = vx * vx + vy * vy
  local k = vv > 0 and max(0, min(1, -(dx * vx + dy * vy) / vv)) or 0
  local cx, cy = dx + vx * k, dy + vy * k
  return cx * cx + cy * cy <= r * r
end
local sweep = M.sweep

-- ---------------------------------------------------------
-- Rocce
-- ---------------------------------------------------------
local function rockSpeed(g, size, rng)
  local wave = min(S.MAX_SPEEDUP, 1 + S.WAVE_SPEEDUP * (g.wave - 1))
  local r = S.ROCK_SPEED[size]
  return between(rng, r[1], r[2]) * g.k * wave
end

function M.newRock(g, size, x, y, dir, ore, rng)
  local v = rockSpeed(g, size, rng)
  local rock = {
    x = x % FW, y = y % FH, vx = cos(dir) * v, vy = sin(dir) * v,
    size = size, r = S.ROCK_R[size], ore = ore or 0,
    a = rng() * TAU, spin = between(rng, -1.2, 1.2) / size, shape = {},
  }
  -- la forma: la distanza di ogni spigolo dal centro (1 = r)
  for k = 1, S.CORNERS[size] do rock.shape[k] = between(rng, 0.86, 1.14) end
  g.rocks[#g.rocks + 1] = rock
  return rock
end

function M.rocksInWave(wave) return min(S.MAX_ROCKS, S.FIRST_ROCKS + wave - 1) end

function M.buildWave(g, rng)
  local n = M.rocksInWave(g.wave)
  for k = 1, n do
    -- lontano dalla navetta: si riprova finché il posto va bene
    local x, y
    for _ = 1, 60 do
      x, y = rng() * FW, rng() * FH
      local dx, dy = delta(x, y, g.ship.x, g.ship.y)
      if dx * dx + dy * dy >= S.CLEAR_OF_SHIP ^ 2 then break end
    end
    M.newRock(g, 3, x, y, rng() * TAU, k % 2 == 1 and S.ORE or 0, rng)
  end
end

local function newShip(safe)
  return { x = FW / 2, y = FH / 2, vx = 0, vy = 0, a = -PI / 2, thrust = false, safe = safe or 0, turnT = 0 }
end

function M.newGame(speed, rng)
  local g = {
    speed = speed or S.DEFAULT_SPEED,
    score = 0, lives = S.LIVES, wave = 1, nextExtra = S.EXTRA_EVERY,
    chain = 1, bestChain = 1, charge = 0,
    ship = newShip(1), shots = {}, rocks = {}, gems = {}, bolts = {},
    raider = nil, raiderT = between(rng, S.RAIDER_TIME[1], S.RAIDER_TIME[2]),
    pulse = nil, shotT = 0, phase = "play", timer = 0, clearT = nil,
    fired = 0, hits = 0, caught = 0, dropped = 0, time = 0,
  }
  g.k = S.SPEEDS[g.speed].k
  M.buildWave(g, rng)
  return g
end

local function addScore(g, pts, ev)
  g.score = g.score + pts
  while g.score >= g.nextExtra do
    g.nextExtra = g.nextExtra + S.EXTRA_EVERY
    if g.lives < S.MAX_LIVES then
      g.lives = g.lives + 1
      ev[#ev + 1] = { "extra" }
    end
  end
end

local function dropGem(g, x, y, vx, vy, ev)
  g.gems[#g.gems + 1] = { x = x % FW, y = y % FH, vx = vx, vy = vy, t = S.GEM_LIFE }
  g.dropped = g.dropped + 1
  ev[#ev + 1] = { "drop", x, y }
end

-- Rompe la roccia numero i: due più piccole che si aprono a V, e il
-- minerale passa ai pezzi (dalle piccole esce il cristallo)
function M.breakRock(g, i, ev, rng)
  local rock = table.remove(g.rocks, i)
  addScore(g, S.ROCK_POINTS[rock.size], ev)
  ev[#ev + 1] = { "rock", rock }
  if rock.size > 1 then
    local dir = atan2(rock.vy, rock.vx)
    local ore1 = math.ceil(rock.ore / 2)
    for side = -1, 1, 2 do
      local a = dir + side * between(rng, 0.4, 1.3)
      M.newRock(g, rock.size - 1, rock.x + cos(a) * rock.r * 0.4, rock.y + sin(a) * rock.r * 0.4, a,
        side < 0 and ore1 or rock.ore - ore1, rng)
    end
  elseif rock.ore > 0 then
    dropGem(g, rock.x, rock.y, rock.vx * 0.3, rock.vy * 0.3, ev)
  end
end

-- ---------------------------------------------------------
-- La navetta
-- ---------------------------------------------------------
local function moveShip(g, input, dt)
  local s = g.ship
  s.safe = max(0, s.safe - dt)

  -- Girarsi: verso un angolo (mouse, dito) o a destra e sinistra (tasti)
  if input.heading then
    local d = angleTo(s.a, input.heading)
    s.a = s.a + max(-S.TURN * dt, min(S.TURN * dt, d))
  elseif input.turn and input.turn ~= 0 then
    s.turnT = min(S.TURN_EASE, s.turnT + dt)
    local ease = S.TURN_START + (1 - S.TURN_START) * s.turnT / S.TURN_EASE
    s.a = s.a + input.turn * S.TURN * ease * dt
  end
  if not input.turn or input.turn == 0 then s.turnT = 0 end
  s.a = s.a % TAU

  -- L'inerzia
  s.thrust = input.thrust and true or false
  if s.thrust then
    s.vx = s.vx + cos(s.a) * S.THRUST * dt
    s.vy = s.vy + sin(s.a) * S.THRUST * dt
  end
  local keep = math.exp(-S.DRAG * dt)
  s.vx, s.vy = s.vx * keep, s.vy * keep
  local v = sqrt(s.vx * s.vx + s.vy * s.vy)
  if v > S.MAX_SPEED then s.vx, s.vy = s.vx * S.MAX_SPEED / v, s.vy * S.MAX_SPEED / v end
end

local function kill(g, ev)
  g.lives = g.lives - 1
  g.phase, g.timer = "dead", 0
  g.chain, g.shots, g.pulse = 1, {}, nil
  g.ship.thrust = false
  ev[#ev + 1] = { "dead", g.ship.x, g.ship.y }
end

-- ---------------------------------------------------------
-- Il ladro: va verso il cristallo più vicino, se no attraversa il
-- campo; ogni tanto ti spara. Colpito, lascia tutto quello che ha preso.
-- Lui non passa dai bordi: entra da un lato e se ne va.
-- ---------------------------------------------------------
local function newRaider(g, rng)
  local side = rng() < 0.5 and -1 or 1
  g.raider = {
    x = side < 0 and -S.RAIDER_R or FW + S.RAIDER_R, y = between(rng, 50, FH - 50),
    vx = -side * S.RAIDER_SPEED, vy = 0, dir = -side, t = 0, shotT = 1.2, loot = 0,
  }
end

local function killRaider(g, ev, rng)
  local q = g.raider
  g.raider = nil
  g.raiderT = between(rng, S.RAIDER_TIME[1], S.RAIDER_TIME[2])
  addScore(g, S.RAIDER_POINTS, ev)
  ev[#ev + 1] = { "raider", q.x, q.y }
  for k = 1, q.loot do
    local a = TAU * k / q.loot
    dropGem(g, q.x + cos(a) * 8, q.y + sin(a) * 8, cos(a) * 18, sin(a) * 18, ev)
  end
end

local function moveRaider(g, dt, ev, rng)
  local q = g.raider
  if not q then
    if g.wave >= S.RAIDER_WAVE and #g.rocks > 0 then
      g.raiderT = g.raiderT - dt * (1 + 0.1 * (g.wave - S.RAIDER_WAVE))  -- sempre più spesso
      if g.raiderT <= 0 then
        newRaider(g, rng)
        ev[#ev + 1] = { "raider_on" }
      end
    end
    return
  end
  q.t = q.t + dt
  local leaving = q.t > S.RAIDER_STAY
  -- dove vuole andare
  local tx, ty = q.dir, 0.5 * sin(q.t * 1.3)
  if not leaving then
    local best = 1e9
    for _, gem in ipairs(g.gems) do
      local dx, dy = gem.x - q.x, gem.y - q.y
      local d = dx * dx + dy * dy
      if d < best then best, tx, ty = d, dx, dy end
    end
    -- senza cristalli gira al bordo invece di uscire
    if best == 1e9 then
      if q.x > FW - 40 then q.dir = -1 elseif q.x < 40 then q.dir = 1 end
      tx = q.dir
      if q.y < 30 then ty = 0.6 elseif q.y > FH - 30 then ty = -0.6 end
    end
  end
  local len = max(0.001, sqrt(tx * tx + ty * ty))
  local ease = 1 - math.exp(-3 * dt)
  q.vx = q.vx + (tx / len * S.RAIDER_SPEED - q.vx) * ease
  q.vy = q.vy + (ty / len * S.RAIDER_SPEED - q.vy) * ease
  q.x, q.y = q.x + q.vx * dt, q.y + q.vy * dt
  if leaving and (q.x < -20 or q.x > FW + 20 or q.y < -20 or q.y > FH + 20) then
    g.raider = nil
    g.raiderT = between(rng, S.RAIDER_TIME[1], S.RAIDER_TIME[2])
    return
  end

  -- ruba
  for k = #g.gems, 1, -1 do
    local gem = g.gems[k]
    if (gem.x - q.x) ^ 2 + (gem.y - q.y) ^ 2 < (S.RAIDER_R + S.GEM_R) ^ 2 then
      table.remove(g.gems, k)
      q.loot = q.loot + 1
      ev[#ev + 1] = { "stolen", gem.x, gem.y }
    end
  end

  -- spara
  q.shotT = q.shotT - dt
  if q.shotT <= 0 and g.phase == "play" and not leaving then
    q.shotT = S.RAIDER_EVERY / g.k
    local err = S.RAIDER_ERROR / (1 + 0.15 * (g.wave - S.RAIDER_WAVE))
    local a = atan2(g.ship.y - q.y, g.ship.x - q.x) + between(rng, -err, err)
    local v = S.RAIDER_SHOT * g.k
    g.bolts[#g.bolts + 1] = { x = q.x, y = q.y, vx = cos(a) * v, vy = sin(a) * v, t = S.RAIDER_SHOT_LIFE }
    ev[#ev + 1] = { "bolt" }
  end
end

-- ---------------------------------------------------------
-- L'onda: un cerchio che si allarga. Ogni cosa toccata una volta sola:
-- le rocce piccole si rompono, le altre (e il ladro) volano via
-- ---------------------------------------------------------
local function movePulse(g, dt, ev, rng)
  local p = g.pulse
  if not p then return end
  p.t = p.t + dt
  local r = S.PULSE_R * min(1, p.t / S.PULSE_TIME)
  local function away(o)
    local dx, dy = delta(p.x, p.y, o.x, o.y)
    local d = sqrt(dx * dx + dy * dy)
    if d > r + (o.r or 0) then return nil end
    if d < 0.01 then return 1, 0 end
    return dx / d, dy / d
  end
  for i = #g.rocks, 1, -1 do
    local rock = g.rocks[i]
    if not p.hit[rock] then
      local ux, uy = away(rock)
      if ux then
        p.hit[rock] = true
        rock.vx, rock.vy = ux * S.PULSE_PUSH, uy * S.PULSE_PUSH
        if rock.size == 1 then M.breakRock(g, i, ev, rng) end
      end
    end
  end
  for i = #g.bolts, 1, -1 do
    if away(g.bolts[i]) then table.remove(g.bolts, i) end
  end
  if g.raider and not p.hit[g.raider] then
    local ux, uy = away(g.raider)
    if ux then
      p.hit[g.raider] = true
      g.raider.vx, g.raider.vy = ux * 260, uy * 260
    end
  end
  if p.t >= S.PULSE_TIME then g.pulse = nil end
end

-- ---------------------------------------------------------
-- Un passo del gioco
-- ---------------------------------------------------------
function M.update(g, dt, input, rng)
  local ev = {}
  input = input or {}
  g.timer = g.timer + dt
  local s = g.ship
  local alive = g.phase == "play"

  if alive then
    g.time = g.time + dt
    moveShip(g, input, dt)
    g.shotT = max(0, g.shotT - dt)
    if input.fire and g.shotT <= 0 and #g.shots < S.MAX_SHOTS then
      local c, n = cos(s.a), sin(s.a)
      g.shots[#g.shots + 1] = { x = (s.x + c * 10) % FW, y = (s.y + n * 10) % FH,
        vx = s.vx + c * S.SHOT_SPEED, vy = s.vy + n * S.SHOT_SPEED, t = S.SHOT_LIFE }
      g.shotT = S.SHOT_EVERY
      g.fired = g.fired + 1
      ev[#ev + 1] = { "shot" }
    end
    if input.pulse and g.charge >= S.PULSE_COST and not g.pulse then
      g.charge = 0
      g.pulse = { x = s.x, y = s.y, t = 0, hit = {} }
      ev[#ev + 1] = { "pulse" }
    end
    movePulse(g, dt, ev, rng)
  end

  -- I tuoi colpi: prima gli urti (sul tratto), poi si muovono
  for k = #g.shots, 1, -1 do
    local b = g.shots[k]
    local hit = false
    for i = #g.rocks, 1, -1 do
      if sweep(b, g.rocks[i], g.rocks[i].r + 1, dt) then
        M.breakRock(g, i, ev, rng)
        hit = true
        break
      end
    end
    if not hit and g.raider and sweep(b, g.raider, S.RAIDER_R + 1, dt) then
      killRaider(g, ev, rng)
      hit = true
    end
    b.t = b.t - dt
    if hit then g.hits = g.hits + 1 end
    if hit or b.t <= 0 then table.remove(g.shots, k) else move(b, dt) end
  end

  -- La navetta si fa male? Rocce, colpi del ladro, il ladro stesso
  if alive and s.safe <= 0 then
    for i = #g.rocks, 1, -1 do
      if sweep(s, g.rocks[i], g.rocks[i].r * 0.94 + S.SHIP_R, dt) then
        M.breakRock(g, i, ev, rng)
        kill(g, ev)
        alive = false
        break
      end
    end
    for i = #g.bolts, 1, -1 do
      if alive and sweep(s, g.bolts[i], S.SHIP_R + 1.5, dt) then
        table.remove(g.bolts, i)
        kill(g, ev)
        alive = false
      end
    end
    if alive and g.raider and sweep(s, g.raider, S.SHIP_R + S.RAIDER_R - 2, dt) then
      killRaider(g, ev, rng)
      kill(g, ev)
      alive = false
    end
  end

  -- Tutto si muove
  if alive then move(s, dt) end
  for _, rock in ipairs(g.rocks) do
    move(rock, dt)
    rock.a = rock.a + rock.spin * dt
  end
  for k = #g.bolts, 1, -1 do
    local b = g.bolts[k]
    b.t = b.t - dt
    b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
    if b.t <= 0 or b.x < 0 or b.x > FW or b.y < 0 or b.y > FH then table.remove(g.bolts, k) end
  end
  moveRaider(g, dt, ev, rng)

  -- I cristalli: ti vengono incontro da vicino, poi si spengono
  for k = #g.gems, 1, -1 do
    local gem = g.gems[k]
    gem.t = gem.t - dt
    local dx, dy = delta(gem.x, gem.y, s.x, s.y)
    local d = sqrt(dx * dx + dy * dy)
    if alive and d < S.MAGNET and d > 0 then
      gem.vx, gem.vy = dx / d * S.MAGNET_PULL, dy / d * S.MAGNET_PULL
    end
    if alive and d < S.GEM_R + S.SHIP_R + 2 then
      local pts = S.GEM_POINTS * g.chain
      table.remove(g.gems, k)
      g.caught = g.caught + 1
      g.chain = min(S.MAX_CHAIN, g.chain + 1)
      g.bestChain = max(g.bestChain, g.chain)
      addScore(g, pts, ev)
      ev[#ev + 1] = { "gem", pts, gem.x, gem.y }
      if g.charge < S.PULSE_COST then
        g.charge = g.charge + 1
        if g.charge == S.PULSE_COST then ev[#ev + 1] = { "ready" } end
      end
    elseif gem.t <= 0 then
      table.remove(g.gems, k)
      ev[#ev + 1] = { "lost", gem.x, gem.y, g.chain > 1 }
      g.chain = 1
    else
      move(gem, dt)
    end
  end

  -- Dopo un urto: si rientra al centro
  if g.phase == "dead" and g.timer >= S.DEAD_TIME then
    if g.lives <= 0 then
      g.phase, g.timer = "over", 0
      ev[#ev + 1] = { "over" }
      return ev
    end
    g.ship = newShip(S.SAFE_TIME)
    g.phase, g.timer = "play", 0
  end

  -- Ondata finita: un attimo per raccogliere gli ultimi cristalli
  if #g.rocks == 0 and g.phase ~= "over" then
    if not g.clearT then
      g.clearT = S.CLEAR_TIME
      ev[#ev + 1] = { "clear" }
    end
    g.clearT = g.clearT - dt
    if g.clearT <= 0 and g.phase == "play" then
      g.clearT = nil
      g.wave = g.wave + 1
      M.buildWave(g, rng)
      ev[#ev + 1] = { "wave" }
    end
  end
  return ev
end

-- ---------------------------------------------------------
-- Il telefono è stato girato a metà partita: gira anche il mondo di 90
-- gradi. I due campi hanno i lati scambiati, quindi tutto resta dentro
-- e alle stesse distanze.
-- ---------------------------------------------------------
function M.turnWorld(g, tall)
  if tall == (FH > FW) then return end
  local oldH = FH
  M.setField(tall)
  local function turn(o)
    if not o then return end
    o.x, o.y = oldH - o.y, o.x
    if o.vx then o.vx, o.vy = -o.vy, o.vx end
    if o.a then o.a = (o.a + PI / 2) % TAU end
  end
  turn(g.ship); turn(g.raider); turn(g.pulse)
  for _, list in ipairs({ g.rocks, g.shots, g.gems, g.bolts }) do
    for _, o in ipairs(list) do turn(o) end
  end
end

-- ---------------------------------------------------------
-- La demo. Tre pensieri, in ordine di importanza:
--   1) qualcosa sta per colpirmi? via (o l'onda, se è carica)
--   2) c'è un cristallo? raggiungilo, tenendo conto dell'inerzia
--   3) se no mira alla roccia più vicina, dove SARÀ quando arriva il colpo
-- opts (per i test di bilanciamento): gems = false non li insegue,
-- still = true non accende mai il motore.
-- ---------------------------------------------------------
local function threat(g, look)
  local s = g.ship
  local worst, ax, ay, soon = 0, 0, 0, 9
  local function see(o, r)
    local dx, dy = delta(s.x, s.y, o.x, o.y)
    local vx, vy = o.vx - s.vx, o.vy - s.vy
    local vv = vx * vx + vy * vy
    local t = vv > 0 and max(0, min(look, -(dx * vx + dy * vy) / vv)) or 0
    local cx, cy = dx + vx * t, dy + vy * t
    local d = sqrt(cx * cx + cy * cy)
    local room = r + S.SHIP_R + 9
    if d < room then
      local w = (1.2 - d / room) / (0.15 + t)
      -- scappa dal punto più vicino; se ci passa proprio sopra, di lato
      local ux, uy = -cx, -cy
      if d < 4 then ux, uy = -vy, vx end
      local l = max(0.01, sqrt(ux * ux + uy * uy))
      ax, ay = ax + ux / l * w, ay + uy / l * w
      worst = max(worst, w)
      soon = min(soon, max(0, (sqrt(dx * dx + dy * dy) - r - S.SHIP_R)) / max(1, sqrt(vv)))
    end
  end
  for _, rock in ipairs(g.rocks) do see(rock, rock.r) end
  for _, b in ipairs(g.bolts) do see(b, 2) end
  if g.raider then see(g.raider, S.RAIDER_R) end
  return worst, ax, ay, soon
end

-- L'angolo a cui sparare per colpire o (nil se non ci si arriva)
function M.lead(g, o)
  local s = g.ship
  local dx, dy = delta(s.x, s.y, o.x, o.y)
  local vx, vy = o.vx - s.vx, o.vy - s.vy
  -- |d + v t| = SHOT_SPEED t: un'equazione di secondo grado in t
  local a = vx * vx + vy * vy - S.SHOT_SPEED ^ 2
  local b = 2 * (dx * vx + dy * vy)
  local c = dx * dx + dy * dy
  local disc = b * b - 4 * a * c
  if disc < 0 then return nil end
  local t = (-b - sqrt(disc)) / (2 * a)
  if t < 0 or t > S.SHOT_LIFE then return nil end
  return atan2(dy + vy * t, dx + vx * t), t
end

function M.demoInput(g, opts)
  opts = opts or {}
  local s = g.ship
  local input = {}
  if g.phase ~= "play" then return input end

  -- spara se il colpo, partendo adesso, prende qualcosa
  local target, targetT, targetA
  local function aim(o, r, bonus)
    local a, t = M.lead(g, o)
    if not a then return end
    if abs(angleTo(s.a, a)) * max(20, t * S.SHOT_SPEED) < r * 0.8 then input.fire = true end
    local cost = t + 0.25 * abs(angleTo(s.a, a)) - bonus
    if not targetT or cost < targetT then target, targetT, targetA = o, cost, a end
  end
  for _, rock in ipairs(g.rocks) do aim(rock, rock.r, 0) end
  if g.raider then aim(g.raider, S.RAIDER_R, 0.4) end

  local danger, ax, ay, soon = threat(g, 1.1)
  if danger > 0 and s.safe <= 0.3 and not opts.still then
    if soon < 0.28 and g.charge >= S.PULSE_COST then input.pulse = true end
    input.heading = atan2(ay, ax)
    input.thrust = abs(angleTo(s.a, input.heading)) < 0.9
    return input
  end

  -- verso il cristallo che si raggiunge prima
  local gem, gemD
  if opts.gems ~= false and not opts.still then
    for _, m in ipairs(g.gems) do
      local dx, dy = delta(s.x, s.y, m.x, m.y)
      local d = sqrt(dx * dx + dy * dy)
      if d < m.t * 95 and (not gemD or d < gemD) then gem, gemD = m, d end
    end
  end
  local wantX, wantY = 0, 0
  if gem then
    local dx, dy = delta(s.x, s.y, gem.x, gem.y)
    local v = min(120, 30 + gemD)
    wantX, wantY = dx / gemD * v, dy / gemD * v
  end
  -- la spinta che manca per avere la velocità voluta
  local ex, ey = wantX - s.vx, wantY - s.vy
  local e = sqrt(ex * ex + ey * ey)
  if not opts.still and e > (gem and 25 or 60) then
    input.heading = atan2(ey, ex)
    input.thrust = abs(angleTo(s.a, input.heading)) < 0.35
  elseif target then
    input.heading = targetA
  end
  return input
end

return M
