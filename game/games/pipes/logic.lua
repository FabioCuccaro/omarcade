-- =========================================================
-- games/pipes/logic.lua – regole di PIPES (niente love.*)
-- Ruota i tubi finché l'acqua della sorgente (al centro) arriva
-- dappertutto. Ogni livello è un albero di tubi a caso (core/rng.lua),
-- poi girati: quindi è sempre risolvibile.
-- =========================================================

local Rng = require("core.rng")

local M = { LEVELS = 40 }

-- lati: 1 alto, 2 destra, 4 basso, 8 sinistra
M.DIRS = { { bit = 1, dx = 0, dy = -1, back = 4 }, { bit = 2, dx = 1, dy = 0, back = 8 },
           { bit = 4, dx = 0, dy = 1, back = 1 }, { bit = 8, dx = -1, dy = 0, back = 2 } }

function M.has(mask, bit) return math.floor(mask / bit) % 2 == 1 end

-- un quarto di giro in senso orario
function M.rot(mask) return (mask * 2) % 16 + math.floor(mask / 8) end

local function near(n, i, d)
  local x, y = (i - 1) % n + d.dx, math.floor((i - 1) / n) + d.dy
  if x >= 0 and x < n and y >= 0 and y < n then return y * n + x + 1 end
end

-- Quanti quarti di giro servono per tornare come la soluzione
local function need(mask, sol)
  for k = 0, 3 do
    if mask == sol then return k end
    mask = M.rot(mask)
  end
  return 0
end

function M.load(level)
  local n = level <= 10 and 5 or level <= 22 and 6 or level <= 32 and 7 or 8
  local r = Rng.new(level * 3301 + 11)
  local s = { n = n, cells = {}, sol = {}, source = math.floor(n / 2) * n + math.floor(n / 2) + 1, moves = 0 }
  for i = 1, n * n do s.sol[i] = 0 end
  -- albero che cresce da un bordo a caso (tanti rami, non un serpente)
  local inside, edges = { [s.source] = true }, {}
  local function add(i)
    for _, d in ipairs(M.DIRS) do
      local j = near(n, i, d)
      if j and not inside[j] then edges[#edges + 1] = { i, j, d } end
    end
  end
  add(s.source)
  while #edges > 0 do
    local k = r:chance(0.5) and #edges or r:int(1, #edges)
    local e = table.remove(edges, k)
    local a, b, d = e[1], e[2], e[3]
    if not inside[b] then
      -- mai pezzi a quattro bocche: girarli non cambia nulla
      local bits = 0
      for _, dd in ipairs(M.DIRS) do if M.has(s.sol[a], dd.bit) then bits = bits + 1 end end
      if bits < 3 then
        inside[b] = true
        s.sol[a], s.sol[b] = s.sol[a] + d.bit, s.sol[b] + d.back
        add(b)
      end
    end
  end
  local par = 0
  for i = 1, n * n do
    local m = s.sol[i]
    for _ = 1, r:int(0, 3) do m = M.rot(m) end
    s.cells[i] = m
    par = par + need(m, s.sol[i])
  end
  return s, par
end

-- Le caselle dove arriva l'acqua
function M.wet(s)
  local wet, queue = { [s.source] = true }, { s.source }
  local count = 1
  while #queue > 0 do
    local i = table.remove(queue)
    for _, d in ipairs(M.DIRS) do
      local j = near(s.n, i, d)
      if j and not wet[j] and M.has(s.cells[i], d.bit) and M.has(s.cells[j], d.back) then
        wet[j], count = true, count + 1
        queue[#queue + 1] = j
      end
    end
  end
  return wet, count
end

function M.solved(s)
  local _, count = M.wet(s)
  return count == s.n * s.n
end

function M.turn(s, i, dir)
  for _ = 1, (dir or 1) % 4 do s.cells[i] = M.rot(s.cells[i]) end
  s.moves = s.moves + 1
end

-- Un quarto di giro al primo tubo messo male, partendo dalla sorgente
function M.step(s)
  local n, best, bd = s.n, nil, math.huge
  for i = 1, n * n do
    if s.cells[i] ~= s.sol[i] then
      local d = math.abs((i - 1) % n - (s.source - 1) % n)
        + math.abs(math.floor((i - 1) / n) - math.floor((s.source - 1) / n))
      if d < bd then best, bd = i, d end
    end
  end
  if not best then return false end
  M.turn(s, best)
  return true
end

return M
