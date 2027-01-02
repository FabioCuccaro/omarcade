-- =========================================================
-- games/triplet/logic.lua – regole di TRIPLET (niente love.*)
-- Si scambiano due pezzi vicini per farne tre o più in fila: spariscono,
-- gli altri cadono, ne arrivano di nuovi. Ogni livello chiede un
-- punteggio entro un numero di mosse. Caso ripetibile (core/rng.lua).
-- =========================================================

local Rng = require("core.rng")

local M = { LEVELS = 24, SIZE = 7 }
local N = M.SIZE

-- Le caselle che fanno parte di una fila di 3+; il secondo valore sono
-- i punti (una fila da 4 vale di più, da 5 ancora di più)
function M.matches(c)
  local hit, points = {}, 0
  local function line(start, step)
    local len = 1
    for k = 1, N do
      local i = start + (k - 1) * step
      if k < N and c[i] ~= 0 and c[i + step] == c[i] then len = len + 1
      else
        if len >= 3 then
          points = points + (len == 3 and 30 or len == 4 and 60 or 100)
          for j = 0, len - 1 do hit[i - j * step] = true end
        end
        len = 1
      end
    end
  end
  for k = 0, N - 1 do line(k * N + 1, 1); line(k + 1, N) end
  return hit, points
end

-- Toglie le file, fa cadere, riempie; ripete finché ce ne sono (le
-- cascate successive valgono doppio, triplo...). drop = righe cadute
local function settle(s)
  local r, chain = Rng.wrap({ s = s.r }), 0
  local drop = {}
  while true do
    local hit, points = M.matches(s.cells)
    if not next(hit) then break end
    chain = chain + 1
    s.score = s.score + points * chain
    for x = 0, N - 1 do
      local to = N - 1
      for y = N - 1, 0, -1 do
        local i = y * N + x + 1
        if not hit[i] then
          local j = to * N + x + 1
          s.cells[j] = s.cells[i]
          drop[j] = (drop[i] or 0) + (to - y)
          to = to - 1
        end
      end
      for y = to, 0, -1 do
        local j = y * N + x + 1
        s.cells[j] = r:int(1, s.kinds)
        drop[j] = to + 1
      end
    end
  end
  s.r, s.drop, s.chain = r.s, drop, chain
end

local function adjacent(a, b)
  local d = math.abs(a - b)
  return d == N or (d == 1 and math.floor((a - 1) / N) == math.floor((b - 1) / N))
end

-- Quanti punti fa subito lo scambio (0 = mossa non valida)
function M.gain(s, a, b)
  if not adjacent(a, b) or s.cells[a] == s.cells[b] then return 0 end
  local c = s.cells
  c[a], c[b] = c[b], c[a]
  local _, points = M.matches(c)
  c[a], c[b] = c[b], c[a]
  return points
end

function M.best(s)
  local ba, bb, bp = nil, nil, 0
  for a = 1, N * N do
    for _, b in ipairs({ a + 1, a + N }) do
      if b <= N * N then
        local p = M.gain(s, a, b)
        if p > bp then ba, bb, bp = a, b, p end
      end
    end
  end
  return ba, bb
end

-- Nessuna mossa possibile: si rimescola
local function unstick(s)
  local r = Rng.wrap({ s = s.r })
  while not M.best(s) or next((M.matches(s.cells))) do r:shuffle(s.cells) end
  s.r = r.s
end

function M.swap(s, a, b)
  if M.lost(s) or M.solved(s) or M.gain(s, a, b) == 0 then return false end
  s.cells[a], s.cells[b] = s.cells[b], s.cells[a]
  s.moves = s.moves + 1
  settle(s)
  unstick(s)
  return true
end

function M.load(level)
  local r = Rng.new(level * 911 + 7)
  local s = { cells = {}, score = 0, moves = 0, drop = {},
    kinds = level <= 8 and 5 or 6,
    limit = 20,
    target = math.huge }
  for i = 1, N * N do
    local k
    repeat
      k = r:int(1, s.kinds)
    until not ((i - 1) % N >= 2 and s.cells[i - 1] == k and s.cells[i - 2] == k)
      and not (i > 2 * N and s.cells[i - N] == k and s.cells[i - 2 * N] == k)
    s.cells[i] = k
  end
  s.r = r.s
  unstick(s)
  -- Il traguardo è una parte di quello che fa il computer, scegliendo
  -- sempre la mossa migliore, sulla stessa griglia: dal 45% al 70%
  local sim = { cells = {}, r = s.r, kinds = s.kinds, limit = s.limit, target = s.target,
    score = 0, moves = 0 }
  for i = 1, N * N do sim.cells[i] = s.cells[i] end
  while M.step(sim) do end
  s.target = math.floor(sim.score * math.min(0.7, 0.44 + level * 0.012) / 10) * 10
  return s
end

function M.solved(s) return s.score >= s.target end
function M.lost(s) return not M.solved(s) and s.moves >= s.limit end

function M.step(s)
  local a, b = M.best(s)
  return a ~= nil and M.swap(s, a, b)
end

return M
