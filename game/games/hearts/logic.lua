-- =========================================================
-- games/hearts/logic.lua – le regole di Hearts (4 giocatori)
-- Niente disegno e niente tasti: solo dati (tests/hearts).
--   giocatori: 1 tu (sotto), 2 ovest, 3 nord, 4 est; si gioca in
--   quest'ordine (senso orario). 13 carte a testa.
--   prima di ogni mano si passano 3 carte: a sinistra, a destra,
--   di fronte, poi una mano senza passaggio (e si ricomincia).
--   apre il 2 di fiori; si risponde al seme se si può; niente
--   cuori né donna di picche alla prima presa; i cuori si aprono
--   solo dopo che qualcuno ne ha "scaricato" uno.
--   punti: ogni cuori 1, donna di picche 13 (26 in tutto). Chi le
--   prende tutte "spara alla luna": 0 per lui, 26 agli altri.
--   a 100 punti finisce: vince chi ne ha meno.
-- Una carta è { r = 1..13, s = 1..4 } (1 cuori, 2 quadri, 3 picche,
-- 4 fiori, come core/cards.lua). Qui l'asso è la carta più alta.
-- =========================================================

local M = {}

M.HEARTS, M.DIAMONDS, M.SPADES, M.CLUBS = 1, 2, 3, 4
M.END_SCORE = 100
M.NAMES = { "YOU", "WEST", "NORTH", "EAST" }

-- Valore per confrontare: asso = 14
function M.rank(c) return c.r == 1 and 14 or c.r end

function M.isQS(c) return c.s == M.SPADES and c.r == 12 end

function M.points(c)
  if c.s == M.HEARTS then return 1 end
  if M.isQS(c) then return 13 end
  return 0
end

-- Ordine nella mano: fiori, quadri, picche, cuori (colori alternati)
local SUIT_ORDER = { [4] = 1, [2] = 2, [3] = 3, [1] = 4 }
function M.sort(hand)
  table.sort(hand, function(a, b)
    if a.s ~= b.s then return SUIT_ORDER[a.s] < SUIT_ORDER[b.s] end
    return M.rank(a) < M.rank(b)
  end)
end

-- Passaggio della mano n (1, 2, 3...): di quanto si sposta (0 = nessuno)
--   1 a sinistra (+1), 2 a destra (+3), 3 di fronte (+2), 4 niente
function M.passShift(n)
  return ({ 1, 3, 2, 0 })[(n - 1) % 4 + 1]
end
M.PASS_NAME = { [1] = "LEFT", [3] = "RIGHT", [2] = "ACROSS", [0] = "NONE" }

function M.next(p) return p % 4 + 1 end

