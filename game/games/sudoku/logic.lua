-- =========================================================
-- games/sudoku/logic.lua – le regole di SUDOKU, il risolutore e il
-- generatore. Niente love.* qui: si prova nei test (tests/sudoku).
--
-- Caselle 1..81, riga per riga; 0 = vuota.
--
-- Come nasce uno schema:
--   1) si riempie a caso una griglia completa valida;
--   2) si tolgono i numeri uno alla volta (a coppie simmetriche), e
--      ogni volta si controlla che la soluzione resti UNA SOLA: se
--      ne spunta un'altra, il numero torna al suo posto;
--   3) si misura la difficoltà risolvendolo "come una persona" e, se
--      non è quella voluta, si ricomincia da un'altra griglia.
--
-- I candidati di una casella sono un numero solo, un bit per cifra:
-- la cifra d vale 2^(d-1), "tutte e nove" è 511.
-- =========================================================

local bit = require("bit")
local band, bor, bnot, lshift = bit.band, bit.bor, bit.bnot, bit.lshift

local M = {}

local ALL = 511
local BIT, COUNT, DIGIT = {}, {}, {}
for d = 1, 9 do BIT[d] = lshift(1, d - 1); DIGIT[BIT[d]] = d end
for m = 0, ALL do
  local n, x = 0, m
  while x > 0 do n = n + x % 2; x = math.floor(x / 2) end
  COUNT[m] = n
end
M.BIT, M.COUNT = BIT, COUNT

function M.row(i) return math.floor((i - 1) / 9) + 1 end
function M.col(i) return (i - 1) % 9 + 1 end
function M.box(i) return math.floor((M.row(i) - 1) / 3) * 3 + math.floor((M.col(i) - 1) / 3) + 1 end

-- Le 27 "unità" (9 righe, 9 colonne, 9 riquadri) e le 20 caselle che
-- ognuna "vede"
M.UNITS, M.PEERS = {}, {}
for u = 1, 27 do M.UNITS[u] = {} end
for i = 1, 81 do
  local list = { M.row(i), 9 + M.col(i), 18 + M.box(i) }
  for _, u in ipairs(list) do table.insert(M.UNITS[u], i) end
