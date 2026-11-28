-- =========================================================
-- games/connect4/logic.lua – le regole di Connect 4 (Forza 4),
-- senza grafica: nessuna chiamata a love.*
--
-- Regole:
--   - griglia verticale di 7 colonne e 6 righe, 21 dischi a testa
--   - a turno si sceglie una colonna: il disco CADE nella casella
--     libera più bassa (gravità); una colonna piena non si può usare
--   - vince chi mette 4 dischi in fila: in orizzontale, in verticale
--     o in diagonale
--   - griglia piena senza 4 in fila = patta
--   - DARK (1) muove per primo, LIGHT (-1) per secondo
--
-- La griglia è un core/board.lua 7x6 (riga 1 in alto, riga 6 in
-- fondo). Valori: nil vuota, 1 disco DARK, -1 disco LIGHT.
-- Una MOSSA è solo il numero della colonna (1..7).
--
-- Lo stato è { board, heights, turn, ply, last, winner, line }:
--   heights[c] = quanti dischi ci sono nella colonna c
--   last       = { col, row, i } l'ultimo disco messo
--   winner     = chi ha fatto 4 in fila (nil finché nessuno)
--   line       = le caselle della fila vincente (anche più di 4)
--   runs       = le file vincenti come coppie di estremi { a, b }
-- =========================================================

local Board = require("core.board")
local S     = require("games.connect4.settings")

local M = {}

M.DARK, M.LIGHT = 1, -1
local COLS, ROWS, K = S.COLS, S.ROWS, S.CONNECT

-- Il computer prova prima le colonne centrali: sono le più forti,
-- e con alpha-beta "le mosse buone prima" vuol dire molti tagli in più
M.ORDER = { 4, 3, 5, 2, 6, 1, 7 }

-- 4 direzioni bastano (le altre 4 sono le stesse al contrario):
-- orizzontale, verticale, diagonale \ e diagonale /
local DIRS = { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, -1 } }

