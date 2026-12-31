-- =========================================================
-- games/chess/logic.lua – UNA partita di scacchi, senza love.*
--
-- Le mosse legali, lo scacco e il matto sono in core/chess.lua. Qui
-- c'è quello che serve a una partita intera e che da una posizione sola
-- non si vede: la storia (per UNDO), le patte, la resa, i pezzi presi.
--
-- La partita (g):
--   pos      la posizione adesso (core/chess.lua)
--   list     { { mv, san, before, key } ... } le mosse giocate;
--            before = la posizione prima, così UNDO è un attimo
--   keys     quante volte è uscita ogni posizione (per la ripetizione)
--   legal    le mosse legali di chi muove
--   result   nil, oppure { winner = "w"|"b"|nil, reason = "..." }
--
-- Patte automatiche: stallo, materiale insufficiente, stessa posizione
-- tre volte, 50 mosse a testa senza prese né pedoni. (Nei tornei le
-- ultime due vanno chieste; qui, come in quasi tutte le app, arrivano da
-- sole.) Più la patta d'accordo e la resa.
-- =========================================================

local Chess = require("core.chess")

local M = {}

-- ---------------------------------------------------------
-- La "firma" di una posizione: pezzi, chi muove, arrocchi, en passant.
-- L'en passant conta solo se una presa è davvero possibile (regola FIDE):
-- core/chess.lua segna la casella dopo ogni passo doppio.
-- ---------------------------------------------------------
local function keyOf(pos, legal)
  local fen = Chess.fen(pos)
  local pieces, turn, castle = fen:match("^(%S+) (%S+) (%S+)")
  local ep = "-"
  for _, mv in ipairs(legal) do
    if mv.flag == "ep" then ep = Chess.name(mv.to) break end
  end
  return pieces .. " " .. turn .. " " .. castle .. " " .. ep
end

-- ---------------------------------------------------------
-- Nessuno può più dare matto, nemmeno giocando malissimo:
-- re contro re; re e un pezzo leggero contro re; solo alfieri tutti
-- sulle caselle dello stesso colore.
-- ---------------------------------------------------------
function M.deadPosition(pos)
  local knights, bishops = 0, { [0] = 0, [1] = 0 }
  for i = 1, 64 do
    local p = pos.board[i]
    if p then
      local kind = p:lower()
      if kind == "p" or kind == "r" or kind == "q" then return false end
      if kind == "n" then knights = knights + 1 end
      if kind == "b" then
        local c = (Chess.fileOf(i) + Chess.rankOf(i)) % 2
        bishops[c] = bishops[c] + 1
      end
    end
  end
  if knights > 0 then return knights == 1 and bishops[0] + bishops[1] == 0 end
  return bishops[0] == 0 or bishops[1] == 0
end

-- Legge la posizione di adesso: mosse legali e, se è finita, il risultato
local function look(g)
  g.legal = Chess.moves(g.pos)
  g.key = keyOf(g.pos, g.legal)
  g.check = Chess.inCheck(g.pos)
  g.result = nil
end

local function judge(g)
  if #g.legal == 0 then
    if g.check then g.result = { winner = Chess.other(g.pos.turn), reason = "mate" }
    else g.result = { reason = "stalemate" } end
  elseif M.deadPosition(g.pos) then g.result = { reason = "material" }
  elseif g.keys[g.key] >= 3 then g.result = { reason = "repetition" }
  elseif g.pos.half >= 100 then g.result = { reason = "fifty" }
  end
end

function M.new(fen)
  local g = { pos = Chess.parse(fen or Chess.START), list = {}, keys = {} }
  look(g)
  g.keys[g.key] = 1
  judge(g)
  return g
end

-- Le mosse legali di un pezzo (o di una casella vuota: nessuna)
function M.from(g, sq)
  local out = {}
  if g.result then return out end
  for _, mv in ipairs(g.legal) do if mv.from == sq then out[#out + 1] = mv end end
  return out
end

-- Le mosse legali da -> a: una, oppure quattro se è una promozione
function M.options(g, from, to)
  local out = {}
  for _, mv in ipairs(M.from(g, from)) do if mv.to == to then out[#out + 1] = mv end end
  return out
end

-- Gioca una mossa LEGALE (presa da from / options / find)
function M.play(g, mv)
  if g.result then return false end
  g.list[#g.list + 1] = { mv = mv, san = Chess.san(g.pos, mv), before = g.pos, key = g.key }
  g.pos = Chess.play(g.pos, mv)
  look(g)
  g.keys[g.key] = (g.keys[g.key] or 0) + 1
  judge(g)
  return true
end

-- Torna indietro di una mossa. Toglie anche una resa o una patta
-- d'accordo: in quel caso la mossa resta (si annulla solo la fine).
function M.undo(g)
  if g.result and g.result.agreed then
    g.result = nil
    return "result"
  end
  local last = table.remove(g.list)
  if not last then return nil end
  g.keys[g.key] = g.keys[g.key] - 1
  g.pos = last.before
  look(g)
  return "move", last.mv
end

-- Decise dai giocatori, non dalla scacchiera (agreed = true)
function M.resign(g)
  if g.result then return false end
  g.result = { winner = Chess.other(g.pos.turn), reason = "resign", agreed = true }
  return true
end

function M.agreeDraw(g)
  if g.result then return false end
  g.result = { reason = "agreed", agreed = true }
  return true
end

-- ---------------------------------------------------------
-- I pezzi presi da ogni parte, dal più prezioso, e il vantaggio in
-- punti (pedone 1, cavallo e alfiere 3, torre 5, donna 9).
-- Si legge dalle mosse: così le promozioni non confondono i conti.
-- ---------------------------------------------------------
local VALUE = { p = 1, n = 3, b = 3, r = 5, q = 9, k = 0 }
M.VALUE = VALUE
local ORDER = { q = 1, r = 2, b = 3, n = 4, p = 5 }

function M.taken(g, side)
  local out = {}
  for _, e in ipairs(g.list) do
    if e.mv.capture and Chess.color(e.mv.piece) == side then out[#out + 1] = e.mv.capture end
  end
  table.sort(out, function(a, b) return ORDER[a:lower()] < ORDER[b:lower()] end)
  return out
end

function M.lead(g, side)
  local n = 0
  for i = 1, 64 do
    local p = g.pos.board[i]
    if p then n = n + (Chess.color(p) == side and 1 or -1) * VALUE[p:lower()] end
  end
  return n
end

-- La mossa scritta come "Nbd7" / "Rd8#", oppure nil (per la demo)
function M.find(g, san)
  local bare = san:gsub("[+#]", "")
  for _, mv in ipairs(g.legal) do
    if Chess.san(g.pos, mv):gsub("[+#]", "") == bare then return mv end
  end
  return nil
end

-- ---------------------------------------------------------
-- Salvare e riprendere: bastano le mosse ("e2e4 e7e5 ..."). Si
-- rigiocano una per una con le regole vere, quindi un file rovinato o
-- modificato non può mai creare una posizione impossibile.
-- ---------------------------------------------------------
function M.encode(g)
  local out = {}
  for i, e in ipairs(g.list) do out[i] = Chess.uci(e.mv) end
  return table.concat(out, " ")
end

function M.decode(text)
  local g = M.new()
  for word in (text or ""):gmatch("%S+") do
    if not word:match("^[a-h][1-8][a-h][1-8][qrbn]?$") then return nil end
    local mv = Chess.find(g.pos, word)
    if not mv or not M.play(g, mv) then return nil end
  end
  return g
end

return M
