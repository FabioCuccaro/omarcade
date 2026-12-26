-- =========================================================
-- tests/holdem – prova automatica di Hold'em: il valore delle mani,
-- i giri di puntate, i piatti a parte, l'uscita dal torneo, il
-- salvataggio, e tornei interi fra CPU.
--   love tests/holdem               dalla cartella della repo
--   love tests/holdem --sim 200     confronta i livelli del computer
--   love tests/holdem --sim 200 3 2 solo un PRO contro quattro NORMAL
-- =========================================================
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Hands  = require("games.holdem.hands")
local Logic  = require("games.holdem.logic")
local Ai     = require("games.holdem.ai")
local S      = require("games.holdem.settings")
local Rng    = require("core.rng")
local Serial = require("core.serial")

-- cards("AS KH 10D") -> tre carte
local SUITS = { H = 1, D = 2, S = 3, C = 4 }
local RANKS = { A = 1, J = 11, Q = 12, K = 13 }
local function cards(text)
  local out = {}
  for r, s in text:gmatch("(%w-)([HDSC])%f[%s%z]") do
    out[#out + 1] = { r = RANKS[r] or tonumber(r), s = SUITS[s] }
  end
  return out
end
local function score(t) return Hands.score(cards(t)) end

-- Un tavolo con le fiches scelte (0 = già fuori)
local function sit(stacks, button)
  local g = Logic.newGame(5, 2)
  for p, s in ipairs(g.seats) do
    s.stack = stacks[p] or 0
    if s.stack == 0 then s.place = 5 end
  end
  g.button = button
  Logic.startHand(g)
  return g
end

local TOTAL = S.STACK * #S.SEATS
local function chips(g)
  local t = 0
  for _, s in ipairs(g.seats) do t = t + s.stack + ((g.stage == "result" or g.stage == "over") and 0 or s.total) end
  return t
end

-- Gioca un torneo; who(p) = livello di quel posto. Conta gli errori.
local function tournament(seed, who, random)
  local g = Logic.newGame(seed, 2)
  local bad, steps = 0, 0
  local stats = { sidepots = 0, splits = 0, showdowns = 0 }
  local rnd = Rng.new(seed + 99)
  Logic.startHand(g)
  while g.stage ~= "over" and steps < 60000 do
    steps = steps + 1
    if g.stage == "bet" then
      if random then
        local o = Logic.options(g)
        local x = rnd:next()
        local ok
        if x < 0.2 then ok = Logic.act(g, "fold")
        elseif x < 0.75 or not o.raise then ok = Logic.act(g, "call")
        else
          local a = x < 0.8 and o.max or o.min + S.CHIP * rnd:int(0, math.floor((o.max - o.min) / S.CHIP / 4))
          ok = Logic.act(g, "raise", a)
        end
        if not ok then bad = bad + 1 break end
      else
        local what, amount = Ai.choose(g, g.turn, who(g.turn))
        if not Logic.act(g, what, amount) then bad = bad + 1 break end
      end
    elseif g.stage == "street" then Logic.advance(g)
    else
      if #g.result.pots > 1 then stats.sidepots = stats.sidepots + 1 end
      if g.result.showdown then stats.showdowns = stats.showdowns + 1 end
      for _, p in ipairs(g.result.pots) do if #p.winners > 1 then stats.splits = stats.splits + 1 break end end
      Logic.startHand(g)
    end
    if chips(g) ~= TOTAL then bad = bad + 1 end
    for _, s in ipairs(g.seats) do if s.stack < 0 or s.stack % S.CHIP ~= 0 then bad = bad + 1 end end
  end
  if g.stage ~= "over" then bad = bad + 1 end
  return g, bad, stats
end

function love.load(args)
  -- Confronto tra livelli: un posto a un livello, quattro all'altro
  if args[1] == "--sim" then
    local n = tonumber(args[2]) or 100
    local pairs2 = { { 2, 1 }, { 3, 2 }, { 3, 1 } }
    if args[3] then pairs2 = { { tonumber(args[3]), tonumber(args[4]) } } end
    for _, pair in ipairs(pairs2) do
      local wins, hands = 0, 0
      for i = 1, n do
        -- il posto forte gira, così il carattere e la posizione non contano
        local seat = i % 5 + 1
        local g = tournament(i * 7919, function(p) return p == seat and pair[1] or pair[2] end)
        if g.winner == seat then wins = wins + 1 end
        hands = hands + g.hand
      end
      print(string.format("one %s against four %s: wins %.0f%% (20%% = no better), %.0f hands per game",
        S.LEVELS[pair[1]].name, S.LEVELS[pair[2]].name, 100 * wins / n, hands / n))
    end
    love.event.quit(0)
    return
  end

  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) else print("ok   " .. msg) end
  end

  -- 1. Il valore delle mani, dalla più bassa alla più alta
  local order = {
    { "HIGH CARD",       "7H 5D 4S 3C 2H" },
    { "HIGH CARD",       "AH KD QS JC 9H" },
    { "PAIR",            "2H 2D 5S 4C 3H" },
    { "PAIR",            "AH AD 5S 4C 3H" },
    { "TWO PAIR",        "3H 3D 2S 2C 4H" },
    { "TWO PAIR",        "AH AD 2S 2C 3H" },
    { "TWO PAIR",        "AH AD 3S 3C 2H" },
    { "THREE OF A KIND", "2H 2D 2S 4C 3H" },
    { "STRAIGHT",        "AH 2D 3S 4C 5H" },
    { "STRAIGHT",        "2H 3D 4S 5C 6H" },
    { "STRAIGHT",        "10H JD QS KC AH" },
    { "FLUSH",           "2H 3H 4H 5H 7H" },
    { "FULL HOUSE",      "2H 2D 2S AC AH" },
    { "FULL HOUSE",      "3H 3D 3S 2C 2H" },
    { "FOUR OF A KIND",  "2H 2D 2S 2C 3H" },
    { "STRAIGHT FLUSH",  "AH 2H 3H 4H 5H" },
    { "STRAIGHT FLUSH",  "9S 10S JS QS KS" },
    { "ROYAL FLUSH",     "10S JS QS KS AS" },
  }
  local good, last = true, -1
  for _, h in ipairs(order) do
    local v = score(h[2])
    if v <= last or Hands.name(v) ~= h[1] then good = false; print("     wrong: " .. h[2] .. " = " .. Hands.name(v)) end
    last = v
  end
  check(good, "18 hands in the right order, with the right name")
  check(score("AH KD 9S 9C 4H 3D 2S") == score("AS KC 9H 9D 4C 2D 3H"), "same five best cards: a tie")
  check(score("AH AD KS KC QH QD 2S") > score("AH AD KS KC JH JD 2S"), "three pairs: the third one is the kicker")
  check(Hands.name(score("KH KD KS 4C 4H 4D 2S")) == "FULL HOUSE", "two threes of a kind make a full house")
  check(Hands.name(score("AH 2H 3H 4H 5D 9H KS")) == "FLUSH", "a flush beats the straight in the same seven cards")
  check(Hands.detail(score("KH KD KS 4C 4H")) == "KINGS FULL OF 4S" and Hands.detail(score("7H 5D 4S 3C 2H")) == "7 HIGH"
    and Hands.detail(score("AH AD 3S 3C 2H")) == "ACES AND 3S", "hand descriptions")
  local five = Hands.best(cards("KH 2D KS 4C 4H 9D 7S"))
  check(#five == 5 and Hands.score(five) == score("KH 2D KS 4C 4H 9D 7S"), "best five out of seven")
  check(Hands.preflop({ r = 1, s = 1 }, { r = 1, s = 2 }) == 1 and Hands.preflop({ r = 7, s = 1 }, { r = 2, s = 2 }) < 0.1
    and Hands.preflop({ r = 1, s = 1 }, { r = 13, s = 1 }) > Hands.preflop({ r = 1, s = 1 }, { r = 13, s = 2 }), "starting hands ranked")
  -- valori noti: AA contro una mano a caso 85%, 72 di semi diversi 35%
  local aa = Hands.equity(cards("AH AS"), {}, 1, 4000, Rng.new(3))
  local low = Hands.equity(cards("7H 2S"), {}, 1, 4000, Rng.new(3))
  check(math.abs(aa - 0.852) < 0.03 and math.abs(low - 0.346) < 0.03,
    string.format("odds against a random hand: AA %.0f%%, 72 %.0f%%", aa * 100, low * 100))

  -- 2. Bui, ordine di gioco, giri di puntate
  local g = sit({ 1000, 1000, 1000, 1000, 1000 }, 5)   -- il bottone passa a 1
  check(g.button == 1 and g.small == 2 and g.big == 3 and g.turn == 4, "blinds after the button, the next one speaks first")
  check(Logic.pot(g) == 30 and Logic.options(g).call == 20 and Logic.options(g).min == 40, "call 20, raise at least to 40")
  Logic.act(g, "fold"); Logic.act(g, "fold"); Logic.act(g, "fold"); Logic.act(g, "call")
  check(g.stage == "bet" and g.turn == 3 and Logic.options(g).call == 0 and Logic.options(g).raise, "the big blind can still raise")
  Logic.act(g, "call")
  check(g.stage == "street", "everybody even: the round is over")
  Logic.advance(g)
  check(#g.board == 3 and g.turn == 2, "three cards on the flop, first after the button speaks")
  Logic.act(g, "raise", 50)
  check(not Logic.act(g, "raise", 80) and not Logic.act(g, "raise", 105), "a raise too small or in broken chips is refused")
  Logic.act(g, "fold")
  check(g.stage == "result" and not g.result.showdown and g.result.wins[2] == 40 and g.result.back.amount == 50
    and g.seats[2].stack == 1020, "all fold: pot won without showing, uncalled bet returned")

  g = sit({ 1000, 1000 }, 1)
  check(g.button == 2 and g.small == 2 and g.big == 1 and g.turn == 2, "heads-up: the button is the small blind and speaks first")
  Logic.act(g, "call"); Logic.act(g, "call"); Logic.advance(g)
  check(g.turn == 1, "heads-up: after the flop the button speaks last")

  g = sit({ 1000, 1000, 1000 }, 1)
  Logic.act(g, "call"); Logic.act(g, "call"); Logic.act(g, "call"); Logic.advance(g)
  local quitter = g.turn
  Logic.act(g, "fold")
  local asked = false
  while g.stage == "bet" or g.stage == "street" do
    if g.stage == "bet" then asked = asked or g.turn == quitter; Logic.act(g, "call") else Logic.advance(g) end
  end
  check(not asked and not g.result.scores[quitter], "a fold with a free check still ends the hand for that player")

  -- 3. ALL IN più basso di un rilancio: non riapre le puntate
  g = sit({ 1000, 1000, 1000, 1000, 130 }, 1)          -- bottone 2, bui 3 e 4, parla 5
  g.turn = 1; g.seats[5].acted = true                  -- facciamo aprire il posto 1
  Logic.act(g, "raise", 100)
  Logic.act(g, "fold"); Logic.act(g, "call"); Logic.act(g, "fold")
  g.seats[5].acted = nil
  check(g.turn == 5 and Logic.act(g, "raise", 130), "a short all-in is allowed")
  check(g.turn == 1 and Logic.options(g).call == 30 and not Logic.options(g).raise, "...but who already spoke can only call or fold")

  -- 4. Piatti a parte e pareggi
  g = sit({ 100, 300, 600, 600 }, 4)
  g.seats[1].cards, g.seats[2].cards = cards("AH AD"), cards("KH KD")
  g.seats[3].cards, g.seats[4].cards = cards("QH QD"), cards("2C 7D")
  while g.stage == "bet" do
    local o = Logic.options(g)
    if g.turn == 4 then Logic.act(g, "fold") elseif o.raise then Logic.act(g, "raise", o.max) else Logic.act(g, "call") end
  end
  check(Logic.allIn(g), "all in: the cards are shown at once")
  g.deck = cards("5S 3C 9H 8S 4C")
  while g.stage == "street" do Logic.advance(g) end
  local r = g.result
  check(#r.pots == 2 and r.wins[1] == 300 and r.wins[2] == 400 and g.seats[3].stack == 300 and not r.back,
    "main pot to the short stack, side pot to the second best hand")

  g = sit({ 500, 500, 500 }, 3)                        -- bottone 1
  g.seats[1].cards, g.seats[2].cards, g.seats[3].cards = cards("AH 2D"), cards("AD 3C"), cards("4H 5H")
  g.deck = cards("KS QS 9S KD 9D")
  Logic.act(g, "call"); Logic.act(g, "fold"); Logic.act(g, "call")   -- 1 vede, 2 (piccolo buio) passa
  while g.stage ~= "result" do if g.stage == "bet" then Logic.act(g, "call") else Logic.advance(g) end end
  check(g.result.wins[1] == 50 and not g.result.wins[3], "folded chips stay in the pot")
  g = sit({ 500, 500, 500 }, 3)
  g.seats[1].cards, g.seats[2].cards, g.seats[3].cards = cards("AH 2D"), cards("4C 3C"), cards("AC 5H")
  g.deck = cards("KS QS 9S KD 9D")
  Logic.act(g, "call"); Logic.act(g, "fold"); Logic.act(g, "call")
  while g.stage ~= "result" do if g.stage == "bet" then Logic.act(g, "call") else Logic.advance(g) end end
  check(g.result.wins[3] == 30 and g.result.wins[1] == 20, "a tie splits the pot; the odd chip goes left of the button")

  -- 5. Uscita dal torneo: in due nella stessa mano, conta chi aveva di più
  g = sit({ 100, 200, 600 }, 3)
  g.seats[1].cards, g.seats[2].cards, g.seats[3].cards = cards("KH KD"), cards("QH QD"), cards("AH AD")
  while g.stage == "bet" do
    local o = Logic.options(g)
    if o.raise then Logic.act(g, "raise", o.max) else Logic.act(g, "call") end
  end
  g.deck = cards("5S 3C 9H 8S 4C")
  while g.stage == "street" do Logic.advance(g) end
  check(g.stage == "over" and g.winner == 3 and g.seats[2].place == 2 and g.seats[1].place == 3, "two out in one hand: the bigger stack ranks higher")

  -- 6. Tornei a caso: le fiches non si creano e non si perdono
  local bad, side, split = 0, 0, 0
  for i = 1, 150 do
    local _, b, st = tournament(i, nil, true)
    bad, side, split = bad + b, side + st.sidepots, split + st.splits
  end
  check(bad == 0 and side > 20 and split > 5,
    string.format("150 random tournaments: chips always add up (%d side pots, %d split pots)", side, split))

  -- 7. Il computer: mosse valide, e non sbircia
  bad = 0
  for i = 1, 6 do
    local _, b = tournament(i * 31, function(p) return (p + i) % 3 + 1 end)
    bad = bad + b
  end
  check(bad == 0, "6 tournaments between CPUs of mixed levels: every move legal")
  local peeks, seen = 0, 0
  for i = 1, 60 do
    local a = Logic.newGame(i, i % 3 + 1)
    Logic.startHand(a)
    for _ = 1, i % 14 do
      if a.stage == "bet" then Logic.act(a, "call") elseif a.stage == "street" then Logic.advance(a) end
    end
    if a.stage == "bet" then
      seen = seen + 1
      local b = Logic.restore(Serial.decode(Serial.encode(a)))
      -- stessa situazione, altre carte coperte e un altro mazzo
      for p, s in ipairs(b.seats) do if p ~= b.turn and s.cards then s.cards = { table.remove(b.deck, 1), table.remove(b.deck, 1) } end end
      local w1, a1 = Ai.choose(a)
      local w2, a2 = Ai.choose(b)
      if w1 ~= w2 or a1 ~= a2 then peeks = peeks + 1 end
    end
  end
  check(peeks == 0 and seen > 30, "the computer never looks at the other cards (" .. seen .. " situations)")

  -- 8. Salvataggio: si riprende identici, e un file rovinato si rifiuta
  local a = Logic.newGame(77, 3)
  Logic.startHand(a)
  for _ = 1, 5 do if a.stage == "bet" then Logic.act(a, Ai.choose(a)) elseif a.stage == "street" then Logic.advance(a) end end
  local text = Serial.encode(a)
  local b = Logic.restore(Serial.decode(text))
  local same = b ~= nil
  for _ = 1, 60 do
    for _, x in ipairs({ a, b }) do
      if x.stage == "bet" then Logic.act(x, Ai.choose(x)) elseif x.stage == "street" then Logic.advance(x)
      elseif x.stage == "result" then Logic.startHand(x) end
    end
    if a.stage ~= b.stage or a.turn ~= b.turn or Logic.pot(a) ~= Logic.pot(b) then same = false end
  end
  check(same, "a saved game goes on exactly the same")
  local cheat = Serial.decode(text)
  cheat.seats[1].stack = cheat.seats[1].stack + 5000
  check(Logic.restore(cheat) == nil and Logic.restore(nil) == nil and Logic.restore({}) == nil, "a damaged save is refused")

  print(ok and "ALL TESTS PASSED" or "SOME TESTS FAILED")
  love.event.quit(ok and 0 or 1)
end
