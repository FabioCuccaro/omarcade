-- =========================================================
-- core/chess.lua – le REGOLE degli scacchi, senza grafica
--
-- Un modulo riusabile: lo usano i problemi (Chess Puzzles)
-- e la partita a due (Chess), domani quella contro il computer.
--
-- La posizione (pos) è una tabella:
--   board[1..64]  la casella i: 1 = a8 (in alto a sinistra), 8 = h8,
--                 57 = a1, 64 = h1 (lo stesso ordine di core/boardview.lua,
--                 con il Bianco in basso). Il pezzo è una lettera:
--                 "PNBRQK" Bianco, "pnbrqk" Nero, nil = vuota.
--   turn          "w" | "b"
--   castle        { K = bool, Q = bool, k = bool, q = bool } (arrocchi possibili)
--   ep            casella dove si può prendere en passant, o nil
--   half, full    mezze mosse senza catture/pedoni, numero della mossa
--   kings         { w = i, b = i } dove stanno i re
--
-- Una mossa (mv): { from = i, to = i, promo = "q"|"r"|"b"|"n"|nil,
--   flag = nil | "ep" | "castle" | "double", piece = lettera, capture = lettera|nil }
--
-- Le funzioni principali:
--   Chess.parse(fen) / Chess.fen(pos)
--   Chess.moves(pos)          le mosse LEGALI di chi muove
--   Chess.play(pos, mv)       una posizione NUOVA (quella vecchia resta)
--   Chess.inCheck(pos)        chi muove è sotto scacco?
--   Chess.status(pos)         "play" | "check" | "mate" | "stalemate"
--   Chess.san(pos, mv)        la notazione: "Qh7#", "exd6", "O-O", "e8=N+"
--   Chess.uci(mv) / Chess.find(pos, "e2e4")
--   Chess.mateIn(pos, n)      le prime mosse che danno matto in n (o meno)
-- =========================================================

local M = {}

-- ---------------------------------------------------------
-- Caselle: indice <-> nome ("e4")
-- ---------------------------------------------------------
local function fileOf(i) return (i - 1) % 8 end              -- 0..7 = a..h
local function rankOf(i) return 7 - math.floor((i - 1) / 8) end  -- 0..7 = 1..8
local function at(f, r) return (7 - r) * 8 + f + 1 end

function M.name(i) return string.char(97 + fileOf(i)) .. (rankOf(i) + 1) end
function M.index(s)
  local f, r = s:byte(1) - 97, tonumber(s:sub(2, 2)) - 1
  return at(f, r)
end
M.fileOf, M.rankOf = fileOf, rankOf

function M.color(p) if not p then return nil end return p:upper() == p and "w" or "b" end
local color = M.color
local function other(side) return side == "w" and "b" or "w" end
M.other = other

