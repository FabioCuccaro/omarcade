-- =========================================================
-- games/gomoku/logic.lua – cinque in fila su 13x13, senza grafica
-- s.b[i] = 0 | 1 | 2 (i = (riga-1)*N + colonna). Una mossa è i.
-- =========================================================
local M = {}
M.N = 13
local N = M.N
M.breathe = function() end

local DIRS = { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, -1 } }

function M.new()
  local s = { turn = 1, b = {}, count = 0, last = 0 }
  for i = 1, N * N do s.b[i] = 0 end
  return s
end

-- Quante pedine di p di fila da (x,y) in una direzione, e se dopo c'è posto
local function run(b, x, y, dx, dy, p)
  local n = 0
  x, y = x + dx, y + dy
  while x >= 0 and x < N and y >= 0 and y < N and b[y * N + x + 1] == p do
    n, x, y = n + 1, x + dx, y + dy
  end
  return n, x >= 0 and x < N and y >= 0 and y < N and b[y * N + x + 1] == 0
end

-- La fila vincente che passa per i (lista di caselle), oppure nil
function M.line(b, i)
  local p = b[i]
  if p == 0 then return nil end
  local x, y = (i - 1) % N, math.floor((i - 1) / N)
  for _, d in ipairs(DIRS) do
    local a = run(b, x, y, d[1], d[2], p)
    local c = run(b, x, y, -d[1], -d[2], p)
    if a + c >= 4 then
      local out = {}
      for k = -c, a do out[#out + 1] = (y + d[2] * k) * N + x + d[1] * k + 1 end
      return out
    end
  end
end

function M.play(s, i)
  local n = { turn = 3 - s.turn, b = {}, count = s.count + 1, last = i }
  for k = 1, N * N do n.b[k] = s.b[k] end
  n.b[i] = s.turn
  return n
end

function M.result(s)
  if s.last > 0 and M.line(s.b, s.last) then return { winner = s.b[s.last], why = "FIVE IN A ROW" } end
  if s.count >= N * N then return { winner = 0, why = "BOARD FULL" } end
end

-- ---------------------------------------------------------
-- Quanto vale per p giocare in i: si sommano le quattro direzioni
-- (lunghezza della fila che nasce e quante estremità restano libere)
-- ---------------------------------------------------------
local function worth(b, i, p)
  local x, y = (i - 1) % N, math.floor((i - 1) / N)
  local total, threats = 0, 0
  for _, d in ipairs(DIRS) do
    local a, ao = run(b, x, y, d[1], d[2], p)
    local c, co = run(b, x, y, -d[1], -d[2], p)
    local len, open = a + c + 1, (ao and 1 or 0) + (co and 1 or 0)
    local v = 0
    if len >= 5 then v = 100000
    elseif len == 4 then v = open == 2 and 10000 or open == 1 and 1200 or 0
    elseif len == 3 then v = open == 2 and 1000 or open == 1 and 100 or 0
    elseif len == 2 then v = open == 2 and 100 or open == 1 and 10 or 0
    else v = open end
    if v >= 1000 then threats = threats + 1 end
    total = total + v
  end
  if threats >= 2 then total = total + 5000 end    -- forchetta
  return total
end

-- Le caselle vuote vicine a una pedina, le più promettenti prima
local function candidates(b, p, limit)
  local list = {}
  for i = 1, N * N do
    if b[i] == 0 then
      local x, y, near = (i - 1) % N, math.floor((i - 1) / N), false
      for yy = math.max(0, y - 2), math.min(N - 1, y + 2) do
        for xx = math.max(0, x - 2), math.min(N - 1, x + 2) do
          if b[yy * N + xx + 1] ~= 0 then near = true break end
        end
        if near then break end
      end
      if near then
        local mine, his = worth(b, i, p), worth(b, i, 3 - p)
        list[#list + 1] = { i = i, mine = mine, his = his, v = mine * 1.1 + his }
      end
    end
  end
  table.sort(list, function(a, c) if a.v ~= c.v then return a.v > c.v end return a.i < c.i end)
  while limit and #list > limit do table.remove(list) end
  return list
end

-- Alpha-beta sulle sole mosse migliori
local DEPTH = 5
local function search(b, p, depth, alpha, beta)
  M.breathe()
  local list = candidates(b, p, 8)
  if #list == 0 then return 0 end
  if list[1].mine >= 100000 then return 1e6 + depth end
  if depth == 0 then
    -- chi muove ha il vantaggio del tratto: se può fare un quattro
    -- aperto (e l'altro non ha un cinque pronto) ha di fatto vinto
    local mine, his, block = 0, 0, false
    for _, c in ipairs(list) do
      mine = math.max(mine, c.mine)
      block = block or c.his >= 100000
    end
    if mine >= 10000 and not block then return 5e5 end
    local a, z = 0, 0
    for i = 1, math.min(5, #list) do a, z = a + list[i].mine, z + list[i].his end
    return a - z * 0.9
  end
  for _, c in ipairs(list) do
    b[c.i] = p
    local v = -search(b, 3 - p, depth - 1, -beta, -alpha)
    b[c.i] = 0
    if v > alpha then alpha = v end
    if alpha >= beta then break end
  end
  return alpha
end

function M.ai(s, level, random)
  random = random or math.random
  local mid = math.floor(N * N / 2) + 1
  if s.count == 0 then return mid end
  local b = {}
  for k = 1, N * N do b[k] = s.b[k] end
  local list = candidates(b, s.turn, level == 3 and 12 or 8)
  if #list == 0 then
    for i = 1, N * N do if b[i] == 0 then return i end end
  end
  -- vincere subito, o fermare chi vincerebbe
  for _, c in ipairs(list) do if c.mine >= 100000 then return c.i end end
  for _, c in ipairs(list) do if c.his >= 100000 then return c.i end end
  if level == 1 then return list[random(math.min(#list, 4))].i end
  if level == 2 then
    local top = {}
    for _, c in ipairs(list) do if c.v >= list[1].v * 0.9 then top[#top + 1] = c.i end end
    return top[random(#top)]
  end
  local best, bestV = list[1].i, -math.huge
  for _, c in ipairs(list) do
    b[c.i] = s.turn
    local bonus = c.v * 0.5
    local v = -search(b, 3 - s.turn, DEPTH, -math.huge, -(bestV - bonus)) + bonus
    b[c.i] = 0
    if v > bestV then best, bestV = c.i, v end
  end
  return best
end

return M
