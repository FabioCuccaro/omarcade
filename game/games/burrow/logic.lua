-- Regole di BURROW (senza love.*): scavi gallerie sotto terra.
-- I mostri si gonfiano con la pompa (4 colpi e scoppiano) o restano
-- sotto i sassi, che cadono quando scavi il terreno che li regge.
local S = {
  COLS = 15, ROWS = 11, CELL = 30,
  LEVELS = { { enemies = 3, speed = 1.6 }, { enemies = 4, speed = 2.1 }, { enemies = 5, speed = 2.6 } },
  SPEED = 3.4, PUMP_RANGE = 3, PUMP_EVERY = 0.28, DEFLATE = 0.9, POPS = 4,
  GHOST_AFTER = 7, ROCK_WAIT = 0.6, ROCK_SPEED = 7, LIVES = 3,
}
S.W, S.H = S.COLS * S.CELL, S.ROWS * S.CELL
local M = { S = S }

local DIRS = { { "left", -1, 0 }, { "right", 1, 0 }, { "up", 0, -1 }, { "down", 0, 1 } }
local function key(x, y) return y * 100 + x end
local function inside(x, y) return x >= 0 and x < S.COLS and y >= 0 and y < S.ROWS end

local function rockAt(g, x, y)
  for _, r in ipairs(g.rocks) do if r.x == x and math.floor(r.y + 0.5) == y then return r end end
end

local function spawnPlayer(g)
  g.p = { x = 7, y = 0, fx = 7, fy = 0, t = 1, face = { 0, 1 } }
  g.hose, g.deadT, g.safe = nil, nil, 2
end