end
for i = 1, 81 do
  local seen, list = { [i] = true }, {}
  for _, u in ipairs({ M.row(i), 9 + M.col(i), 18 + M.box(i) }) do
    for _, j in ipairs(M.UNITS[u]) do
      if not seen[j] then seen[j] = true; list[#list + 1] = j end
    end
  end
  M.PEERS[i] = list
end

local ROW, COL, BOX = {}, {}, {}
for i = 1, 81 do ROW[i], COL[i], BOX[i] = M.row(i), M.col(i), M.box(i) end

-- ---------------------------------------------------------
-- Risolutore: prova la casella con meno candidati e torna indietro
-- se si blocca. Conta le soluzioni fino a "limit" (2 basta per
-- sapere se è una sola). Restituisce quante, e la prima trovata.
-- random (facoltativo) mescola le cifre: serve per riempire a caso.
-- ---------------------------------------------------------
function M.solve(grid, limit, random)
  limit = limit or 2
  local g, rows, cols, boxes = {}, {}, {}, {}
  for u = 1, 9 do rows[u], cols[u], boxes[u] = 0, 0, 0 end
  for i = 1, 81 do
    local d = grid[i]
    g[i] = d
    if d ~= 0 then
      local b = BIT[d]
      if band(bor(rows[ROW[i]], cols[COL[i]], boxes[BOX[i]]), b) ~= 0 then return 0 end
      rows[ROW[i]] = bor(rows[ROW[i]], b)
      cols[COL[i]] = bor(cols[COL[i]], b)
      boxes[BOX[i]] = bor(boxes[BOX[i]], b)
    end
  end
  local found, first = 0, nil
  local function step()
    local best, bm, bn = nil, 0, 10
    for i = 1, 81 do
      if g[i] == 0 then
        local m = band(ALL, bnot(bor(rows[ROW[i]], cols[COL[i]], boxes[BOX[i]])))
        local n = COUNT[m]
        if n == 0 then return end
        if n < bn then
          best, bm, bn = i, m, n
          if n == 1 then break end
        end
      end
    end
    if not best then
      found = found + 1
      if not first then
        first = {}
        for i = 1, 81 do first[i] = g[i] end
      end
      return
    end
    local r, c, b = ROW[best], COL[best], BOX[best]
    local shift = random and random(9) or 0
    for k = 1, 9 do
      local d = (k + shift - 1) % 9 + 1
      local v = BIT[d]
      if band(bm, v) ~= 0 then
        g[best] = d
        rows[r], cols[c], boxes[b] = rows[r] + v, cols[c] + v, boxes[b] + v
        step()
        rows[r], cols[c], boxes[b] = rows[r] - v, cols[c] - v, boxes[b] - v
        g[best] = 0
        if found >= limit then return end
      end
    end
  end
  step()
  return found, first
end

-- ---------------------------------------------------------
-- Risolvere "come una persona"
-- ---------------------------------------------------------
function M.candidates(grid)
  local cand = {}
  for i = 1, 81 do
    local m = 0
    if grid[i] == 0 then
      m = ALL
      for _, j in ipairs(M.PEERS[i]) do
        if grid[j] ~= 0 then m = band(m, bnot(BIT[grid[j]])) end
      end
    end
    cand[i] = m
  end
  return cand
end

local UNIT_NAME = {}
for u = 1, 27 do UNIT_NAME[u] = u <= 9 and "ROW" or u <= 18 and "COLUMN" or "BOX" end

-- La prossima cifra sicura con i due ragionamenti di base:
--   "BOX" / "ROW" / "COLUMN": lì quella cifra ha un posto solo
--   "CELL": in quella casella resta una cifra sola
-- Restituisce casella, cifra, motivo (o nil).
function M.single(cand)
  for u = 27, 1, -1 do          -- prima i riquadri: si vedono meglio
    local once, twice = 0, 0
    for _, i in ipairs(M.UNITS[u]) do
      twice = bor(twice, band(once, cand[i]))
      once = bor(once, cand[i])
    end
    local only = band(once, bnot(twice))
    if only ~= 0 then
      for _, i in ipairs(M.UNITS[u]) do
        local m = band(cand[i], only)
        if m ~= 0 then
          for d = 1, 9 do if band(m, BIT[d]) ~= 0 then return i, d, UNIT_NAME[u] end end
        end
      end
    end
  end
  for i = 1, 81 do if COUNT[cand[i]] == 1 then return i, DIGIT[cand[i]], "CELL" end end
  return nil
end

local function put(grid, cand, i, d)
  grid[i] = d
  cand[i] = 0
  for _, j in ipairs(M.PEERS[i]) do cand[j] = band(cand[j], bnot(BIT[d])) end
end

-- Ragionamenti più lunghi, che tolgono candidati senza scrivere:
--   - allineati: in un riquadro la cifra può stare solo su una riga
--     (o colonna), quindi sparisce dal resto di quella riga (e viceversa)
--   - coppia: due caselle di un'unità con gli stessi due candidati li
--     tolgono a tutte le altre
-- Restituisce true se ha tolto qualcosa.
function M.eliminate(cand)
  local changed = false
  local function clear(i, m)
    if band(cand[i], m) ~= 0 then
      cand[i] = band(cand[i], bnot(m))
      changed = true
    end
  end
  for u = 1, 27 do
    for d = 1, 9 do
      local b = BIT[d]
      local places = {}
      for _, i in ipairs(M.UNITS[u]) do if band(cand[i], b) ~= 0 then places[#places + 1] = i end end
      if #places == 2 or #places == 3 then
        for _, kind in ipairs(u > 18 and { ROW, COL } or { BOX }) do
          local k = kind[places[1]]
          if k == kind[places[2]] and (not places[3] or k == kind[places[3]]) then
            local other = k + (kind == COL and 9 or kind == BOX and 18 or 0)
            local mine = {}
            for _, i in ipairs(places) do mine[i] = true end
            for _, i in ipairs(M.UNITS[other]) do if not mine[i] then clear(i, b) end end
          end
        end
      end
    end
    local unit = M.UNITS[u]
    for a = 1, 8 do
      local m = cand[unit[a]]
      if COUNT[m] == 2 then
        for b = a + 1, 9 do
          if cand[unit[b]] == m then
            for k = 1, 9 do if k ~= a and k ~= b then clear(unit[k], m) end end
          end
        end
      end
    end
  end
  return changed
end

-- Difficoltà di uno schema:
--   1  bastano i "posti unici" (una cifra ha un posto solo)
--   2  servono anche le caselle con un solo candidato
--   3  servono allineati e coppie
--   4  non basta: qui bisogna fare ipotesi (non li proponiamo)
function M.grade(puzzle)
  local grid, left = {}, 0
  for i = 1, 81 do grid[i] = puzzle[i]; if grid[i] == 0 then left = left + 1 end end
  local cand, level = M.candidates(grid), 1
  while left > 0 do
    local i, d, why = M.single(cand)
    if i then
      if why == "CELL" then level = math.max(level, 2) end
      put(grid, cand, i, d)
      left = left - 1
    elseif M.eliminate(cand) then
      level = 3
    else
      return 4
    end
  end
  return level
end

-- La mossa da suggerire: casella, cifra, motivo. Se i ragionamenti di
-- base non bastano usa anche gli altri ("LOGIC"), e per ultima la soluzione.
function M.hint(grid, solution)
  local cand = M.candidates(grid)
  local i, d, why = M.single(cand)
  if i and solution[i] == d then return i, d, why end
  while M.eliminate(cand) do
    i, d = M.single(cand)
    if i and solution[i] == d then return i, d, "LOGIC" end
  end
  for k = 1, 81 do if grid[k] == 0 then return k, solution[k], "LOGIC" end end
  return nil
end

-- ---------------------------------------------------------
-- Generatore. level = 1 (EASY), 2 (NORMAL), 3 (HARD)
--   random(n) -> 1..n
--   yield (facoltativa) viene chiamata ogni tanto: dentro una
--   coroutine permette di spezzare il lavoro su più frame
-- Restituisce schema, soluzione, indizi rimasti.
-- ---------------------------------------------------------
M.CLUES = { 38, 31, 24 }      -- si smette di togliere arrivati qui

function M.fill(random)
  local empty = {}
  for i = 1, 81 do empty[i] = 0 end
  local _, full = M.solve(empty, 1, random)
  return full
end

function M.generate(level, random, yield)
  while true do
    local solution = M.fill(random)
    local puzzle, order = {}, {}
    for i = 1, 81 do puzzle[i] = solution[i] end
    for i = 1, 41 do order[i] = i end
    for i = 41, 2, -1 do
      local j = random(i)
      order[i], order[j] = order[j], order[i]
    end
    local clues = 81
    for _, i in ipairs(order) do
      if clues <= M.CLUES[level] then break end
      local j = 82 - i            -- la casella simmetrica
      puzzle[i], puzzle[j] = 0, 0
      if M.solve(puzzle, 2) == 1 then
        clues = clues - (i == j and 1 or 2)
      else
        puzzle[i], puzzle[j] = solution[i], solution[j]
      end
      if yield then yield() end
    end
    if M.grade(puzzle) == level then return puzzle, solution, clues end
  end
end

-- ---------------------------------------------------------
-- La partita. s = { cells, notes }: notes[i] = maschera di appunti
-- ---------------------------------------------------------
function M.new(puzzle, solution)
  local g = { given = {}, solution = solution, s = { cells = {}, notes = {} } }
  for i = 1, 81 do
    g.given[i] = puzzle[i] ~= 0
    g.s.cells[i] = puzzle[i]
    g.s.notes[i] = 0
  end
  return g
end

function M.copyState(s)
  local c, n = {}, {}
  for i = 1, 81 do c[i], n[i] = s.cells[i], s.notes[i] end
  return { cells = c, notes = n }
end

-- Scrive d (0 = cancella). Gli appunti con la stessa cifra nelle
-- caselle che la vedono spariscono da soli. true se è cambiato qualcosa.
function M.write(g, i, d)
  if g.given[i] then return false end
  local s = g.s
  if s.cells[i] == d and (d ~= 0 or s.notes[i] == 0) then return false end
  s.cells[i] = d
  s.notes[i] = 0
  if d ~= 0 then
    for _, j in ipairs(M.PEERS[i]) do s.notes[j] = band(s.notes[j], bnot(BIT[d])) end
  end
  return true
end

-- Accende o spegne l'appunto d (solo nelle caselle vuote)
function M.note(g, i, d)
  if g.given[i] or g.s.cells[i] ~= 0 then return false end
  g.s.notes[i] = bit.bxor(g.s.notes[i], BIT[d])
  return true
end

function M.hasNote(g, i, d) return band(g.s.notes[i], BIT[d]) ~= 0 end

-- Le caselle in contrasto: la stessa cifra due volte in un'unità
function M.conflicts(cells)
  local bad = {}
  for i = 1, 81 do
    if cells[i] ~= 0 then
      for _, j in ipairs(M.PEERS[i]) do if cells[j] == cells[i] then bad[i] = true break end end
    end
  end
  return bad
end

function M.count(cells, d)
  local n = 0
  for i = 1, 81 do if cells[i] == d then n = n + 1 end end
  return n
end

-- La prima casella sbagliata rispetto alla soluzione, o nil
function M.mistake(g)
  for i = 1, 81 do
    local d = g.s.cells[i]
    if d ~= 0 and d ~= g.solution[i] then return i end
  end
  return nil
end

function M.solved(g)
  for i = 1, 81 do if g.s.cells[i] ~= g.solution[i] then return false end end
  return true
end

-- ---------------------------------------------------------
-- Salvare a metà: lo schema, le cifre e gli appunti in tre righe
-- ---------------------------------------------------------
function M.encode(g)
  local p, c, n = {}, {}, {}
  for i = 1, 81 do
    p[i] = g.given[i] and g.s.cells[i] or 0
    c[i] = g.s.cells[i]
    n[i] = g.s.notes[i]
  end
  return table.concat(p) .. "\n" .. table.concat(c) .. "\n" .. table.concat(n, ",")
end

-- Da rileggere con prudenza: un file rovinato dà nil, non un errore
function M.decode(p, c, n)
  if not (p and c and n) or not p:match("^%d+$") or not c:match("^%d+$") or #p ~= 81 or #c ~= 81 then return nil end
  local puzzle, cells, notes = {}, {}, {}
  for i = 1, 81 do puzzle[i], cells[i] = tonumber(p:sub(i, i)), tonumber(c:sub(i, i)) end
  for v in n:gmatch("%d+") do notes[#notes + 1] = math.min(ALL, tonumber(v)) end
  if #notes ~= 81 then return nil end
  local count, solution = M.solve(puzzle, 2)
  if count ~= 1 then return nil end
  local g = M.new(puzzle, solution)
  for i = 1, 81 do
    if not g.given[i] then g.s.cells[i], g.s.notes[i] = cells[i], cells[i] == 0 and notes[i] or 0 end
  end
  return g
end

return M
