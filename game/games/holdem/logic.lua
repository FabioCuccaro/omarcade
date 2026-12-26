-- =========================================================
-- games/holdem/logic.lua – le regole del Texas Hold'em (no limit)
-- Niente disegno e niente tasti: solo dati (tests/holdem).
--
-- Un TORNEO: tutti partono con le stesse fiches, i bui salgono, chi
-- le finisce esce; vince chi le ha tutte.
-- Una MANO: 2 carte a testa, poi 3 + 1 + 1 carte comuni (flop, turn,
-- river), con un giro di puntate prima e dopo ogni passo.
--
-- Chi disegna guarda g.stage e chiama la funzione giusta:
--   "bet"    tocca a g.turn: Logic.act(g, "fold" | "call" | "raise", a)
--   "street" giro chiuso: Logic.advance(g) scopre le prossime carte
--            (o, dopo il river, le mani)
--   "result" mano finita, il piatto è già stato dato (g.result):
--            Logic.startHand(g) per la prossima
--   "over"   torneo finito (g.winner)
--
-- g è una tabella di soli dati (niente funzioni): core/serial.lua la
-- salva così com'è. Un posto (g.seats[p]):
--   stack   fiches davanti a sé       bet    puntate in questo giro
--   total   puntate in questa mano    cards  le due carte (nil = fuori)
--   folded, allin                     acted  ha già parlato nel giro
--   faced   g.bet quando ha parlato l'ultima volta (vedi canRaise)
--   heat    quanta forza ha mostrato nella mano: +2 a ogni rilancio,
--           1 se ha visto un rilancio (la legge ai.lua)
--   place   posizione finale (nil = ancora in gioco)
-- =========================================================
local Hands = require("games.holdem.hands")
local Rng   = require("core.rng")
local S     = require("games.holdem.settings")

local M = {}

M.STREETS = { "PRE-FLOP", "FLOP", "TURN", "RIVER" }

-- ---------------------------------------------------------
-- Il giro del tavolo
-- ---------------------------------------------------------
-- Il primo posto dopo p per cui test(posto) è vero (p compreso, per ultimo)
local function after(g, p, test)
  for i = 1, #g.seats do
    local q = (p - 1 + i) % #g.seats + 1
    if test(g.seats[q]) then return q end
  end
  return nil
end
local function playing(s) return not s.place end          -- nel torneo
local function inHand(s) return s.cards and not s.folded end
local function canAct(s) return inHand(s) and not s.allin end

local function count(g, test)
  local n = 0
  for _, s in ipairs(g.seats) do if test(s) then n = n + 1 end end
  return n
end

function M.alive(g) return count(g, playing) end
function M.inHand(s) return inHand(s) end
function M.contenders(g) return count(g, inHand) end

