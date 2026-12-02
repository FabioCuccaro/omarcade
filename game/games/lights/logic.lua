-- =========================================================
-- games/lights/logic.lua – le regole di LIGHTS
-- Una griglia N x N di luci. Premere una casella cambia lei e le
-- quattro vicine (su, giù, sinistra, destra). Si vince spegnendo tutto.
-- Niente love.* qui: si prova nei test (tests/lights).
--
-- Perché ogni livello si può risolvere: lo costruiamo al contrario,
-- partendo dalla griglia spenta e "premendo" alcune caselle a caso.
-- Ripremere le stesse caselle la spegne di nuovo.
--
-- Il risolutore: ogni casella si preme 0 o 1 volte (due volte è
-- come zero, e l'ordine non conta), quindi è un sistema di equazioni
-- "modulo 2" (XOR). Lo risolve l'eliminazione di Gauss. Con 5x5 ci
-- sono 4 soluzioni diverse: teniamo quella con meno pressioni (par).
-- =========================================================

local M = {}

M.SIZE = 5

function M.copyState(s)
  local on = {}
  for i = 1, #s.on do on[i] = s.on[i] end
  return { on = on, presses = s.presses }
end

-- Le caselle cambiate premendo i (lei e le vicine dentro la griglia)
function M.area(n, i)
  local x, y = (i - 1) % n, math.floor((i - 1) / n)
  local list = { i }
  if x > 0 then list[#list + 1] = i - 1 end
  if x < n - 1 then list[#list + 1] = i + 1 end
  if y > 0 then list[#list + 1] = i - n end
  if y < n - 1 then list[#list + 1] = i + n end
  return list
end

function M.toggle(on, n, i)
  for _, c in ipairs(M.area(n, i)) do on[c] = not on[c] end
end

function M.new(on, n)
  local s = { on = {}, presses = 0 }
  for i = 1, n * n do s.on[i] = on[i] and true or false end
  return { n = n, s = s }
end

function M.press(g, i)
  M.toggle(g.s.on, g.n, i)
  g.s.presses = g.s.presses + 1
end

function M.litCount(on)
  local c = 0
  for _, v in ipairs(on) do if v then c = c + 1 end end
  return c
end

function M.solved(g) return M.litCount(g.s.on) == 0 end

-- ---------------------------------------------------------
-- Risolutore: restituisce la lista delle caselle da premere (la più
-- corta) oppure nil se la griglia non si può spegnere.
-- ---------------------------------------------------------
function M.solve(on, n)
  local N = n * n
  -- matrice aumentata: riga r = "la luce r cambia se premo c"
  local A = {}
  for r = 1, N do
    A[r] = {}
    for c = 1, N + 1 do A[r][c] = 0 end
  end
  for c = 1, N do
    for _, r in ipairs(M.area(n, c)) do A[r][c] = 1 end
  end
  for r = 1, N do A[r][N + 1] = on[r] and 1 or 0 end

  local pivotCol, row = {}, 1
  for col = 1, N do
    local p
    for r = row, N do if A[r][col] == 1 then p = r break end end
    if p then
      A[row], A[p] = A[p], A[row]
      for r = 1, N do
        if r ~= row and A[r][col] == 1 then
          for c = col, N + 1 do A[r][c] = (A[r][c] + A[row][c]) % 2 end
        end
      end
      pivotCol[row] = col
      row = row + 1
    end
  end
  for r = row, N do if A[r][N + 1] == 1 then return nil end end

  -- colonne libere: proviamo tutte le combinazioni (con 5x5 sono 2)
  local isPivot = {}
  for r = 1, row - 1 do isPivot[pivotCol[r]] = r end
  local freeCols = {}
  for c = 1, N do if not isPivot[c] then freeCols[#freeCols + 1] = c end end
  local best
  for mask = 0, 2 ^ #freeCols - 1 do
    local x = {}
    for k, c in ipairs(freeCols) do x[c] = math.floor(mask / 2 ^ (k - 1)) % 2 end
    for r = row - 1, 1, -1 do
      local c = pivotCol[r]
      local v = A[r][N + 1]
      for _, f in ipairs(freeCols) do v = (v + A[r][f] * x[f]) % 2 end
      x[c] = v
    end
    local list = {}
    for c = 1, N do if x[c] == 1 then list[#list + 1] = c end end
    if not best or #list < #best then best = list end
  end
  return best
end

-- ---------------------------------------------------------
-- I livelli: sempre gli stessi per tutti (il numero del livello fa
-- da seme), con più pressioni nascoste man mano che si sale.
-- Restituisce le luci accese e il par (il minimo di pressioni).
-- ---------------------------------------------------------
M.LEVELS = 50

function M.pressesFor(level)
  return math.min(3 + math.floor((level - 1) / 3), 15)
end

function M.level(level, rng)
  local n = M.SIZE
  local want = M.pressesFor(level)
  local seed = level * 7919
  local function random(k)
    -- generatore lineare semplice (uguale ovunque): così i livelli
    -- non dipendono dalla versione di LÖVE
    seed = (seed * 1103515245 + 12345) % 2147483648
    return math.floor(seed / 2147483648 * k) + 1
  end
  if rng then random = function(k) return math.floor(rng() * k) + 1 end end
  while true do
    local on, picked, count = {}, {}, 0
    for i = 1, n * n do on[i] = false end
    while count < want do
      local i = random(n * n)
      if not picked[i] then picked[i] = true; count = count + 1; M.toggle(on, n, i) end
    end
    local sol = M.solve(on, n)
    -- niente livelli più facili del previsto (pressioni che si annullano)
    if sol and #sol >= math.min(want, 12) - 1 and M.litCount(on) > 0 then return on, #sol end
  end
end

return M
