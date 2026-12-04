-- =========================================================
-- games/mill/logic.lua – le regole del Mulino (Nine Men's Morris),
-- SENZA love.*: si prova da sola (tests/mill).
--
-- Il tavoliere ha 24 PUNTI su 3 quadrati (esterno, medio, interno),
-- uniti a metà dei lati. Numerazione: anello r (0 = esterno) e
-- posizione k (0..7, in senso orario dall'angolo in alto a sinistra):
--   punto = r * 8 + k + 1
-- Le k pari sono angoli, le k dispari metà dei lati (lì si passa
-- da un anello all'altro).
--
-- Una MOSSA è una tabella { from = punto o nil, to = punto, take = punto o nil }:
--   from = nil      -> posa una pedina dalla mano (prima fase)
--   take            -> la mossa chiude un MULINO (3 in fila sulle
--                      linee) e toglie quella pedina all'avversario
-- La cattura sta DENTRO la mossa: così il minimax (core/minimax.lua)
-- la vede come una sola scelta.
--
-- Fasi: 1) POSA: 9 pedine a testa, una a turno. 2) MUOVI: una
-- pedina su un punto vicino libero. 3) VOLA: chi ha solo 3 pedine
-- può andare su qualunque punto libero.
-- Si perde con meno di 3 pedine o senza mosse.
-- =========================================================

local Minimax = require("core.minimax")
local S       = require("games.mill.settings")

local M = {}

M.DARK, M.LIGHT = 1, -1
M.POINTS = 24

-- Posizione dei punti sulla griglia 7x7 (colonna, riga da 0 a 6)
local RING_K = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 2, 1 }, { 2, 2 }, { 1, 2 }, { 0, 2 }, { 0, 1 } }
M.POS = {}
for r = 0, 2 do
  local lo, step = r, 3 - r            -- anello r: da r a 6 - r, passo 3 - r
  for k = 0, 7 do
    local q = RING_K[k + 1]
    M.POS[r * 8 + k + 1] = { lo + q[1] * step, lo + q[2] * step }
  end
end

-- Vicini (dove può scivolare una pedina) e mulini (terne in fila)
M.ADJ, M.MILLS, M.MILLS_OF = {}, {}, {}
for i = 1, 24 do M.ADJ[i], M.MILLS_OF[i] = {}, {} end
local function link(a, b)
  table.insert(M.ADJ[a], b); table.insert(M.ADJ[b], a)
