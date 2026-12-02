-- =========================================================
-- games/slide/logic.lua – le regole di SLIDE (tessere scorrevoli)
-- Una griglia N x N con le tessere 1 .. N*N-1 e un buco (0).
-- Si fa scorrere verso il buco una tessera della sua riga o colonna
-- (anche più tessere insieme). Si vince rimettendole in ordine,
-- con il buco in fondo a destra.
-- Niente love.* qui: si prova nei test (tests/slide).
--
-- Non tutte le disposizioni si possono risolvere: esattamente la metà.
-- La regola (parità): contiamo le "inversioni" (coppie di tessere
-- nell'ordine sbagliato). Con N dispari si risolve se sono pari; con
-- N pari conta anche la riga del buco contata dal basso.
-- Il mescolamento sceglie a caso e, se esce una disposizione
-- impossibile, scambia due tessere: così è sempre risolvibile.
-- =========================================================

local M = {}

function M.copyState(s)
  local t = {}
  for i = 1, #s.tiles do t[i] = s.tiles[i] end
  return { tiles = t, moves = s.moves }
end

function M.goal(n)
  local t = {}
  for i = 1, n * n - 1 do t[i] = i end
  t[n * n] = 0
  return t
end

function M.blank(tiles)
  for i, v in ipairs(tiles) do if v == 0 then return i end end
end

function M.inversions(tiles)
  local inv = 0
  for i = 1, #tiles do
    if tiles[i] ~= 0 then
      for j = i + 1, #tiles do
        if tiles[j] ~= 0 and tiles[j] < tiles[i] then inv = inv + 1 end
      end
    end
  end
  return inv
end

function M.solvable(tiles, n)
  local inv = M.inversions(tiles)
  if n % 2 == 1 then return inv % 2 == 0 end
  local rowFromBottom = n - math.floor((M.blank(tiles) - 1) / n)
  return (inv + rowFromBottom) % 2 == 1
end

function M.isSolved(tiles)
  for i = 1, #tiles - 1 do if tiles[i] ~= i then return false end end
  return tiles[#tiles] == 0
end

function M.shuffle(n, rng)
  local t
  repeat
    t = M.goal(n)
    for i = #t, 2, -1 do
      local j = math.floor(rng() * i) + 1
      t[i], t[j] = t[j], t[i]
    end
    if not M.solvable(t, n) then
      -- scambia due tessere (non il buco): cambia la parità
      local a, b = 1, 2
      if t[a] == 0 then a = 3 elseif t[b] == 0 then b = 3 end
      t[a], t[b] = t[b], t[a]
    end
  until not M.isSolved(t)
  return t
end

function M.new(n, tiles)
  return { n = n, s = { tiles = tiles, moves = 0 } }
end

function M.solved(g) return M.isSolved(g.s.tiles) end

-- Fa scorrere la tessera nella casella i (e quelle tra lei e il buco).
-- Restituisce il numero di tessere mosse (0 = non si può).
function M.slide(g, i)
  local n, t = g.n, g.s.tiles
  local b = M.blank(t)
  if i == b or not t[i] then return 0 end
  local bx, by = (b - 1) % n, math.floor((b - 1) / n)
  local x, y = (i - 1) % n, math.floor((i - 1) / n)
  local step
  if bx == x then step = (y > by) and n or -n
  elseif by == y then step = (x > bx) and 1 or -1
  else return 0 end
  local count = 0
  local c = b
  while c ~= i do
    t[c] = t[c + step]
    c = c + step
    count = count + 1
  end
  t[i] = 0
  g.s.moves = g.s.moves + count
  return count
end

-- Con le frecce: "up" fa salire la tessera SOTTO il buco, ecc.
function M.tileFor(g, dir)
  local n, b = g.n, M.blank(g.s.tiles)
  local x, y = (b - 1) % n, math.floor((b - 1) / n)
  if dir == "up" and y < n - 1 then return b + n end
  if dir == "down" and y > 0 then return b - n end
  if dir == "left" and x < n - 1 then return b + 1 end
  if dir == "right" and x > 0 then return b - 1 end
  return nil
end

-- ---------------------------------------------------------
-- Risolutore IDA* (ricerca in profondità con limite che cresce),
-- guidato dalla distanza "Manhattan" più i conflitti in linea.
-- Trova la soluzione più corta (in mosse da una tessera). Va bene
-- per 3x3 e per 4x4 poco mescolati; maxNodes evita le attese lunghe.
-- Restituisce la lista delle caselle da far scorrere, o nil.
-- ---------------------------------------------------------
function M.heuristic(t, n)
  local h = 0
  for i, v in ipairs(t) do
    if v ~= 0 then
      local x, y = (i - 1) % n, math.floor((i - 1) / n)
      local gx, gy = (v - 1) % n, math.floor((v - 1) / n)
      h = h + math.abs(x - gx) + math.abs(y - gy)
    end
  end
  -- conflitti in linea: due tessere nella loro riga giusta ma
  -- invertite devono "scavalcarsi" (+2)
  for y = 0, n - 1 do
    for a = 0, n - 1 do
      local va = t[y * n + a + 1]
      if va ~= 0 and math.floor((va - 1) / n) == y then
        for b = a + 1, n - 1 do
          local vb = t[y * n + b + 1]
          if vb ~= 0 and math.floor((vb - 1) / n) == y and vb < va then h = h + 2 end
        end
      end
    end
  end
  for x = 0, n - 1 do
    for a = 0, n - 1 do
      local va = t[a * n + x + 1]
      if va ~= 0 and (va - 1) % n == x then
        for b = a + 1, n - 1 do
          local vb = t[b * n + x + 1]
          if vb ~= 0 and (vb - 1) % n == x and vb < va then h = h + 2 end
        end
      end
    end
  end
  return h
end

function M.solve(tiles, n, maxNodes)
  if not M.solvable(tiles, n) then return nil end
  maxNodes = maxNodes or 2000000
  local t = {}
  for i = 1, #tiles do t[i] = tiles[i] end
  local path, nodes = {}, 0
  local NB = {}
  for i = 1, n * n do
    local x, y = (i - 1) % n, math.floor((i - 1) / n)
    NB[i] = {}
    if y > 0 then NB[i][#NB[i] + 1] = i - n end
    if y < n - 1 then NB[i][#NB[i] + 1] = i + n end
    if x > 0 then NB[i][#NB[i] + 1] = i - 1 end
    if x < n - 1 then NB[i][#NB[i] + 1] = i + 1 end
  end
  local function md(v, i)
    local x, y = (i - 1) % n, math.floor((i - 1) / n)
    local gx, gy = (v - 1) % n, math.floor((v - 1) / n)
    return math.abs(x - gx) + math.abs(y - gy)
  end
  -- h si aggiorna a ogni mossa solo con la Manhattan (veloce);
  -- il limite parte dalla stima completa con i conflitti
  local found
  local function search(b, g, bound, prev, h)
    local f = g + h
    if f > bound then return f end
    if h == 0 and M.isSolved(t) then found = true return f end
    nodes = nodes + 1
    if nodes > maxNodes then return math.huge end
    local min = math.huge
    for _, c in ipairs(NB[b]) do
      if c ~= prev then
        local v = t[c]
        local nh = h - md(v, c) + md(v, b)
        t[b], t[c] = v, 0
        path[#path + 1] = c
        local r = search(c, g + 1, bound, b, nh)
        if found then return r end
        path[#path] = nil
        t[c], t[b] = v, 0
        if r < min then min = r end
      end
    end
    return min
  end
  local b = M.blank(t)
  local h0 = 0
  for i, v in ipairs(t) do if v ~= 0 then h0 = h0 + md(v, i) end end
  local bound = math.max(h0, M.heuristic(t, n))
  while true do
    local r = search(b, 0, bound, nil, h0)
    if found then return path, nodes end
    if r == math.huge then return nil, nodes end
    bound = r
  end
end

return M
