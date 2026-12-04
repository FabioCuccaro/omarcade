-- =========================================================
-- games/freecell/logic.lua – le regole di FreeCell
-- Niente disegno e niente tasti: solo dati (tests/freecell).
--
-- La partita (g):
--   g.cells   4 celle libere: g.cells[i] = carta o false
--   g.found   4 fondazioni, una per seme (1 cuori, 2 quadri, 3 picche, 4 fiori)
--   g.tab     8 colonne (liste di carte, l'ultima è in cima)
--   g.deal    il numero della smazzata (1..32000)
--   g.moves
-- Una carta è { r = 1..13, s = 1..4 } (come Solitaire, core/cards.lua).
-- Le pile: "c1".."c4" celle, "f1".."f4" fondazioni, "t1".."t8" colonne.
-- =========================================================

local M = {}

M.RANK = { "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K" }
M.SUIT = { "H", "D", "S", "C" }

function M.orange(c) return c.s <= 2 end
function M.name(c) return M.RANK[c.r] .. M.SUIT[c.s] end

-- ---------------------------------------------------------
-- Smazzata numerata, la stessa del FreeCell "storico": il
-- generatore lineare dei vecchi PC. La #1 comincia con
-- JD 2D 9H JC 5D 7H 7C 5H (vedi tests/freecell).
-- ---------------------------------------------------------
local MS_SUIT = { 4, 2, 1, 3 }    -- l'ordine originale: fiori, quadri, cuori, picche

function M.newGame(deal)
  local seed = deal
  local function rand()
    seed = (seed * 214013 + 2531011) % 2147483648
    return math.floor(seed / 65536)
  end
  local deck = {}
  for i = 0, 51 do deck[i] = { r = math.floor(i / 4) + 1, s = MS_SUIT[i % 4 + 1] } end
  local g = { deal = deal, cells = { false, false, false, false }, found = { {}, {}, {}, {} },
    tab = {}, moves = 0, history = {} }
  for c = 1, 8 do g.tab[c] = {} end
  local left = 52
  for k = 0, 51 do
    local j = rand() % left
    local col = g.tab[k % 8 + 1]
    col[#col + 1] = deck[j]
    deck[j] = deck[left - 1]
    left = left - 1
  end
  return g
end

-- La lista di una pila (le celle sono liste di 0 o 1 carta, al volo)
function M.list(g, id)
  local k, n = id:sub(1, 1), tonumber(id:sub(2))
  if k == "c" then return g.cells[n] and { g.cells[n] } or {} end
  if k == "f" then return g.found[n] end
  return g.tab[n]
end

function M.freeCells(g)
  local n = 0
  for i = 1, 4 do if not g.cells[i] then n = n + 1 end end
  return n
end

function M.emptyCols(g)
  local n = 0
  for i = 1, 8 do if #g.tab[i] == 0 then n = n + 1 end end
  return n
end

-- Quante carte si spostano insieme (con le celle e le colonne vuote
-- come appoggio): (celle libere + 1) x 2^(colonne vuote)
function M.capacity(g, to)
  local empty = M.emptyCols(g)
  if to and to:sub(1, 1) == "t" and #g.tab[tonumber(to:sub(2))] == 0 then empty = empty - 1 end
  return (M.freeCells(g) + 1) * 2 ^ empty
end

-- ---------------------------------------------------------
-- Undo: una copia delle liste prima di ogni mossa del giocatore.
-- Le carte che salgono da sole (autoStep) non salvano niente: un
-- UNDO le rimette giù insieme alla mossa che le ha liberate.
-- ---------------------------------------------------------
local function copy(t)
  local o = {}
  for i, v in ipairs(t) do o[i] = v end
  return o
end

local function push(g)
  local h = { cells = { g.cells[1], g.cells[2], g.cells[3], g.cells[4] }, found = {}, tab = {}, moves = g.moves }
  for i = 1, 4 do h.found[i] = copy(g.found[i]) end
  for i = 1, 8 do h.tab[i] = copy(g.tab[i]) end
  g.history[#g.history + 1] = h
end

function M.canUndo(g) return #g.history > 0 end

function M.undo(g)
  local h = table.remove(g.history)
  if not h then return false end
  g.cells, g.found, g.tab, g.moves = h.cells, h.found, h.tab, h.moves
  return true
end

-- ---------------------------------------------------------
-- Regole
-- ---------------------------------------------------------

-- Una fila ordinata: scende di uno e alterna i colori
local function run(list, index)
  for i = index + 1, #list do
    local a, b = list[i - 1], list[i]
    if a.r ~= b.r + 1 or M.orange(a) == M.orange(b) then return false end
  end
  return true
end

-- Si può prendere la carta "index" della pila (con quelle sopra)?
function M.movable(g, from, index)
  local k = from:sub(1, 1)
  local list = M.list(g, from)
  if index < 1 or index > #list then return false end
  if k == "c" then return true end
  if k == "f" then return false end
  return run(list, index)
end

function M.canPlace(g, moving, to)
  local k, n = to:sub(1, 1), tonumber(to:sub(2))
  local c = moving[1]
  if not c then return false end
  if k == "c" then return #moving == 1 and not g.cells[n] end
  if k == "f" then return #moving == 1 and c.s == n and c.r == #g.found[n] + 1 end
  local col = g.tab[n]
  if #moving > M.capacity(g, to) then return false end
  local top = col[#col]
  if not top then return true end
  return top.r == c.r + 1 and M.orange(top) ~= M.orange(c)
end

local function slice(list, index)
  local o = {}
  for i = index, #list do o[#o + 1] = list[i] end
  return o
end

function M.legal(g, from, index, to)
  if from == to or not M.movable(g, from, index) then return false end
  return M.canPlace(g, slice(M.list(g, from), index), to)
end

-- Toglie le carte da "index" in su (celle comprese)
local function take(g, from, index)
  local k, n = from:sub(1, 1), tonumber(from:sub(2))
  if k == "c" then
    local c = g.cells[n]
    g.cells[n] = false
    return { c }
  end
  local src = M.list(g, from)
  local moving = slice(src, index)
  for i = #src, index, -1 do src[i] = nil end
  return moving
end

-- Una mossa. Eventi: { "place" } | { "found", carta } | { "cell" }; nil se non vale.
-- auto = true: carta "sicura" che sale da sola (non conta, niente undo)
function M.move(g, from, index, to, auto)
  if not M.legal(g, from, index, to) then return nil end
  if not auto then push(g) end
  local moving = take(g, from, index)
  local k, n = to:sub(1, 1), tonumber(to:sub(2))
  local ev
  if k == "c" then
    g.cells[n] = moving[1]
    ev = { { "cell" } }
  else
    local dst = M.list(g, to)
    for _, c in ipairs(moving) do dst[#dst + 1] = c end
    ev = { k == "f" and { "found", moving[1] } or { "place" } }
  end
  if not auto then g.moves = g.moves + 1 end
  return ev
end

function M.won(g)
  for i = 1, 4 do if #g.found[i] < 13 then return false end end
  return true
end

-- ---------------------------------------------------------
-- Carte "sicure": possono salire in fondazione senza che nessuno
-- ne abbia più bisogno (le due fondazioni dell'altro colore sono
-- arrivate almeno a una sotto). Asso e 2 sono sempre sicuri.
-- ---------------------------------------------------------
local function safe(g, c)
  if c.r ~= #g.found[c.s] + 1 then return false end
  if c.r <= 2 then return true end
  for s = 1, 4 do
    if (s <= 2) ~= (c.s <= 2) and #g.found[s] < c.r - 1 then return false end
  end
  return true
end

-- Le sorgenti con una carta in cima: { id, index, card }
local function tops(g)
  local out = {}
  for i = 1, 4 do if g.cells[i] then out[#out + 1] = { "c" .. i, 1, g.cells[i] } end end
  for t = 1, 8 do
    local col = g.tab[t]
    if #col > 0 then out[#out + 1] = { "t" .. t, #col, col[#col] } end
  end
  return out
end

-- Un passo dell'auto-salita: restituisce eventi e la mossa, o nil
function M.autoStep(g)
  for _, src in ipairs(tops(g)) do
    if safe(g, src[3]) then
      local to = "f" .. src[3].s
      return M.move(g, src[1], src[2], to, true), { from = src[1], index = src[2], to = to }
    end
  end
  return nil
end

-- ---------------------------------------------------------
-- Tutte le mosse sensate: { from, index, to, pri } (più basso = meglio)
--   1 in fondazione · 2 dalla cella a una colonna · 3 fila su un'altra
--   colonna · 4 in una colonna vuota · 5 in una cella
-- ---------------------------------------------------------
function M.moves(g)
  local out = {}
  local function add(from, index, to, pri) out[#out + 1] = { from = from, index = index, to = to, pri = pri, n = #out } end
  for _, src in ipairs(tops(g)) do
    local to = "f" .. src[3].s
    if M.canPlace(g, { src[3] }, to) then add(src[1], src[2], to, 1) end
  end
  for i = 1, 4 do
    local c = g.cells[i]
    if c then
      for t = 1, 8 do
        if M.canPlace(g, { c }, "t" .. t) then add("c" .. i, 1, "t" .. t, #g.tab[t] > 0 and 2 or 4) end
      end
    end
  end
  for f = 1, 8 do
    local col = g.tab[f]
    -- da ogni carta di una fila ordinata in cima
    local i = #col
    while i >= 1 do
      if not run(col, i) then break end
      local moving = slice(col, i)
      for t = 1, 8 do
        if t ~= f then
          local to = "t" .. t
          local empty = #g.tab[t] == 0
          -- una fila intera già in fondo non va in una colonna vuota
          if not (empty and i == 1) and M.canPlace(g, moving, to) then
            -- in una colonna vuota solo la fila più lunga (le altre sono doppioni)
            if not empty or i == 1 or not run(col, i - 1) or #moving + 1 > M.capacity(g, to) then
              add("t" .. f, i, to, empty and 4 or 3)
            end
          end
        end
      end
      i = i - 1
    end
    if #col > 0 then
      for c = 1, 4 do
        if not g.cells[c] then add("t" .. f, #col, "c" .. c, 5) break end
      end
    end
  end
  table.sort(out, function(a, b)
    if a.pri ~= b.pri then return a.pri < b.pri end
    return a.n < b.n
  end)
  return out
end

-- Nessuna mossa possibile
function M.stuck(g)
  return not M.won(g) and #M.moves(g) == 0
end

-- ---------------------------------------------------------
-- Il "bot" (demo e suggerimenti): prova ogni mossa, fa salire le
-- carte sicure, e dà un voto alla posizione che resta:
--   carte in fondazione, celle e colonne libere, e quante carte
--   coprono le prossime che servono alle fondazioni.
-- Non torna mai in una posizione già vista (g.seen).
-- ---------------------------------------------------------
local function key(g)
  local parts = {}
  local cells = {}
  for i = 1, 4 do if g.cells[i] then cells[#cells + 1] = M.name(g.cells[i]) end end
  table.sort(cells)
  parts[1] = table.concat(cells, ",")
  local cols = {}
  for t = 1, 8 do
    local s = {}
    for i, c in ipairs(g.tab[t]) do s[i] = M.name(c) end
    cols[t] = table.concat(s, ",")
  end
  table.sort(cols)
  parts[2] = table.concat(cols, "|")
  return table.concat(parts, "/")
end
M.key = key

local function score(g)
  local v = 0
  for s = 1, 4 do v = v + 30 * #g.found[s] end
  v = v + 6 * M.freeCells(g) + 12 * M.emptyCols(g)
  -- le prossime carte delle fondazioni: quanto sono sepolte?
  for s = 1, 4 do
    local need = #g.found[s] + 1
    if need <= 13 then
      for t = 1, 8 do
        local col = g.tab[t]
        for i, c in ipairs(col) do
          if c.s == s and c.r <= need + 1 then v = v - 4 * (#col - i) end
        end
      end
    end
  end
  -- file ordinate lunghe in cima alle colonne: bene
  for t = 1, 8 do
    local col = g.tab[t]
    local i = #col
    while i > 1 and run(col, i - 1) do i = i - 1 end
    if #col > 0 then v = v + (#col - i) end
  end
  return v
end

-- Prova una mossa su una copia e restituisce il voto (e la chiave)
local function try(g, m)
  local h = { cells = { g.cells[1], g.cells[2], g.cells[3], g.cells[4] }, found = {}, tab = {}, moves = 0, history = {} }
  for i = 1, 4 do h.found[i] = copy(g.found[i]) end
  for i = 1, 8 do h.tab[i] = copy(g.tab[i]) end
  M.move(h, m.from, m.index, m.to, true)
  while M.autoStep(h) do end
  return score(h) - m.pri, key(h)
end

-- Le mosse, dalla migliore secondo il bot (senza posizioni già viste)
function M.ranked(g)
  g.seen = g.seen or {}
  g.seen[key(g)] = true
  local list = {}
  for _, m in ipairs(M.moves(g)) do
    local v, k = try(g, m)
    if not g.seen[k] then m.v = v; list[#list + 1] = m end
  end
  table.sort(list, function(a, b)
    if a.v ~= b.v then return a.v > b.v end
    return a.n < b.n
  end)
  return list
end

-- Un passo del bot: la mossa migliore (le carte sicure le fa salire
-- chi gioca, con autoStep). nil se non sa più cosa fare.
function M.botStep(g)
  local m = M.ranked(g)[1]
  if not m then return nil end
  local ev = M.move(g, m.from, m.index, m.to)
  g.seen[key(g)] = true
  return ev, m
end

-- ---------------------------------------------------------
-- Il risolutore della demo: ricerca in profondità, le mosse in
-- ordine di voto, mai due volte la stessa posizione. Restituisce
-- la lista delle mosse { from, index, to } (dopo ognuna si fanno
-- salire le carte sicure) o nil. yieldEvery: dentro una coroutine
-- si ferma ogni tanto, così la demo non blocca lo schermo.
-- ---------------------------------------------------------
local function clone(g)
  local h = { cells = { g.cells[1], g.cells[2], g.cells[3], g.cells[4] }, found = {}, tab = {}, moves = 0, history = {} }
  for i = 1, 4 do h.found[i] = copy(g.found[i]) end
  for i = 1, 8 do h.tab[i] = copy(g.tab[i]) end
  return h
end

function M.solve(g, maxNodes, yieldEvery)
  local seen, path, nodes = {}, {}, 0
  local function dfs(h, depth)
    if M.won(h) then return true end
    nodes = nodes + 1
    if nodes > maxNodes or depth > 300 then return false end
    if yieldEvery and nodes % yieldEvery == 0 then coroutine.yield() end
    local k = key(h)
    if seen[k] then return false end
    seen[k] = true
    local kids = {}
    for _, m in ipairs(M.moves(h)) do
      local c = clone(h)
      M.move(c, m.from, m.index, m.to, true)
      while M.autoStep(c) do end
      kids[#kids + 1] = { m = m, g = c, v = score(c) - m.pri, n = #kids }
    end
    table.sort(kids, function(a, b)
      if a.v ~= b.v then return a.v > b.v end
      return a.n < b.n
    end)
    for _, kid in ipairs(kids) do
      path[depth] = { from = kid.m.from, index = kid.m.index, to = kid.m.to }
      if dfs(kid.g, depth + 1) then return true end
    end
    path[depth] = nil
    return false
  end
  local h = clone(g)
  while M.autoStep(h) do end
  if dfs(h, 1) then return path, nodes end
  return nil, nodes
end

-- Doppio clic / F: fondazione, poi una colonna con carte, poi una
-- colonna vuota, infine una cella
function M.bestTarget(g, from, index)
  if not M.movable(g, from, index) then return nil end
  local list = M.list(g, from)
  if index == #list then
    for f = 1, 4 do if M.legal(g, from, index, "f" .. f) then return "f" .. f end end
  end
  local empty
  for t = 1, 8 do
    local to = "t" .. t
    if M.legal(g, from, index, to) then
      if #g.tab[t] > 0 then return to end
      if not (from:sub(1, 1) == "t" and index == 1) then empty = empty or to end
    end
  end
  if empty then return empty end
  if from:sub(1, 1) == "t" and index == #list then
    for c = 1, 4 do if not g.cells[c] then return "c" .. c end end
  end
  return nil
end

return M
