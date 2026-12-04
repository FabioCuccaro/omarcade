-- =========================================================
-- tests/hearts – prova automatica delle regole di Hearts
-- (games/hearts/logic.lua): smazzata, passaggio, regole di gioco,
-- prese, punti, luna, fine partita, e partite intere fra CPU.
-- Avvio dalla cartella della repo:  love tests/hearts
-- =========================================================
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.hearts.logic")

local function C(r, s) return { r = r, s = s } end
local H, D, Sp, Cl = 1, 2, 3, 4

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) else print("ok   " .. msg) end
  end
  local rng = love.math.newRandomGenerator(42)

  -- 1. Smazzata e passaggio
  local r = Logic.newRound(rng, 1)
  check(#r.hands[1] == 13 and #r.hands[4] == 13, "13 cards each")
  check(Logic.passShift(1) == 1 and Logic.passShift(2) == 3 and Logic.passShift(3) == 2 and Logic.passShift(4) == 0
    and Logic.passShift(5) == 1, "pass left, right, across, none")
  local picks = {}
  for p = 1, 4 do picks[p] = Logic.choosePass(r.hands[p], 2, rng) end
  local give = picks[1][1]
  Logic.applyPass(r, picks)
  local found = false
  for _, c in ipairs(r.hands[2]) do if c == give then found = true end end
  check(found and #r.hands[1] == 13, "a card passed left ends up with WEST")
  local lead = Logic.legal(r, r.turn)
  check(#lead == 1 and lead[1].s == Cl and lead[1].r == 2, "the 2 of clubs leads")

  -- 2. Regole su mani fatte a mano
  r = { n = 1, hands = { { C(5, Cl), C(9, H), C(12, Sp) }, { C(3, H), C(12, Sp) }, {}, {} }, taken = { {}, {}, {}, {} },
    heartsBroken = false, tricks = 0, gone = {} }
  r.trick = { lead = 4, cards = { { p = 4, card = C(2, Cl) } } }
  r.turn = 1
  local l = Logic.legal(r, 1)
  check(#l == 1 and l[1].s == Cl, "must follow suit")
  r.turn = 2
  l = Logic.legal(r, 2)
  check(#l == 2, "first trick with only points in hand: anything goes")
  r.hands[2] = { C(3, H), C(12, Sp), C(7, D) }
  l = Logic.legal(r, 2)
  check(#l == 1 and l[1].s == D, "first trick: no hearts and no queen of spades")
  r.tricks, r.trick = 3, { lead = 1, cards = {} }
  r.turn = 1
  l = Logic.legal(r, 1)
  check(#l == 2, "hearts cannot be led before they are broken")
  r.heartsBroken = true
  check(#Logic.legal(r, 1) == 3, "after hearts are broken they can be led")

  local trick = { cards = { { p = 1, card = C(10, D) }, { p = 2, card = C(1, Cl) }, { p = 3, card = C(1, D) }, { p = 4, card = C(12, Sp) } } }
  check(Logic.winner(trick) == 3 and Logic.trickPoints(trick) == 13, "A of diamonds wins; queen of spades = 13")

  -- 3. Luna e fine partita
  r = { taken = { {}, {}, {}, {} } }
  for rank = 1, 13 do r.taken[3][#r.taken[3] + 1] = C(rank, H) end
  r.taken[3][#r.taken[3] + 1] = C(12, Sp)
  local pts, moon = Logic.roundPoints(r)
  check(moon == 3 and pts[3] == 0 and pts[1] == 26 and pts[4] == 26, "shooting the moon: 26 to the others")
  check(Logic.gameWinner({ 40, 101, 12, 60 }) == 3 and Logic.gameWinner({ 40, 99, 12, 60 }) == nil, "game ends at 100, lowest wins")

  -- 4. Partite intere fra CPU (tutte le mosse devono essere valide)
  local games, normalWins, bad = 0, 0, 0
  for gNo = 1, 30 do
    local totals = { 0, 0, 0, 0 }
    local n = 0
    repeat
      n = n + 1
      r = Logic.newRound(rng, n)
      local pk = {}
      for p = 1, 4 do pk[p] = Logic.choosePass(r.hands[p], 2, rng) end
      Logic.applyPass(r, pk)
      while not Logic.over(r) do
        local p = r.turn
        -- il giocatore 1 è NORMAL, gli altri EASY
        local c = Logic.choosePlay(r, p, p == 1 and 2 or 1, rng)
        local res = Logic.play(r, p, c)
        if not res then bad = bad + 1 break end
        if res.done then Logic.collect(r) end
      end
      local p = Logic.roundPoints(r)
      local sum = p[1] + p[2] + p[3] + p[4]
      if sum ~= 26 and sum ~= 78 then bad = bad + 1 end
      for q = 1, 4 do totals[q] = totals[q] + p[q] end
    until Logic.gameWinner(totals) or n > 60
    games = games + 1
    if Logic.gameWinner(totals) == 1 then normalWins = normalWins + 1 end
  end
  check(bad == 0, "30 games: every card legal, 26 points per hand")
  print(string.format("     NORMAL won %d of %d games against three EASY players", normalWins, games))
  check(normalWins >= 12, "NORMAL beats EASY clearly more than 1 in 4")

  print(ok and "ALL TESTS PASSED" or "SOME TESTS FAILED")
  love.event.quit(ok and 0 or 1)
end
