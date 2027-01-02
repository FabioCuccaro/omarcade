-- =========================================================
-- games/pegs/logic.lua – regole di PEGS (il solitario coi pioli)
-- Un piolo salta un vicino e finisce in un buco: il saltato si toglie.
-- Si vince quando ne resta uno. I primi livelli nascono giocando al
-- contrario da un piolo solo (core/rng.lua); l'ultimo è il classico.
-- =========================================================

local Rng = require("core.rng")

local M = { LEVELS = 16 }
local N = 7

local HOLE = {}
for i = 1, N * N do
  local x, y = (i - 1) % N, math.floor((i - 1) / N)
  HOLE[i] = (x >= 2 and x <= 4) or (y >= 2 and y <= 4)
end
M.N, M.HOLE, M.CENTER = N, HOLE, 25

-- tutti i salti della plancia: da, sopra, a
local JUMPS = {}
for i = 1, N * N do
  for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
    local x, y = (i - 1) % N, math.floor((i - 1) / N)
    local tx, ty = x + 2 * d[1], y + 2 * d[2]
    if HOLE[i] and tx >= 0 and tx < N and ty >= 0 and ty < N then
      local over, to = (y + d[2]) * N + x + d[1] + 1, ty * N + tx + 1
      if HOLE[over] and HOLE[to] then JUMPS[#JUMPS + 1] = { i, over, to } end
    end
  end
end

-- La soluzione del classico (32 pioli, buco al centro, finisce al
-- centro): indici di JUMPS, trovata dal risolutore qui sotto
local CLASSIC = { 8,13,2,4,20,11,26,29,36,2,31,36,42,46,44,5,54,7,47,56,71,65,73,35,75,73,49,55,25,63,69 }

local function valid(peg, j) return peg[j[1]] and peg[j[2]] and not peg[j[3]] end
local function apply(peg, j, back)
  peg[j[1]], peg[j[2]], peg[j[3]] = back or false, back or false, not back
end

function M.count(peg)
  local n = 0
  for i = 1, N * N do if peg[i] then n = n + 1 end end
  return n
end

local function key(peg)
  local k = {}
  for i = 1, N * N do k[i] = peg[i] and "1" or "0" end
  return table.concat(k)
end

-- Cerca la strada fino a un piolo solo (in profondità, ricordando le
-- posizioni senza uscita). Restituisce i salti, o nil
function M.solve(peg, budget, center)
  local p, dead, path, nodes = {}, {}, {}, 0
  for i = 1, N * N do p[i] = peg[i] or false end
  local function go(left)
    if left == 1 then return not center or p[M.CENTER] end
    local k = key(p)
    if dead[k] then return false end
    nodes = nodes + 1
    if nodes > budget then return false end
    for _, j in ipairs(JUMPS) do
      if valid(p, j) then
        apply(p, j)
        path[#path + 1] = j
        if go(left - 1) then return true end
        path[#path] = nil
        apply(p, j, true)
      end
    end
    dead[k] = true
    return false
  end
  if go(M.count(p)) then return path end
end

function M.load(level)
  local s = { peg = {}, moves = 0, classic = level == M.LEVELS }
  if s.classic then
    for i = 1, N * N do s.peg[i] = HOLE[i] and i ~= M.CENTER end
    return s
  end
  local want = level + 2 + math.max(0, level - 8)       -- quanti pioli
  local r = Rng.new(level * 613 + 5)
  local best, sol
  for _ = 1, 200 do
    local peg, path = {}, {}
    for i = 1, N * N do peg[i] = false end
    peg[M.CENTER] = true
    while M.count(peg) < want do
      local list = {}
      for _, j in ipairs(JUMPS) do
        if peg[j[3]] and not peg[j[1]] and not peg[j[2]] then list[#list + 1] = j end
      end
      if #list == 0 then break end
      local j = r:pick(list)
      apply(peg, j, true)
      table.insert(path, 1, j)
    end
    if not best or M.count(peg) > M.count(best) then best, sol = peg, path end
    if M.count(best) == want then break end
  end
  s.peg, s.sol = best, sol
  return s
end

function M.jump(s, from, to)
  for _, j in ipairs(JUMPS) do
    if j[1] == from and j[3] == to and valid(s.peg, j) then
      apply(s.peg, j)
      s.moves = s.moves + 1
      return true
    end
  end
  return false
end

function M.canMove(s, from)
  for _, j in ipairs(JUMPS) do
    if (not from or j[1] == from) and valid(s.peg, j) then return true end
  end
  return false
end

function M.solved(s) return M.count(s.peg) == 1 end
function M.lost(s) return not M.solved(s) and not M.canMove(s) end

-- La soluzione già nota, se la posizione è una di quelle lungo la sua
-- strada; sennò si cerca (con un limite, per non bloccare il gioco)
local function known(s)
  local sol, start = s.sol, nil
  if s.classic then
    sol = {}
    for k, idx in ipairs(CLASSIC) do sol[k] = JUMPS[idx] end
    start = M.load(M.LEVELS).peg
  end
  if not sol or #sol == 0 then return end
  if not start then            -- si rifà dalla fine, al contrario
    start = {}
    for i = 1, N * N do start[i] = false end
    start[M.CENTER] = true
    for k = #sol, 1, -1 do apply(start, sol[k], true) end
  end
  local now = key(s.peg)
  for _, j in ipairs(sol) do
    if key(start) == now then return j end
    apply(start, j)
  end
end

function M.step(s)
  local j = known(s)
  if not j then
    local path = M.solve(s.peg, 60000)
    j = path and path[1]
  end
  return j ~= nil and M.jump(s, j[1], j[3])
end

M.JUMPS = JUMPS
return M