local function startStage(g, ev)
  local rnd = g.rnd
  g.open, g.rocks, g.enemies = {}, {}, {}
  for x = 0, S.COLS - 1 do g.open[key(x, 0)] = true end      -- il prato in cima
  for y = 1, 5 do g.open[key(7, y)] = true end               -- il pozzo di partenza
  g.open[key(6, 5)], g.open[key(8, 5)] = true, true
  local n = math.min(7, g.L.enemies + math.floor((g.stage - 1) / 2))
  local spots = { { 1, 3, 1 }, { 11, 3, 1 }, { 2, 8, 0 }, { 12, 8, 0 }, { 6, 9, 1 }, { 1, 6, 0 }, { 13, 6, 0 } }
  for i = 1, n do
    local s = table.remove(spots, rnd(1, #spots))
    for k = -1, 1 do
      local x, y = s[1] + (s[3] == 1 and k or 0), s[2] + (s[3] == 0 and k or 0)
      if inside(x, y) then g.open[key(x, y)] = true end
    end
    g.enemies[i] = { x = s[1], y = s[2], fx = s[1], fy = s[2], t = 1, air = 0, airT = 0, wait = 1.5 + i * 0.3,
      ghost = 0, ghostT = S.GHOST_AFTER + rnd() * 6 }
  end
  local rocks = 0
  while rocks < 4 do
    local x, y = rnd(1, S.COLS - 2), rnd(2, S.ROWS - 4)
    if x ~= 7 and not g.open[key(x, y)] and not g.open[key(x, y + 1)] and not rockAt(g, x, y) then
      g.rocks[#g.rocks + 1] = { x = x, y = y, state = "still", t = 0 }
      rocks = rocks + 1
    end
  end
  spawnPlayer(g)
  g.safe, g.clearT = 0, nil
  if ev then ev[#ev + 1] = { "toast", string.format("ROUND %02d", g.stage), 1.2 } end
end

function M.new(level, rnd)
  local g = { level = level, L = S.LEVELS[level], rnd = rnd, score = 0, stage = 1, lives = S.LIVES }
  startStage(g)
  return g
end

function M.pos(e) return e.fx + (e.x - e.fx) * e.t, e.fy + (e.y - e.fy) * e.t end
local function move(e, x, y) e.fx, e.fy, e.x, e.y, e.t = e.x, e.y, x, y, 0 end
local function center(x, y) return (x + 0.5) * S.CELL, (y + 0.5) * S.CELL end

local function die(g, ev)
  local x, y = center(M.pos(g.p))
  g.lives, g.deadT, g.hose = g.lives - 1, 1.5, nil
  ev[#ev + 1] = { "burst", x, y, 30, "accent" }
  ev[#ev + 1] = { "sfx", "a_boom", 0.6 }
  ev[#ev + 1] = { "buzz", 0.08 }
end

local function kill(g, i, points, ev)
  local x, y = center(M.pos(g.enemies[i]))
  table.remove(g.enemies, i)
  g.score = g.score + points
  ev[#ev + 1] = { "label", x, y, "+" .. points }
  ev[#ev + 1] = { "burst", x, y, 22, "ink" }
  ev[#ev + 1] = { "sfx", "a_boom", 1.6 }
end

-- La pompa: parte davanti a te e si attacca al primo mostro
local function pump(g, ev)
  local p = g.p
  if g.hose and g.hose.target then
    if g.hose.cool > 0 then return end
    local e = g.hose.target
    e.air, e.airT, g.hose.cool = e.air + 1, S.DEFLATE, S.PUMP_EVERY
    ev[#ev + 1] = { "sfx", "a_jump", 0.7 + e.air * 0.25 }
    return
  end
  local px, py = M.pos(p)
  local dx, dy = p.face[1], p.face[2]
  g.hose = { len = 0, t = 0.18, cool = 0 }
  ev[#ev + 1] = { "sfx", "a_shoot", 1.6 }
  for i = 1, S.PUMP_RANGE do
    local x, y = math.floor(px + dx * i + 0.5), math.floor(py + dy * i + 0.5)
    local prev = i == 1 and { math.floor(px + 0.5), math.floor(py + 0.5) }
    for _, e in ipairs(g.enemies) do
      local ex, ey = M.pos(e)
      if e.ghost == 0 and (math.abs(ex - (px + dx * i)) < 0.7 and math.abs(ey - (py + dy * i)) < 0.7
          or prev and math.abs(ex - prev[1]) < 0.5 and math.abs(ey - prev[2]) < 0.5) then
        g.hose.len, g.hose.target, g.hose.cool = i, e, S.PUMP_EVERY
        e.air, e.airT = e.air + 1, S.DEFLATE
        return
      end
    end
    if not g.open[key(x, y)] or rockAt(g, x, y) then break end
    g.hose.len = i
  end
end

-- La strada più breve nelle gallerie verso il giocatore: il primo passo
local function path(g, e, tx, ty)
  local seen, queue, head = { [key(e.x, e.y)] = true }, { { e.x, e.y } }, 1
  while queue[head] do
    local c = queue[head]
    head = head + 1
    if c[1] == tx and c[2] == ty then return c.first end
    for _, d in ipairs(DIRS) do
      local x, y = c[1] + d[2], c[2] + d[3]
      local k = key(x, y)
      if not seen[k] and g.open[k] and not rockAt(g, x, y) then
        seen[k] = true
        queue[#queue + 1] = { x, y, first = c.first or { x, y } }
      end
    end
  end
end

local function enemyStep(g, e, dt)
  if e.wait > 0 then e.wait = e.wait - dt return end
  local p = g.p
  if e.ghost > 0 then
    e.ghost = e.ghost + dt
    e.t = math.min(1, e.t + g.L.speed * 0.6 * dt)
  else
    e.ghostT = e.ghostT - dt
    e.t = math.min(1, e.t + (g.L.speed + math.min(1.2, (g.stage - 1) * 0.15)) * dt)
  end
  if e.t < 1 then return end
  if e.ghost > 0.8 and g.open[key(e.x, e.y)] and not rockAt(g, e.x, e.y) then
    e.ghost, e.ghostT = 0, S.GHOST_AFTER + g.rnd() * 6
  end
  local tx, ty = p.x, p.y
  if e.ghost == 0 then
    local step = path(g, e, tx, ty)
    if step and e.ghostT > 0 then move(e, step[1], step[2]) return end
    e.ghost = 0.01          -- nessuna strada (o si è stufato): attraversa la terra
  end
  local dx, dy = tx - e.x, ty - e.y
  if dx == 0 and dy == 0 then return end
  if math.abs(dx) > math.abs(dy) then move(e, e.x + (dx > 0 and 1 or -1), e.y)
  else move(e, e.x, e.y + (dy > 0 and 1 or -1)) end
end

local function rocks(g, dt, ev)
  for i = #g.rocks, 1, -1 do
    local r = g.rocks[i]
    local y = math.floor(r.y)
    if r.state == "still" then
      if y + 1 < S.ROWS and g.open[key(r.x, y + 1)] then r.state, r.t = "wobble", S.ROCK_WAIT end
    elseif r.state == "wobble" then
      r.t = r.t - dt
      if r.t <= 0 then r.state, r.dist, r.crushed = "fall", 0, 0; g.open[key(r.x, y)] = true end
    else
      local step = S.ROCK_SPEED * dt
      local next = math.floor(r.y + step)
      if r.y + step > y and (y + 1 >= S.ROWS or not g.open[key(r.x, math.ceil(r.y + step))]) then
        table.remove(g.rocks, i)
        ev[#ev + 1] = { "burst", (r.x + 0.5) * S.CELL, (y + 0.9) * S.CELL, 20, "mid" }
        ev[#ev + 1] = { "sfx", "a_boom", 0.8 }
        ev[#ev + 1] = { "shake", 0.25 }
      else
        r.y = r.y + step
        for k = #g.enemies, 1, -1 do
          local ex, ey = M.pos(g.enemies[k])
          if math.abs(ex - r.x) < 0.6 and math.abs(ey - r.y) < 0.6 then
            r.crushed = r.crushed + 1
            kill(g, k, 1000 * r.crushed, ev)
          end
        end
        if not g.deadT then
          local px, py = M.pos(g.p)
          if math.abs(px - r.x) < 0.6 and math.abs(py - r.y) < 0.6 then die(g, ev) end
        end
      end
    end
  end
end

function M.step(g, dt, input, ev)
  if g.over then return end
  if g.clearT then
    g.clearT = g.clearT - dt
    if g.clearT <= 0 then g.stage = g.stage + 1; startStage(g, ev) end
    return
  end
  rocks(g, dt, ev)
  if g.deadT then
    g.deadT = g.deadT - dt
    if g.deadT <= 0 then
      if g.lives <= 0 then g.over = true return end
      spawnPlayer(g)
      for _, e in ipairs(g.enemies) do e.wait, e.air = 2, 0 end
    end
    return
  end
  g.safe = math.max(0, g.safe - dt)

  local p = g.p
  p.t = math.min(1, p.t + S.SPEED * (p.digging and 0.75 or 1) * dt)
  local want
  for _, d in ipairs(DIRS) do
    if input[d[1]] and (not want or input.hit[d[1]]) then want = d end
  end
  if g.hose then
    g.hose.cool = g.hose.cool - dt
    g.hose.t = g.hose.t - dt
    local e = g.hose.target
    if want or (e and (e.air <= 0 or e.gone)) or (not e and g.hose.t <= 0) then g.hose = nil end
  end
  if input.pump and p.t >= 0.6 then pump(g, ev) end
  if want and not input.pump then
    local dx, dy = want[2], want[3]
    p.face = { dx, dy }
    if p.t < 1 and dx == -(p.x - p.fx) and dy == -(p.y - p.fy) then
      p.x, p.y, p.fx, p.fy, p.t = p.fx, p.fy, p.x, p.y, 1 - p.t
    elseif p.t >= 1 then
      local x, y = p.x + dx, p.y + dy
      if inside(x, y) and not rockAt(g, x, y) then
        p.digging = not g.open[key(x, y)]
        if p.digging then
          g.open[key(x, y)] = true
          g.score = g.score + 10
          ev[#ev + 1] = { "sfx", "a_tick", 0.35 }
        end
        move(p, x, y)
      end
    end
  end

  local px, py = M.pos(p)
  for i = #g.enemies, 1, -1 do
    local e = g.enemies[i]
    if e.air >= S.POPS then
      e.gone = true
      -- più giù è, più vale
      kill(g, i, 200 + 100 * math.floor(e.y / 3), ev)
      g.hose = nil
    elseif e.air > 0 then
      e.airT = e.airT - dt
      if e.airT <= 0 then e.air, e.airT = e.air - 1, S.DEFLATE end
    else
      enemyStep(g, e, dt)
      local ex, ey = M.pos(e)
      if g.safe <= 0 and not g.deadT and math.abs(ex - px) + math.abs(ey - py) < 0.6 then die(g, ev) end
    end
  end

  if #g.enemies == 0 and not g.deadT then
    g.clearT = 1.8
    g.score = g.score + 500
    g.hose = nil
    ev[#ev + 1] = { "sfx", "a_clear" }
    ev[#ev + 1] = { "toast", "ALL CLEAR · +500", 1.8 }
  end
end

-- La demo: va verso il mostro più vicino, si gira e pompa
function M.bot(g, input)
  if g.clearT or g.deadT then return end
  local p = g.p
  local px, py = M.pos(p)
  if g.hose and g.hose.target then input.pump = true return end
  local best, dist
  for _, e in ipairs(g.enemies) do
    local ex, ey = M.pos(e)
    local d = math.abs(ex - px) + math.abs(ey - py)
    if not best or d < dist then best, dist = e, d end
  end
  if not best then return end
  local ex, ey = M.pos(best)
  local dx, dy = ex - px, ey - py
  -- a tiro (stessa riga o colonna, galleria libera)? girati e pompa
  if best.ghost == 0 and (math.abs(dy) < 0.4 and math.abs(dx) < S.PUMP_RANGE or
      math.abs(dx) < 0.4 and math.abs(dy) < S.PUMP_RANGE) and p.t >= 1 then
    local fx, fy = 0, 0
    if math.abs(dx) > math.abs(dy) then fx = dx > 0 and 1 or -1 else fy = dy > 0 and 1 or -1 end
    local clear = true
    for i = 1, math.floor(dist + 0.5) do
      if not g.open[key(p.x + fx * i, p.y + fy * i)] then clear = false end
    end
    if clear then
      p.face = { fx, fy }
      input.pump = true
      return
    end
  end
  if p.t < 1 then return end
  if dist < 1.6 then return end
  -- scava verso di lui, evitando di passare sotto i sassi
  local tries = { { dx > 0 and "right" or "left", dx > 0 and 1 or -1, 0, math.abs(dx) },
                  { dy > 0 and "down" or "up", 0, dy > 0 and 1 or -1, math.abs(dy) } }
  if tries[2][4] > tries[1][4] then tries[1], tries[2] = tries[2], tries[1] end
  for _, t in ipairs(tries) do
    local x, y = p.x + t[2], p.y + t[3]
    local r = rockAt(g, x, y - 1) or rockAt(g, x, y - 2)
    if t[4] > 0.3 and inside(x, y) and not rockAt(g, x, y) and not r then input[t[1]] = true return end
  end
  input[p.x > 0 and "left" or "right"] = true
end

return M
