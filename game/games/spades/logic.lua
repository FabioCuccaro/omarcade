-- =========================================================
-- games/spades/logic.lua – Spades a coppie (tu + NORTH contro
-- WEST + EAST). 13 carte a testa, picche sempre atout.
--   Ognuno dichiara le prese (0 = NIL). Si risponde al seme; non si
--   esce a picche finché non sono state giocate (o si hanno solo quelle).
--   Coppia: 10 punti per presa dichiarata se ci arriva (+1 per ogni
--   presa in più, un "bag"; ogni 10 bag -100), altrimenti -10.
--   NIL: +100 se non prende nulla, -100 se prende.
--   giocatori: 1 tu, 2 ovest, 3 nord, 4 est; coppie {1,3} e {2,4}.
-- Niente love.* qui dentro (tests/spades).
-- =========================================================
local M = {}
M.NAMES = { "YOU", "WEST", "NORTH", "EAST" }
M.SPADES = 3

function M.rank(c) return c.r == 1 and 14 or c.r end
function M.team(p) return (p - 1) % 2 + 1 end

local ORDER = { [4] = 1, [2] = 2, [3] = 4, [1] = 3 }   -- picche in fondo
function M.sort(h)
  table.sort(h, function(a, b)
    if a.s ~= b.s then return ORDER[a.s] < ORDER[b.s] end
    return M.rank(a) < M.rank(b)
  end)
end

