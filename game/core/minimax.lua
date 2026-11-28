-- =========================================================
-- core/minimax.lua – il "cervello" dei giochi a turni a due
-- giocatori, SENZA love.* (Checkers oggi, Reversi domani).
--
-- È il minimax del Tris con due trucchi in più, perché qui le
-- partite possibili sono troppe per guardarle tutte:
--
--   1) PROFONDITÀ: si guarda avanti solo "depth" mezze mosse;
--      lì ci si ferma e si dà un VOTO alla posizione (evaluate).
--   2) ALPHA-BETA: se una mossa si rivela già peggiore di una
--      provata prima, non serve sapere QUANTO è peggiore: si
--      smette di esplorarla. Stesso risultato, molti meno conti.
--
-- Forma "negamax": il voto è sempre dal punto di vista di chi
-- deve muovere, e il voto dell'avversario è il mio con il segno
-- cambiato (quello che è buono per lui è cattivo per me).
--
-- Il gioco passa le sue regole in una tabella:
--   rules.moves(state)        -> lista delle mosse legali
--   rules.play(state, move)   -> NUOVO stato (non tocca quello vecchio)
--   rules.evaluate(state)     -> voto per chi muove (numero intero)
--   rules.terminal(state, ply)-> voto di una posizione finita, per chi
--                                muove (es. -10000 + ply: ho perso)
--   rules.over(state)         -> (facoltativo) true se è finita anche
--                                se ci sono mosse (es. patta)
--   rules.noisy(state, moves) -> (facoltativo) true se la posizione è
--                                "agitata" (es. catture obbligatorie):
--                                allora a profondità 0 si continua,
--                                per non dare il voto a metà di uno scambio
--
-- Se la ricerca gira dentro una coroutine, ogni opts.yieldEvery
-- posizioni fa coroutine.yield(): così il gioco pensa "a fette",
-- un pezzo per frame, e la finestra non si blocca.
-- =========================================================

local M = {}

local MAX_EXTEND = 12      -- quante mezze mosse "agitate" in più al massimo

local nodes, yieldEvery

local function tick()
  nodes = nodes + 1
  if yieldEvery and nodes % yieldEvery == 0 and coroutine.running() then
    coroutine.yield()
  end
end

-- ---------------------------------------------------------
-- negamax con alpha-beta. Restituisce il voto per chi muove.
--   alpha = il meglio che chi muove ha già in tasca
--   beta  = oltre questo, l'avversario non ci lascerebbe arrivare
-- ---------------------------------------------------------
local function negamax(rules, state, depth, alpha, beta, ply)
  tick()
  if rules.over and rules.over(state) then return rules.terminal(state, ply) end
  local moves = rules.moves(state)
  if #moves == 0 then return rules.terminal(state, ply) end
  if depth <= 0 then
    local noisy = rules.noisy and rules.noisy(state, moves) and depth > -MAX_EXTEND
    if not noisy then return rules.evaluate(state) end
  end

  for _, mv in ipairs(moves) do
    local score = -negamax(rules, rules.play(state, mv), depth - 1, -beta, -alpha, ply + 1)
    if score >= beta then return beta end        -- taglio: l'avversario non lo permetterebbe
    if score > alpha then alpha = score end
  end
  return alpha
end

-- ---------------------------------------------------------
-- Le mosse migliori a partire da state.
--   opts.depth      = mezze mosse da guardare (1 = solo la mia)
--   opts.yieldEvery = ogni quante posizioni cedere il passo (coroutine)
-- Restituisce: lista delle mosse con il voto migliore (spesso più
-- di una: sceglierne una a caso fa giocare in modo meno ripetitivo),
-- il voto, e quante posizioni ha guardato.
-- ---------------------------------------------------------
function M.best(rules, state, opts)
  opts = opts or {}
  nodes, yieldEvery = 0, opts.yieldEvery
  local depth = opts.depth or 4
  local moves = rules.moves(state)
  local best, bestScore = {}, -math.huge
  for _, mv in ipairs(moves) do
    -- Finestra (bestScore - 1, +inf): con voti interi trova anche
    -- le mosse che valgono ESATTAMENTE quanto la migliore (pari merito)
    local alpha = (bestScore == -math.huge) and -math.huge or bestScore - 1
    local score = -negamax(rules, rules.play(state, mv), depth - 1, -math.huge, -alpha, 1)
    if score > bestScore then
      bestScore, best = score, { mv }
    elseif score == bestScore then
      best[#best + 1] = mv
    end
  end
  return best, bestScore, nodes
end

return M