function M.blindLevel(hand)
  return math.min(#S.BLINDS, math.floor((hand - 1) / S.HANDS_PER_LEVEL) + 1)
end
function M.blinds(g) return S.BLINDS[M.blindLevel(g.hand)] end

-- Mani che mancano al prossimo aumento dei bui (nil = sono al massimo)
function M.handsToRaise(g)
  if M.blindLevel(g.hand) == #S.BLINDS then return nil end
  return S.HANDS_PER_LEVEL - (g.hand - 1) % S.HANDS_PER_LEVEL
end

function M.pot(g)
  local t = 0
  for _, s in ipairs(g.seats) do t = t + (s.total or 0) end
  return t
end

-- ---------------------------------------------------------
-- Nuovo torneo e nuova mano
-- ---------------------------------------------------------
function M.newGame(seed, level)
  local g = { rng = Rng.new(seed), level = level, hand = 0, seats = {}, board = {}, stage = "result" }
  for p = 1, #S.SEATS do g.seats[p] = { stack = S.STACK, bet = 0, total = 0 } end
  g.button = g.rng:int(1, #g.seats)
  return g
end

-- Mette fino a n fiches nel giro (meno, se non le ha: è ALL IN)
local function put(s, n)
  n = math.min(n, s.stack)
  s.stack = s.stack - n
  s.bet = s.bet + n
  s.total = s.total + n
  if s.stack == 0 then s.allin = true end
  return n
end

-- C'è ancora qualcuno che deve parlare? Passa il turno o chiude il giro.
local function passTurn(g, from)
  if count(g, inHand) == 1 then return M.finish(g) end
  -- uno solo può ancora puntare: parla solo se deve pareggiare qualcosa
  local alone = count(g, canAct) == 1
  local top = 0
  for _, s in ipairs(g.seats) do
    if inHand(s) and s.allin then top = math.max(top, s.bet) end
  end
  g.turn = after(g, from, function(s)
    if not canAct(s) then return false end
    if alone then return s.bet < top end
    return not s.acted or s.bet < g.bet
  end)
  g.stage = g.turn and "bet" or "street"
end

function M.startHand(g)
  g.hand = g.hand + 1
  g.board, g.result, g.street = {}, nil, 1
  for _, s in ipairs(g.seats) do
    s.bet, s.total, s.heat = 0, 0, 0
    s.cards, s.folded, s.allin, s.acted, s.faced, s.last = nil, nil, nil, nil, nil, nil
  end
  g.button = after(g, g.button, playing)
  g.deck = {}
  for suit = 1, 4 do for r = 1, 13 do g.deck[#g.deck + 1] = { r = r, s = suit } end end
  g.rng:shuffle(g.deck)

  -- in due il bottone è il piccolo buio (e parla per primo solo ora)
  g.small = M.alive(g) == 2 and g.button or after(g, g.button, playing)
  g.big = after(g, g.small, playing)
  local p = g.button
  for _ = 1, M.alive(g) do
    p = after(g, p, playing)
    g.seats[p].cards = { table.remove(g.deck), table.remove(g.deck) }
  end
  local blinds = M.blinds(g)
  put(g.seats[g.small], blinds[1])
  put(g.seats[g.big], blinds[2])
  g.bet = blinds[2]       -- la puntata da pareggiare in questo giro
  g.step = blinds[2]      -- l'ultimo rilancio: il prossimo vale almeno così
  g.raises = 0            -- rilanci in questo giro
  g.raiser = nil          -- chi ha rilanciato per ultimo nella mano
  passTurn(g, g.big)
end

-- ---------------------------------------------------------
-- Che cosa può fare chi è di turno
--   call   quanto costa vedere (0 = CHECK)
--   raise  si può rilanciare?  min, max: il totale a cui si arriva
-- Un ALL IN più basso di un rilancio intero non riapre le puntate per
-- chi ha già parlato: può vedere o passare, non rilanciare ancora.
-- ---------------------------------------------------------
function M.options(g)
  local s = g.seats[g.turn]
  local o = { call = math.min(s.stack, math.max(0, g.bet - s.bet)) }
  local reopened = not s.acted or g.bet - (s.faced or 0) >= g.step
  local others = 0
  for _, q in ipairs(g.seats) do if q ~= s and canAct(q) then others = others + 1 end end
  o.max = s.bet + s.stack
  o.min = math.min(o.max, g.bet + g.step)
  o.raise = reopened and others > 0 and o.max > g.bet
  return o
end

-- ---------------------------------------------------------
-- La mossa di chi è di turno. amount (solo "raise") = il totale a cui
-- porta la sua puntata in questo giro. Restituisce false se non vale.
-- ---------------------------------------------------------
function M.act(g, what, amount)
  if g.stage ~= "bet" then return false end
  local p = g.turn
  local s = g.seats[p]
  local o = M.options(g)
  if what == "fold" then
    s.folded = true
    s.last = "FOLD"
  elseif what == "call" then
    put(s, o.call)
    if g.raises > 0 and o.call > 0 then s.heat = math.max(s.heat, 1) end
    s.last = o.call == 0 and "CHECK" or "CALL"
  elseif what == "raise" then
    if not o.raise or not amount or amount > o.max or amount < o.min or amount % S.CHIP ~= 0 then return false end
    local by = amount - g.bet
    s.last = g.bet == 0 and "BET" or "RAISE"
    put(s, amount - s.bet)
    g.step = math.max(g.step, by)
    g.bet = amount
    g.raises = g.raises + 1
    g.raiser = p
    s.heat = s.heat + 2
  else
    return false
  end
  if s.allin then s.last = "ALL IN" end
  s.acted, s.faced = true, g.bet
  passTurn(g, p)
  return true
end

-- ---------------------------------------------------------
-- Il giro è chiuso: altre carte comuni, o la fine
-- ---------------------------------------------------------
function M.advance(g)
  if g.stage ~= "street" then return end
  for _, s in ipairs(g.seats) do
    s.bet, s.acted, s.faced = 0, nil, nil
    if s.last ~= "FOLD" and s.last ~= "ALL IN" then s.last = nil end
  end
  if g.street == 4 then return M.finish(g) end
  g.street = g.street + 1
  for _ = 1, g.street == 2 and 3 or 1 do g.board[#g.board + 1] = table.remove(g.deck) end
  g.bet, g.step, g.raises = 0, M.blinds(g)[2], 0
  passTurn(g, g.button)
end

-- Le mani si vedono già? (nessuno può più puntare: si scoprono subito)
function M.allIn(g)
  return g.stage == "street" and count(g, inHand) > 1 and count(g, canAct) <= 1
end

-- ---------------------------------------------------------
-- I piatti. Chi è ALL IN con poche fiches può vincere da ognuno solo
-- quanto ha messo lui: il resto va in un piatto a parte, tra gli altri.
-- Restituisce { { amount, seats = {...} }, ... }, dal principale.
-- ---------------------------------------------------------
function M.pots(g)
  local levels, seen = {}, {}
  for _, s in ipairs(g.seats) do
    if inHand(s) and not seen[s.total] then seen[s.total] = true; levels[#levels + 1] = s.total end
  end
  table.sort(levels)
  local out, from = {}, 0
  for _, lv in ipairs(levels) do
    local pot = { amount = 0, seats = {} }
    for p, s in ipairs(g.seats) do
      pot.amount = pot.amount + math.max(0, math.min(s.total, lv) - from)
      if inHand(s) and s.total >= lv then pot.seats[#pot.seats + 1] = p end
    end
    if pot.amount > 0 then out[#out + 1] = pot end
    from = lv
  end
  return out
end

-- Le fiches che nessuno ha visto tornano a chi le ha puntate
local function giveBack(g)
  local first, second = nil, 0
  for p, s in ipairs(g.seats) do
    if not first or s.total > g.seats[first].total then
      second = first and g.seats[first].total or 0
      first = p
    elseif s.total > second then second = s.total end
  end
  local s = g.seats[first]
  local extra = s.total - second
  if extra > 0 and inHand(s) then
    s.total = s.total - extra
    s.bet = math.max(0, s.bet - extra)
    s.stack = s.stack + extra
    return { seat = first, amount = extra }
  end
end

-- ---------------------------------------------------------
-- Fine della mano: chi vince, quanto, e chi esce dal torneo.
-- g.result = {
--   showdown  le mani si vedono (almeno due sono arrivate in fondo)
--   wins      { [posto] = fiches vinte }
--   pots      come M.pots, più winners e score
--   scores    { [posto] = punteggio } (solo con showdown)
--   back      fiches non viste restituite { seat, amount }, o nil
--   out       { posti usciti in questa mano }
-- }
-- ---------------------------------------------------------
function M.finish(g)
  local r = { wins = {}, scores = {}, out = {}, showdown = count(g, inHand) > 1 }
  r.back = giveBack(g)
  r.pots = M.pots(g)
  if r.showdown then
    for p, s in ipairs(g.seats) do
      if inHand(s) then
        local seven = { s.cards[1], s.cards[2], unpack(g.board) }
        r.scores[p] = Hands.score(seven)
      end
    end
  end
  for _, pot in ipairs(r.pots) do
    pot.winners = {}
    for _, p in ipairs(pot.seats) do
      local best = pot.winners[1]
      if not best or (r.scores[p] or 0) > (r.scores[best] or 0) then pot.winners = { p }
      elseif r.scores[p] == r.scores[best] then pot.winners[#pot.winners + 1] = p end
    end
    -- parti uguali in fiches intere; quelle che avanzano, una a testa
    -- dal primo dopo il bottone
    local n = #pot.winners
    local share = math.floor(pot.amount / n / S.CHIP) * S.CHIP
    local rest = pot.amount - share * n
    local isWinner = {}
    for _, p in ipairs(pot.winners) do isWinner[p] = true end
    for i = 1, #g.seats do
      local p = (g.button - 1 + i) % #g.seats + 1
      if isWinner[p] then
        local get = share
        if rest > 0 then get = get + S.CHIP; rest = rest - S.CHIP end
        r.wins[p] = (r.wins[p] or 0) + get
        g.seats[p].stack = g.seats[p].stack + get
      end
    end
  end

  -- chi è rimasto senza fiches esce; se escono in due, sta davanti chi
  -- aveva di più all'inizio della mano (cioè chi ha messo di più)
  local before = M.alive(g)
  for p, s in ipairs(g.seats) do if playing(s) and s.stack == 0 then r.out[#r.out + 1] = p end end
  table.sort(r.out, function(a, b)
    if g.seats[a].total ~= g.seats[b].total then return g.seats[a].total < g.seats[b].total end
    return a < b
  end)
  for i, p in ipairs(r.out) do g.seats[p].place = before - i + 1 end

  g.result, g.turn = r, nil
  g.stage = "result"
  if M.alive(g) == 1 then
    g.winner = after(g, 1, playing)
    g.seats[g.winner].place = 1
    g.stage = "over"
  end
end

-- ---------------------------------------------------------
-- Rilegge una partita salvata: nil se manca qualcosa o se le fiches
-- non tornano (file rovinato o cambiato a mano).
-- ---------------------------------------------------------
function M.restore(g)
  if type(g) ~= "table" or type(g.seats) ~= "table" or #g.seats ~= #S.SEATS then return nil end
  if type(g.rng) ~= "table" or type(g.rng.s) ~= "number" or not S.LEVELS[g.level] then return nil end
  if type(g.board) ~= "table" or type(g.hand) ~= "number" or type(g.button) ~= "number" then return nil end
  if g.stage ~= "bet" and g.stage ~= "street" and g.stage ~= "result" then return nil end
  if g.stage == "bet" and not (g.seats[g.turn] and g.seats[g.turn].cards) then return nil end
  local chips = 0
  for _, s in ipairs(g.seats) do
    if type(s) ~= "table" or type(s.stack) ~= "number" or type(s.total) ~= "number" then return nil end
    chips = chips + s.stack + (g.stage == "result" and 0 or s.total)
  end
  if chips ~= S.STACK * #S.SEATS then return nil end
  Rng.wrap(g.rng)
  return g
end

return M
