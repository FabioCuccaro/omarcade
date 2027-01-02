-- Regole di PINBALL (senza love.*): il flipper.
-- La fisica è a piccoli passi: la palla è un cerchio, il tavolo è
-- fatto di segmenti e di cerchi (i bumper), le palette sono segmenti
-- che ruotano e, ruotando, spingono.
local S = {
  W = 240, H = 344, R = 5,
  LEVELS = { { balls = 5, gravity = 360, length = 42, save = 10 }, { balls = 3, gravity = 430, length = 40, save = 7 },
             { balls = 3, gravity = 500, length = 36, save = 3 } },
  SUB = 12, MAX_V = 720, FLIP = 17,           -- velocità di rotazione (rad/s)
  REST = math.rad(28), UP = math.rad(-30),
  LANE_X = 223, LAUNCH = 640,
  PIVOTS = { { 60, 303 }, { 158, 303 } },
  BUMPERS = { { 72, 98 }, { 146, 98 }, { 109, 142 } }, BUMPER_R = 14, BUMPER_V = 270,
  MULT_MAX = 5,
}
local M = { S = S }

-- I muri: { x1, y1, x2, y2, rimbalzo }
local WALLS = {}
do
  local function line(...)
    local p = { ... }
    for i = 1, #p - 3, 2 do WALLS[#WALLS + 1] = { p[i], p[i + 1], p[i + 2], p[i + 3], 0.45 } end
  end
  -- il contorno: lato sinistro, cupola, lato destro, corsia del lancio
  local dome = {}
  for i = 0, 24 do
    local a = math.pi + i / 24 * math.pi
    dome[#dome + 1] = 120 + 114 * math.cos(a)
    dome[#dome + 1] = 100 + 94 * math.sin(a)
  end
  line(6, 344, 6, 100)
  line(unpack(dome))
  line(234, 100, 234, 344)
  line(212, 104, 212, 344)
  line(6, 262, 60, 303)        -- le guide verso le palette
  line(212, 262, 158, 303)
  line(212, 326, 234, 326)     -- il fondo della corsia: la molla
end
M.WALLS = WALLS
M.GATE = { 212, 104, 227, 52, 0.4 }          -- chiude la corsia dopo il lancio
M.SLINGS = { { 34, 226, 54, 270 }, { 184, 226, 164, 270 } }
M.TARGETS = {}
for i = 0, 2 do
  M.TARGETS[#M.TARGETS + 1] = { 8, 150 + i * 22, 8, 166 + i * 22, side = 1 }
  M.TARGETS[#M.TARGETS + 1] = { 210, 150 + i * 22, 210, 166 + i * 22, side = 2 }
end

local function waiting(g)
  g.ball = { x = S.LANE_X, y = 320 - S.R, vx = 0, vy = 0 }
  g.wait, g.inPlay, g.still, g.waitT = true, false, 0, 0
end

function M.new(level, rnd)
  local g = { level = level, L = S.LEVELS[level], rnd = rnd, score = 0, stage = 1, used = 0,
    flip = { { a = S.REST, w = 0 }, { a = S.REST, w = 0 } }, lit = {}, glow = {}, save = 0 }
  g.balls = g.L.balls
  waiting(g)
  return g
end

-- Il segmento di una paletta (n = 1 sinistra, 2 destra)
function M.flipper(g, n)
  local p, a = S.PIVOTS[n], g.flip[n].a
  local dir = n == 1 and 1 or -1
  return p[1], p[2], p[1] + dir * math.cos(a) * g.L.length, p[2] + math.sin(a) * g.L.length
end

local function closest(x, y, x1, y1, x2, y2)
  local dx, dy = x2 - x1, y2 - y1
  local t = math.max(0, math.min(1, ((x - x1) * dx + (y - y1) * dy) / (dx * dx + dy * dy)))
  return x1 + dx * t, y1 + dy * t
end

-- Palla contro un punto del bordo: la sposta fuori e la fa rimbalzare.
-- (sx, sy) = velocità della superficie. Restituisce la forza del colpo.
local function bounce(b, px, py, thick, e, sx, sy)
  local dx, dy = b.x - px, b.y - py
  local d = math.sqrt(dx * dx + dy * dy)
  local reach = S.R + thick
  if d >= reach or d < 1e-6 then return nil end
  local nx, ny = dx / d, dy / d
  b.x, b.y = px + nx * reach, py + ny * reach
  local vn = (b.vx - (sx or 0)) * nx + (b.vy - (sy or 0)) * ny
  if vn >= 0 then return 0, nx, ny end
  b.vx, b.vy = b.vx - (1 + e) * vn * nx, b.vy - (1 + e) * vn * ny
  return -vn, nx, ny
end

local function add(g, points) g.score = g.score + points * g.stage end

local function target(g, i, ev)
  if g.lit[i] then return end
  g.lit[i] = true
  add(g, 200)
  ev[#ev + 1] = { "sfx", "a_pick", 1 + i * 0.08 }
  local side = M.TARGETS[i].side
  for j, t in ipairs(M.TARGETS) do if t.side == side and not g.lit[j] then return end end
  for j, t in ipairs(M.TARGETS) do if t.side == side then g.lit[j] = nil end end
  add(g, 1000)
  g.stage = math.min(S.MULT_MAX, g.stage + 1)
  ev[#ev + 1] = { "toast", "BANK CLEARED · x" .. g.stage, 1.4 }
  ev[#ev + 1] = { "sfx", "a_clear" }
end

local function physics(g, h, ev)
  local b = g.ball
  b.vy = b.vy + g.L.gravity * h
  local v = math.sqrt(b.vx * b.vx + b.vy * b.vy)
  if v > S.MAX_V then b.vx, b.vy = b.vx * S.MAX_V / v, b.vy * S.MAX_V / v end
  b.x, b.y = b.x + b.vx * h, b.y + b.vy * h

  local function wall(w, e)
    local px, py = closest(b.x, b.y, w[1], w[2], w[3], w[4])
    return bounce(b, px, py, 1.5, e or w[5])
  end
  for _, w in ipairs(WALLS) do wall(w) end
  if g.inPlay then wall(M.GATE) end
  for n, s in ipairs(M.SLINGS) do
    local hit, nx, ny = wall(s, 0.4)
    if hit and hit > 40 then
      b.vx, b.vy = b.vx + nx * 190, b.vy + ny * 190
      add(g, 25)
      g.glow["s" .. n] = 0.15
      ev[#ev + 1] = { "sfx", "a_hit", 1.2 }
    end
  end
  for i, t in ipairs(M.TARGETS) do
    local hit = wall(t, 0.6)
    if hit and hit > 20 then target(g, i, ev) end
  end
  for i, c in ipairs(S.BUMPERS) do
    local hit, nx, ny = bounce(b, c[1], c[2], S.BUMPER_R, 0.5)
    if hit then
      local vn = b.vx * nx + b.vy * ny
      if vn < S.BUMPER_V then b.vx, b.vy = b.vx + nx * (S.BUMPER_V - vn), b.vy + ny * (S.BUMPER_V - vn) end
      add(g, 100)
      g.glow["b" .. i] = 0.15
      ev[#ev + 1] = { "sfx", "a_jump", 1 + i * 0.25 }
      ev[#ev + 1] = { "label", c[1], c[2] - 10, "+" .. 100 * g.stage }
    end
  end
  for n = 1, 2 do
    local x1, y1, x2, y2 = M.flipper(g, n)
    local px, py = closest(b.x, b.y, x1, y1, x2, y2)
    -- la velocità della paletta in quel punto (rotazione intorno al perno)
    local w = g.flip[n].w * (n == 1 and 1 or -1)
    bounce(b, px, py, 4, 0.35, -w * (py - y1), w * (px - x1))
  end
end

local function launch(g, ev)
  g.wait, g.save = false, g.L.save
  g.ball.vy = -(S.LAUNCH + g.rnd() * 60) * math.sqrt(g.L.gravity / 430)
  ev[#ev + 1] = { "sfx", "a_shoot", 0.7 }
end

function M.step(g, dt, input, ev)
  if g.over then return end
  for k, t in pairs(g.glow) do g.glow[k] = t > dt and t - dt or nil end
  local keys = { input.left, input.right }
  for n = 1, 2 do
    local f = g.flip[n]
    local goal = keys[n] and S.UP or S.REST
    if input.hit[n == 1 and "left" or "right"] then ev[#ev + 1] = { "sfx", "a_tick", 0.4 } end
    local before = f.a
    f.a = keys[n] and math.max(goal, f.a - S.FLIP * dt) or math.min(goal, f.a + S.FLIP * dt)
    f.w = (f.a - before) / dt
    f.from = before
  end
  if g.wait then
    g.waitT = g.waitT + dt
    if input.hit.launch or input.tap then launch(g, ev) end
    return
  end

  g.save = math.max(0, g.save - dt)
  local h = dt / S.SUB
  local a1, a2 = g.flip[1].a, g.flip[2].a
  for i = 1, S.SUB do
    -- le palette si muovono insieme alla palla, un pezzetto alla volta
    g.flip[1].a = g.flip[1].from + (a1 - g.flip[1].from) * i / S.SUB
    g.flip[2].a = g.flip[2].from + (a2 - g.flip[2].from) * i / S.SUB
    physics(g, h, ev)
  end
  local b = g.ball
  if not g.inPlay and b.x < 205 then g.inPlay = true end
  -- lancio troppo debole: la palla è tornata sulla molla
  if not g.inPlay and b.x > 212 and b.y > 310 and math.abs(b.vy) < 25 then waiting(g) return end
  -- ferma in un angolo? un colpetto
  g.still = (math.abs(b.vx) + math.abs(b.vy) < 12 and b.y < 280) and g.still + dt or 0
  if g.still > 1.5 then b.vx, b.vy, g.still = (g.rnd() - 0.5) * 200, -200, 0 end

  if b.y > S.H + S.R then
    ev[#ev + 1] = { "sfx", "a_boom", 0.7 }
    if g.save > 0 then
      ev[#ev + 1] = { "toast", "BALL SAVED", 1.2 }
      g.save = 0
      waiting(g)
      return
    end
    g.used = g.used + 1
    g.lit = {}
    if g.used >= g.balls then g.over = true return end
    -- premio di fine palla, poi il moltiplicatore torna a 1
    local bonus = 500 * g.stage
    g.score = g.score + bonus
    g.stage = 1
    ev[#ev + 1] = { "toast", "BALL LOST · BONUS " .. bonus, 1.6 }
    ev[#ev + 1] = { "shake", 0.25 }
    waiting(g)
  end
end

-- La demo: alza la paletta quando la palla le arriva sopra
function M.bot(g, input)
  if g.wait then
    if g.waitT > 0.6 then input.hit.launch = true end
    return
  end
  local b = g.ball
  g.hold = g.hold or { 0, 0 }
  for n = 1, 2 do
    local x1, y1, x2 = S.PIVOTS[n][1], S.PIVOTS[n][2], 0
    x2 = x1 + (n == 1 and 1 or -1) * g.L.length
    local near = b.x > math.min(x1, x2) - 4 and b.x < math.max(x1, x2) + 6
    if near and b.y > y1 - 16 and b.y < y1 + 22 and b.vy > -40 and g.hold[n] <= -0.25 then g.hold[n] = 0.16 end
    g.hold[n] = g.hold[n] - 1 / 60
    if g.hold[n] > 0 then input[n == 1 and "left" or "right"] = true end
  end
end

return M
