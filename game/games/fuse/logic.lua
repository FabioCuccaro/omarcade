-- Regole di FUSE (senza love.*): bombe in un labirinto.
-- Griglia 15x11: muri fissi, casse da far saltare, nemici in giro.
-- Spariti i nemici si apre l'uscita (nascosta sotto una cassa).
local S = {
  COLS = 15, ROWS = 11, CELL = 30,
  LEVELS = { { enemies = 3, speed = 1.5, crates = 0.5 }, { enemies = 4, speed = 2.0, crates = 0.55 },
             { enemies = 5, speed = 2.6, crates = 0.6 } },
  SPEED = 3.6, FUSE = 2.2, FLAME = 0.45, LIVES = 3,
}
S.W, S.H = S.COLS * S.CELL, S.ROWS * S.CELL
local M = { S = S }

local DIRS = { { "left", -1, 0 }, { "right", 1, 0 }, { "up", 0, -1 }, { "down", 0, 1 } }

local function key(x, y) return y * 100 + x end
local function wall(x, y)
  return x < 0 or y < 0 or x >= S.COLS or y >= S.ROWS or x == 0 or y == 0 or x == S.COLS - 1
    or y == S.ROWS - 1 or (x % 2 == 0 and y % 2 == 0)
end
M.wall = wall

