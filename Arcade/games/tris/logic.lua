-- =========================================================
-- games/tris/logic.lua – le regole del Tris, senza grafica
--
-- Qui non c'è nessuna chiamata a love.*: solo dati e funzioni.
-- Vantaggio: si capisce meglio e si può provare da sola
-- (anche con un normale interprete Lua).
--
-- La griglia è una lista di 9 caselle, numerate così:
--     1 | 2 | 3
--     4 | 5 | 6
--     7 | 8 | 9
-- Ogni casella vale nil (vuota), "X" oppure "O".
-- =========================================================

local M = {}

-- Le 8 file vincenti: 3 righe, 3 colonne, 2 diagonali
M.LINES = {
  { 1, 2, 3 }, { 4, 5, 6 }, { 7, 8, 9 },
  { 1, 4, 7 }, { 2, 5, 8 }, { 3, 6, 9 },
  { 1, 5, 9 }, { 3, 5, 7 },
}

function M.newBoard()
  return {}   -- tutte nil = tutte vuote
end

function M.other(mark)
  return mark == "X" and "O" or "X"
end

-- ---------------------------------------------------------
-- C'è un vincitore? Restituisce il segno e la fila, oppure nil.
-- ---------------------------------------------------------
function M.winner(board)
  for _, line in ipairs(M.LINES) do
    local a, b, c = board[line[1]], board[line[2]], board[line[3]]
    if a and a == b and a == c then
      return a, line
    end
  end
  return nil
end

-- Lista delle caselle libere
function M.freeCells(board)
  local cells = {}
  for i = 1, 9 do
    if not board[i] then cells[#cells + 1] = i end
  end
  return cells
end

function M.isFull(board)
  return #M.freeCells(board) == 0
end

-- ---------------------------------------------------------
-- MINIMAX: il computer "immagina" TUTTE le partite possibili.
--
-- Per ogni mossa libera la prova, poi immagina la risposta
-- migliore dell'avversario, poi la sua, e così via fino alla fine.
-- Ogni finale riceve un punteggio dal punto di vista di "me":
--   +10  ho vinto      (meno la profondità: meglio vincere presto)
--   -10  ho perso      (più la profondità: meglio perdere tardi)
--     0  pareggio
-- Al mio turno scelgo il MASSIMO, al turno dell'avversario
-- immagino che lui scelga il MINIMO (cioè il peggio per me).
-- Il Tris ha al massimo 9! = 362.880 partite: per un PC è nulla.
-- ---------------------------------------------------------
local function minimax(board, turn, me, depth)
  local w = M.winner(board)
  if w == me then return 10 - depth end
  if w then return depth - 10 end
  if M.isFull(board) then return 0 end

  local best = (turn == me) and -math.huge or math.huge
  for _, i in ipairs(M.freeCells(board)) do
    board[i] = turn                                  -- provo la mossa...
    local score = minimax(board, M.other(turn), me, depth + 1)
    board[i] = nil                                   -- ...e la tolgo
    if turn == me then
      best = math.max(best, score)
    else
      best = math.min(best, score)
    end
  end
  return best
end

-- ---------------------------------------------------------
-- Tutte le mosse migliori per "me" (spesso sono più di una:
-- scegliendone una a caso il computer non gioca sempre uguale).
-- ---------------------------------------------------------
function M.bestMoves(board, me)
  local bestScore, moves = -math.huge, {}
  for _, i in ipairs(M.freeCells(board)) do
    board[i] = me
    local score = minimax(board, M.other(me), me, 1)
    board[i] = nil
    if score > bestScore then
      bestScore, moves = score, { i }
    elseif score == bestScore then
      moves[#moves + 1] = i
    end
  end
  return moves, bestScore
end

-- ---------------------------------------------------------
-- La mossa del computer.
--   skill  = da 0 a 1: probabilità di giocare la mossa migliore
--   random = funzione che dà un numero tra 0 e 1 (es. love.math.random)
-- ---------------------------------------------------------
function M.cpuMove(board, me, skill, random)
  random = random or math.random
  local options
  if #M.freeCells(board) == 9 then
    -- Griglia vuota: con il gioco perfetto OGNI prima mossa porta al
    -- pareggio, quindi minimax non serve (e risparmiamo ~500.000 calcoli)
    options = M.freeCells(board)
  elseif random() < skill then
    options = M.bestMoves(board, me)
  else
    options = M.freeCells(board)   -- distrazione: una casella qualsiasi
  end
  return options[math.floor(random() * #options) + 1]
end

return M
