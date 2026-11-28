-- =========================================================
-- games/reversi/logic.lua – le regole di Reversi (Othello),
-- senza grafica: nessuna chiamata a love.*
--
-- Regole:
--   - scacchiera 8x8, all'inizio 4 dischi al centro, a croce:
--     d5 ed e4 DARK, d4 ed e5 LIGHT; DARK muove per primo
--   - si mette un disco in una casella vuota solo se "chiude" in
--     mezzo, in linea retta (8 direzioni), uno o più dischi avversari
--     fino a un proprio disco: tutti quelli chiusi si GIRANO
--   - chi non ha mosse legali PASSA; se non può muovere nessuno dei
--     due (di solito: scacchiera piena) la partita è finita
--   - vince chi ha più dischi; stessi dischi = patta
--
-- La scacchiera è un core/board.lua 8x8 (riga 1 in alto).
-- Valori: nil vuota, 1 disco DARK, -1 disco LIGHT.
-- Una MOSSA è { i = casella, flips = { caselle girate } }, oppure
-- M.PASS quando chi muove non può mettere nessun disco.
--
-- Lo stato è { board, turn, ply, last, empty }:
--   last  = l'ultima mossa (per evidenziarla)
--   empty = quante caselle vuote restano (serve al finale "perfetto")
-- =========================================================

local Board = require("core.board")
local S     = require("games.reversi.settings")

local M = {}

M.DARK, M.LIGHT = 1, -1
local N = S.SIZE
local CELLS = N * N
M.PASS = { pass = true }

-- ---------------------------------------------------------
-- Il "valore" classico delle caselle: gli angoli non si possono più
-- girare (valgono tanto), le caselle vicine agli angoli li regalano
-- all'avversario (valgono poco), i bordi sono buoni.
-- ---------------------------------------------------------
local W8 = {
  { 100, -20, 10,  5,  5, 10, -20, 100 },
  { -20, -50, -2, -2, -2, -2, -50, -20 },
  {  10,  -2,  1,  1,  1,  1,  -2,  10 },
  {   5,  -2,  1,  0,  0,  1,  -2,   5 },
  {   5,  -2,  1,  0,  0,  1,  -2,   5 },
  {  10,  -2,  1,  1,  1,  1,  -2,  10 },
  { -20, -50, -2, -2, -2, -2, -50, -20 },
  { 100, -20, 10,  5,  5, 10, -20, 100 },
}
local WEIGHT = {}
for r = 1, N do
  for c = 1, N do WEIGHT[(r - 1) * N + c] = W8[r][c] end
end
M.WEIGHT = WEIGHT

-- Le caselle in ordine di valore: il computer prova prima le
-- migliori (angoli, bordi) e alpha-beta taglia molto di più
local ORDER = {}
for i = 1, CELLS do ORDER[i] = i end
table.sort(ORDER, function(a, b)
  if WEIGHT[a] ~= WEIGHT[b] then return WEIGHT[a] > WEIGHT[b] end
  return a < b
end)

