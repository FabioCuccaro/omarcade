-- =========================================================
-- games/memory/logic.lua – le regole di MEMORY
-- Carte coperte: se ne girano due per turno, due uguali restano
-- scoperte. Niente love.* qui: si prova nei test (tests/memory).
--
-- Le coppie vengono da un mazzo vero di 52 carte: due carte fanno
-- coppia se hanno lo stesso NUMERO e lo stesso COLORE (7 di cuori e
-- 7 di quadri). Così il mazzo ha 26 coppie. Fino a 13 coppie usiamo
-- numeri tutti diversi; oltre, qualche numero c'è in tutti e due i
-- colori e bisogna guardare anche il seme.
-- =========================================================

local M = {}

-- Semi come in core/cards.lua: 1 cuori, 2 quadri, 3 picche, 4 fiori
function M.key(c) return c.r * 2 + (c.s <= 2 and 0 or 1) end
function M.isPair(a, b) return M.key(a) == M.key(b) end

local function shuffle(t, random)
  for i = #t, 2, -1 do
    local j = random(i)
    t[i], t[j] = t[j], t[i]
  end
  return t
end

-- Le carte di una partita (random(n) -> 1..n, es. love.math.random)
function M.deal(pairsCount, random)
  local kinds = {}
  local function add(count)
    local ranks = {}
    for r = 1, 13 do ranks[r] = r end
    shuffle(ranks, random)
    for i = 1, count do
      local r = ranks[i]
      local red = random(2) == 1
      if kinds[r * 2 + (red and 0 or 1)] then red = not red end
      kinds[r * 2 + (red and 0 or 1)] = { r = r, red = red }
    end
  end
  add(math.min(13, pairsCount))
  if pairsCount > 13 then add(pairsCount - 13) end
  local cards = {}
  for k = 2, 27 do   -- in ordine di chiave: stesso caso, stessa partita
    local kind = kinds[k]
    if kind then
      cards[#cards + 1] = { r = kind.r, s = kind.red and 1 or 3 }
      cards[#cards + 1] = { r = kind.r, s = kind.red and 2 or 4 }
    end
  end
  return shuffle(cards, random)
end

-- ---------------------------------------------------------
-- La partita.
--   open  = carte girate in questo turno (0, 1 o 2 posizioni)
--   owner = owner[i] = chi ha preso la carta i (1 o 2), o nil
-- ---------------------------------------------------------
function M.new(pairsCount, players, random)
  return { cards = M.deal(pairsCount, random), open = {}, owner = {}, players = players or 1,
           turn = 1, score = { 0, 0 }, tries = 0, left = pairsCount }
end

function M.canFlip(g, i)
  return g.cards[i] ~= nil and not g.owner[i] and #g.open < 2 and g.open[1] ~= i
end

-- Gira la carta i. Restituisce "first", "match", "miss" o nil.
function M.flip(g, i)
  if not M.canFlip(g, i) then return nil end
  g.open[#g.open + 1] = i
  if #g.open == 1 then return "first" end
  g.tries = g.tries + 1
  local a, b = g.open[1], g.open[2]
  if M.isPair(g.cards[a], g.cards[b]) then
    g.owner[a], g.owner[b] = g.turn, g.turn
    g.score[g.turn] = g.score[g.turn] + 1
    g.left = g.left - 1
    g.open = {}
    return "match"            -- chi fa coppia gioca ancora
  end
  return "miss"
end

-- Dopo un errore: ricopre le due carte e passa il turno
function M.cover(g)
  if #g.open < 2 then return false end
  g.open = {}
  if g.players == 2 then g.turn = 3 - g.turn end
  return true
end

function M.over(g) return g.left == 0 end

-- 1, 2, 0 = pari, nil = non finita
function M.winner(g)
  if not M.over(g) then return nil end
  if g.score[1] == g.score[2] then return 0 end
  return g.score[1] > g.score[2] and 1 or 2
end

-- ---------------------------------------------------------
-- La memoria del computer: sa SOLO le carte che ha visto girare.
--   recall = quanto spesso una carta vista gli resta in mente (0..1)
--   slip   = quanto spesso, a ogni turno, ne dimentica una
-- ---------------------------------------------------------
function M.newMind(recall, slip) return { seen = {}, recall = recall, slip = slip or 0 } end

function M.watch(mind, g, i, rnd)
  if mind.seen[i] or rnd() < mind.recall then mind.seen[i] = M.key(g.cards[i]) end
end

-- Una carta a caso tra quelle ricordate svanisce (una volta per turno)
function M.fade(mind, g, rnd)
  if rnd() >= mind.slip then return end
  local known = {}
  for i = 1, #g.cards do if mind.seen[i] and not g.owner[i] then known[#known + 1] = i end end
  if #known > 0 then mind.seen[known[math.floor(rnd() * #known) + 1]] = nil end
end

-- Quale carta girare adesso
function M.choose(mind, g, rnd)
  local function free(i) return not g.owner[i] and g.open[1] ~= i end
  local first = g.open[1]
  if first then
    -- la prima è girata: ne ricordo la gemella?
    local k = M.key(g.cards[first])
    for i = 1, #g.cards do if free(i) and mind.seen[i] == k then return i end end
  else
    -- conosco già una coppia intera?
    local byKey = {}
    for i = 1, #g.cards do
      local k = free(i) and mind.seen[i]
      if k then
        if byKey[k] then return byKey[k] end
        byKey[k] = i
      end
    end
  end
  -- altrimenti una carta mai vista; se non ce ne sono, una qualsiasi
  local new, any = {}, {}
  for i = 1, #g.cards do
    if free(i) then
      any[#any + 1] = i
      if not mind.seen[i] then new[#new + 1] = i end
    end
  end
  local list = #new > 0 and new or any
  return list[math.floor(rnd() * #list) + 1]
end

return M
