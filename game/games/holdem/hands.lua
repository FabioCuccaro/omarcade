-- =========================================================
-- games/holdem/hands.lua – quanto vale una mano di poker
--
--   Hands.score(carte)  da 5 a 7 carte -> un numero solo: più alto
--                       = mano migliore, uguale = pareggio
--   Hands.name(score)   "FULL HOUSE", "TWO PAIR"...
--   Hands.detail(score) "KINGS FULL OF 4S", "ACE HIGH"...
--   Hands.best(carte)   le 5 carte che fanno quel punteggio
--
-- Il punteggio è un numero in base 15: prima cifra la categoria (0
-- carta alta ... 8 scala colore), poi fino a 5 valori in ordine di
-- importanza (per la doppia coppia: coppia alta, coppia bassa, quinta
-- carta). Così il confronto tra due mani è un semplice ">".
-- Una carta è { r = 1..13, s = 1..4 } (core/cards.lua): l'asso vale 14,
-- e 1 solo nella scala A 2 3 4 5.
-- =========================================================
local M = {}

M.NAMES = { [0] = "HIGH CARD", "PAIR", "TWO PAIR", "THREE OF A KIND", "STRAIGHT",
  "FLUSH", "FULL HOUSE", "FOUR OF A KIND", "STRAIGHT FLUSH" }

local BASE = 15
local TOP = BASE ^ 5

local function pack(cat, a, b, c, d, e)
  return ((((cat * BASE + a) * BASE + (b or 0)) * BASE + (c or 0)) * BASE + (d or 0)) * BASE + (e or 0)
end

-- La carta più alta di una scala nella tabella has[valore], o nil
local function straight(has)
  local run = 0
  for v = 14, 2, -1 do
    if has[v] then
      run = run + 1
      if run == 5 then return v + 4 end
    else
      run = 0
    end
  end
  if run == 4 and has[14] then return 5 end   -- 5 4 3 2 A
  return nil
end

-- Tabelle riusate a ogni chiamata: score() gira migliaia di volte
-- quando il computer stima le probabilità
local count, suits = {}, {}
local top = {}

function M.score(cards)
  for v = 2, 14 do count[v] = nil end
  suits[1], suits[2], suits[3], suits[4] = 0, 0, 0, 0
  for i = 1, #cards do
    local c = cards[i]
    local v = c.r == 1 and 14 or c.r
    count[v] = (count[v] or 0) + 1
    suits[c.s] = suits[c.s] + 1
  end

  for s = 1, 4 do
    if suits[s] >= 5 then
      local has = {}
      for i = 1, #cards do
        local c = cards[i]
        if c.s == s then has[c.r == 1 and 14 or c.r] = true end
      end
      local high = straight(has)
      if high then return pack(8, high) end
      -- con 7 carte un colore esclude poker e full: ha già 5 valori
      -- diversi, e con un full ce ne sono al massimo 4
      local n = 0
      for v = 14, 2, -1 do
        if has[v] then n = n + 1; top[n] = v if n == 5 then break end end
      end
      return pack(5, top[1], top[2], top[3], top[4], top[5])
    end
  end

  local four, three, pair1, pair2
  for v = 14, 2, -1 do
    local n = count[v]
    if n == 4 then four = four or v
    elseif n == 3 and not three then three = v
    elseif n and n >= 2 then
      if not pair1 then pair1 = v elseif not pair2 then pair2 = v end
    end
  end
  -- i valori più alti, saltando quelli già usati
  local function kick(k, x, y)
    local n = 0
    top[1], top[2], top[3], top[4], top[5] = 0, 0, 0, 0, 0
    for v = 14, 2, -1 do
      if count[v] and v ~= x and v ~= y then
        n = n + 1
        top[n] = v
        if n == k then return end
      end
    end
  end

  if four then kick(1, four); return pack(7, four, top[1]) end
  if three and pair1 then return pack(6, three, pair1) end
  local high = straight(count)
  if high then return pack(4, high) end
  if three then kick(2, three); return pack(3, three, top[1], top[2]) end
  if pair2 then kick(1, pair1, pair2); return pack(2, pair1, pair2, top[1]) end
  if pair1 then kick(3, pair1); return pack(1, pair1, top[1], top[2], top[3]) end
  kick(5)
  return pack(0, top[1], top[2], top[3], top[4], top[5])
end

function M.category(score) return math.floor(score / TOP) end

local function digit(score, i) return math.floor(score / BASE ^ (5 - i)) % BASE end

function M.name(score)
  if M.category(score) == 8 and digit(score, 1) == 14 then return "ROYAL FLUSH" end
  return M.NAMES[M.category(score)]
end

local ONE = { "ACE", "2", "3", "4", "5", "6", "7", "8", "9", "10", "JACK", "QUEEN", "KING", "ACE" }
local function many(v) return ONE[v] .. "S" end

