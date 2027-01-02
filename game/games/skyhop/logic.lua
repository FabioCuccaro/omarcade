-- Regole di SKYHOP (senza love.*): salti da soli, tu scegli dove.
-- Il mondo va in su: la telecamera segue, quello che esce sotto sparisce.
local S = {
  W = 272, H = 344,
  GRAVITY = 620, JUMP = 345, SPRING = 560, MOVE = 190, ACCEL = 1400, R = 9,
  LEVELS = { { gap = 44, w = 48 }, { gap = 52, w = 42 }, { gap = 60, w = 36 } },
  MID = 150,
}
local M = { S = S }

-- La prossima piattaforma, sopra l'ultima. Le rotte non contano
-- per la distanza: c'è sempre una strada buona.
local function add(g)
  local rnd, L = g.rnd, g.L
  local hard = math.min(1, g.score / 6000)
  local gap = L.gap * (0.75 + 0.35 * rnd()) + 28 * hard
  local y = g.topY - gap
  g.topY = y
  local w = L.w - 8 * hard
  local p = { x = rnd() * (S.W - w), y = y, w = w, kind = "plain" }
  local r = rnd()
  if r < 0.06 then p.kind = "spring"
  elseif r < 0.10 + 0.25 * hard then
    p.kind, p.vx = "move", (rnd() < 0.5 and -1 or 1) * (35 + 45 * hard)
  end
  g.plats[#g.plats + 1] = p
  if rnd() < 0.12 + 0.18 * hard then
    g.plats[#g.plats + 1] = { x = rnd() * (S.W - w), y = y + gap * 0.5, w = w, kind = "crack" }
  end
  if g.score > 1200 and rnd() < 0.04 + 0.05 * hard then
    g.drones[#g.drones + 1] = { x = rnd() * (S.W - 30) + 15, y = y - 20, vx = (rnd() < 0.5 and -1 or 1) * 30 }
  end
end

function M.new(level, rnd)
  local g = { level = level, L = S.LEVELS[level], rnd = rnd, score = 0, stage = 1,
    x = S.W / 2, y = S.H - 40, vx = 0, vy = -S.JUMP, climbed = 0, topY = S.H - 20, plats = {}, drones = {}, face = 1 }
  g.plats[1] = { x = S.W / 2 - 40, y = S.H - 20, w = 80, kind = "plain" }
  while g.topY > -40 do add(g) end
  return g
end

function M.step(g, dt, input, ev)
  if g.over then return end
  local want = (input.right and 1 or 0) - (input.left and 1 or 0)
  local target = want * S.MOVE
  local dv = math.max(-S.ACCEL * dt, math.min(S.ACCEL * dt, target - g.vx))
  g.vx = g.vx + dv
  if want ~= 0 then g.face = want end
  g.x = (g.x + g.vx * dt) % S.W
  local prev = g.y
  g.vy = g.vy + S.GRAVITY * dt
  g.y = g.y + g.vy * dt

  for _, p in ipairs(g.plats) do
    if p.vx then
      p.x = p.x + p.vx * dt
      if p.x < 0 or p.x > S.W - p.w then p.vx = -p.vx; p.x = math.max(0, math.min(S.W - p.w, p.x)) end
    end
    if p.broken then p.y = p.y + 160 * dt end
  end
  if g.vy > 0 then
    for _, p in ipairs(g.plats) do
      if not p.broken and prev + S.R <= p.y + 1 and g.y + S.R >= p.y
          and g.x > p.x - 6 and g.x < p.x + p.w + 6 then
        if p.kind == "crack" then
          p.broken = true
          ev[#ev + 1] = { "sfx", "a_hit", 0.6 }
        else
          g.y = p.y - S.R
          g.vy = -(p.kind == "spring" and S.SPRING or S.JUMP)
          ev[#ev + 1] = { "sfx", "a_jump", p.kind == "spring" and 1.8 or 1 }
          if p.kind == "spring" then p.used = 0.25 end
          break
        end
      end
    end
  end

  for i = #g.drones, 1, -1 do
    local d = g.drones[i]
    d.x = d.x + d.vx * dt
    if d.x < 12 or d.x > S.W - 12 then d.vx = -d.vx end
    if math.abs(d.x - g.x) < 18 and math.abs(d.y - g.y) < 16 then
      if g.vy > 0 and g.y < d.y - 3 then
        table.remove(g.drones, i)
        g.vy = -S.JUMP
        g.score = g.score + 150
        ev[#ev + 1] = { "burst", d.x, d.y, 18, "ink" }
        ev[#ev + 1] = { "label", d.x, d.y, "+150" }
        ev[#ev + 1] = { "sfx", "a_pick" }
      else
        g.over = true
        ev[#ev + 1] = { "burst", g.x, g.y, 30, "accent" }
        ev[#ev + 1] = { "sfx", "a_boom" }
        ev[#ev + 1] = { "shake", 0.3 }
        return
      end
    end
  end

  if g.y < S.MID then
    local up = S.MID - g.y
    g.y = S.MID
    g.climbed = g.climbed + up
    local before = math.floor(g.score / 1000)
    g.score = g.score + math.floor(g.climbed) - math.floor(g.climbed - up)
    g.topY = g.topY + up
    for _, list in ipairs({ g.plats, g.drones }) do
      for i = #list, 1, -1 do
        list[i].y = list[i].y + up
        if list[i].y > S.H + 30 then table.remove(list, i) end
      end
    end
    local stage = 1 + math.floor(g.climbed / 1500)
    if stage > g.stage then
      g.stage = stage
      ev[#ev + 1] = { "toast", "HIGHER! ZONE " .. stage }
      ev[#ev + 1] = { "sfx", "a_clear" }
    elseif math.floor(g.score / 1000) > before then
      ev[#ev + 1] = { "sfx", "a_pick" }
    end
  end
  while g.topY > -40 do add(g) end
  if g.y > S.H + S.R then
    g.over = true
    ev[#ev + 1] = { "sfx", "a_boom", 0.7 }
  end
end

-- La demo: ogni passo sceglie la piattaforma più alta che può ancora
-- raggiungere (in altezza e di lato) quando ci ricadrà sopra
function M.bot(g, input)
  local apex = g.y - (g.vy < 0 and g.vy * g.vy / (2 * S.GRAVITY) or 0)
  local best, bdx
  for _, p in ipairs(g.plats) do
    local drop = p.y - S.R - g.y
    local disc = g.vy * g.vy + 2 * S.GRAVITY * drop
    if p.kind ~= "crack" and p.y - S.R > apex + 3 and disc > 0 then
      local t = (-g.vy + math.sqrt(disc)) / S.GRAVITY
      local cx = p.x + p.w / 2 + (p.vx or 0) * t
      if p.vx then cx = math.max(p.w / 2, math.min(S.W - p.w / 2, cx)) end
      local dx = (cx - g.x + S.W / 2) % S.W - S.W / 2
      if math.abs(dx) < S.MOVE * t * 0.8 + p.w / 2 - 4 and (not best or p.y < best.y) then best, bdx = p, dx end
    end
  end
  if not best then return end
  local dx = bdx - g.vx * 0.1
  input.right, input.left = dx > 5, dx < -5
end

return M
