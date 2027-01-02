-- =========================================================
-- games/links/logic.lua – regole di LINKS (niente love.*)
-- Unisci le coppie con linee che non si incrociano, riempiendo tutta
-- la griglia. Ogni livello nasce da una serpentina mescolata e tagliata
-- a pezzi (core/rng.lua): quindi è sempre risolvibile.
-- =========================================================

local Rng = require("core.rng")

local M = { LEVELS = 40 }

function M.neighbours(n, i)
  local out = {}
  local x, y = (i - 1) % n, math.floor((i - 1) / n)
  if x > 0 then out[#out + 1] = i - 1 end
  if x < n - 1 then out[#out + 1] = i + 1 end
  if y > 0 then out[#out + 1] = i - n end
  if y < n - 1 then out[#out + 1] = i + n end
  return out
end

-- Un cammino che passa per tutte le caselle, mescolato con la mossa
-- "backbite": un capo si attacca a un vicino e si rigira un pezzo
local function snake(n, r)
  local path = {}
  for y = 0, n - 1 do
    for x = 0, n - 1 do path[#path + 1] = y * n + (y % 2 == 0 and x or n - 1 - x) + 1 end
  end
  local function reverse(a, b)
    while a < b do path[a], path[b] = path[b], path[a]; a, b = a + 1, b - 1 end
  end
  for _ = 1, n * n * 20 do
    if r:chance(0.5) then reverse(1, #path) end
    local to = r:pick(M.neighbours(n, path[1]))
    for k = 3, #path do
      if path[k] == to then reverse(1, k - 1) break end
    end
  end
  return path
end

local function size(level)
  return level <= 10 and 5 or level <= 22 and 6 or level <= 32 and 7 or 8
end

function M.load(level)
  local n = size(level)
  local r = Rng.new(level * 5779 + 3)
  local path = snake(n, r)
  local k = n == 5 and 4 or n == 6 and 5 or n == 7 and 6 or 7
  -- le lunghezze: almeno 3 caselle a pezzo, il resto a caso
  local len = {}
  for c = 1, k do len[c] = 3 end
  for _ = 1, n * n - 3 * k do local c = r:int(1, k); len[c] = len[c] + 1 end
  local s = { n = n, ends = {}, sol = {}, paths = {}, moves = 0 }
  local at = 1
  for c = 1, k do
    local part = {}
    for j = 1, len[c] do part[j] = path[at]; at = at + 1 end
    s.sol[c], s.paths[c] = part, {}
    s.ends[c] = { part[1], part[#part] }
  end
  return s
end

-- Di che colore è l'estremo in questa casella?
function M.endAt(s, i)
  for c, e in ipairs(s.ends) do if e[1] == i or e[2] == i then return c end end
end

-- Quale linea passa di qui? colore e posizione nella linea
function M.owner(s, i)
  for c, p in ipairs(s.paths) do
    for k, j in ipairs(p) do if j == i then return c, k end end
  end
end

function M.joined(s, c)
  local p = s.paths[c]
  if #p < 2 then return false end
  local a, b = s.ends[c][1], s.ends[c][2]
  return (p[1] == a and p[#p] == b) or (p[1] == b and p[#p] == a)
end

local function cut(s, c, keep)
  local p = s.paths[c]
  for k = #p, keep + 1, -1 do p[k] = nil end
end

-- Il dito scende su i: restituisce il colore che si sta disegnando
function M.grab(s, i)
  local e = M.endAt(s, i)
  if e then s.paths[e] = { i } return e end
  local c, k = M.owner(s, i)
  if c then cut(s, c, k) return c end
end

-- Il dito passa in una casella vicina alla punta della linea c
function M.extend(s, c, i)
  local p = s.paths[c]
  local tip = p[#p]
  if not tip or tip == i then return false end
  for k, j in ipairs(p) do
    if j == i then cut(s, c, k) return true end       -- si torna indietro
  end
  if M.joined(s, c) then return false end
  local near = false
  for _, j in ipairs(M.neighbours(s.n, tip)) do near = near or j == i end
  local e = M.endAt(s, i)
  if not near or (e and e ~= c) then return false end
  local o, k = M.owner(s, i)
  if o then cut(s, o, k - 1) end                       -- taglia chi c'era
  p[#p + 1] = i
  return true
end

function M.filled(s)
  local n = 0
  for _, p in ipairs(s.paths) do n = n + #p end
  return n
end

function M.solved(s)
  for c = 1, #s.ends do if not M.joined(s, c) then return false end end
  return M.filled(s) == s.n * s.n
end

local function same(a, b)
  if #a ~= #b then return false end
  local fwd, back = true, true
  for i = 1, #a do
    fwd = fwd and a[i] == b[i]
    back = back and a[i] == b[#b + 1 - i]
  end
  return fwd or back
end

-- Una mossa giusta: disegna la prima linea che non è come la soluzione
function M.step(s)
  for c, sol in ipairs(s.sol) do
    if not same(s.paths[c], sol) then
      s.paths[c] = {}
      for _, i in ipairs(sol) do
        local o, k = M.owner(s, i)
        if o then cut(s, o, k - 1) end
      end
      for k, i in ipairs(sol) do s.paths[c][k] = i end
      s.moves = s.moves + 1
      return true
    end
  end
  return false
end

return M
