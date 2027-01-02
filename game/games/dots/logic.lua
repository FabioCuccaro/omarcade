-- =========================================================
-- games/dots/logic.lua – Dots and Boxes su 5x5 caselle, senza grafica
--
-- Linee: le orizzontali sono (N+1) righe da N, le verticali N righe da
-- N+1, numerate di seguito. s.e[i] = 0 (non tracciata) | 1 | 2;
-- s.box[k] = chi ha chiuso la casella. Chi chiude gioca ancora.
-- =========================================================
local M = {}
M.N = 5
local N = M.N
M.breathe = function() end

local H = (N + 1) * N
M.EDGES = H + N * (N + 1)
function M.h(r, c) return r * N + c + 1 end              -- r 0..N, c 0..N-1
function M.v(r, c) return H + r * (N + 1) + c + 1 end    -- r 0..N-1, c 0..N

local SIDES, OF = {}, {}     -- le 4 linee di ogni casella; le caselle di ogni linea
for i = 1, M.EDGES do OF[i] = {} end
for r = 0, N - 1 do
  for c = 0, N - 1 do
    local k = r * N + c + 1
    SIDES[k] = { M.h(r, c), M.h(r + 1, c), M.v(r, c), M.v(r, c + 1) }
    for _, e in ipairs(SIDES[k]) do table.insert(OF[e], k) end
  end
end
M.SIDES = SIDES

function M.new()
  local s = { turn = 1, e = {}, box = {}, left = M.EDGES, last = 0 }
  for i = 1, M.EDGES do s.e[i] = 0 end
  for k = 1, N * N do s.box[k] = 0 end
  return s
end

local function filled(e, k)
  local n = 0
  for _, i in ipairs(SIDES[k]) do if e[i] ~= 0 then n = n + 1 end end
  return n
end

function M.play(s, i)
  local n = { turn = s.turn, e = {}, box = {}, left = s.left - 1, last = i }
  for k = 1, M.EDGES do n.e[k] = s.e[k] end
  for k = 1, N * N do n.box[k] = s.box[k] end
  n.e[i] = s.turn
  local closed = false
  for _, k in ipairs(OF[i]) do
    if filled(n.e, k) == 4 then n.box[k] = s.turn; closed = true end
  end
  if not closed then n.turn = 3 - s.turn end
  return n
end

function M.score(s)
  local a, b = 0, 0
  for k = 1, N * N do
    if s.box[k] == 1 then a = a + 1 elseif s.box[k] == 2 then b = b + 1 end
  end
  return a, b
end

function M.result(s)
  if s.left > 0 then return nil end
  local a, b = M.score(s)
  return { winner = a > b and 1 or b > a and 2 or 0, why = a .. " - " .. b .. " BOXES" }
end

-- La linea che chiude una casella, se c'è
local function closer(e)
  for k = 1, N * N do
    if filled(e, k) == 3 then
      for _, i in ipairs(SIDES[k]) do if e[i] == 0 then return i, k end end
    end
  end
end

-- Quante caselle si prende l'avversario se traccio la linea i
local function gift(e, i)
  local t = {}
  for k = 1, M.EDGES do t[k] = e[k] end
  t[i] = 1
  local n = 0
  while true do
    local j = closer(t)
    if not j then return n end
    t[j] = 1
    for _, k in ipairs(OF[j]) do if filled(t, k) == 4 then n = n + 1 end end
  end
end

-- Una linea "sicura" non dà a nessuna casella il terzo lato
local function safe(e, i)
  for _, k in ipairs(OF[i]) do if filled(e, k) == 2 then return false end end
  return true
end

function M.ai(s, level, random)
  random = random or math.random
  local free, safes = {}, {}
  for i = 1, M.EDGES do
    if s.e[i] == 0 then
      free[#free + 1] = i
      if safe(s.e, i) then safes[#safes + 1] = i end
    end
  end
  local take = closer(s.e)
  if take and (level > 1 or random() < 0.8) then
    -- HARD: quando di una catena restano due caselle può lasciarle
    -- all'avversario, che poi è costretto ad aprire la catena dopo
    if level == 3 and #safes == 0 then
      local three, two, rest = 0, nil, 0
      for _, k in ipairs(OF[take]) do
        if filled(s.e, k) == 2 then two = k end
      end
      for k = 1, N * N do
        if filled(s.e, k) == 3 then three = three + 1 end
        if s.box[k] == 0 then rest = rest + 1 end
      end
      if three == 1 and two and rest > 4 then
        for _, i in ipairs(SIDES[two]) do
          if s.e[i] == 0 and i ~= take then
            local alone = true
            for _, k in ipairs(OF[i]) do
              if k ~= two and filled(s.e, k) >= 2 then alone = false end
            end
            if alone then return i end
          end
        end
      end
    end
    return take
  end
  if #safes > 0 and (level > 1 or random() < 0.7) then return safes[random(#safes)] end
  if level == 1 then return free[random(#free)] end
  -- costretti a regalare: il regalo più piccolo
  local best, bestN = {}, math.huge
  for _, i in ipairs(free) do
    M.breathe()
    local n = gift(s.e, i)
    if n < bestN then best, bestN = { i }, n elseif n == bestN then best[#best + 1] = i end
  end
  return best[random(#best)]
end

return M
