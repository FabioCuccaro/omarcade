-- Regole di TOUCHDOWN (senza love.*): atterraggio col razzo.
-- Gravità, un solo motore che spinge "in su" rispetto alla navetta,
-- poco carburante. Si atterra piano e dritti su una piazzola.
local S = {
  W = 544, H = 344,
  TURN = 2.4, ANGLE_MAX = math.pi / 2,
  LEVELS = {
    { g = 14, thrust = 40, fuel = 1000, vx = 22, vy = 30, angle = 0.30, pads = { 74, 58, 42 } },
    { g = 18, thrust = 48, fuel = 850,  vx = 17, vy = 25, angle = 0.22, pads = { 62, 46, 32 } },
    { g = 22, thrust = 56, fuel = 750,  vx = 13, vy = 20, angle = 0.16, pads = { 50, 36, 26 } },
  },
  MULT = { 1, 2, 5 }, BURN = 40, REFILL = 260, SHIPS = 3, R = 9,
}
local M = { S = S }

-- Il terreno: punti da sinistra a destra, con tre piazzole piatte
local function terrain(g)
  local rnd = g.rnd
  local order = { 1, 2, 3 }
  for i = 3, 2, -1 do local j = rnd(1, i); order[i], order[j] = order[j], order[i] end
  local pts, pads = {}, {}
  local x, y = 0, 250 + rnd(0, 60)
  local function add(px, py) pts[#pts + 1] = { x = px, y = py } end
  local rough = math.min(60, 26 + g.stage * 6)
  add(0, y)
  for slot = 1, 3 do
    local w = g.L.pads[order[slot]]
    local left = (slot - 1) * S.W / 3 + 14 + rnd() * (S.W / 3 - w - 28)
    while x + 30 < left do
      x = x + 14 + rnd() * 16
      if x >= left then break end
      y = math.max(190, math.min(330, y + (rnd() - 0.5) * 2 * rough))
      add(x, y)
    end
    y = 220 + rnd() * 100
    add(left, y)
    add(left + w, y)
    pads[slot] = { x = left, w = w, y = y, mult = S.MULT[order[slot]] }
    x = left + w
  end
  while x < S.W - 30 do
    x = x + 14 + rnd() * 16
    y = math.max(190, math.min(330, y + (rnd() - 0.5) * 2 * rough))
    add(x, y)
  end
  add(S.W, y)
  g.pts, g.pads = pts, pads
end

local function spawn(g)
  local side = g.rnd() < 0.5 and 1 or -1
  g.ship = { x = S.W / 2 - side * 200, y = 34, vx = side * (14 + g.rnd() * 10), vy = 0, a = 0 }
  g.state, g.t, g.burn, g.target = "fly", 0, false, nil
end

function M.new(level, rnd)
  local g = { level = level, L = S.LEVELS[level], rnd = rnd, score = 0, stage = 1, ships = S.SHIPS }
  g.fuel = g.L.fuel
  terrain(g)
  spawn(g)
  return g
end

function M.ground(g, x)
  local p = g.pts
  for i = 1, #p - 1 do
    if x <= p[i + 1].x then
      local k = (x - p[i].x) / math.max(1e-6, p[i + 1].x - p[i].x)
      return p[i].y + (p[i + 1].y - p[i].y) * math.max(0, k)
    end
  end
  return p[#p].y
end

local function padUnder(g, x)
  for _, pad in ipairs(g.pads) do
    if x - 6 >= pad.x and x + 6 <= pad.x + pad.w then return pad end
  end
end

local function crash(g, ev)
  local s = g.ship
  g.state, g.t, g.burn = "crash", 1.6, false
  g.ships = g.ships - 1
  ev[#ev + 1] = { "burst", s.x, s.y, 40, "accent" }
  ev[#ev + 1] = { "burst", s.x, s.y, 20, "ink" }
  ev[#ev + 1] = { "sfx", "a_boom" }
  ev[#ev + 1] = { "shake", 0.4 }
  ev[#ev + 1] = { "buzz", 0.08 }
  ev[#ev + 1] = { "toast", g.ships > 0 and "CRASH!" or "LAST SHIP LOST", 1.5 }
end

local function land(g, pad, ev)
  local points = 100 * pad.mult + math.floor(g.fuel / 10)
  g.score = g.score + points
  g.state, g.t, g.burn = "landed", 2.2, false
  g.fuel = math.min(g.L.fuel, g.fuel + S.REFILL)
  ev[#ev + 1] = { "toast", "LANDED x" .. pad.mult .. " · +" .. points, 2 }
  ev[#ev + 1] = { "sfx", "a_clear" }
end

function M.step(g, dt, input, ev)
  if g.over then return end
  local s = g.ship
  if g.state ~= "fly" then
    g.t = g.t - dt
    if g.t <= 0 then
      if g.ships <= 0 or g.fuel <= 0 then g.over = true return end
      if g.state == "landed" then g.stage = g.stage + 1; terrain(g) end
      spawn(g)
    end
    return
  end
  local turn = (input.right and 1 or 0) - (input.left and 1 or 0)
  s.a = math.max(-S.ANGLE_MAX, math.min(S.ANGLE_MAX, s.a + turn * S.TURN * dt))
  if input.level then s.a = s.a + (input.level - s.a) * math.min(1, dt * 12) end  -- demo
  g.burn = input.thrust and g.fuel > 0 or false
  if g.burn then
    g.fuel = math.max(0, g.fuel - S.BURN * dt)
    s.vx = s.vx + math.sin(s.a) * g.L.thrust * dt
    s.vy = s.vy - math.cos(s.a) * g.L.thrust * dt
    g.beep = (g.beep or 0) - dt
    if g.beep <= 0 then g.beep = 0.09; ev[#ev + 1] = { "sfx", "a_boom", 2.6 } end
  end
  s.vy = s.vy + g.L.g * dt
  s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
  if s.x < S.R then s.x, s.vx = S.R, 0 elseif s.x > S.W - S.R then s.x, s.vx = S.W - S.R, 0 end
  if s.y < S.R then s.y, s.vy = S.R, 0 end

  local feet = s.y + S.R
  local touching = feet >= M.ground(g, s.x)
      or feet - 3 >= math.min(M.ground(g, s.x - 7), M.ground(g, s.x + 7))
  if touching then
    local pad = padUnder(g, s.x)
    if pad and s.vy <= g.L.vy and math.abs(s.vx) <= g.L.vx and math.abs(s.a) <= g.L.angle then
      s.y, s.vx, s.vy, s.a = pad.y - S.R, 0, 0, 0
      land(g, pad, ev)
    else
      crash(g, ev)
    end
  end
end

-- La demo: va sopra la piazzola più facile e scende piano
function M.bot(g, input)
  if g.state ~= "fly" then return end
  local s = g.ship
  if not g.target then
    for _, p in ipairs(g.pads) do if p.mult == 1 then g.target = p end end
  end
  local p = g.target
  local dx = p.x + p.w / 2 - s.x
  local h = p.y - s.y - S.R
  local over = math.abs(dx) < p.w / 2 - 8
  local wantVx = math.max(-40, math.min(40, dx * 0.45))
  local wantVy
  if over then
    wantVy = math.max(9, math.min(34, h * 0.28))
  else
    -- resta sopra le montagne mentre si sposta
    local top = 400
    for x = math.min(s.x, p.x), math.max(s.x, p.x + p.w), 8 do top = math.min(top, M.ground(g, x)) end
    wantVy = math.max(-18, math.min(14, (top - 46 - s.y) * 0.4))
  end
  local tilt = math.max(-0.5, math.min(0.5, (wantVx - s.vx) * 0.035))
  if h < 30 and over then tilt = math.max(-0.08, math.min(0.08, tilt)) end
  input.level = tilt
  input.thrust = s.vy > wantVy or (math.abs(wantVx - s.vx) > 9 and s.vy > wantVy - 6)
end

return M
