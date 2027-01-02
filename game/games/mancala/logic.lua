-- =========================================================
-- games/mancala/logic.lua – Mancala (regole Kalah), senza grafica
--
-- s.p[1..14]: 1..6 le buche del giocatore 1, 7 il suo granaio,
-- 8..13 le buche del 2, 14 il suo granaio (si semina in quest'ordine).
-- Una mossa è il numero della buca.
-- =========================================================
local M = {}
M.breathe = function() end

local STORE = { 7, 14 }
local function first(p) return p == 1 and 1 or 8 end

function M.new()
  local s = { turn = 1, p = {}, last = 0, from = 0, note = "" }
  for i = 1, 14 do s.p[i] = (i == 7 or i == 14) and 0 or 4 end
  return s
end

function M.moves(s)
  local out = {}
  for i = first(s.turn), first(s.turn) + 5 do
    if s.p[i] > 0 then out[#out + 1] = i end
  end
  return out
end

function M.play(s, i)
  local me = s.turn
  local n = { turn = me, p = {}, from = i, note = "" }
  for k = 1, 14 do n.p[k] = s.p[k] end
  local seeds, at = n.p[i], i
  n.p[i] = 0
  while seeds > 0 do
    at = at % 14 + 1
    if at ~= STORE[3 - me] then n.p[at] = n.p[at] + 1; seeds = seeds - 1 end
  end
  n.last = at
  if at == STORE[me] then
    n.note = "PLAY AGAIN"
  else
    -- ultimo seme in una propria buca vuota: si prende quella di fronte
    if at >= first(me) and at <= first(me) + 5 and n.p[at] == 1 and n.p[14 - at] > 0 then
      n.p[STORE[me]] = n.p[STORE[me]] + n.p[14 - at] + 1
      n.p[14 - at], n.p[at] = 0, 0
      n.note = "CAPTURE"
    end
    n.turn = 3 - me
  end
  -- un lato vuoto: l'altro raccoglie il resto
  for p = 1, 2 do
    local sum = 0
    for k = first(p), first(p) + 5 do sum = sum + n.p[k] end
    if sum == 0 then
      local o = 3 - p
      for k = first(o), first(o) + 5 do n.p[STORE[o]] = n.p[STORE[o]] + n.p[k]; n.p[k] = 0 end
      break
    end
  end
  return n
end

function M.score(s) return s.p[7], s.p[14] end

function M.result(s)
  local a, b = s.p[7], s.p[14]
  if a + b < 48 then return nil end
  return { winner = a > b and 1 or b > a and 2 or 0, why = a .. " - " .. b .. " SEEDS" }
end

-- Alpha-beta: chi rigioca non cambia segno
local function search(s, p, depth, alpha, beta)
  M.breathe()
  local moves = M.moves(s)
  if depth <= 0 or #moves == 0 or s.p[7] + s.p[14] == 48 then
    local v = s.p[STORE[p]] - s.p[STORE[3 - p]]
    if s.p[STORE[p]] > 24 then v = v + 100 elseif s.p[STORE[3 - p]] > 24 then v = v - 100 end
    return v
  end
  local mine = s.turn == p
  for i = #moves, 1, -1 do
    local v = search(M.play(s, moves[i]), p, depth - 1, alpha, beta)
    if mine then alpha = math.max(alpha, v) else beta = math.min(beta, v) end
    if alpha >= beta then break end
  end
  return mine and alpha or beta
end

local DEPTH = { 1, 4, 9 }

function M.ai(s, level, random)
  random = random or math.random
  local moves = M.moves(s)
  if level == 1 and random() < 0.4 then return moves[random(#moves)] end
  local best, bestV = {}, -math.huge
  for _, mv in ipairs(moves) do
    local v = search(M.play(s, mv), s.turn, DEPTH[level] - 1, bestV - 1, math.huge)
    if v > bestV then best, bestV = { mv }, v elseif v == bestV then best[#best + 1] = mv end
  end
  return best[random(#best)]
end

return M