-- I "raggi" di ogni casella: per ognuna delle 8 direzioni, la lista
-- delle caselle che si incontrano andando dritti fino al bordo.
-- Calcolati una volta: così trovare le mosse è solo scorrere liste.
local RAYS = {}
do
  local b = Board.new(N, N)
  for i = 1, CELLS do
    local rays = {}
    for _, d in ipairs(Board.ALL8) do
      local ray, k = {}, 1
      while true do
        local j = Board.step(b, i, d, k)
        if not j then break end
        ray[#ray + 1] = j
        k = k + 1
      end
      if #ray >= 2 then rays[#rays + 1] = ray end   -- serve almeno 1 da chiudere + 1 mio
    end
    RAYS[i] = rays
  end
end

local CORNERS = { 1, N, CELLS - N + 1, CELLS }
M.CORNERS = CORNERS

function M.newGame()
  local b = Board.new(N, N)
  local m = N / 2
  -- (nomi "da scacchi": riga 1 in basso, quindi d5 = quarta riga dall'alto)
  Board.set(b, m, m, M.DARK)           -- d5
  Board.set(b, m + 1, m + 1, M.DARK)   -- e4
  Board.set(b, m + 1, m, M.LIGHT)      -- e5
  Board.set(b, m, m + 1, M.LIGHT)      -- d4
  return { board = b, turn = M.DARK, ply = 0, empty = CELLS - 4 }
end

-- ---------------------------------------------------------
-- Le caselle che girerebbe "side" mettendo un disco in i
-- (lista vuota = non si può). La casella deve essere vuota.
-- ---------------------------------------------------------
local function flipsAt(cells, i, side)
  local out
  for _, ray in ipairs(RAYS[i]) do
    local j1 = ray[1]
    if cells[j1] == -side then
      for k = 2, #ray do
        local v = cells[ray[k]]
        if v == side then
          out = out or {}
          for q = 1, k - 1 do out[#out + 1] = ray[q] end
          break
        elseif v == nil then
          break
        end
      end
    end
  end
  return out
end

-- Stessa cosa ma risponde solo sì/no (più veloce: serve per contare)
local function canPlace(cells, i, side)
  for _, ray in ipairs(RAYS[i]) do
    if cells[ray[1]] == -side then
      for k = 2, #ray do
        local v = cells[ray[k]]
        if v == side then return true end
        if v == nil then break end
      end
    end
  end
  return false
end

function M.flips(state, i, side)
  if state.board.cells[i] ~= nil then return {} end
  return flipsAt(state.board.cells, i, side or state.turn) or {}
end

-- Le mosse vere (dischi da mettere) di "side", le migliori prima
function M.placements(state, side)
  side = side or state.turn
  local cells, out = state.board.cells, {}
  for _, i in ipairs(ORDER) do
    if cells[i] == nil then
      local f = flipsAt(cells, i, side)
      if f then out[#out + 1] = { i = i, flips = f } end
    end
  end
  return out
end

-- Quante mosse ha "side" (la "mobilità")
function M.mobility(cells, side)
  local n = 0
  for i = 1, CELLS do
    if cells[i] == nil and canPlace(cells, i, side) then n = n + 1 end
  end
  return n
end

-- ---------------------------------------------------------
-- Le mosse legali di chi muove: i dischi che può mettere, oppure
-- { M.PASS } se non ne ha ma l'avversario sì. Vuota = partita finita.
-- ---------------------------------------------------------
function M.moves(state)
  local list = M.placements(state)
  if #list > 0 then return list end
  if state.empty > 0 and M.mobility(state.board.cells, -state.turn) > 0 then
    return { M.PASS }
  end
  return list
end

-- ---------------------------------------------------------
-- Gioca una mossa: restituisce un NUOVO stato (quello vecchio non
-- cambia: serve al minimax, che prova tante mosse da uno stato).
-- ---------------------------------------------------------
function M.play(state, mv)
  if mv.pass then
    return { board = state.board, turn = -state.turn, ply = state.ply + 1,
             last = mv, empty = state.empty }
  end
  local src = state.board.cells
  assert(src[mv.i] == nil and mv.flips and #mv.flips > 0, "mossa non valida: " .. tostring(mv.i))
  local cells = {}
  for k = 1, CELLS do cells[k] = src[k] end
  local side = state.turn
  cells[mv.i] = side
  for _, j in ipairs(mv.flips) do cells[j] = side end
  return { board = { cols = N, rows = N, cells = cells }, turn = -side,
           ply = state.ply + 1, last = mv, empty = state.empty - 1 }
end

-- La mossa che mette un disco in i (nil se lì non si può)
function M.moveAt(state, i)
  if state.board.cells[i] ~= nil then return nil end
  local f = flipsAt(state.board.cells, i, state.turn)
  return f and { i = i, flips = f } or nil
end

-- Quanti dischi ha un giocatore
function M.count(board, side)
  local n = 0
  for k = 1, CELLS do
    if board.cells[k] == side then n = n + 1 end
  end
  return n
end

-- Partita finita? -> vincitore (1 / -1), 0 = patta, nil = si continua
function M.result(state, moves)
  moves = moves or M.moves(state)
  if #moves > 0 then return nil end
  local d, l = M.count(state.board, M.DARK), M.count(state.board, M.LIGHT)
  if d > l then return M.DARK elseif l > d then return M.LIGHT end
  return 0
end

-- Nome della mossa per il registro ("d3", "pass")
function M.notation(mv)
  if mv.pass then return "pass" end
  return Board.name({ cols = N, rows = N }, mv.i)
end

-- ---------------------------------------------------------
-- VOTO di una posizione per chi deve muovere (numero intero):
--   - il valore delle caselle occupate (tabella WEIGHT), ma le
--     caselle vicine a un angolo GIÀ preso non sono più pericolose
--   - la mobilità: avere più mosse dell'avversario conta molto
--     (chi resta senza mosse buone è costretto a regalare angoli)
-- =========================================================
local MOB = 6

function M.evaluate(state)
  local cells = state.board.cells
  local value = 0
  for i = 1, CELLS do
    local v = cells[i]
    if v then value = value + v * WEIGHT[i] end
  end
  -- correzione: se l'angolo è occupato le caselle accanto valgono 0
  for k, c in ipairs(CORNERS) do
    if cells[c] then
      local cc, cr = Board.colRow(state.board, c)
      local dc = cc == 1 and 1 or -1
      local dr = cr == 1 and 1 or -1
      for _, j in ipairs({ Board.index(state.board, cc + dc, cr), Board.index(state.board, cc, cr + dr),
                           Board.index(state.board, cc + dc, cr + dr) }) do
        local v = cells[j]
        if v then value = value - v * WEIGHT[j] end
      end
    end
  end
  local me = state.turn
  value = value * me
  value = value + MOB * (M.mobility(cells, me) - M.mobility(cells, -me))
  return value
end

local WIN = 100000
M.WIN = WIN

-- Voto di una partita finita (o del finale contato fino in fondo)
-- per chi muove: vincere vale WIN più i dischi di scarto
local function final(state)
  local me = state.turn
  local diff = M.count(state.board, me) - M.count(state.board, -me)
  if diff > 0 then return WIN + diff elseif diff < 0 then return -WIN + diff end
  return 0
end

M.rules = {
  moves = M.moves,
  play = M.play,
  evaluate = M.evaluate,
  terminal = function(state) return final(state) end,
}

-- Nel finale perfetto anche le foglie (rare: le passate consumano
-- profondità) si contano a dischi
M.exactRules = {
  moves = M.moves,
  play = M.play,
  evaluate = function(state)
    local me = state.turn
    return M.count(state.board, me) - M.count(state.board, -me)
  end,
  terminal = M.rules.terminal,
}

-- ---------------------------------------------------------
-- La mossa del computer.
--   level  = una riga di S.LEVELS (profondità, distrazione, finale)
--   random = funzione che dà un numero tra 0 e 1
--   yieldEvery = per pensare a fette dentro una coroutine (facoltativo)
-- Anche quando "si distrae" non si lascia sfuggire un angolo:
-- sarebbe un errore troppo strano da vedere.
-- ---------------------------------------------------------
function M.cpuMove(state, level, random, yieldEvery)
  random = random or math.random
  local moves = M.moves(state)
  if #moves == 0 then return nil end
  if #moves == 1 then return moves[1] end
  if random() < level.blunder then
    for _, mv in ipairs(moves) do
      for _, c in ipairs(CORNERS) do if mv.i == c then return mv end end
    end
    return moves[math.floor(random() * #moves) + 1]
  end
  local Minimax = require("core.minimax")
  local best
  if state.empty <= level.exact then
    best = Minimax.best(M.exactRules, state, { depth = state.empty + 2, yieldEvery = yieldEvery })
  else
    best = Minimax.best(M.rules, state, { depth = level.depth, yieldEvery = yieldEvery })
  end
  return best[math.floor(random() * #best) + 1]
end

return M