function M.detail(score)
  local cat, a, b = M.category(score), digit(score, 1), digit(score, 2)
  if cat == 1 or cat == 3 or cat == 7 then return many(a) end
  if cat == 2 then return many(a) .. " AND " .. many(b) end
  if cat == 6 then return many(a) .. " FULL OF " .. many(b) end
  if cat == 8 and a == 14 then return "THE BEST HAND" end
  return ONE[a] .. " HIGH"
end

-- Le 5 carte che contano (per metterle in evidenza): si prova a
-- toglierne una o due finché il punteggio resta lo stesso.
function M.best(cards)
  local target = M.score(cards)
  local list = { unpack(cards) }
  while #list > 5 do
    local found = false
    for i = #list, 1, -1 do
      local c = table.remove(list, i)
      if M.score(list) == target then found = true break end
      table.insert(list, i, c)
    end
    if not found then break end
  end
  return list, target
end

-- ---------------------------------------------------------
-- Le due carte in mano, prima delle carte comuni: un voto da 0 a 1 =
-- quale parte di TUTTE le mani possibili è peggiore (AA = 1, 72 = 0).
-- Il voto di partenza è la formula di Bill Chen, messa poi in fila.
-- ---------------------------------------------------------
local function chen(hi, lo, suited)
  local base = ({ [14] = 10, [13] = 8, [12] = 7, [11] = 6 })[hi] or hi / 2
  if hi == lo then return math.max(5, base * 2) + hi / 100 end
  local gap = hi - lo - 1
  local p = base + (suited and 2 or 0) - (({ [0] = 0, 1, 2, 4 })[gap] or 5)
  if gap <= 1 and hi < 12 then p = p + 1 end
  return p + hi / 100 + lo / 1000
end

local percent = {}
do
  local all, total = {}, 0
  for hi = 2, 14 do
    for lo = 2, hi do
      for suited = 0, 1 do
        if not (hi == lo and suited == 1) then
          local n = hi == lo and 6 or (suited == 1 and 4 or 12)
          all[#all + 1] = { key = hi * 100 + lo * 2 + suited, v = chen(hi, lo, suited == 1), n = n }
          total = total + n
        end
      end
    end
  end
  table.sort(all, function(a, b) if a.v ~= b.v then return a.v < b.v end return a.key < b.key end)
  local below = 0
  for _, h in ipairs(all) do
    percent[h.key] = below / (total - 6)   -- 6 = gli AA, che così valgono 1
    below = below + h.n
  end
end

function M.preflop(a, b)
  local x, y = a.r == 1 and 14 or a.r, b.r == 1 and 14 or b.r
  if x < y then x, y = y, x end
  return percent[x * 100 + y * 2 + ((a.s == b.s and x ~= y) and 1 or 0)]
end

-- ---------------------------------------------------------
-- La probabilità di vincere, stimata giocando n mani a caso (metodo
-- Monte Carlo): le carte che non si vedono si pescano ogni volta.
--   own = le mie 2 carte, board = le comuni (0..5), foes = avversari
--   rng = core/rng.lua, floor = (facoltativo) quanto sono buone almeno
--   le mani degli avversari, 0..1: chi ha rilanciato non ha due carte
--   qualsiasi
-- Un pareggio in k vale 1/k.
-- ---------------------------------------------------------
function M.equity(own, board, foes, n, rng, floor)
  local seen = {}
  for _, c in ipairs(own) do seen[c.s * 16 + c.r] = true end
  for _, c in ipairs(board) do seen[c.s * 16 + c.r] = true end
  local deck = {}
  for s = 1, 4 do
    for r = 1, 13 do if not seen[s * 16 + r] then deck[#deck + 1] = { r = r, s = s } end end
  end
  local size = #deck
  local mine, his = { own[1], own[2] }, {}
  for i, c in ipairs(board) do mine[2 + i], his[2 + i] = c, c end
  local missing = 5 - #board
  local used
  local function pick()   -- pesca senza ripetizioni: scambia con la testa
    used = used + 1
    local j = rng:int(used, size)
    deck[used], deck[j] = deck[j], deck[used]
    return deck[used]
  end
  local won = 0
  for _ = 1, n do
    used = 0
    for i = 1, missing do
      local c = pick()
      mine[2 + #board + i], his[2 + #board + i] = c, c
    end
    local me, ties, lost = M.score(mine), 1, false
    for f = 1, foes do
      his[1], his[2] = pick(), pick()
      local tries = 0
      while floor and floor[f] and tries < 6 and M.preflop(his[1], his[2]) < floor[f] do
        used = used - 2
        his[1], his[2] = pick(), pick()
        tries = tries + 1
      end
      local h = M.score(his)
      if h > me then lost = true break end
      if h == me then ties = ties + 1 end
    end
    if not lost then won = won + 1 / ties end
  end
  return won / n
end

return M