-- ---------------------------------------------------------
-- Tabelle precalcolate: per ogni casella dove arrivano cavallo e
-- re, e i "raggi" nelle 8 direzioni (per torre, alfiere, donna)
-- ---------------------------------------------------------
local ORTHO = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local DIAG  = { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
local KNIGHT_D = { { 1, 2 }, { 2, 1 }, { 2, -1 }, { 1, -2 }, { -1, -2 }, { -2, -1 }, { -2, 1 }, { -1, 2 } }

local KNIGHT, KING, RAYS_O, RAYS_D = {}, {}, {}, {}
for i = 1, 64 do
  local f, r = fileOf(i), rankOf(i)
  local function jumps(list)
    local out = {}
    for _, d in ipairs(list) do
      local nf, nr = f + d[1], r + d[2]
      if nf >= 0 and nf < 8 and nr >= 0 and nr < 8 then out[#out + 1] = at(nf, nr) end
    end
    return out
  end
  local function rays(list)
    local out = {}
    for _, d in ipairs(list) do
      local ray, nf, nr = {}, f + d[1], r + d[2]
      while nf >= 0 and nf < 8 and nr >= 0 and nr < 8 do
        ray[#ray + 1] = at(nf, nr)
        nf, nr = nf + d[1], nr + d[2]
      end
      out[#out + 1] = ray
    end
    return out
  end
  KNIGHT[i] = jumps(KNIGHT_D)
  local around = {}
  for _, d in ipairs(ORTHO) do around[#around + 1] = d end
  for _, d in ipairs(DIAG) do around[#around + 1] = d end
  KING[i] = jumps(around)
  RAYS_O[i] = rays(ORTHO)
  RAYS_D[i] = rays(DIAG)
end

-- ---------------------------------------------------------
-- FEN: la riga di testo standard che descrive una posizione
--   "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
-- ---------------------------------------------------------
function M.parse(fen)
  local placement, turn, castle, ep, half, full = fen:match("^(%S+)%s+([wb])%s*(%S*)%s*(%S*)%s*(%d*)%s*(%d*)")
  if not placement then error("FEN non valida: " .. tostring(fen)) end
  local pos = { board = {}, turn = turn, castle = {}, kings = {},
                half = tonumber(half) or 0, full = tonumber(full) or 1 }
  local i = 1
  for ch in placement:gmatch(".") do
    if ch == "/" then
      -- riga nuova: i è già al punto giusto
    elseif ch:match("%d") then
      i = i + tonumber(ch)
    else
      pos.board[i] = ch
      if ch == "K" then pos.kings.w = i elseif ch == "k" then pos.kings.b = i end
      i = i + 1
    end
  end
  if i ~= 65 then error("FEN non valida (caselle " .. (i - 1) .. "): " .. fen) end
  for _, c in ipairs({ "K", "Q", "k", "q" }) do pos.castle[c] = castle:find(c, 1, true) ~= nil end
  pos.ep = (ep ~= "" and ep ~= "-") and M.index(ep) or nil
  return pos
end

function M.fen(pos)
  local rows = {}
  for r = 0, 7 do
    local s, empty = "", 0
    for f = 1, 8 do
      local p = pos.board[r * 8 + f]
      if p then
        if empty > 0 then s = s .. empty; empty = 0 end
        s = s .. p
      else
        empty = empty + 1
      end
    end
    if empty > 0 then s = s .. empty end
    rows[#rows + 1] = s
  end
  local c = ""
  for _, k in ipairs({ "K", "Q", "k", "q" }) do if pos.castle[k] then c = c .. k end end
  return string.format("%s %s %s %s %d %d", table.concat(rows, "/"), pos.turn,
    c == "" and "-" or c, pos.ep and M.name(pos.ep) or "-", pos.half, pos.full)
end

M.START = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

-- ---------------------------------------------------------
-- La casella sq è attaccata dai pezzi di "by"?
-- ---------------------------------------------------------
local function attacked(board, sq, by)
  local white = by == "w"
  -- pedoni: un pedone bianco attacca in diagonale verso l'alto
  local f, r = fileOf(sq), rankOf(sq)
  local pr = white and r - 1 or r + 1
  if pr >= 0 and pr < 8 then
    local pawn = white and "P" or "p"
    if f > 0 and board[at(f - 1, pr)] == pawn then return true end
    if f < 7 and board[at(f + 1, pr)] == pawn then return true end
  end
  local N, K = white and "N" or "n", white and "K" or "k"
  for _, t in ipairs(KNIGHT[sq]) do if board[t] == N then return true end end
  for _, t in ipairs(KING[sq]) do if board[t] == K then return true end end
  local R, B, Q = white and "R" or "r", white and "B" or "b", white and "Q" or "q"
  for _, ray in ipairs(RAYS_O[sq]) do
    for _, t in ipairs(ray) do
      local p = board[t]
      if p then
        if p == R or p == Q then return true end
        break
      end
    end
  end
  for _, ray in ipairs(RAYS_D[sq]) do
    for _, t in ipairs(ray) do
      local p = board[t]
      if p then
        if p == B or p == Q then return true end
        break
      end
    end
  end
  return false
end
M.attacked = function(pos, sq, by) return attacked(pos.board, sq, by) end

function M.inCheck(pos, side)
  side = side or pos.turn
  local k = pos.kings[side]
  return k ~= nil and attacked(pos.board, k, other(side))
end

-- ---------------------------------------------------------
-- Mosse "pseudo-legali": come si muovono i pezzi, senza ancora
-- guardare se il proprio re resta sotto scacco.
-- ---------------------------------------------------------
local PROMOS = { "q", "r", "b", "n" }

local function pseudo(pos, out)
  local board, side = pos.board, pos.turn
  local white = side == "w"
  local function add(from, to, flag, promo)
    out[#out + 1] = { from = from, to = to, flag = flag, promo = promo,
                      piece = board[from], capture = flag == "ep" and (white and "p" or "P") or board[to] }
  end
  for i = 1, 64 do
    local p = board[i]
    if p and color(p) == side then
      local kind = p:lower()
      if kind == "p" then
        local f, r = fileOf(i), rankOf(i)
        local dir = white and 1 or -1
        local last = white and 7 or 0
        local nr = r + dir
        if nr >= 0 and nr < 8 then
          local fwd = at(f, nr)
          if not board[fwd] then
            if nr == last then
              for _, pr in ipairs(PROMOS) do add(i, fwd, nil, pr) end
            else
              add(i, fwd)
              local startRank = white and 1 or 6
              if r == startRank and not board[at(f, r + 2 * dir)] then add(i, at(f, r + 2 * dir), "double") end
            end
          end
          for _, df in ipairs({ -1, 1 }) do
            local nf = f + df
            if nf >= 0 and nf < 8 then
              local t = at(nf, nr)
              local q = board[t]
              if q and color(q) ~= side then
                if nr == last then
                  for _, pr in ipairs(PROMOS) do add(i, t, nil, pr) end
                else
                  add(i, t)
                end
              elseif t == pos.ep then
                add(i, t, "ep")
              end
            end
          end
        end
      elseif kind == "n" or kind == "k" then
        for _, t in ipairs(kind == "n" and KNIGHT[i] or KING[i]) do
          local q = board[t]
          if not q or color(q) ~= side then add(i, t) end
        end
        if kind == "k" then
          -- Arrocco: diritto ancora valido, caselle vuote, il re non è
          -- sotto scacco e non passa su una casella attaccata
          local home = white and 61 or 5
          local enemy = other(side)
          if i == home and not attacked(board, i, enemy) then
            local KS, QS = white and "K" or "k", white and "Q" or "q"
            local rook = white and "R" or "r"
            if pos.castle[KS] and board[i + 3] == rook and not board[i + 1] and not board[i + 2]
              and not attacked(board, i + 1, enemy) and not attacked(board, i + 2, enemy) then
              add(i, i + 2, "castle")
            end
            if pos.castle[QS] and board[i - 4] == rook and not board[i - 1] and not board[i - 2] and not board[i - 3]
              and not attacked(board, i - 1, enemy) and not attacked(board, i - 2, enemy) then
              add(i, i - 2, "castle")
            end
          end
        end
      else
        local list = {}
        if kind == "r" or kind == "q" then list[#list + 1] = RAYS_O[i] end
        if kind == "b" or kind == "q" then list[#list + 1] = RAYS_D[i] end
        for _, rays in ipairs(list) do
          for _, ray in ipairs(rays) do
            for _, t in ipairs(ray) do
              local q = board[t]
              if q then
                if color(q) ~= side then add(i, t) end
                break
              end
              add(i, t)
            end
          end
        end
      end
    end
  end
  return out
end

-- ---------------------------------------------------------
-- Fare e disfare una mossa SULLA STESSA scacchiera (veloce, per
-- controllare se il re resta al sicuro). Restituisce cosa serve
-- per tornare indietro.
-- ---------------------------------------------------------
local function make(board, mv)
  local p = board[mv.from]
  local undo = { cap = board[mv.to], capAt = mv.to }
  if mv.flag == "ep" then
    undo.capAt = mv.to + (color(p) == "w" and 8 or -8)
    undo.cap = board[undo.capAt]
    board[undo.capAt] = nil
  end
  board[mv.to] = mv.promo and (color(p) == "w" and mv.promo:upper() or mv.promo) or p
  board[mv.from] = nil
  if mv.flag == "castle" then
    local kingSide = mv.to > mv.from
    local rf, rt = kingSide and mv.from + 3 or mv.from - 4, kingSide and mv.from + 1 or mv.from - 1
    board[rt], board[rf] = board[rf], nil
  end
  return undo
end

local function unmake(board, mv, undo)
  local p = board[mv.to]
  if mv.promo then p = color(p) == "w" and "P" or "p" end
  board[mv.from] = p
  board[mv.to] = nil
  board[undo.capAt] = undo.cap
  if mv.flag == "castle" then
    local kingSide = mv.to > mv.from
    local rf, rt = kingSide and mv.from + 3 or mv.from - 4, kingSide and mv.from + 1 or mv.from - 1
    board[rf], board[rt] = board[rt], nil
  end
end

local function legal(pos, mv)
  local board, side = pos.board, pos.turn
  local undo = make(board, mv)
  local k = (mv.piece == "K" or mv.piece == "k") and mv.to or pos.kings[side]
  local ok = not (k and attacked(board, k, other(side)))
  unmake(board, mv, undo)
  return ok
end

function M.moves(pos)
  local out = {}
  for _, mv in ipairs(pseudo(pos, {})) do
    if legal(pos, mv) then out[#out + 1] = mv end
  end
  return out
end

-- Almeno una mossa legale? (più veloce di #M.moves: si ferma alla prima)
function M.hasMove(pos)
  for _, mv in ipairs(pseudo(pos, {})) do
    if legal(pos, mv) then return true end
  end
  return false
end

-- ---------------------------------------------------------
-- Giocare una mossa: posizione nuova
-- ---------------------------------------------------------
local ROOK_HOME = { [64] = "K", [57] = "Q", [8] = "k", [1] = "q" }

function M.play(pos, mv)
  local board = {}
  for i = 1, 64 do board[i] = pos.board[i] end
  make(board, mv)
  local np = { board = board, turn = other(pos.turn),
               castle = { K = pos.castle.K, Q = pos.castle.Q, k = pos.castle.k, q = pos.castle.q },
               kings = { w = pos.kings.w, b = pos.kings.b },
               half = pos.half + 1, full = pos.full + (pos.turn == "b" and 1 or 0) }
  local p = mv.piece or pos.board[mv.from]
  if p == "K" then np.kings.w = mv.to; np.castle.K, np.castle.Q = false, false end
  if p == "k" then np.kings.b = mv.to; np.castle.k, np.castle.q = false, false end
  if ROOK_HOME[mv.from] then np.castle[ROOK_HOME[mv.from]] = false end
  if ROOK_HOME[mv.to] then np.castle[ROOK_HOME[mv.to]] = false end
  if p == "P" or p == "p" or pos.board[mv.to] or mv.flag == "ep" then np.half = 0 end
  if mv.flag == "double" then np.ep = (mv.from + mv.to) / 2 end
  np.last = mv
  return np
end

function M.status(pos)
  local check = M.inCheck(pos)
  if not M.hasMove(pos) then return check and "mate" or "stalemate" end
  return check and "check" or "play"
end

function M.isMate(pos) return M.inCheck(pos) and not M.hasMove(pos) end

-- ---------------------------------------------------------
-- Notazione
-- ---------------------------------------------------------
function M.uci(mv) return M.name(mv.from) .. M.name(mv.to) .. (mv.promo or "") end

-- La mossa legale scritta come "e2e4" / "e7e8q", oppure nil
function M.find(pos, s)
  local from, to, promo = M.index(s:sub(1, 2)), M.index(s:sub(3, 4)), s:sub(5, 5)
  if promo == "" then promo = nil end
  for _, mv in ipairs(M.moves(pos)) do
    if mv.from == from and mv.to == to and mv.promo == promo then return mv end
  end
  return nil
end

function M.san(pos, mv)
  local p = mv.piece or pos.board[mv.from]
  local kind = p:upper()
  local s
  if mv.flag == "castle" then
    s = mv.to > mv.from and "O-O" or "O-O-O"
  elseif kind == "P" then
    s = ""
    if mv.capture then s = string.char(97 + fileOf(mv.from)) .. "x" end
    s = s .. M.name(mv.to)
    if mv.promo then s = s .. "=" .. mv.promo:upper() end
  else
    s = kind
    -- Due pezzi uguali possono andare sulla stessa casella? colonna o riga
    local sameFile, sameRank, other_ = false, false, false
    for _, o in ipairs(M.moves(pos)) do
      if o.to == mv.to and o.from ~= mv.from and o.piece == p then
        other_ = true
        if fileOf(o.from) == fileOf(mv.from) then sameFile = true end
        if rankOf(o.from) == rankOf(mv.from) then sameRank = true end
      end
    end
    if other_ then
      local n = M.name(mv.from)
      if not sameFile then s = s .. n:sub(1, 1)
      elseif not sameRank then s = s .. n:sub(2, 2)
      else s = s .. n end
    end
    if mv.capture then s = s .. "x" end
    s = s .. M.name(mv.to)
  end
  local np = M.play(pos, mv)
  local st = M.status(np)
  if st == "mate" then s = s .. "#" elseif st == "check" then s = s .. "+" end
  return s
end

-- ---------------------------------------------------------
-- Il risolutore dei problemi: le mosse di chi muove che danno
-- matto in AL PIÙ n mosse sue, qualunque cosa risponda l'altro.
-- (Ricerca completa con tagli: basta una difesa che regge per
-- scartare una mossa, e una mossa che funziona per un nodo.)
-- Va bene per n <= 3 sulle posizioni dei problemi; non è un motore
-- per la partita (quello verrà con iterative deepening e tempo).
-- ---------------------------------------------------------
local forced

-- Chi muove dà matto in al più n?
local function wins(pos, n)
  for _, mv in ipairs(M.moves(pos)) do
    if forced(pos, mv, n) then return true end
  end
  return false
end

-- Dopo mv (di chi attacca) il matto arriva in al più n mosse?
forced = function(pos, mv, n)
  if n < 1 then return false end
  local np = M.play(pos, mv)
  local check = M.inCheck(np)
  if n == 1 then
    -- all'ultima mossa serve uno scacco senza scampo
    return check and not M.hasMove(np)
  end
  local replies = M.moves(np)
  if #replies == 0 then return check end          -- matto subito (lo stallo no)
  for _, r in ipairs(replies) do
    if not wins(M.play(np, r), n - 1) then return false end
  end
  return true
end

function M.mateIn(pos, n)
  local out = {}
  for _, mv in ipairs(M.moves(pos)) do
    if forced(pos, mv, n) then out[#out + 1] = mv end
  end
  return out
end
M.forced = forced
M.wins = wins

-- Per il motore (core/chessai.lua): fare e disfare sul posto
M.pseudo, M.make, M.unmake = pseudo, make, unmake

return M
