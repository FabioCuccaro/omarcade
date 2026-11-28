-- =========================================================
-- games/checkers/logic.lua – le regole della dama (Checkers),
-- senza grafica: nessuna chiamata a love.*
--
-- Regole "inglesi/americane" (8x8, le più diffuse nel mondo):
--   - si gioca sulle caselle scure; 12 pedine a testa
--   - le NERE (DARK) stanno in basso e muovono per prime
--   - la pedina va avanti in diagonale di una casella
--   - si mangia saltando una pedina avversaria vicina, se dietro
--     c'è una casella libera; mangiare è OBBLIGATORIO
--   - dopo un salto, se si può, si salta ancora (presa multipla):
--     la mossa finisce solo quando non si può più mangiare
--   - in fondo alla scacchiera la pedina diventa DAMA (king): va
--     avanti e indietro, di una casella. Diventare dama chiude la mossa
--   - perde chi non può più muovere (o non ha più pezzi)
--   - patta dopo S.DRAW_PLIES mezze mosse senza catture né pedine mosse
--
-- La scacchiera è un core/board.lua 8x8. Valori delle caselle:
--   nil vuota,  1 pedina nera,  2 dama nera,
--              -1 pedina bianca, -2 dama bianca
-- Così il segno dice di chi è (DARK = 1, LIGHT = -1) e il valore
-- assoluto se è una dama.
--
-- Una MOSSA è { from = casella, path = {caselle di arrivo...},
-- caps = {caselle mangiate...} }: una mossa semplice ha path di 1
-- e caps vuoto, una presa tripla ha path e caps di 3.
-- =========================================================

local Board = require("core.board")
local S     = require("games.checkers.settings")

local M = {}

M.DARK, M.LIGHT = 1, -1
local N = S.SIZE

-- ---------------------------------------------------------
-- Tabelle dei vicini, calcolate una volta: NEXT[d][i] è la casella
-- accanto a i in diagonale d, JUMP[d][i] quella dopo (nil = fuori).
-- Direzioni (core/board.lua): 1 su-sx, 2 su-dx, 3 giù-sx, 4 giù-dx
-- ---------------------------------------------------------
local NEXT, JUMP = {}, {}
do
  local b = Board.new(N, N)
  for d, dir in ipairs(Board.DIAGONAL) do
    NEXT[d], JUMP[d] = {}, {}
    for i = 1, N * N do
      NEXT[d][i] = Board.step(b, i, dir, 1)
      JUMP[d][i] = Board.step(b, i, dir, 2)
    end
  end
end

-- Le pedine nere vanno su (direzioni 1, 2), le bianche giù (3, 4)
local FORWARD = { [M.DARK] = { 1, 2 }, [M.LIGHT] = { 3, 4 } }
local ALL = { 1, 2, 3, 4 }

local function sideOf(v) return v > 0 and M.DARK or M.LIGHT end
function M.side(v) return v and v ~= 0 and sideOf(v) or nil end
function M.isKing(v) return v ~= nil and (v == 2 or v == -2) end

-- La riga dove una pedina diventa dama: le nere in cima, le bianche in fondo
local function promoteRow(side) return side == M.DARK and 1 or N end
local function rowOf(i) return math.floor((i - 1) / N) + 1 end

-- ---------------------------------------------------------
-- Posizione iniziale: tre righe a testa sulle caselle scure
-- ---------------------------------------------------------
function M.newBoard()
  local b = Board.new(N, N)
  for i = 1, N * N do
    if Board.isDark(b, i) then
      local r = rowOf(i)
      if r <= 3 then b.cells[i] = -1 end
      if r >= N - 2 then b.cells[i] = 1 end
    end
  end
  return b
end

-- Lo stato della partita: scacchiera, chi muove, contatori
function M.newGame()
  return { board = M.newBoard(), turn = M.DARK, quiet = 0, ply = 0 }
end

function M.other(side) return -side end

