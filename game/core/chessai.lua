-- =========================================================
-- core/chessai.lua – il computer che gioca a scacchi, senza grafica
--
-- Alpha-beta con approfondimento progressivo (1, 2, 3... mosse) finché
-- c'è tempo, una tabella delle posizioni già viste (trasposizioni),
-- le catture guardate fino in fondo (quiescence) e un voto fatto di
-- materiale + "dove sta ogni pezzo".
--
--   AI.best(pos, { time = 2, depth = 5, seen = { [hash] = true } })
--       -> mossa (di core/chess.lua), profondità raggiunta
--   Dentro una coroutine cede il passo ogni AI.SLICE secondi, così la
--   finestra non si blocca mentre pensa.
-- =========================================================

local Chess = require("core.chess")
local bit = require("bit")
local bxor = bit.bxor

local M = {}
M.SLICE = 0.010

local VAL = { p = 100, n = 320, b = 330, r = 500, q = 900, k = 0 }
local MATE = 100000

-- Dove sta bene ogni pezzo (visto dal Bianco, 1 = a8)
local function rows(t)
  local out = {}
  for n in t:gmatch("-?%d+") do out[#out + 1] = tonumber(n) end
  return out
end
local PST = {
  p = rows([[0 0 0 0 0 0 0 0  50 50 50 50 50 50 50 50  10 10 20 30 30 20 10 10  5 5 10 25 25 10 5 5
             0 0 0 22 22 0 0 0  5 -5 -10 0 0 -10 -5 5  5 10 10 -22 -22 10 10 5  0 0 0 0 0 0 0 0]]),
  n = rows([[-50 -40 -30 -30 -30 -30 -40 -50  -40 -20 0 0 0 0 -20 -40  -30 0 10 15 15 10 0 -30
             -30 5 15 20 20 15 5 -30  -30 0 15 20 20 15 0 -30  -30 5 10 15 15 10 5 -30
             -40 -20 0 5 5 0 -20 -40  -50 -40 -30 -30 -30 -30 -40 -50]]),
  b = rows([[-20 -10 -10 -10 -10 -10 -10 -20  -10 0 0 0 0 0 0 -10  -10 0 5 10 10 5 0 -10
             -10 5 5 10 10 5 5 -10  -10 0 10 10 10 10 0 -10  -10 10 10 10 10 10 10 -10
             -10 5 0 0 0 0 5 -10  -20 -10 -10 -10 -10 -10 -10 -20]]),
  r = rows([[0 0 0 0 0 0 0 0  5 10 10 10 10 10 10 5  -5 0 0 0 0 0 0 -5  -5 0 0 0 0 0 0 -5
             -5 0 0 0 0 0 0 -5  -5 0 0 0 0 0 0 -5  -5 0 0 0 0 0 0 -5  0 0 0 5 5 0 0 0]]),
  q = rows([[-20 -10 -10 -5 -5 -10 -10 -20  -10 0 0 0 0 0 0 -10  -10 0 5 5 5 5 0 -10
             -5 0 5 5 5 5 0 -5  0 0 5 5 5 5 0 -5  -10 5 5 5 5 5 0 -10
             -10 0 5 0 0 0 0 -10  -20 -10 -10 -5 -5 -10 -10 -20]]),
  k = rows([[-30 -40 -40 -50 -50 -40 -40 -30  -30 -40 -40 -50 -50 -40 -40 -30  -30 -40 -40 -50 -50 -40 -40 -30
             -30 -40 -40 -50 -50 -40 -40 -30  -20 -30 -30 -40 -40 -30 -30 -20  -10 -20 -20 -20 -20 -20 -20 -10
             20 20 0 0 0 0 20 20  20 30 10 0 0 10 30 20]]),
  -- il re nel finale va al centro
  e = rows([[-50 -40 -30 -20 -20 -30 -40 -50  -30 -20 -10 0 0 -10 -20 -30  -30 -10 20 30 30 20 -10 -30
             -30 -10 30 40 40 30 -10 -30  -30 -10 30 40 40 30 -10 -30  -30 -10 20 30 30 20 -10 -30
             -30 -30 0 0 0 0 -30 -30  -50 -30 -30 -30 -30 -30 -30 -50]]),
}
local function mirror(i) local r = math.floor((i - 1) / 8); return (7 - r) * 8 + (i - 1) % 8 + 1 end

-- Numeri a caso fissi per "firmare" le posizioni (Zobrist)
local seed = 2463534242
local function rand()
  seed = bxor(seed, bit.lshift(seed, 13)); seed = bxor(seed, bit.rshift(seed, 17))
  seed = bxor(seed, bit.lshift(seed, 5))
  return seed
end
local Z = {}
for _, p in ipairs({ "P", "N", "B", "R", "Q", "K", "p", "n", "b", "r", "q", "k" }) do
  Z[p] = {}
  for i = 1, 64 do Z[p][i] = rand() end
end
local ZSIDE, ZEP, ZC = rand(), {}, { K = rand(), Q = rand(), k = rand(), q = rand() }
for i = 1, 64 do ZEP[i] = rand() end

function M.hash(pos)
  local h = 0
  for i = 1, 64 do
    local p = pos.board[i]
    if p then h = bxor(h, Z[p][i]) end
  end
  if pos.turn == "b" then h = bxor(h, ZSIDE) end
  for k, v in pairs(ZC) do if pos.castle[k] then h = bxor(h, v) end end
  if pos.ep then h = bxor(h, ZEP[pos.ep]) end
  return h
end

-- Voto per chi muove
function M.evaluate(pos)
  local board = pos.board
  local score, heavy, wb, bb = 0, 0, 0, 0
  for i = 1, 64 do
    local p = board[i]
    if p then
      local low = p:lower()
      local white = p ~= low
      if low ~= "k" then
        if low ~= "p" then heavy = heavy + VAL[low] end
        local v = VAL[low] + PST[low][white and i or mirror(i)]
        score = score + (white and v or -v)
        if low == "b" then if white then wb = wb + 1 else bb = bb + 1 end end
      end
    end
  end
  local kt = heavy <= 1400 and PST.e or PST.k
  score = score + kt[pos.kings.w] - kt[mirror(pos.kings.b)]
  if wb >= 2 then score = score + 30 end
  if bb >= 2 then score = score - 30 end
  -- nel finale, chi è in vantaggio spinge il re avversario al bordo
  if heavy <= 1400 and math.abs(score) > 300 then
    local strong, weak = score > 0 and pos.kings.w or pos.kings.b, score > 0 and pos.kings.b or pos.kings.w
    local wf, wr = (weak - 1) % 8, math.floor((weak - 1) / 8)
    local sf, sr = (strong - 1) % 8, math.floor((strong - 1) / 8)
    local push = 10 * (math.abs(wf - 3.5) + math.abs(wr - 3.5)) + 4 * (14 - math.abs(wf - sf) - math.abs(wr - sr))
    score = score + (score > 0 and push or -push)
  end
  return pos.turn == "w" and score or -score
end

-- ---------------------------------------------------------
-- La ricerca. La posizione si modifica sul posto (e si rimette com'era)
-- ---------------------------------------------------------
local TT, killers, history, path, nodes, deadline, sliceEnd, stopped, canStop

local function clock() return love.timer.getTime() end

local function tick()
  nodes = nodes + 1
  if nodes % 128 == 0 then
    local now = clock()
    if canStop and now > deadline then stopped = true end
    if coroutine.running() and now > sliceEnd then
      coroutine.yield()
      sliceEnd = clock() + M.SLICE
    end
  end
end

local ROOK_HOME = { [64] = "K", [57] = "Q", [8] = "k", [1] = "q" }

-- Fa la mossa; restituisce come tornare indietro, o nil se lascia il re in presa
local function push(pos, mv)
  local board, side, h = pos.board, pos.turn, pos.hash
  local undo = Chess.make(board, mv)
  local k = (mv.piece == "K" or mv.piece == "k") and mv.to or pos.kings[side]
  local enemy = side == "w" and "b" or "w"
  if Chess.attacked(pos, k, enemy) then Chess.unmake(board, mv, undo) return nil end
  undo.hash, undo.ep, undo.half, undo.king = h, pos.ep, pos.half, pos.kings[side]
  local c = pos.castle
  undo.K, undo.Q, undo.k, undo.q = c.K, c.Q, c.k, c.q
  pos.kings[side] = k
  h = bxor(h, Z[mv.piece][mv.from], Z[board[mv.to]][mv.to], ZSIDE)
  if undo.cap then h = bxor(h, Z[undo.cap][undo.capAt]) end
  if mv.flag == "castle" then
    local kingSide = mv.to > mv.from
    local rf, rt = kingSide and mv.from + 3 or mv.from - 4, kingSide and mv.from + 1 or mv.from - 1
    h = bxor(h, Z[board[rt]][rf], Z[board[rt]][rt])
  end
  local function drop(flag) if c[flag] then c[flag] = false; h = bxor(h, ZC[flag]) end end
  if mv.piece == "K" then drop("K"); drop("Q") elseif mv.piece == "k" then drop("k"); drop("q") end
  if ROOK_HOME[mv.from] then drop(ROOK_HOME[mv.from]) end
  if ROOK_HOME[mv.to] then drop(ROOK_HOME[mv.to]) end
  if pos.ep then h = bxor(h, ZEP[pos.ep]) end
  pos.ep = nil
  if mv.flag == "double" then pos.ep = (mv.from + mv.to) / 2; h = bxor(h, ZEP[pos.ep]) end
  pos.half = (mv.capture or mv.piece == "P" or mv.piece == "p") and 0 or pos.half + 1
  pos.turn, pos.hash = enemy, h
  return undo
end

local function pop(pos, mv, undo)
  pos.turn = pos.turn == "w" and "b" or "w"
  pos.hash, pos.ep, pos.half, pos.kings[pos.turn] = undo.hash, undo.ep, undo.half, undo.king
  local c = pos.castle
  c.K, c.Q, c.k, c.q = undo.K, undo.Q, undo.k, undo.q
  Chess.unmake(pos.board, mv, undo)
end

local function same(a, b) return a and b and a.from == b.from and a.to == b.to and a.promo == b.promo end

-- Le mosse più promettenti prima: così alpha-beta taglia molto di più
local function order(moves, first, ply)
  local k = killers[ply]
  for _, mv in ipairs(moves) do
    local s
    if same(mv, first) then s = 1e9
    elseif mv.capture then s = 1e6 + VAL[mv.capture:lower()] * 10 - VAL[mv.piece:lower()] / 10
    elseif mv.promo then s = mv.promo == "q" and 9e5 or -1
    elseif k and same(mv, k) then s = 8e5
    else s = history[mv.from * 64 + mv.to] or 0 end
    mv.order = s
  end
  table.sort(moves, function(a, b) return a.order > b.order end)
  return moves
end

local function quiesce(pos, alpha, beta, ply)
  tick()
  local stand = M.evaluate(pos)
  if stand >= beta then return beta end
  if stand > alpha then alpha = stand end
  local list = {}
  for _, mv in ipairs(Chess.pseudo(pos, {})) do
    if mv.capture or mv.promo == "q" then list[#list + 1] = mv end
  end
  for _, mv in ipairs(order(list, nil, ply)) do
    -- una presa che nemmeno così arriva ad alpha non serve guardarla
    if not mv.capture or stand + VAL[mv.capture:lower()] + 200 > alpha then
      local undo = push(pos, mv)
      if undo then
        local s = -quiesce(pos, -beta, -alpha, ply + 1)
        pop(pos, mv, undo)
        if s >= beta then return beta end
        if s > alpha then alpha = s end
      end
    end
  end
  return alpha
end

local function search(pos, depth, alpha, beta, ply)
  tick()
  if stopped then return 0 end
  local h = pos.hash
  if path[h] or pos.half >= 100 then return 0 end
  local check = Chess.inCheck(pos)
  if check and ply < 20 then depth = depth + 1 end
  if depth <= 0 then return quiesce(pos, alpha, beta, ply) end
  local e = TT[h]
  if e and e.depth >= depth then
    local s = e.score
    if s > MATE - 1000 then s = s - ply elseif s < -MATE + 1000 then s = s + ply end
    if e.flag == 0 then return s end
    if e.flag > 0 and s >= beta then return s end
    if e.flag < 0 and s <= alpha then return s end
  end
  local best, bestMove, legal, a0 = -math.huge, nil, 0, alpha
  path[h] = true
  for _, mv in ipairs(order(Chess.pseudo(pos, {}), e and e.move, ply)) do
    local undo = push(pos, mv)
    if undo then
      legal = legal + 1
      local s = -search(pos, depth - 1, -beta, -alpha, ply + 1)
      pop(pos, mv, undo)
      if s > best then best, bestMove = s, mv end
      if s > alpha then alpha = s end
      if alpha >= beta then
        if not mv.capture then
          killers[ply] = mv
          history[mv.from * 64 + mv.to] = (history[mv.from * 64 + mv.to] or 0) + depth * depth
        end
        break
      end
    end
  end
  path[h] = nil
  if stopped then return 0 end
  if legal == 0 then return check and -MATE + ply or 0 end
  local stored = best
  if stored > MATE - 1000 then stored = stored + ply elseif stored < -MATE + 1000 then stored = stored - ply end
  TT[h] = { depth = depth, score = stored, move = bestMove, flag = best <= a0 and -1 or best >= beta and 1 or 0 }
  return best
end

-- ---------------------------------------------------------
-- La mossa da giocare. opt:
--   depth   profondità massima      time   secondi massimi
--   blunder quanto spesso gioca a caso (0..1)
--   noise   quanto "sbaglia" il voto delle mosse (centesimi di pedone)
--   seen    posizioni già viste in partita (M.hash), per le ripetizioni
--   random  funzione random (per i test)
-- ---------------------------------------------------------
function M.best(pos, opt)
  opt = opt or {}
  local random = opt.random or math.random
  local legal = Chess.moves(pos)
  if #legal <= 1 then return legal[1], 0 end
  if opt.blunder and random() < opt.blunder then return legal[random(#legal)], 0 end

  local p = { board = {}, turn = pos.turn, ep = pos.ep, half = pos.half,
              castle = { K = pos.castle.K, Q = pos.castle.Q, k = pos.castle.k, q = pos.castle.q },
              kings = { w = pos.kings.w, b = pos.kings.b } }
  for i = 1, 64 do p.board[i] = pos.board[i] end
  p.hash = M.hash(p)
  TT, killers, history, path, nodes, stopped, canStop = {}, {}, {}, {}, 0, false, false
  for h in pairs(opt.seen or {}) do if h ~= p.hash then path[h] = true end end
  local now = clock()
  deadline, sliceEnd = now + (opt.time or 2), now + M.SLICE
  path[p.hash] = true

  local scored = {}
  for _, mv in ipairs(order(legal, nil, 0)) do scored[#scored + 1] = { mv = mv, s = 0 } end
  local noise = opt.noise or 8
  for _, e in ipairs(scored) do e.n = noise > 0 and random(0, noise) or 0 end
  local best, reached = scored[1].mv, 0
  for depth = 1, opt.depth or 30 do
    local alpha, found = -math.huge, nil
    for _, e in ipairs(scored) do
      local undo = push(p, e.mv)
      -- il rumore entra nella finestra, così il confronto resta giusto
      local s = -search(p, depth - 1, -math.huge, -(alpha - e.n), 1) + e.n
      pop(p, e.mv, undo)
      if stopped then break end
      e.s = s
      if s > alpha then alpha, found = s, e end
    end
    if found then best = found.mv end
    if stopped then break end
    reached = depth
    -- la migliore in testa per il giro dopo
    for i, e in ipairs(scored) do
      if e == found then table.remove(scored, i); table.insert(scored, 1, e) break end
    end
    if alpha > MATE - 1000 then break end      -- matto trovato
    if clock() - now > (opt.time or 2) * 0.6 then break end
    canStop = true                              -- almeno una profondità intera
  end
  return best, reached
end

return M