end
local function mill(a, b, c)
  local m = { a, b, c }
  M.MILLS[#M.MILLS + 1] = m
  for _, p in ipairs(m) do table.insert(M.MILLS_OF[p], m) end
end
for r = 0, 2 do
  for k = 0, 7 do link(r * 8 + k + 1, r * 8 + (k + 1) % 8 + 1) end
  for k = 0, 6, 2 do mill(r * 8 + k + 1, r * 8 + k + 2, r * 8 + (k + 2) % 8 + 1) end
end
for k = 1, 7, 2 do
  link(k + 1, 8 + k + 1); link(8 + k + 1, 16 + k + 1)
  mill(k + 1, 8 + k + 1, 16 + k + 1)
end

-- Nome di un punto come sui libri: colonna a..g, riga 1..7 dal basso
function M.name(i)
  local p = M.POS[i]
  return string.char(97 + p[1]) .. tostring(7 - p[2])
end

function M.notation(mv)
  local s = mv.from and (M.name(mv.from) .. "-" .. M.name(mv.to)) or M.name(mv.to)
  if mv.take then s = s .. "x" .. M.name(mv.take) end
  return s
end

-- ---------------------------------------------------------
-- Stato di partita
-- ---------------------------------------------------------
function M.newGame(pieces)
  pieces = pieces or S.PIECES
  return {
    cells = {},                                  -- punto -> 1 / -1 / nil
    turn = M.DARK,
    hand = { [1] = pieces, [-1] = pieces },      -- ancora da posare
    onb  = { [1] = 0, [-1] = 0 },                -- sul tavoliere
    ply = 0, quiet = 0, last = nil,
  }
end

-- Pedine in tutto (sul tavoliere + in mano)
function M.total(state, side) return state.hand[side] + state.onb[side] end

-- In che fase è chi muove? "place" | "move" | "fly"
function M.phase(state, side)
  side = side or state.turn
  if state.hand[side] > 0 then return "place" end
  if state.onb[side] == 3 then return "fly" end
  return "move"
end

-- Il punto p fa parte di un mulino di side? (cells già aggiornate)
local function inMill(cells, p, side)
  for _, m in ipairs(M.MILLS_OF[p]) do
    if cells[m[1]] == side and cells[m[2]] == side and cells[m[3]] == side then return true end
  end
  return false
end
M.inMill = inMill

-- Le pedine avversarie che si possono togliere: quelle FUORI dai
-- mulini; se sono tutte in un mulino, allora tutte.
function M.takeable(cells, side)
  local free, all = {}, {}
  for i = 1, 24 do
    if cells[i] == side then
      all[#all + 1] = i
      if not inMill(cells, i, side) then free[#free + 1] = i end
    end
  end
  return #free > 0 and free or all
end

-- ---------------------------------------------------------
-- Le mosse legali di chi muove (prima quelle che catturano:
-- l'alpha-beta taglia di più se guarda subito le mosse forti)
-- ---------------------------------------------------------
function M.moves(state)
  local side, cells = state.turn, state.cells
  local caps, quiet = {}, {}
  local function add(from, to)
    if from then cells[from] = nil end
    cells[to] = side
    if inMill(cells, to, side) then
      for _, t in ipairs(M.takeable(cells, -side)) do
        caps[#caps + 1] = { from = from, to = to, take = t }
      end
    else
      quiet[#quiet + 1] = { from = from, to = to }
    end
    cells[to] = nil
    if from then cells[from] = side end
  end

  local phase = M.phase(state, side)
  if phase == "place" then
    for i = 1, 24 do if not cells[i] then add(nil, i) end end
  else
    for f = 1, 24 do
      if cells[f] == side then
        if phase == "fly" then
          for t = 1, 24 do if not cells[t] then add(f, t) end end
        else
          for _, t in ipairs(M.ADJ[f]) do if not cells[t] then add(f, t) end end
        end
      end
    end
  end
  for _, mv in ipairs(quiet) do caps[#caps + 1] = mv end
  return caps
end

-- Un NUOVO stato dopo la mossa (quello vecchio non cambia)
function M.play(state, mv)
  local side = state.turn
  local cells = {}
  for i = 1, 24 do cells[i] = state.cells[i] end
  local hand = { [1] = state.hand[1], [-1] = state.hand[-1] }
  local onb  = { [1] = state.onb[1],  [-1] = state.onb[-1] }
  if mv.from then
    cells[mv.from] = nil
  else
    hand[side] = hand[side] - 1
    onb[side] = onb[side] + 1
  end
  cells[mv.to] = side
  if mv.take then
    cells[mv.take] = nil
    onb[-side] = onb[-side] - 1
  end
  local placing = hand[1] > 0 or hand[-1] > 0
  return {
    cells = cells, turn = -side, hand = hand, onb = onb,
    ply = state.ply + 1,
    quiet = (mv.take or placing) and 0 or state.quiet + 1,
    last = mv,
  }
end

-- ---------------------------------------------------------
-- Fine partita? nil = si gioca; 1 / -1 = chi ha vinto; 0 = patta
-- (moves = le mosse di chi muove, se già calcolate)
-- ---------------------------------------------------------
function M.result(state, moves)
  local side = state.turn
  if M.total(state, side) < 3 then return -side end
  if M.total(state, -side) < 3 then return side end
  moves = moves or M.moves(state)
  if #moves == 0 then return -side end
  if state.quiet >= S.DRAW_PLIES then return 0 end
  return nil
end

-- ---------------------------------------------------------
-- Il voto di una posizione per chi muove (per il computer)
-- ---------------------------------------------------------
function M.evaluate(state)
  local me, cells = state.turn, state.cells
  local score = (M.total(state, me) - M.total(state, -me)) * 100

  -- Mulini chiusi e "quasi mulini" (due in fila con il terzo libero)
  for _, m in ipairs(M.MILLS) do
    local a, b, c = cells[m[1]], cells[m[2]], cells[m[3]]
    local n, e = 0, 0
    for _, v in ipairs({ a, b, c }) do
      if v == me then n = n + 1 elseif v == -me then n = n - 1 end
      if not v then e = e + 1 end
    end
    if n == 3 then score = score + 10
    elseif n == -3 then score = score - 10
    elseif n == 2 and e == 1 then score = score + 14
    elseif n == -2 and e == 1 then score = score - 14 end
  end

  -- Libertà: passi possibili verso punti liberi (contano anche durante
  -- la posa: chi si fa chiudere ora resta BLOCCATO quando si muove)
  local free = { [1] = 0, [-1] = 0 }
  for i = 1, 24 do
    local v = cells[i]
    if v then
      for _, t in ipairs(M.ADJ[i]) do if not cells[t] then free[v] = free[v] + 1 end end
    end
  end
  if M.phase(state, me) ~= "fly" then score = score + free[me] * 3 end
  if M.phase(state, -me) ~= "fly" then score = score - free[-me] * 3 end
  -- i punti con 4 vicini (incroci dell'anello medio) valgono un po' di più
  for _, k in ipairs({ 10, 12, 14, 16 }) do
    if cells[k] == me then score = score + 4 elseif cells[k] == -me then score = score - 4 end
  end
  return score
end

-- Le regole nella forma che vuole core/minimax.lua
local RULES = {
  moves = M.moves,
  play = M.play,
  evaluate = M.evaluate,
  over = function(state)
    return state.quiet >= S.DRAW_PLIES or M.total(state, state.turn) < 3 or M.total(state, -state.turn) < 3
  end,
  terminal = function(state, ply)
    if state.quiet >= S.DRAW_PLIES and M.total(state, state.turn) >= 3 and M.total(state, -state.turn) >= 3 then
      return 0
    end
    if M.total(state, -state.turn) < 3 then return 10000 - ply end
    return -10000 + ply           -- chi muove ha perso (pochi pezzi o bloccato)
  end,
}

-- ---------------------------------------------------------
-- La mossa del computer. lv = una riga di S.LEVELS.
-- rand = generatore (love.math.random nel gioco).
-- ---------------------------------------------------------
function M.cpuMove(state, lv, rand, yieldEvery)
  local moves = M.moves(state)
  if #moves == 0 then return nil end
  rand = rand or math.random
  if lv.blunder > 0 and rand() < lv.blunder then return moves[rand(#moves)] end
  local depth = lv.depth
  if state.hand[1] + state.hand[-1] > 2 then depth = lv.placeDepth or depth end
  local best = Minimax.best(RULES, state, { depth = depth, yieldEvery = yieldEvery })
  return best[rand(#best)]
end

return M