-- ---------------------------------------------------------
-- Prese a partire da una casella: cerca TUTTE le catene di salti
-- (ricerca in profondità) e aggiunge a out solo quelle complete.
--   cells = le caselle (la pedina è già "sollevata" da from)
--   taken = caselle già mangiate in questa catena (non si salta due volte)
-- ---------------------------------------------------------
local function jumpsFrom(cells, from, at, piece, path, caps, taken, out)
  local side = sideOf(piece)
  local dirs = (piece == 2 or piece == -2) and ALL or FORWARD[side]
  local found = false
  for _, d in ipairs(dirs) do
    local mid, land = NEXT[d][at], JUMP[d][at]
    if land and cells[land] == nil and not taken[mid] then
      local v = cells[mid]
      if v and sideOf(v) ~= side then
        found = true
        path[#path + 1], caps[#caps + 1], taken[mid] = land, mid, true
        -- Una pedina che arriva in fondo diventa dama e si ferma lì
        local crowned = (piece == 1 or piece == -1) and rowOf(land) == promoteRow(side)
        if crowned or not jumpsFrom(cells, from, land, piece, path, caps, taken, out) then
          out[#out + 1] = { from = from, path = { unpack(path) }, caps = { unpack(caps) } }
        end
        path[#path], caps[#caps], taken[mid] = nil, nil, nil
      end
    end
  end
  return found
end

-- ---------------------------------------------------------
-- Tutte le mosse legali di chi deve muovere. Se c'è almeno una
-- presa, valgono SOLO le prese (cattura obbligatoria).
-- Restituisce la lista e true se sono prese.
-- ---------------------------------------------------------
function M.moves(state)
  local cells, side = state.board.cells, state.turn
  local jumps = {}
  for i = 1, N * N do
    local v = cells[i]
    if v and sideOf(v) == side then
      cells[i] = nil                 -- la pedina si "solleva": la sua casella è libera
      jumpsFrom(cells, i, i, v, {}, {}, {}, jumps)
      cells[i] = v
    end
  end
  if #jumps > 0 then return jumps, true end

  local steps = {}
  for i = 1, N * N do
    local v = cells[i]
    if v and sideOf(v) == side then
      local dirs = (v == 2 or v == -2) and ALL or FORWARD[side]
      for _, d in ipairs(dirs) do
        local to = NEXT[d][i]
        if to and cells[to] == nil then
          steps[#steps + 1] = { from = i, path = { to }, caps = {} }
        end
      end
    end
  end
  return steps, false
end

-- Le mosse che partono da una certa casella
function M.movesFrom(moves, from)
  local out = {}
  for _, mv in ipairs(moves) do
    if mv.from == from then out[#out + 1] = mv end
  end
  return out
end

-- ---------------------------------------------------------
-- Gioca una mossa e restituisce il NUOVO stato (quello vecchio
-- resta com'è: serve al minimax per "provare" le mosse).
-- ---------------------------------------------------------
function M.play(state, mv)
  local board = Board.copy(state.board)
  local cells = board.cells
  local piece = cells[mv.from]
  local to = mv.path[#mv.path]
  cells[mv.from] = nil
  for _, c in ipairs(mv.caps) do cells[c] = nil end

  local crowned = false
  if (piece == 1 or piece == -1) and rowOf(to) == promoteRow(sideOf(piece)) then
    piece, crowned = piece * 2, true
  end
  cells[to] = piece

  -- Il contatore della patta riparte con una presa o una pedina semplice mossa
  local man = state.board.cells[mv.from] == 1 or state.board.cells[mv.from] == -1
  local quiet = (#mv.caps > 0 or man) and 0 or state.quiet + 1

  return { board = board, turn = -state.turn, quiet = quiet, ply = state.ply + 1,
           last = mv, crowned = crowned }
end

-- ---------------------------------------------------------
-- La partita è finita? Restituisce nil se si gioca ancora, altrimenti
--   winner  = M.DARK / M.LIGHT, oppure 0 per la patta
--   reason  = "pieces" (non ha più pezzi) | "blocked" (non può muovere) | "quiet"
-- ---------------------------------------------------------
function M.result(state, moves)
  if state.quiet >= S.DRAW_PLIES then return 0, "quiet" end
  moves = moves or M.moves(state)
  if #moves > 0 then return nil end
  local left = M.count(state.board, state.turn)
  return -state.turn, (left == 0) and "pieces" or "blocked"
end

-- Quanti pezzi ha un lato (kingsOnly = solo le dame)
function M.count(board, side, kingsOnly)
  local n = 0
  for i = 1, N * N do
    local v = board.cells[i]
    if v and sideOf(v) == side and (not kingsOnly or v == 2 or v == -2) then n = n + 1 end
  end
  return n
end

-- =========================================================
-- Il computer: le regole in forma "core/minimax.lua" e il voto
-- di una posizione.
-- =========================================================

-- Pesi del voto (in "centesimi di pedina")
local MAN, KING = 100, 165
local ADVANCE = 3          -- per ogni riga avanzata da una pedina
local CENTER = 5           -- caselle centrali
local BACK = 8             -- pedine rimaste sulla riga di partenza (difendono dalle dame)

-- Bonus di posizione per casella e lato, calcolato una volta
local POS = { [M.DARK] = {}, [M.LIGHT] = {} }
for i = 1, N * N do
  local c, r = (i - 1) % N + 1, rowOf(i)
  local center = (c >= 3 and c <= 6 and r >= 3 and r <= 6) and CENTER or 0
  POS[M.DARK][i]  = { man = center + (N - r) * ADVANCE + (r == N and BACK or 0), king = center }
  POS[M.LIGHT][i] = { man = center + (r - 1) * ADVANCE + (r == 1 and BACK or 0), king = center }
end

-- ---------------------------------------------------------
-- Voto della posizione dal punto di vista di chi muove.
-- Materiale prima di tutto; poi pedine avanzate, centro, difesa.
-- In vantaggio conviene cambiare pezzi (meno pezzi = vantaggio più
-- forte) e avvicinare le dame all'avversario, se no si gira a vuoto.
-- ---------------------------------------------------------
function M.evaluate(state)
  local cells = state.board.cells
  local posD, posL = POS[M.DARK], POS[M.LIGHT]
  local matD, matL, scD, scL, total = 0, 0, 0, 0, 0
  for i = 1, N * N do
    local v = cells[i]
    if v then
      total = total + 1
      if v == 1 then matD = matD + MAN;  scD = scD + posD[i].man
      elseif v == 2 then matD = matD + KING; scD = scD + posD[i].king
      elseif v == -1 then matL = matL + MAN;  scL = scL + posL[i].man
      else matL = matL + KING; scL = scL + posL[i].king end
    end
  end

  -- Tutto dal punto di vista delle nere, poi si gira il segno se muovono le bianche
  local diff = matD - matL
  local value = diff + scD - scL + math.floor(diff * 6 / math.max(1, total))  -- in vantaggio, cambia

  -- Finale: chi è avanti porta le dame verso i pezzi avversari
  if total <= 10 and diff ~= 0 then
    local ahead = diff > 0 and M.DARK or M.LIGHT
    local dist = 0
    for k = 1, N * N do
      local v = cells[k]
      if v and v * ahead == 2 then                    -- una dama di chi è avanti
        local kc, kr = (k - 1) % N, rowOf(k)
        local near = 0
        for p = 1, N * N do
          local w = cells[p]
          if w and w * ahead < 0 then
            local d = math.max(math.abs((p - 1) % N - kc), math.abs(rowOf(p) - kr))
            if near == 0 or d < near then near = d end
          end
        end
        dist = dist + near
      end
    end
    value = value - ahead * 2 * dist
  end
  return value * state.turn
end

local WIN = 100000

M.rules = {
  moves = function(state) return (M.moves(state)) end,
  play = M.play,
  evaluate = M.evaluate,
  -- Senza mosse si ha perso (prima si perde, peggio è); la patta vale 0
  terminal = function(state, ply)
    if state.quiet >= S.DRAW_PLIES then return 0 end
    return -WIN + ply
  end,
  over = function(state) return state.quiet >= S.DRAW_PLIES end,
  -- Una presa obbligatoria in sospeso: non è il momento di dare un voto
  noisy = function(state, moves) return moves[1] and #moves[1].caps > 0 end,
}
M.WIN = WIN

-- ---------------------------------------------------------
-- La mossa del computer.
--   level  = una riga di S.LEVELS (profondità e "distrazione")
--   random = funzione che dà un numero tra 0 e 1
--   yieldEvery = per pensare a fette dentro una coroutine (facoltativo)
-- ---------------------------------------------------------
function M.cpuMove(state, level, random, yieldEvery)
  random = random or math.random
  local Minimax = require("core.minimax")
  local moves = M.moves(state)
  if #moves == 0 then return nil end
  if #moves == 1 then return moves[1] end            -- mossa obbligata: niente da pensare
  if random() < level.blunder then
    return moves[math.floor(random() * #moves) + 1]
  end
  local best = Minimax.best(M.rules, state, { depth = level.depth, yieldEvery = yieldEvery })
  return best[math.floor(random() * #best) + 1]
end

-- Stessa mossa? (stessa partenza e stesso percorso)
function M.sameMove(a, b)
  if not a or not b or a.from ~= b.from or #a.path ~= #b.path then return false end
  for k = 1, #a.path do if a.path[k] ~= b.path[k] then return false end end
  return true
end

-- ---------------------------------------------------------
-- La mossa scritta come nei libri: "c3-d4" (semplice), "c3xe5xc7" (prese)
-- ---------------------------------------------------------
function M.notation(mv)
  local b = { cols = N, rows = N }
  local sep = #mv.caps > 0 and "x" or "-"
  local out = Board.name(b, mv.from)
  for _, p in ipairs(mv.path) do out = out .. sep .. Board.name(b, p) end
  return out
end

return M
