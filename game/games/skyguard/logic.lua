-- Regole di SKYGUARD (senza love.*): difendi le città dai missili.
-- Tocchi il cielo, parte un razzo dalla base più vicina con colpi,
-- esplode lì: tutto quello che entra nella palla di fuoco salta.
local S = {
  W = 544, H = 344, GROUND = 318,
  BASES = { 28, 272, 516 },
  CITIES = { 82, 138, 194, 350, 406, 462 },
  LEVELS = { { ammo = 12, speed = 22 }, { ammo = 10, speed = 27 }, { ammo = 9, speed = 34 } },
  ROCKET = 420, BLAST_R = 30, BLAST_GROW = 70, CURSOR = 260,
  BONUS_CITY = 100, BONUS_AMMO = 5, HIT = 25, NEW_CITY = 8000,
}
local M = { S = S }

local function startWave(g, ev)
  g.bases = {}
  for i, x in ipairs(S.BASES) do g.bases[i] = { x = x, ammo = g.L.ammo, alive = true } end
  g.enemies, g.rockets, g.blasts = {}, {}, {}
  g.queue = 8 + g.stage * 2
  g.spawnT, g.clearT = 1, nil
  if ev then ev[#ev + 1] = { "toast", string.format("WAVE %02d", g.stage), 1.4 } end
end

function M.new(level, rnd)
  local g = { level = level, L = S.LEVELS[level], rnd = rnd, score = 0, stage = 1,
    cities = {}, nextCity = S.NEW_CITY, cx = S.W / 2, cy = S.H / 2 }
  for i, x in ipairs(S.CITIES) do g.cities[i] = { x = x, alive = true } end
  startWave(g)
  return g
end

local function targets(g)
  local t = {}
  for _, c in ipairs(g.cities) do if c.alive then t[#t + 1] = c end end
  -- le basi si attaccano anche loro, ma le città sono il bersaglio vero
  for _, b in ipairs(g.bases) do if b.alive then t[#t + 1] = b end end
  return t
end

local function launch(g, x, y, split)
  local t = targets(g)
  if #t == 0 then return end
  local target = t[g.rnd(1, #t)]
  local dx, dy = target.x - x, S.GROUND - y
  local d = math.sqrt(dx * dx + dy * dy)
  local v = g.L.speed * (1 + (g.stage - 1) * 0.12) * (0.85 + g.rnd() * 0.3)
  g.enemies[#g.enemies + 1] = { x = x, y = y, x0 = x, y0 = y, vx = dx / d * v, vy = dy / d * v,
    split = split and (90 + g.rnd() * 80) or nil }
end

-- Spara dalla base più vicina che ha ancora colpi
function M.fire(g, x, y, ev)
  y = math.min(y, S.GROUND - 24)
  local best
  for _, b in ipairs(g.bases) do
    if b.alive and b.ammo > 0 and (not best or math.abs(b.x - x) < math.abs(best.x - x)) then best = b end
  end
  if not best then ev[#ev + 1] = { "sfx", "a_tick", 0.5 } return false end
  best.ammo = best.ammo - 1
  g.rockets[#g.rockets + 1] = { x = best.x, y = S.GROUND - 10, x0 = best.x, tx = x, ty = y }
  ev[#ev + 1] = { "sfx", "a_shoot", 1.3 }
  return true
end

local function blast(g, x, y, r) g.blasts[#g.blasts + 1] = { x = x, y = y, r = 0, max = r, grow = 1 } end

local function explodeGround(g, e, ev)
  for _, list in ipairs({ g.cities, g.bases }) do
    for _, c in ipairs(list) do
      if c.alive and math.abs(c.x - e.x) < 18 then
        c.alive = false
        if c.ammo then c.ammo = 0 end
        ev[#ev + 1] = { "burst", c.x, S.GROUND - 6, 26, "accent" }
      end
    end
  end
  ev[#ev + 1] = { "sfx", "a_boom" }
  ev[#ev + 1] = { "shake", 0.3 }
  ev[#ev + 1] = { "buzz", 0.05 }
end

local function endWave(g, ev)
  local cities, ammo = 0, 0
  for _, c in ipairs(g.cities) do if c.alive then cities = cities + 1 end end
  for _, b in ipairs(g.bases) do ammo = ammo + b.ammo end
  local bonus = cities * S.BONUS_CITY + ammo * S.BONUS_AMMO
  g.score = g.score + bonus
  ev[#ev + 1] = { "toast", "WAVE CLEAR · +" .. bonus, 2 }
  ev[#ev + 1] = { "sfx", "a_clear" }
  g.clearT = 2.2
end

function M.step(g, dt, input, ev)
  if g.over then return end
  -- mirino: frecce o puntatore; Spazio o un tocco sparano
  local k = S.CURSOR * dt
  g.cx = g.cx + ((input.right and k or 0) - (input.left and k or 0))
  g.cy = g.cy + ((input.down and k or 0) - (input.up and k or 0))
  if input.aim then g.cx, g.cy = input.aim.x, input.aim.y end
  g.cx = math.max(4, math.min(S.W - 4, g.cx))
  g.cy = math.max(4, math.min(S.GROUND - 24, g.cy))
  if not g.clearT then
    if input.hit.fire then M.fire(g, g.cx, g.cy, ev) end
    for _, p in ipairs(input.shots or {}) do M.fire(g, p.x, p.y, ev) end
  end

  if g.clearT then
    g.clearT = g.clearT - dt
    if g.clearT <= 0 then
      g.stage = g.stage + 1
      startWave(g, ev)
    end
    return
  end

  g.spawnT = g.spawnT - dt
  if g.queue > 0 and g.spawnT <= 0 then
    local n = math.min(g.queue, g.rnd(1, 1 + math.min(3, math.floor(g.stage / 2))))
    for _ = 1, n do
      launch(g, 20 + g.rnd() * (S.W - 40), 0, g.stage >= 3 and g.rnd() < 0.18)
    end
    g.queue = g.queue - n
    g.spawnT = math.max(0.9, 3 - g.stage * 0.2) * (0.7 + g.rnd() * 0.6)
  end

  for i = #g.rockets, 1, -1 do
    local r = g.rockets[i]
    local dx, dy = r.tx - r.x, r.ty - r.y
    local d = math.sqrt(dx * dx + dy * dy)
    local s = S.ROCKET * dt
    if d <= s then
      blast(g, r.tx, r.ty, S.BLAST_R)
      table.remove(g.rockets, i)
      ev[#ev + 1] = { "sfx", "a_boom", 2.2 }
    else
      r.x, r.y = r.x + dx / d * s, r.y + dy / d * s
    end
  end

  for i = #g.blasts, 1, -1 do
    local b = g.blasts[i]
    b.r = b.r + b.grow * S.BLAST_GROW * dt
    if b.r >= b.max then b.r, b.grow = b.max, -0.6 end
    if b.r <= 0 then table.remove(g.blasts, i) end
  end

  for i = #g.enemies, 1, -1 do
    local e = g.enemies[i]
    e.x, e.y = e.x + e.vx * dt, e.y + e.vy * dt
    local dead
    for _, b in ipairs(g.blasts) do
      if (e.x - b.x) ^ 2 + (e.y - b.y) ^ 2 < b.r * b.r then dead = true break end
    end
    if dead then
      table.remove(g.enemies, i)
      blast(g, e.x, e.y, 16)          -- reazione a catena
      g.score = g.score + S.HIT
      ev[#ev + 1] = { "label", e.x, e.y, "+" .. S.HIT }
      ev[#ev + 1] = { "sfx", "a_hit", 1.4 }
    elseif e.y >= S.GROUND - 4 then
      table.remove(g.enemies, i)
      explodeGround(g, e, ev)
    elseif e.split and e.y >= e.split then
      e.split = nil
      launch(g, e.x, e.y)
      launch(g, e.x, e.y)
    end
  end

  if g.score >= g.nextCity then
    for _, c in ipairs(g.cities) do
      if not c.alive then
        c.alive, g.nextCity = true, g.nextCity + S.NEW_CITY
        ev[#ev + 1] = { "toast", "CITY REBUILT" }
        break
      end
    end
  end

  local alive = false
  for _, c in ipairs(g.cities) do alive = alive or c.alive end
  if not alive then g.over = true
  elseif g.queue <= 0 and #g.enemies == 0 and #g.rockets == 0 and #g.blasts == 0 then endWave(g, ev) end
end

-- La demo: mira un po' davanti al missile più basso non ancora coperto
function M.bot(g, input)
  g.botT = (g.botT or 0) - 1 / 60
  if g.botT > 0 or g.clearT then return end
  local best, bx, by
  for _, e in ipairs(g.enemies) do
    if not e.aimed and e.y > 40 and (not best or e.y > best.y) then
      local px, py = e.x, e.y
      for _ = 1, 3 do
        local t = math.sqrt((px - e.x) ^ 2 + (S.GROUND - py) ^ 2) / S.ROCKET + S.BLAST_R * 0.6 / S.BLAST_GROW
        px, py = e.x + e.vx * t, e.y + e.vy * t
      end
      if py < S.GROUND - 28 then best, bx, by = e, px, py end
    end
  end
  if best then
    best.aimed = true
    input.aim = { x = bx, y = by }
    input.shots = { { x = bx, y = by } }
    g.botT = 0.35
  end
end

return M
