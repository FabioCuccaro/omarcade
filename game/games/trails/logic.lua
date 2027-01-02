-- Regole di TRAILS (senza love.*): ognuno lascia una scia, chi ci
-- sbatte è fuori. Vinci il round se resti l'ultimo.
local S = {
  COLS = 68, ROWS = 43, CELL = 8,
  LEVELS = { { rivals = 1, rate = 16, smart = 0.6 }, { rivals = 2, rate = 20, smart = 0.85 },
             { rivals = 3, rate = 24, smart = 1 } },
  LIVES = 3, OUT = 100, WIN = 300, READY = 1.2,
}
S.W, S.H = S.COLS * S.CELL, S.ROWS * S.CELL
local M = { S = S }

local DIRS = { left = { -1, 0 }, right = { 1, 0 }, up = { 0, -1 }, down = { 0, 1 } }
local ORDER = { "left", "up", "right", "down" }
local function key(x, y) return y * 100 + x end

function M.free(g, x, y)
  return x >= 0 and y >= 0 and x < S.COLS and y < S.ROWS and not g.cells[key(x, y)]
end

local function startRound(g, ev)
  g.cells, g.bikes = {}, {}
  local mx, my = math.floor(S.COLS / 2), math.floor(S.ROWS / 2)
  local starts = { { 12, my, "right" }, { S.COLS - 13, my, "left" }, { mx, 7, "down" }, { mx, S.ROWS - 8, "up" } }
  for i = 1, 1 + g.L.rivals do
    local s = starts[i]
    g.bikes[i] = { x = s[1], y = s[2], dir = s[3], alive = true, path = { { s[1], s[2] } }, queue = {} }
    g.cells[key(s[1], s[2])] = i
  end
  g.ready, g.tick, g.endT = S.READY, 0, nil
  if ev then ev[#ev + 1] = { "toast", string.format("ROUND %02d", g.stage), S.READY } end
end

function M.new(level, rnd)
  local g = { level = level, L = S.LEVELS[level], rnd = rnd, score = 0, stage = 1, lives = S.LIVES }
  startRound(g)
  return g
end

local opposite = { left = "right", right = "left", up = "down", down = "up" }

-- Si possono accodare due svolte: le curve strette riescono sempre
function M.turn(bike, dir)
  local last = bike.queue[#bike.queue] or bike.dir
  if dir ~= last and dir ~= opposite[last] and #bike.queue < 2 then bike.queue[#bike.queue + 1] = dir end
end

-- Quante celle si raggiungono da (x, y), contando fino a `cap`
local function room(g, x, y, cap)
  if not M.free(g, x, y) then return 0 end
  local seen, queue, head = { [key(x, y)] = true }, { { x, y } }, 1
  while queue[head] and #queue < cap do
    local c = queue[head]
    head = head + 1
    for _, name in ipairs(ORDER) do
      local nx, ny = c[1] + DIRS[name][1], c[2] + DIRS[name][2]
      if not seen[key(nx, ny)] and M.free(g, nx, ny) then
        seen[key(nx, ny)] = true
        queue[#queue + 1] = { nx, ny }
      end
    end
  end
  return math.min(#queue, cap)
end

-- La scelta del computer: la direzione con più spazio; a parità va
-- dritto, o verso il giocatore per chiuderlo
function M.think(g, i, smart)
  local b, you = g.bikes[i], g.bikes[1]
  local best, choice = -1e9, b.dir
  for _, name in ipairs(ORDER) do
    if name ~= opposite[b.dir] then
      local x, y = b.x + DIRS[name][1], b.y + DIRS[name][2]
      local v = room(g, x, y, math.floor(60 + 500 * smart)) * 10
      if name == b.dir then v = v + 8 end
      if i ~= 1 and you.alive then v = v - (math.abs(you.x - x) + math.abs(you.y - y)) * 0.15 * smart end
      -- un muro subito davanti alla testa degli altri: rischio di scontro
      for j, o in ipairs(g.bikes) do
        if j ~= i and o.alive and math.abs(o.x - x) + math.abs(o.y - y) == 1 then v = v - 60 * smart end
      end
      -- un filo di caso, e ai livelli bassi ogni tanto uno sbaglio vero
      v = v + g.rnd() * 6
      if g.rnd() < (1 - smart) * 0.1 then v = v + g.rnd() * 300 end
      if v > best then best, choice = v, name end
    end
  end
  return choice
end

local function crash(g, i, ev)
  local b = g.bikes[i]
  b.alive = false
  ev[#ev + 1] = { "burst", (b.x + 0.5) * S.CELL, (b.y + 0.5) * S.CELL, 30, i == 1 and "accent" or "ink" }
  ev[#ev + 1] = { "sfx", "a_boom", i == 1 and 0.8 or 1.5 }
  ev[#ev + 1] = { "shake", i == 1 and 0.35 or 0.15 }
  if i == 1 then
    ev[#ev + 1] = { "buzz", 0.08 }
  elseif g.bikes[1].alive then
    g.score = g.score + S.OUT
    ev[#ev + 1] = { "label", (b.x + 0.5) * S.CELL, (b.y + 0.5) * S.CELL, "+" .. S.OUT }
  end
end

local function move(g, ev)
  local targets = {}
  for i, b in ipairs(g.bikes) do
    if b.alive then
      if i > 1 then b.dir = M.think(g, i, g.L.smart)
      elseif b.queue[1] then b.dir = table.remove(b.queue, 1) end
      targets[i] = { b.x + DIRS[b.dir][1], b.y + DIRS[b.dir][2] }
    end
  end
  local dead = {}
  for i, t in pairs(targets) do
    if not M.free(g, t[1], t[2]) then dead[i] = true end
    for j, u in pairs(targets) do                       -- scontro frontale
      if i ~= j and t[1] == u[1] and t[2] == u[2] then dead[i] = true end
    end
  end
  for i = 1, #g.bikes do
    local t = targets[i]
    if t and dead[i] then
      crash(g, i, ev)
    elseif t then
      local b = g.bikes[i]
      b.x, b.y = t[1], t[2]
      g.cells[key(b.x, b.y)] = i
      local last = b.path[#b.path]
      local prev = b.path[#b.path - 1]
      if prev and (prev[1] == last[1] and last[1] == b.x or prev[2] == last[2] and last[2] == b.y) then
        last[1], last[2] = b.x, b.y
      else
        b.path[#b.path + 1] = { b.x, b.y }
      end
    end
  end
end

function M.step(g, dt, input, ev)
  if g.over then return end
  for name in pairs(DIRS) do
    if input.hit[name] then M.turn(g.bikes[1], name) end
  end
  if input.steer then M.turn(g.bikes[1], input.steer) end
  if g.endT then
    g.endT = g.endT - dt
    if g.endT <= 0 then
      if g.lives <= 0 then g.over = true return end
      if g.won then g.stage = g.stage + 1 end
      startRound(g, ev)
    end
    return
  end
  if g.ready > 0 then g.ready = g.ready - dt return end
  g.tick = g.tick + dt * (g.L.rate + math.min(10, g.stage - 1))
  while g.tick >= 1 and not g.endT do
    g.tick = g.tick - 1
    move(g, ev)
    local rivals = 0
    for i = 2, #g.bikes do if g.bikes[i].alive then rivals = rivals + 1 end end
    if not g.bikes[1].alive then
      g.lives, g.won, g.endT = g.lives - 1, false, 1.6
      ev[#ev + 1] = { "toast", g.lives > 0 and "YOU CRASHED" or "NO BIKES LEFT", 1.6 }
    elseif rivals == 0 then
      g.won, g.endT = true, 1.6
      g.score = g.score + S.WIN
      ev[#ev + 1] = { "toast", "ROUND WON · +" .. S.WIN, 1.6 }
      ev[#ev + 1] = { "sfx", "a_clear" }
    else
      g.score = g.score + 1
    end
  end
end

-- La demo guida con la testa del computer
function M.bot(g, input)
  local b = g.bikes[1]
  if g.ready > 0 or g.endT or #b.queue > 0 or g.tick + 0.5 < 1 then return end
  local dir = M.think(g, 1, 1)
  if dir ~= b.dir then input.steer = dir end
end

return M