function M.newRound(n, shuffle)
  local d = {}
  for s = 1, 4 do for r = 1, 13 do d[#d + 1] = { r = r, s = s, k = n * 100 + #d + 1 } end end
  shuffle(d)
  local g = { hands = { {}, {}, {}, {} }, bids = {}, won = { 0, 0, 0, 0 }, trick = {}, tricks = 0,
    broken = false, turn = n % 4 + 1 }
  for i, c in ipairs(d) do table.insert(g.hands[(i - 1) % 4 + 1], c) end
  for p = 1, 4 do M.sort(g.hands[p]) end
  g.first = g.turn
  return g
end

function M.bidding(g) return #g.hands[g.turn] == 13 and g.bids[g.turn] == nil end

function M.bid(g, n)
  if not M.bidding(g) then return false end
  g.bids[g.turn] = n
  g.turn = g.turn % 4 + 1
  return true
end

-- Quante prese conta di fare il computer
function M.guess(hand)
  local len = { 0, 0, 0, 0 }
  for _, c in ipairs(hand) do len[c.s] = len[c.s] + 1 end
  local v = 0
  for _, c in ipairs(hand) do
    local r = M.rank(c)
    if c.s == M.SPADES then
      if r >= 12 then v = v + 0.9 end
    elseif r == 14 then v = v + 0.95
    elseif r == 13 and len[c.s] >= 2 then v = v + 0.7
    end
  end
  -- picche lunghe e semi corti con cui tagliare
  v = v + math.max(0, len[M.SPADES] - 3) * 0.8
  for s = 1, 4 do
    if s ~= M.SPADES and len[s] <= 1 and len[M.SPADES] >= 2 and len[M.SPADES] <= 4 then v = v + 0.6 end
  end
  local n = math.max(1, math.min(13, math.floor(v * 1.25 + 0.4)))
  if v < 1.2 and len[M.SPADES] <= 3 then
    local high = false
    for _, c in ipairs(hand) do
      if M.rank(c) >= 13 or (c.s == M.SPADES and M.rank(c) >= 11) then high = true end
    end
    if not high then n = 0 end
  end
  return n
end

function M.legal(g, p)
  local hand, out = g.hands[p], {}
  local lead = g.trick[1]
  if lead then
    for _, c in ipairs(hand) do if c.s == lead.card.s then out[#out + 1] = c end end
  elseif not g.broken then
    for _, c in ipairs(hand) do if c.s ~= M.SPADES then out[#out + 1] = c end end
  end
  if #out == 0 then return { unpack(hand) } end
  return out
end

local function beats(a, b)
  if a.s == b.s then return M.rank(a) > M.rank(b) end
  return a.s == M.SPADES
end

-- La giocata che sta vincendo
function M.winning(trick)
  local best = trick[1]
  for i = 2, #trick do if beats(trick[i].card, best.card) then best = trick[i] end end
  return best
end

function M.play(g, p, card)
  if g.turn ~= p or #g.trick >= 4 or M.bidding(g) then return false end
  local ok = false
  for _, c in ipairs(M.legal(g, p)) do ok = ok or c == card end
  if not ok then return false end
  for i, c in ipairs(g.hands[p]) do if c == card then table.remove(g.hands[p], i) break end end
  g.trick[#g.trick + 1] = { p = p, card = card }
  if card.s == M.SPADES then g.broken = true end
  g.turn = p % 4 + 1
  return true
end

-- Chiude la presa completa: la prende chi ha vinto, che poi esce
function M.collect(g)
  local w = M.winning(g.trick).p
  g.won[w] = g.won[w] + 1
  g.tricks = g.tricks + 1
  g.trick, g.turn = {}, w
  return w
end

-- La carta del computer
function M.choose(g, p)
  local legal = M.legal(g, p)
  table.sort(legal, function(a, b)
    local x = M.rank(a) + (a.s == M.SPADES and 20 or 0)
    local y = M.rank(b) + (b.s == M.SPADES and 20 or 0)
    return x < y
  end)
  local partner = (p + 1) % 4 + 1
  local nil_ = g.bids[p] == 0 and g.won[p] == 0
  if #g.trick == 0 then
    if nil_ then return legal[1] end
    -- un asso fuori atout, se c'è; altrimenti la più bassa
    for _, c in ipairs(legal) do if c.s ~= M.SPADES and c.r == 1 then return c end end
    return legal[1]
  end
  local best = M.winning(g.trick)
  local winners, losers = {}, {}
  for _, c in ipairs(legal) do
    if beats(c, best.card) then winners[#winners + 1] = c else losers[#losers + 1] = c end
  end
  if nil_ then return losers[#losers] or winners[1] end
  local team = g.bids[p] + g.bids[partner]
  local have = g.won[p] + g.won[partner]
  local cover = g.bids[partner] == 0 and g.won[partner] == 0
  local want = have < team or cover
  if best.p == partner and not (cover or (#g.trick < 3 and M.rank(best.card) < 11)) then want = false end
  if want and #winners > 0 then
    -- ultimo: la più piccola che vince; prima: la più forte
    return #g.trick == 3 and winners[1] or winners[#winners]
  end
  if have >= team and #losers > 0 then return losers[#losers] end   -- si evitano i bag
  return losers[1] or winners[1]
end

-- Punti della mano per le due coppie. bags = i contatori (si aggiornano)
function M.score(g, bags)
  local pts = { 0, 0 }
  for t = 1, 2 do
    local bid, won = 0, g.won[t] + g.won[t + 2]
    for _, p in ipairs({ t, t + 2 }) do
      if g.bids[p] == 0 then pts[t] = pts[t] + (g.won[p] == 0 and 100 or -100) end
      bid = bid + g.bids[p]
    end
    if won >= bid then
      local extra = won - bid
      pts[t] = pts[t] + 10 * bid + extra
      bags[t] = bags[t] + extra
      if bags[t] >= 10 then bags[t] = bags[t] - 10; pts[t] = pts[t] - 100 end
    else
      pts[t] = pts[t] - 10 * bid
    end
  end
  return pts
end

-- La coppia che ha vinto la partita, o nil
function M.winner(totals, target)
  local a, b = totals[1], totals[2]
  if a == b or (a < target and b < target and a > -200 and b > -200) then return nil end
  return a > b and 1 or 2
end

return M
