-- =========================================================
-- games/gambit/logic.lua – i problemi di Gambit Run, SENZA love.*
--
-- Una scacchiera è una lista di n*n caselle (1 = in alto a sinistra),
-- con "" se è vuota. MAIUSCOLO = tuo, minuscolo = nemico; i tuoi pedoni
-- salgono, quelli nemici scendono.
--
-- Tre tipi di problema, tutti con UNA sola mossa giusta:
--   take  cattura il pezzo che nessuno difende      (5x5, a caso)
--   flee  vai nell'unica casella sicura             (5x5, a caso)
--   mate  scacco matto in una mossa                 (8x8, da un elenco)
--
-- Per aggiungere un tipo nuovo: una posizione { kind, n, board, from, to }
-- fatta qui, i punti in settings.lua, una riga in M.pickKind e i testi in
-- states/play.lua.
-- =========================================================

local M = {}

local ROOK   = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local BISHOP = { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
local KNIGHT = { { 1, 2 }, { 2, 1 }, { -1, 2 }, { -2, 1 }, { 1, -2 }, { 2, -1 }, { -1, -2 }, { -2, -1 } }
local ROYAL  = {}
for _, d in ipairs(ROOK) do ROYAL[#ROYAL + 1] = d end
for _, d in ipairs(BISHOP) do ROYAL[#ROYAL + 1] = d end
local STEPS  = { r = ROOK, b = BISHOP, n = KNIGHT, q = ROYAL, k = ROYAL }
local SLIDES = { r = true, b = true, q = true }

function M.mine(p) return p ~= "" and p == p:upper() end
function M.foe(p) return p ~= "" and p ~= p:upper() end

function M.rowCol(i, n) return math.floor((i - 1) / n), (i - 1) % n end

function M.copy(b)
  local c = {}
  for i = 1, #b do c[i] = b[i] end
  return c
end

-- ---------------------------------------------------------
-- Le caselle che il pezzo in i "tocca": quelle libere sulla sua
-- strada e la prima occupata (tua o nemica: se è sua, la difende).
-- ---------------------------------------------------------
function M.hits(b, n, i)
  local p = b[i]
  local kind = p:lower()
  local r, c = M.rowCol(i, n)
  local out = {}
  local function put(y, x)
    if y < 0 or x < 0 or y >= n or x >= n then return false end
    local j = y * n + x + 1
    out[#out + 1] = j
    return b[j] == ""
  end
  if kind == "p" then
    local d = M.mine(p) and -1 or 1
    put(r + d, c - 1)
    put(r + d, c + 1)
    return out
  end
  for _, s in ipairs(STEPS[kind]) do
    local y, x = r + s[1], c + s[2]
    while put(y, x) and SLIDES[kind] do y, x = y + s[1], x + s[2] end
  end
  return out
end

-- Le mosse del pezzo in i (senza arrocco, en passant e scacchi scoperti)
function M.moves(b, n, i)
  local p = b[i]
  local white = M.mine(p)
  local out = {}
  local pawn = p:lower() == "p"
  for _, j in ipairs(M.hits(b, n, i)) do
    local q = b[j]
    if (q == "" and not pawn) or (q ~= "" and M.mine(q) ~= white) then out[#out + 1] = j end
  end
  if pawn then
    local d = white and -n or n
    local j = i + d
    if j >= 1 and j <= n * n and b[j] == "" then
      out[#out + 1] = j
      local start = white and n - 2 or 1
      if M.rowCol(i, n) == start and b[j + d] == "" then out[#out + 1] = j + d end
    end
  end
  return out
end

function M.has(list, v)
  for _, x in ipairs(list) do if x == v then return true end end
  return false
end

-- Se muovi da i a j, chi ti può riprendere? La sua casella, o nil
function M.taker(b, n, i, j)
  local a = M.copy(b)
  a[j], a[i] = a[i], ""
  for k = 1, n * n do
    if M.foe(a[k]) and M.has(M.hits(a, n, k), j) then return k end
  end
  return nil
end

-- I tuoi pezzi: se ce n'è uno solo, è già scelto
function M.own(b)
  local list = {}
  for i = 1, #b do if M.mine(b[i]) then list[#list + 1] = i end end
  return list
end

-- ---------------------------------------------------------
-- Il generatore: riempie una 5x5 a caso e tiene solo le posizioni
-- con esattamente una mossa giusta e abbastanza mosse sbagliate.
--   rnd(k) = intero da 1 a k
-- ---------------------------------------------------------
local N = 5
local function pick(list, rnd) return list[rnd(#list)] end

local function tryBoard(kind, level, rnd)
  local b = {}
  for i = 1, N * N do b[i] = "" end
  local function free()
    local i
    repeat i = rnd(N * N) until b[i] == ""
    return i
  end
  local mine = { free() }
  b[mine[1]] = pick(level < 3 and { "R", "B", "Q" } or { "R", "B", "Q", "N", "N" }, rnd)
  if kind == "take" and level > 5 then
    mine[2] = free()
    b[mine[2]] = pick({ "N", "B", "R" }, rnd)
  end
  local foes = kind == "take" and math.min(6, 3 + math.floor(level / 2)) or math.min(4, 2 + math.floor(level / 4))
  for _ = 1, foes do
    local i = free()
    -- niente pedoni nemici in fondo: lì sarebbero già promossi
    b[i] = pick(i <= N * (N - 1) and { "p", "p", "n", "b", "r" } or { "n", "b", "r" }, rnd)
  end

  if kind == "flee" then
    -- devi essere davvero in pericolo dove sei (si controlla prima: costa poco)
    local danger = false
    for k = 1, N * N do
      if M.foe(b[k]) and M.has(M.hits(b, N, k), mine[1]) then danger = true break end
    end
    if not danger then return nil end
  end

  local total, good, from, to = 0, 0, nil, nil
  for _, f in ipairs(mine) do
    for _, j in ipairs(M.moves(b, N, f)) do
      if kind == "flee" or b[j] ~= "" then
        total = total + 1
        if not M.taker(b, N, f, j) then
          good = good + 1
          if good > 1 then return nil end
          from, to = f, j
        end
      end
    end
  end
  if good ~= 1 then return nil end
  if total < (kind == "take" and 2 or 5) then return nil end
  return { kind = kind, n = N, board = b, from = from, to = to }
end

-- Prova al massimo `limit` posizioni (senza limite: finché ne trova una).
-- Sul telefono una "flee" difficile può volerci un po': run.lua la
-- prepara qualche tentativo per volta mentre pensi a quella prima.
function M.generate(kind, level, rnd, limit)
  local tries = 0
  while not limit or tries < limit do
    tries = tries + 1
    local p = tryBoard(kind, level, rnd)
    if p then return p, tries end
  end
  return nil, tries
end

-- ---------------------------------------------------------
-- I matti in una mossa. Schemi classici e trappole famose, gli stessi
-- di Chess Puzzles: posizione, chi muove, mossa. Tu sei sempre in
-- basso: se muove il Nero la scacchiera si gira. A caso si specchia
-- anche a sinistra/destra, così la stessa posizione non si riconosce.
-- ---------------------------------------------------------
M.MATES = {
  { "6k1/5ppp/8/8/8/8/5PPP/3R2K1", "w", "d1d8" },
  { "r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR", "w", "h5f7" },
  { "rnbqkbnr/pppp1ppp/8/4p3/6P1/5P2/PPPPP2P/RNBQKBNR", "b", "d8h4" },
  { "6rk/6pp/8/6N1/8/8/8/6K1", "w", "g5f7" },
  { "k7/2R5/8/8/8/8/8/6KR", "w", "h1h8" },
  { "rnbqkbnr/ppppp2p/5p2/6p1/3PP3/8/PPP2PPP/RNBQKBNR", "w", "d1h5" },
  { "7k/1R6/5N2/8/8/8/8/6K1", "w", "b7h7" },
  { "5rk1/5p2/6P1/8/8/8/8/6KQ", "w", "h1h7" },
  { "r1bqkb1r/pp1npppp/2p2n2/8/3PN3/8/PPP1QPPP/R1B1KBNR", "w", "e4d6" },
  { "8/4Nppk/8/8/8/8/8/1K1R4", "w", "d1h1" },
  { "3rkr2/8/8/8/8/1Q6/8/6K1", "w", "b3e6" },
  { "7k/5Ppp/8/8/8/8/8/6K1", "w", "f7f8" },
  { "r1b1kbnr/pppp1Npp/8/8/3nq3/8/PPPPBP1P/RNBQKR2", "b", "d4f3" },
  { "rn1q1bnr/ppp1kB1p/3p2p1/4N3/4P3/2N5/PPPP1PPP/R1BbK2R", "w", "c3d5" },
  { "2kr4/p2n4/8/8/5B2/8/4B3/K7", "w", "e2a6" },
  { "r1b1k2r/ppppqppp/2n5/4n3/1PP2B2/5N2/1P1NPPPP/R2QKB1R", "b", "e5d3" },
}

function M.mateBoard(entry, mirror)
  local fen, side, uci = entry[1], entry[2], entry[3]
  local rows = {}
  for part in fen:gmatch("[^/]+") do
    local row = {}
    for ch in part:gmatch(".") do
      if ch:match("%d") then
        for _ = 1, tonumber(ch) do row[#row + 1] = "" end
      else
        row[#row + 1] = ch
      end
    end
    rows[#rows + 1] = row
  end
  local flip = side == "b"
  local b = {}
  for r = 1, 8 do
    for c = 1, 8 do
      local p = rows[flip and 9 - r or r][mirror and 9 - c or c]
      if flip and p ~= "" then p = M.mine(p) and p:lower() or p:upper() end
      b[#b + 1] = p
    end
  end
  local function square(s)
    local c, rank = s:byte(1) - 96, tonumber(s:sub(2, 2))
    if mirror then c = 9 - c end
    return ((flip and rank or 9 - rank) - 1) * 8 + c
  end
  return { kind = "mate", n = 8, board = b, from = square(uci:sub(1, 2)), to = square(uci:sub(3, 4)) }
end

-- Quale problema tocca adesso? I primi due insegnano "take", il terzo "flee"
function M.pickKind(level, area, rnd)
  if level % area == area - 1 then return "mate" end
  if level < 2 then return "take" end
  if level == 2 then return "flee" end
  return rnd(2) == 1 and "take" or "flee"
end

return M
