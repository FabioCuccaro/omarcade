-- =========================================================
-- games/chesspuzzles/logic.lua – le regole di UN problema in corso
-- (senza love.*: le prova tests/chesspuzzles)
--
--   local s = Logic.new(puzzle)
--   Logic.try(s, from, to)   -> "illegal" | "wrong" | "ok" | "solved", mossa
--   Logic.reply(s)           -> la risposta dell'avversario (poi Logic.apply)
--   Logic.hint(s)            -> la mossa giusta da suggerire
--
-- Come si giudica una mossa:
--   - la PRIMA mossa (la "chiave") deve essere quella della soluzione:
--     i test garantiscono che è l'unica che matta in n
--   - l'ULTIMA mossa va bene se dà matto, anche se non è quella scritta
--   - quelle in mezzo vanno bene se il matto resta forzato nelle
--     mosse che restano (il risolutore di core/chess.lua controlla)
-- Se il giocatore esce dalla linea scritta, l'avversario sceglie da
-- solo la difesa che resiste di più.
-- =========================================================

local Chess = require("core.chess")

local M = {}

function M.new(puzzle)
  local line = {}
  for u in puzzle.line:gmatch("%S+") do line[#line + 1] = u end
  local pos = Chess.parse(puzzle.fen)
  return {
    puzzle = puzzle, pos = pos, line = line,
    side = pos.turn,            -- chi risolve: "w" o "b"
    step = 0,                   -- mosse fatte da chi risolve
    ply = 0,                    -- mezze mosse giocate in tutto
    onLine = true,              -- ancora sulla soluzione scritta?
    history = {},               -- notazione delle mosse giocate
    done = false,
    mistakes = 0,
  }
end

function M.remaining(s) return s.puzzle.n - s.step end
function M.myTurn(s) return not s.done and s.pos.turn == s.side end

-- La mossa scritta nella soluzione a questo punto (o nil)
local function expected(s)
  return s.onLine and s.line[s.ply + 1] or nil
end

-- Gioca una mossa (di chiunque) e aggiorna lo stato
function M.apply(s, mv)
  local mine = s.pos.turn == s.side
  if s.onLine and Chess.uci(mv) ~= expected(s) then s.onLine = false end
  s.history[#s.history + 1] = Chess.san(s.pos, mv)
  s.pos = Chess.play(s.pos, mv)
  s.ply = s.ply + 1
  if mine then s.step = s.step + 1 end
  if Chess.isMate(s.pos) then s.done = true end
end

-- Le mosse legali da "from" a "to" (più d'una solo per le promozioni),
-- con prima quella della soluzione e poi la donna
local function candidates(s, from, to)
  local out = {}
  local want = expected(s)
  for _, mv in ipairs(Chess.moves(s.pos)) do
    if mv.from == from and mv.to == to then out[#out + 1] = mv end
  end
  table.sort(out, function(a, b)
    local ka = (Chess.uci(a) == want and 0) or (a.promo == "q" and 1) or 2
    local kb = (Chess.uci(b) == want and 0) or (b.promo == "q" and 1) or 2
    return ka < kb
  end)
  return out
end

-- La mossa va bene? (vedi le regole in cima)
function M.good(s, mv)
  local left = M.remaining(s)
  if Chess.uci(mv) == expected(s) then return true end
  if left == 1 then return Chess.isMate(Chess.play(s.pos, mv)) end
  if s.step == 0 then return false end
  return Chess.forced(s.pos, mv, left)
end

-- Chi risolve prova a muovere da "from" a "to"
function M.try(s, from, to)
  if not M.myTurn(s) then return "illegal" end
  local cands = candidates(s, from, to)
  if #cands == 0 then return "illegal" end
  for _, mv in ipairs(cands) do
    if M.good(s, mv) then
      M.apply(s, mv)
      return s.done and "solved" or "ok", mv
    end
  end
  s.mistakes = s.mistakes + 1
  return "wrong", cands[1]
end

-- La risposta dell'avversario: quella scritta, oppure la difesa che
-- allunga di più (dopo la quale il matto non arriva prima)
function M.reply(s)
  local want = expected(s)
  if want then return Chess.find(s.pos, want) end
  local left = M.remaining(s)
  local moves = Chess.moves(s.pos)
  for _, r in ipairs(moves) do
    if left <= 1 or not Chess.wins(Chess.play(s.pos, r), left - 1) then return r end
  end
  return moves[1]
end

-- La mossa da suggerire a chi risolve
function M.hint(s)
  local want = expected(s)
  if want then return Chess.find(s.pos, want) end
  return Chess.mateIn(s.pos, M.remaining(s))[1]
end

return M
