-- =========================================================
-- games/hanoi/logic.lua – regole della TORRE DI HANOI (niente love.*)
-- Sposta la torre sul terzo piolo, un disco alla volta, mai uno
-- grande sopra uno piccolo. Livello = dischi: da 3 a 10.
-- =========================================================

local M = { LEVELS = 8 }

function M.load(level)
  local n = level + 2
  local s = { n = n, pegs = { {}, {}, {} }, moves = 0 }
  for d = n, 1, -1 do table.insert(s.pegs[1], d) end
  return s, 2 ^ n - 1
end

function M.can(s, a, b)
  local d, under = s.pegs[a][#s.pegs[a]], s.pegs[b][#s.pegs[b]]
  return a ~= b and d ~= nil and (under == nil or d < under)
end

function M.move(s, a, b)
  if not M.can(s, a, b) then return false end
  table.insert(s.pegs[b], table.remove(s.pegs[a]))
  s.moves = s.moves + 1
  return true
end

function M.solved(s) return #s.pegs[3] == s.n end

-- La mossa migliore da QUALSIASI posizione: per portare il disco n (il
-- più grande fuori posto) sul suo piolo, i più piccoli vanno sull'altro
local function where(s, d)
  for p = 1, 3 do
    for _, x in ipairs(s.pegs[p]) do if x == d then return p end end
  end
end

function M.next(s)
  local function go(d, target)
    if d == 0 then return nil end
    local p = where(s, d)
    if p == target then return go(d - 1, target) end
    local other = 6 - p - target
    local a, b = go(d - 1, other)
    if a then return a, b end
    return p, target
  end
  return go(s.n, 3)
end

function M.step(s)
  local a, b = M.next(s)
  return a ~= nil and M.move(s, a, b)
end

return M