-- ---------------------------------------------------------
-- Tutte le "finestre" di 4 caselle in fila, calcolate una volta
-- (sono 69 su una griglia 7x6): servono per dare il voto.
-- ---------------------------------------------------------
local WINDOWS = {}
do
  local b = Board.new(COLS, ROWS)
  for i = 1, COLS * ROWS do
    for _, d in ipairs(DIRS) do
      local w = { i }
      for k = 1, K - 1 do
        local j = Board.step(b, i, d, k)
        if not j then w = nil; break end
        w[#w + 1] = j
      end
      if w then WINDOWS[#WINDOWS + 1] = w end
    end
  end
end
M.WINDOWS = WINDOWS

function M.newGame(first)
  local h = {}
  for c = 1, COLS do h[c] = 0 end
  return { board = Board.new(COLS, ROWS), heights = h, turn = first or M.DARK, ply = 0 }
end

-- La riga dove cadrebbe un disco nella colonna c (nil se è piena)
function M.dropRow(state, c)
  if c < 1 or c > COLS then return nil end
  local h = state.heights[c]
  if h >= ROWS then return nil end
  return ROWS - h
end

function M.canDrop(state, c)
  return not state.winner and M.dropRow(state, c) ~= nil
end

-- Le colonne dove si può giocare (le centrali prima). Vuota a partita finita.
function M.moves(state)
  local out = {}
  if state.winner then return out end
  for _, c in ipairs(M.ORDER) do
    if state.heights[c] < ROWS then out[#out + 1] = c end
  end
  return out
end

-- ---------------------------------------------------------
-- Le caselle in fila con il disco in i (stesso colore), in tutte le
-- direzioni dove la fila è lunga almeno 4. Vuota = niente 4 in fila.
-- Il secondo risultato sono le file una per una, come coppie di
-- estremi { a, b } (servono per disegnare la linea vincente).
-- ---------------------------------------------------------
function M.lineThrough(board, i)
  local v = board.cells[i]
  local out, runs = {}, {}
  if not v then return out, runs end
  for _, d in ipairs(DIRS) do
    local run, ends = { i }, { i, i }
    for e, s in ipairs({ 1, -1 }) do
      local k = 1
      while true do
        local j = Board.step(board, i, d, s * k)
        if not j or board.cells[j] ~= v then break end
        run[#run + 1] = j
        ends[e] = j
        k = k + 1
      end
    end
    if #run >= K then
      for _, j in ipairs(run) do out[#out + 1] = j end
      runs[#runs + 1] = { ends[2], ends[1] }
    end
  end
  table.sort(out)
  -- toglie i doppioni (la casella i compare in ogni direzione vincente)
  local uniq = {}
  for _, j in ipairs(out) do
    if uniq[#uniq] ~= j then uniq[#uniq + 1] = j end
  end
  return uniq, runs
end

-- ---------------------------------------------------------
-- Gioca la colonna c: restituisce un NUOVO stato (quello vecchio
-- non cambia: serve al minimax, che prova tante mosse da uno stato).
-- ---------------------------------------------------------
function M.play(state, c)
  local row = M.dropRow(state, c)
  assert(row and not state.winner, "colonna non valida: " .. tostring(c))
  local cells = {}
  for k = 1, COLS * ROWS do cells[k] = state.board.cells[k] end
  local h = {}
  for k = 1, COLS do h[k] = state.heights[k] end
  local i = (row - 1) * COLS + c
  cells[i] = state.turn
  h[c] = h[c] + 1

  local n = {
    board = { cols = COLS, rows = ROWS, cells = cells },
    heights = h, turn = -state.turn, ply = state.ply + 1,
    last = { col = c, row = row, i = i },
  }
  -- Basta guardare le file che passano dal disco appena messo
  local line, runs = M.lineThrough(n.board, i)
  if #line > 0 then n.winner, n.line, n.runs = state.turn, line, runs end
  return n
end

-- Partita finita? -> vincitore (1 / -1), 0 = patta, nil = si continua
function M.result(state)
  if state.winner then return state.winner end
  if state.ply >= COLS * ROWS then return 0 end
  return nil
end

-- Quanti dischi ha messo un giocatore
function M.count(state, side)
  local n = 0
  for k = 1, COLS * ROWS do
    if state.board.cells[k] == side then n = n + 1 end
  end
  return n
end

-- ---------------------------------------------------------
-- VOTO di una posizione per chi deve muovere (numero intero).
-- Per ogni finestra di 4 caselle libera da dischi avversari:
--   3 miei + 1 vuota = 50   (una minaccia: mi manca un disco)
--   2 miei + 2 vuote = 6
-- e lo stesso, in negativo, per l'avversario. Più un piccolo premio
-- per i dischi nella colonna centrale (fanno parte di più file).
-- =========================================================
local W3, W2, CENTER = 50, 6, 4

function M.evaluate(state)
  local cells = state.board.cells
  local value = 0
  for _, w in ipairs(WINDOWS) do
    local d, l = 0, 0
    for k = 1, 4 do
      local v = cells[w[k]]
      if v == 1 then d = d + 1 elseif v == -1 then l = l + 1 end
    end
    if l == 0 then
      if d == 3 then value = value + W3 elseif d == 2 then value = value + W2 end
    elseif d == 0 then
      if l == 3 then value = value - W3 elseif l == 2 then value = value - W2 end
    end
  end
  local mid = math.ceil(COLS / 2)
  for r = 1, ROWS do
    local v = cells[(r - 1) * COLS + mid]
    if v then value = value + v * CENTER end
  end
  return value * state.turn
end

local WIN = 100000
M.WIN = WIN

M.rules = {
  moves = M.moves,
  play = M.play,
  evaluate = M.evaluate,
  -- Se qualcuno ha fatto 4 in fila è stato l'ALTRO (chi ha appena
  -- mosso): per chi muove adesso è una sconfitta, peggio se presto.
  -- Griglia piena senza fila: patta, vale 0.
  terminal = function(state, ply)
    if state.winner then return -WIN + ply end
    return 0
  end,
  over = function(state) return state.winner ~= nil or state.ply >= COLS * ROWS end,
}

-- ---------------------------------------------------------
-- La mossa del computer.
--   level  = una riga di S.LEVELS (profondità e "distrazione")
--   random = funzione che dà un numero tra 0 e 1
--   yieldEvery = per pensare a fette dentro una coroutine (facoltativo)
-- Anche quando "si distrae" non si lascia sfuggire una vittoria
-- immediata: sarebbe un errore troppo strano da vedere.
-- ---------------------------------------------------------
function M.cpuMove(state, level, random, yieldEvery)
  random = random or math.random
  local moves = M.moves(state)
  if #moves == 0 then return nil end
  if #moves == 1 then return moves[1] end
  for _, c in ipairs(moves) do
    if M.play(state, c).winner then return c end
  end
  if random() < level.blunder then
    return moves[math.floor(random() * #moves) + 1]
  end
  local Minimax = require("core.minimax")
  local best = Minimax.best(M.rules, state, { depth = level.depth, yieldEvery = yieldEvery })
  return best[math.floor(random() * #best) + 1]
end

return M