-- ---------------------------------------------------------
-- Nuova mano
-- ---------------------------------------------------------
function M.newRound(rng, n)
  local deck = {}
  for s = 1, 4 do for r = 1, 13 do deck[#deck + 1] = { r = r, s = s } end end
  for i = #deck, 2, -1 do
    local j = rng:random(i)
    deck[i], deck[j] = deck[j], deck[i]
  end
  local r = { n = n, hands = { {}, {}, {}, {} }, taken = { {}, {}, {}, {} }, trick = nil,
    heartsBroken = false, tricks = 0, gone = {}, turn = nil, trick = { lead = 1, cards = {} } }
  for i, c in ipairs(deck) do
    local h = r.hands[(i - 1) % 4 + 1]
    h[#h + 1] = c
  end
  for p = 1, 4 do M.sort(r.hands[p]) end
  return r
end

local function removeCard(hand, card)
  for i, c in ipairs(hand) do
    if c == card then table.remove(hand, i) return true end
  end
  return false
end

-- Il passaggio: picks[p] = le 3 carte di p. Poi chi ha il 2 di fiori apre.
function M.applyPass(r, picks)
  local shift = M.passShift(r.n)
  if shift ~= 0 then
    for p = 1, 4 do for _, c in ipairs(picks[p]) do removeCard(r.hands[p], c) end end
    r.received = {}
    for p = 1, 4 do
      local to = (p - 1 + shift) % 4 + 1
      r.received[to] = picks[p]
      for _, c in ipairs(picks[p]) do r.hands[to][#r.hands[to] + 1] = c end
    end
    for p = 1, 4 do M.sort(r.hands[p]) end
  end
  M.startPlay(r)
end

function M.startPlay(r)
  for p = 1, 4 do
    for _, c in ipairs(r.hands[p]) do
      if c.s == M.CLUBS and c.r == 2 then r.turn = p end
    end
  end
  r.trick = { lead = r.turn, cards = {} }
end

-- ---------------------------------------------------------
-- Le carte che p può giocare adesso
-- ---------------------------------------------------------
function M.legal(r, p)
  local hand = r.hands[p]
  local trick = r.trick
  local out = {}
  local first = r.tricks == 0
  if #trick.cards == 0 then
    if first then
      for _, c in ipairs(hand) do if c.s == M.CLUBS and c.r == 2 then return { c } end end
    end
    for _, c in ipairs(hand) do
      if c.s ~= M.HEARTS or r.heartsBroken then out[#out + 1] = c end
    end
    if #out == 0 then return { unpack(hand) } end   -- solo cuori in mano
    return out
  end
  local suit = trick.cards[1].card.s
  for _, c in ipairs(hand) do if c.s == suit then out[#out + 1] = c end end
  if #out > 0 then return out end
  -- senza il seme: tutto, ma alla prima presa niente punti (se si può)
  if first then
    for _, c in ipairs(hand) do if M.points(c) == 0 then out[#out + 1] = c end end
    if #out > 0 then return out end
  end
  return { unpack(hand) }
end

function M.isLegal(r, p, card)
  for _, c in ipairs(M.legal(r, p)) do if c == card then return true end end
  return false
end

-- Chi vince la presa: la carta più alta del seme di uscita
function M.winner(trick)
  local suit = trick.cards[1].card.s
  local best
  for _, e in ipairs(trick.cards) do
    if e.card.s == suit and (not best or M.rank(e.card) > M.rank(best.card)) then best = e end
  end
  return best.p
end

function M.trickPoints(trick)
  local t = 0
  for _, e in ipairs(trick.cards) do t = t + M.points(e.card) end
  return t
end

-- ---------------------------------------------------------
-- p gioca card. Restituisce nil (non vale) oppure una tabella:
--   { done = false } presa ancora aperta
--   { done = true, winner = p, points = n, last = (fine mano) }
-- Con done, la presa resta in r.trick finché non si chiama collect().
-- ---------------------------------------------------------
function M.play(r, p, card)
  if r.turn ~= p or #r.trick.cards >= 4 or not M.isLegal(r, p, card) then return nil end
  removeCard(r.hands[p], card)
  r.trick.cards[#r.trick.cards + 1] = { p = p, card = card }
  r.gone[card] = true
  if card.s == M.HEARTS then r.heartsBroken = true end
  if #r.trick.cards < 4 then
    r.turn = M.next(p)
    return { done = false }
  end
  local w = M.winner(r.trick)
  r.turn = nil
  return { done = true, winner = w, points = M.trickPoints(r.trick), last = r.tricks == 12 }
end

-- Chi ha vinto prende le carte e apre la presa dopo
function M.collect(r)
  local w = M.winner(r.trick)
  for _, e in ipairs(r.trick.cards) do r.taken[w][#r.taken[w] + 1] = e.card end
  r.tricks = r.tricks + 1
  if r.tricks < 13 then
    r.turn = w
    r.trick = { lead = w, cards = {} }
  else
    r.trick = { lead = w, cards = {} }
  end
  return w
end

function M.over(r) return r.tricks >= 13 end

-- I punti della mano (con la luna). Restituisce la lista e chi ha
-- sparato alla luna (o nil).
function M.roundPoints(r)
  local pts = { 0, 0, 0, 0 }
  for p = 1, 4 do for _, c in ipairs(r.taken[p]) do pts[p] = pts[p] + M.points(c) end end
  for p = 1, 4 do
    if pts[p] == 26 then
      for q = 1, 4 do pts[q] = (q == p) and 0 or 26 end
      return pts, p
    end
  end
  return pts, nil
end

-- La partita è finita? Restituisce il vincitore (punteggio più basso)
function M.gameWinner(totals)
  local over, best = false, nil
  for p = 1, 4 do
    if totals[p] >= M.END_SCORE then over = true end
    if not best or totals[p] < totals[best] then best = p end
  end
  return over and best or nil
end

-- =========================================================
-- Il computer
--   level 1 EASY: carte a caso (fra quelle valide)
--   level 2 NORMAL: passa le carte pericolose, sta sotto quando può,
--   si libera della donna di picche e dei cuori alti appena può
-- =========================================================
local function danger(c, hand)
  if M.isQS(c) then return 100 end
  local spades = 0
  for _, x in ipairs(hand) do if x.s == M.SPADES then spades = spades + 1 end end
  if c.s == M.SPADES and M.rank(c) > 12 then return spades < 5 and 90 or 5 end
  if c.s == M.HEARTS then return 20 + M.rank(c) end
  return M.rank(c)
end

function M.choosePass(hand, level, rng)
  local list = { unpack(hand) }
  if level == 1 then
    for i = #list, 2, -1 do local j = rng:random(i); list[i], list[j] = list[j], list[i] end
  else
    table.sort(list, function(a, b) return danger(a, hand) > danger(b, hand) end)
  end
  return { list[1], list[2], list[3] }
end

local function highest(list) local b for _, c in ipairs(list) do if not b or M.rank(c) > M.rank(b) then b = c end end return b end
local function lowest(list) local b for _, c in ipairs(list) do if not b or M.rank(c) < M.rank(b) then b = c end end return b end

function M.choosePlay(r, p, level, rng)
  local legal = M.legal(r, p)
  if #legal == 1 then return legal[1] end
  if level == 1 then return legal[rng:random(#legal)] end
  local trick = r.trick
  local qsOut = false
  for c in pairs(r.gone) do if M.isQS(c) then qsOut = true end end
  local hasQS = false
  for _, x in ipairs(r.hands[p]) do if M.isQS(x) then hasQS = true end end

  if #trick.cards == 0 then
    -- uscita: la carta più bassa, mai picche alte se la donna è ancora in giro
    local best, bestV
    for _, c in ipairs(legal) do
      local v = M.rank(c)
      if c.s == M.HEARTS then v = v + 6 end
      if c.s == M.SPADES and not qsOut then
        -- picche basse: stanano la donna (se non è nostra)
        if M.rank(c) >= 12 then v = v + 40 elseif not hasQS then v = v - 3 end
      end
      if not bestV or v < bestV then best, bestV = c, v end
    end
    return best
  end

  local suit = trick.cards[1].card.s
  local winCard
  for _, e in ipairs(trick.cards) do
    if e.card.s == suit and (not winCard or M.rank(e.card) > M.rank(winCard)) then winCard = e.card end
  end
  local following = legal[1].s == suit
  if following then
    -- la donna di picche sotto un K o un A di picche che sta vincendo
    if suit == M.SPADES and M.rank(winCard) > 12 then
      for _, c in ipairs(legal) do if M.isQS(c) then return c end end
    end
    local under = {}
    for _, c in ipairs(legal) do if M.rank(c) < M.rank(winCard) then under[#under + 1] = c end end
    if #under > 0 then
      -- sotto: la più alta che non vince (mai la donna, se si può)
      local b
      for _, c in ipairs(under) do if not M.isQS(c) and (not b or M.rank(c) > M.rank(b)) then b = c end end
      return b or under[1]
    end
    -- si vince per forza: ultimo di mano senza punti = la più alta (non la donna)
    local safe = {}
    for _, c in ipairs(legal) do if not M.isQS(c) then safe[#safe + 1] = c end end
    if #trick.cards == 3 and M.trickPoints(trick) == 0 then return highest(#safe > 0 and safe or legal) end
    if suit == M.SPADES and not qsOut then return lowest(#safe > 0 and safe or legal) end
    return #trick.cards == 3 and highest(#safe > 0 and safe or legal) or lowest(legal)
  end
  -- senza il seme: via la donna, poi A/K di picche, poi il cuori più alto, poi la più alta
  for _, c in ipairs(legal) do if M.isQS(c) then return c end end
  for _, c in ipairs(legal) do if c.s == M.SPADES and M.rank(c) > 12 and not qsOut then return c end end
  local hearts = {}
  for _, c in ipairs(legal) do if c.s == M.HEARTS then hearts[#hearts + 1] = c end end
  if #hearts > 0 then return highest(hearts) end
  return highest(legal)
end

return M
