-- Regole di CRAWLER (senza love.*): il millepiedi tra i funghi.
-- Scende a zig-zag su una griglia; dove lo colpisci nasce un fungo e
-- il millepiedi si spezza in due. In basso ti muovi tu e spari.
local S = {
  COLS = 30, ROWS = 28, CELL = 12, ZONE = 22,   -- dalla riga ZONE in giù c'è il tiratore
  LEVELS = { { rate = 9, shrooms = 30 }, { rate = 12, shrooms = 42 }, { rate = 15, shrooms = 55 } },
  MOVE = 190, BULLET = 520, LENGTH = 12, LIVES = 3, EXTRA = 12000,
}
S.W, S.H = S.COLS * S.CELL, S.ROWS * S.CELL
local M = { S = S }

local function key(x, y) return y * 100 + x end

local function plant(g, x, y, hp)
  if y >= 1 and y < S.ROWS - 1 and x >= 0 and x < S.COLS then g.shrooms[key(x, y)] = hp or 4 end
end

local function startWave(g, ev)
  g.chains = {}
  local cells = {}
  local len = math.max(6, S.LENGTH - math.floor((g.stage - 1) / 2))
  for i = 1, len do cells[i] = { x = S.COLS / 2 - 1 + i - 1, y = 0, px = S.COLS / 2 - 1 + i, py = 0 } end
  g.chains[1] = { cells = cells, dx = -1, dy = 1 }
  -- dopo la prima ondata arrivano anche teste sole, veloci da prendere
  for i = 1, math.min(5, g.stage - 1) do
    local x = g.rnd(0, S.COLS - 1)
    g.chains[#g.chains + 1] = { cells = { { x = x, y = 0, px = x, py = 0 } }, dx = i % 2 == 0 and 1 or -1, dy = 1 }
  end
  g.tick, g.spiderT = 0, 4
  if ev then ev[#ev + 1] = { "toast", string.format("WAVE %02d", g.stage), 1.2 } end
end

local function home(g) g.px, g.py = S.W / 2, S.H - S.CELL end

function M.new(level, rnd)
  local g = { level = level, L = S.LEVELS[level], rnd = rnd, score = 0, stage = 1, lives = S.LIVES,
    shrooms = {}, safe = 1, nextLife = S.EXTRA }
  for _ = 1, g.L.shrooms do plant(g, rnd(0, S.COLS - 1), rnd(2, S.ROWS - 4)) end
  home(g)
  startWave(g)
  return g
end

-- Un passo di una catena: la testa decide, il corpo segue
local function stepChain(g, ch)
  local h = ch.cells[1]
  local nx, ny = h.x + ch.dx, h.y
  if nx < 0 or nx >= S.COLS or g.shrooms[key(nx, ny)] then
    if ny + ch.dy >= S.ROWS then ch.dy = -1 end
    if ch.dy < 0 and ny + ch.dy < S.ZONE then ch.dy = 1 end
    nx, ny = h.x, h.y + ch.dy
    ch.dx = -ch.dx
  end
  for i = #ch.cells, 2, -1 do
    local c, p = ch.cells[i], ch.cells[i - 1]
    c.px, c.py, c.x, c.y = c.x, c.y, p.x, p.y
  end
  h.px, h.py, h.x, h.y = h.x, h.y, nx, ny
end

local function hitChain(g, ci, i, ev)
  local ch = g.chains[ci]
  local c = ch.cells[i]
  plant(g, c.x, c.y)
  local points = i == 1 and 100 or 10
  g.score = g.score + points
  ev[#ev + 1] = { "burst", (c.x + 0.5) * S.CELL, (c.y + 0.5) * S.CELL, 10, "accent" }
  ev[#ev + 1] = { "sfx", "a_hit", i == 1 and 1.6 or 1 }
  local front, back = {}, {}
  for k = 1, i - 1 do front[#front + 1] = ch.cells[k] end
  for k = i + 1, #ch.cells do back[#back + 1] = ch.cells[k] end
  table.remove(g.chains, ci)
  if #front > 0 then g.chains[#g.chains + 1] = { cells = front, dx = ch.dx, dy = ch.dy } end
  if #back > 0 then g.chains[#g.chains + 1] = { cells = back, dx = ch.dx, dy = ch.dy } end
end

local function die(g, ev)
  g.lives = g.lives - 1
  ev[#ev + 1] = { "burst", g.px, g.py, 30, "ink" }
  ev[#ev + 1] = { "sfx", "a_boom" }
  ev[#ev + 1] = { "shake", 0.35 }
  ev[#ev + 1] = { "buzz", 0.08 }
  if g.lives <= 0 then g.over = true return end
  -- ripartenza: zona libera, millepiedi di nuovo dall'alto
  g.spider, g.bullet, g.safe = nil, nil, 1.5
  for k in pairs(g.shrooms) do if math.floor(k / 100) >= S.ZONE then g.shrooms[k] = nil end end
  home(g)
  startWave(g)
end

local function solid(g, x, y)
  return g.shrooms[key(math.floor(x / S.CELL), math.floor(y / S.CELL))]
end

local function movePlayer(g, mx, my)
  local nx = math.max(6, math.min(S.W - 6, g.px + mx))
  if not solid(g, nx, g.py) then g.px = nx end
  local ny = math.max(S.ZONE * S.CELL + 6, math.min(S.H - 6, g.py + my))
  if not solid(g, g.px, ny) then g.py = ny end
end

function M.step(g, dt, input, ev)
  if g.over then return end
  g.safe = math.max(0, g.safe - dt)
  local k = S.MOVE * dt
  local mx = (input.right and k or 0) - (input.left and k or 0)
  local my = (input.down and k or 0) - (input.up and k or 0)
  if input.drag then mx, my = mx + input.drag.x, my + input.drag.y end
  -- a passi piccoli, per non attraversare i funghi trascinando in fretta
  local n = math.max(1, math.ceil(math.max(math.abs(mx), math.abs(my)) / 4))
  for _ = 1, n do movePlayer(g, mx / n, my / n) end

  if input.fire and not g.bullet then
    g.bullet = { x = g.px, y = g.py - 8 }
    ev[#ev + 1] = { "sfx", "a_shoot", 2 }
  end

  local b = g.bullet
  if b then
    local left = S.BULLET * dt
    while left > 0 and g.bullet do
      local s = math.min(5, left)
      left, b.y = left - s, b.y - s
      local cx, cy = math.floor(b.x / S.CELL), math.floor(b.y / S.CELL)
      local kk = key(cx, cy)
      if b.y < 0 then g.bullet = nil
      elseif g.spider and math.abs(g.spider.x - b.x) < 11 and math.abs(g.spider.y - b.y) < 8 then
        local d = g.py - g.spider.y
        local points = d < 24 and 900 or d < 48 and 600 or 300
        g.score = g.score + points
        ev[#ev + 1] = { "label", g.spider.x, g.spider.y, "+" .. points }
        ev[#ev + 1] = { "burst", g.spider.x, g.spider.y, 18, "ink" }
        ev[#ev + 1] = { "sfx", "a_pick" }
        g.spider, g.bullet = nil, nil
      else
        for ci, ch in ipairs(g.chains) do
          for i, c in ipairs(ch.cells) do
            if c.x == cx and c.y == cy then hitChain(g, ci, i, ev); g.bullet = nil break end
          end
          if not g.bullet then break end
        end
        if g.bullet and g.shrooms[kk] then
          g.shrooms[kk] = g.shrooms[kk] - 1
          if g.shrooms[kk] <= 0 then g.shrooms[kk] = nil; g.score = g.score + 1 end
          g.bullet = nil
          ev[#ev + 1] = { "sfx", "a_tick", 0.7 }
        end
      end
    end
  end

  g.tick = g.tick + dt * (g.L.rate + math.min(8, g.stage - 1))
  while g.tick >= 1 do
    g.tick = g.tick - 1
    for _, ch in ipairs(g.chains) do stepChain(g, ch) end
  end

  if g.spider then
    local s = g.spider
    s.x = s.x + s.vx * dt
    s.y = s.y + s.vy * dt
    s.turn = s.turn - dt
    if s.y < (S.ZONE - 2) * S.CELL or s.y > S.H - 6 then
      s.vy = -s.vy
      s.y = math.max((S.ZONE - 2) * S.CELL, math.min(S.H - 6, s.y))
    end
    if s.turn <= 0 then s.turn, s.vy = 0.3 + g.rnd() * 0.6, (g.rnd() < 0.5 and -1 or 1) * 90 end
    local cx, cy = math.floor(s.x / S.CELL), math.floor(s.y / S.CELL)
    if g.rnd() < 0.08 then g.shrooms[key(cx, cy)] = nil end       -- mangia i funghi
    if s.x < -20 or s.x > S.W + 20 then g.spider = nil end
  else
    g.spiderT = g.spiderT - dt
    if g.spiderT <= 0 then
      local side = g.rnd() < 0.5 and 1 or -1
      g.spider = { x = side > 0 and -10 or S.W + 10, y = (S.ZONE + 1) * S.CELL, vx = side * (55 + g.level * 12),
        vy = 90, turn = 0.5 }
      g.spiderT = 5 + g.rnd() * 6
    end
  end

  if g.safe <= 0 then
    local hit = g.spider and math.abs(g.spider.x - g.px) < 13 and math.abs(g.spider.y - g.py) < 10
    for _, ch in ipairs(g.chains) do
      for _, c in ipairs(ch.cells) do
        if math.abs((c.x + 0.5) * S.CELL - g.px) < 9 and math.abs((c.y + 0.5) * S.CELL - g.py) < 9 then hit = true end
      end
    end
    if hit then die(g, ev) return end
  end

  if g.score >= g.nextLife then
    g.lives, g.nextLife = g.lives + 1, g.nextLife + S.EXTRA
    ev[#ev + 1] = { "toast", "EXTRA LIFE" }
  end
  if #g.chains == 0 then
    g.stage = g.stage + 1
    g.score = g.score + 200
    ev[#ev + 1] = { "sfx", "a_clear" }
    startWave(g, ev)
  end
end

-- La demo: sta sotto il pezzo più basso, spara sempre, scansa il ragno
function M.bot(g, input)
  local best
  for _, ch in ipairs(g.chains) do
    for _, c in ipairs(ch.cells) do if not best or c.y > best.y then best = c end end
  end
  local tx = best and (best.x + 0.5 + (best.x - best.px) * 0.7) * S.CELL or S.W / 2
  local s = g.spider
  if s and math.abs(s.x - g.px) < 40 and s.y > g.py - 60 then tx = g.px + (s.x > g.px and -40 or 40) end
  input.left, input.right = g.px > tx + 3, g.px < tx - 3
  input.down = g.py < S.H - 14
  input.fire = true
end

return M