local function startStage(g, ev)
  local rnd = g.rnd
  g.crates, g.bombs, g.flames, g.items = {}, {}, {}, {}
  local free = {}
  for y = 1, S.ROWS - 2 do
    for x = 1, S.COLS - 2 do
      if not wall(x, y) and x + y > 3 then
        if rnd() < g.L.crates then g.crates[key(x, y)] = true end
        free[#free + 1] = { x, y }
      end
    end
  end
  local crates = {}
  for k in pairs(g.crates) do crates[#crates + 1] = k end
  table.sort(crates)
  local function hide() return table.remove(crates, rnd(1, #crates)) end
  g.exit = hide()
  g.hidden = { [hide()] = "bomb", [hide()] = "range", [hide()] = g.stage % 2 == 0 and "speed" or "range" }
  g.enemies = {}
  local n = math.min(8, g.L.enemies + math.floor((g.stage - 1) / 2))
  while n > 0 do
    local c = free[rnd(1, #free)]
    local x, y = c[1], c[2]
    if x + y >= 9 then
      g.crates[key(x, y)] = nil
      g.hidden[key(x, y)] = nil
      -- un po' di spazio per muoversi, se no stanno fermi
      for _, d in ipairs(DIRS) do g.crates[key(x + d[2], y + d[3])] = nil end
      g.enemies[#g.enemies + 1] = { x = x, y = y, fx = x, fy = y, t = 1, dx = 0, dy = 0 }
      n = n - 1
    end
  end
  g.p = { x = 1, y = 1, fx = 1, fy = 1, t = 1, face = { 0, 1 } }
  g.clearT, g.deadT = nil, nil
  if ev then ev[#ev + 1] = { "toast", string.format("STAGE %02d", g.stage), 1.2 } end
end

function M.new(level, rnd)
  local g = { level = level, L = S.LEVELS[level], rnd = rnd, score = 0, stage = 1, lives = S.LIVES,
    maxBombs = 1, range = 2, speed = S.SPEED }
  startStage(g)
  return g
end

local function bombAt(g, x, y)
  for _, b in ipairs(g.bombs) do if b.x == x and b.y == y then return b end end
end
local function solid(g, x, y) return wall(x, y) or g.crates[key(x, y)] or bombAt(g, x, y) end

-- e.fx,fy -> e.x,y è il passo in corso; t va da 0 a 1
local function advance(e, speed, dt) e.t = math.min(1, e.t + speed * dt) end
local function try(g, e, dx, dy)
  if solid(g, e.x + dx, e.y + dy) then return false end
  e.fx, e.fy, e.x, e.y, e.t, e.dx, e.dy = e.x, e.y, e.x + dx, e.y + dy, 0, dx, dy
  return true
end
function M.pos(e) return e.fx + (e.x - e.fx) * e.t, e.fy + (e.y - e.fy) * e.t end

function M.drop(g, ev)
  local p = g.p
  local x, y = p.x, p.y
  if p.t < 0.5 then x, y = p.fx, p.fy end
  if #g.bombs >= g.maxBombs or bombAt(g, x, y) then return false end
  g.bombs[#g.bombs + 1] = { x = x, y = y, t = S.FUSE, range = g.range }
  ev[#ev + 1] = { "sfx", "a_tick", 0.5 }
  return true
end

-- Le celle che una bomba brucerà; stop = la cassa ferma la fiamma
function M.reach(g, b)
  local out = { { b.x, b.y } }
  for _, d in ipairs(DIRS) do
    for i = 1, b.range do
      local x, y = b.x + d[2] * i, b.y + d[3] * i
      if wall(x, y) then break end
      out[#out + 1] = { x, y }
      if g.crates[key(x, y)] then break end
    end
  end
  return out
end

local function explode(g, b, ev)
  for i, o in ipairs(g.bombs) do if o == b then table.remove(g.bombs, i) break end end
  local cells = M.reach(g, b)
  for _, c in ipairs(cells) do
    local x, y = c[1], c[2]
    local k = key(x, y)
    if g.crates[k] then
      g.crates[k] = nil
      g.score = g.score + 10
      g.items[k] = g.hidden[k]
      g.hidden[k] = nil
      ev[#ev + 1] = { "burst", (x + 0.5) * S.CELL, (y + 0.5) * S.CELL, 8, "mid" }
      g.flames[k] = S.FLAME
    else
      g.flames[k] = S.FLAME
      g.items[k] = nil
      local other = bombAt(g, x, y)
      if other then other.t = math.min(other.t, 0.08) end      -- a catena
    end
  end
  ev[#ev + 1] = { "sfx", "a_boom", 1.2 }
  ev[#ev + 1] = { "shake", 0.2 }
end

local function die(g, ev)
  local x, y = M.pos(g.p)
  g.lives = g.lives - 1
  g.deadT = 1.4
  ev[#ev + 1] = { "burst", (x + 0.5) * S.CELL, (y + 0.5) * S.CELL, 30, "accent" }
  ev[#ev + 1] = { "sfx", "a_boom", 0.6 }
  ev[#ev + 1] = { "buzz", 0.08 }
end

function M.step(g, dt, input, ev)
  if g.over then return end
  if g.clearT then
    g.clearT = g.clearT - dt
    if g.clearT <= 0 then g.stage = g.stage + 1; startStage(g, ev) end
    return
  end

  for i = #g.bombs, 1, -1 do
    local b = g.bombs[i]
    if b then
      b.t = b.t - dt
      if b.t <= 0 then explode(g, b, ev) end
    end
  end
  for k, t in pairs(g.flames) do
    g.flames[k] = t > dt and t - dt or nil
  end

  if g.deadT then
    g.deadT = g.deadT - dt
    if g.deadT <= 0 then
      if g.lives <= 0 then g.over = true return end
      g.p = { x = 1, y = 1, fx = 1, fy = 1, t = 1, face = { 0, 1 } }
      g.bombs, g.flames, g.deadT, g.safe = {}, {}, nil, 2
      -- i nemici vicini alla partenza tornano lontano
      for _, e in ipairs(g.enemies) do
        if e.x + e.y < 9 then e.x, e.y = S.COLS - 2, S.ROWS - 2; e.fx, e.fy, e.t = e.x, e.y, 1 end
      end
    end
    return
  end

  local p = g.p
  advance(p, g.speed, dt)
  if input.hit.bomb then M.drop(g, ev) end
  local want
  for _, d in ipairs(DIRS) do
    if input[d[1]] and (not want or input.hit[d[1]]) then want = d end
  end
  if want then
    local dx, dy = want[2], want[3]
    if p.t < 1 and dx == -(p.x - p.fx) and dy == -(p.y - p.fy) then
      p.x, p.y, p.fx, p.fy, p.t = p.fx, p.fy, p.x, p.y, 1 - p.t      -- dietrofront subito
    elseif p.t >= 1 then
      try(g, p, dx, dy)
    end
    p.face = { dx, dy }
  end

  local px, py = M.pos(p)
  local cx, cy = math.floor(px + 0.5), math.floor(py + 0.5)
  local item = g.items[key(cx, cy)]
  if item then
    g.items[key(cx, cy)] = nil
    if item == "bomb" then g.maxBombs = math.min(6, g.maxBombs + 1)
    elseif item == "range" then g.range = math.min(7, g.range + 1)
    else g.speed = math.min(5.6, g.speed + 0.6) end
    g.score = g.score + 50
    ev[#ev + 1] = { "sfx", "a_pick" }
    ev[#ev + 1] = { "toast", item == "bomb" and "ONE MORE BOMB" or item == "range" and "LONGER FLAMES" or "FASTER" }
  end

  for i = #g.enemies, 1, -1 do
    local e = g.enemies[i]
    advance(e, g.L.speed, dt)
    if e.t >= 1 then
      local options = {}
      for _, d in ipairs(DIRS) do
        if not solid(g, e.x + d[2], e.y + d[3]) and not g.flames[key(e.x + d[2], e.y + d[3])] then
          options[#options + 1] = d
        end
      end
      if #options > 0 then
        local pick = options[g.rnd(1, #options)]
        -- di solito tira dritto; ogni tanto gira
        for _, d in ipairs(options) do
          if d[2] == e.dx and d[3] == e.dy and g.rnd() < 0.7 then pick = d end
        end
        try(g, e, pick[2], pick[3])
      end
    end
    local ex, ey = M.pos(e)
    if g.flames[key(math.floor(ex + 0.5), math.floor(ey + 0.5))] then
      table.remove(g.enemies, i)
      g.score = g.score + 200
      ev[#ev + 1] = { "label", (ex + 0.5) * S.CELL, (ey + 0.5) * S.CELL, "+200" }
      ev[#ev + 1] = { "burst", (ex + 0.5) * S.CELL, (ey + 0.5) * S.CELL, 16, "ink" }
      ev[#ev + 1] = { "sfx", "a_hit" }
      if #g.enemies == 0 then ev[#ev + 1] = { "toast", "EXIT OPEN" } end
    end
  end

  g.safe = math.max(0, (g.safe or 0) - dt)
  local hit = g.flames[key(cx, cy)]
  for _, e in ipairs(g.enemies) do
    local ex, ey = M.pos(e)
    if g.safe <= 0 and math.abs(ex - px) + math.abs(ey - py) < 0.6 then hit = true end
  end
  if hit then die(g, ev) return end

  if #g.enemies == 0 and not g.crates[g.exit] and key(cx, cy) == g.exit then
    g.clearT = 1.6
    g.score = g.score + 500
    ev[#ev + 1] = { "sfx", "a_clear" }
    ev[#ev + 1] = { "toast", "STAGE CLEAR · +500", 1.6 }
  end
end

-- =========================================================
-- La DEMO: cerca (in ampiezza) la cella sicura più utile
-- =========================================================
local function search(g, sx, sy, danger, goal)
  local seen, queue, head = { [key(sx, sy)] = true }, { { sx, sy } }, 1
  while queue[head] do
    local c = queue[head]
    head = head + 1
    if goal(c[1], c[2]) then return c end
    for _, d in ipairs(DIRS) do
      local x, y = c[1] + d[2], c[2] + d[3]
      local k = key(x, y)
      if not seen[k] and not solid(g, x, y) and not g.flames[k] and (not danger[k] or danger[key(sx, sy)]) then
        seen[k] = true
        queue[#queue + 1] = { x, y, first = c.first or d }
      end
    end
  end
end

function M.bot(g, input)
  if g.clearT or g.deadT or g.p.t < 1 then return end
  local danger = {}
  for _, b in ipairs(g.bombs) do
    for _, c in ipairs(M.reach(g, b)) do danger[key(c[1], c[2])] = true end
  end
  for _, e in ipairs(g.enemies) do
    danger[key(e.x, e.y)] = true
  end
  local p = g.p
  local function go(c) if c and c.first then input[c.first[1]] = true end end
  if danger[key(p.x, p.y)] then
    go(search(g, p.x, p.y, danger, function(x, y) return not danger[key(x, y)] end))
    return
  end
  -- una bomba qui servirebbe? e dopo si scappa?
  local function useful(x, y)
    for _, c in ipairs(M.reach(g, { x = x, y = y, range = g.range })) do
      if g.crates[key(c[1], c[2])] then return true end
      for _, e in ipairs(g.enemies) do if e.x == c[1] and e.y == c[2] then return true end end
    end
    return false
  end
  if #g.bombs == 0 and useful(p.x, p.y) then
    local after = {}
    for k in pairs(danger) do after[k] = true end
    for _, c in ipairs(M.reach(g, { x = p.x, y = p.y, range = g.range })) do after[key(c[1], c[2])] = true end
    if search(g, p.x, p.y, after, function(x, y) return not after[key(x, y)] end) then
      input.bomb, input.hit.bomb = true, true
      return
    end
  end
  if #g.bombs > 0 then return end
  local open = #g.enemies == 0 and not g.crates[g.exit]
  go(search(g, p.x, p.y, danger, function(x, y)
    if x == p.x and y == p.y then return false end
    if open then return key(x, y) == g.exit end
    return g.items[key(x, y)] or useful(x, y)
  end))
end

return M
