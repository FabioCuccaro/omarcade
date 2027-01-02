-- =========================================================
-- games/crazyeights/logic.lua – Crazy Eights (4 giocatori)
--   5 carte a testa. Si scarta una carta dello stesso seme o numero
--   di quella in cima; l'8 va sempre e sceglie il seme. Se non si può,
--   si pesca finché si può (mazzo finito e niente da girare: si passa).
--   Chi resta senza carte prende i punti rimasti agli altri
--   (8 = 50, figure e 10 = 10, A = 1). Si arriva a 100.
--   giocatori: 1 tu, 2 ovest, 3 nord, 4 est.
-- Niente love.* qui dentro (tests/crazyeights).
-- =========================================================
local M = {}
M.END = 100
M.NAMES = { "YOU", "WEST", "NORTH", "EAST" }

function M.points(c)
  if c.r == 8 then return 50 end
  return math.min(10, c.r)
end

function M.sort(hand)
  table.sort(hand, function(a, b) if a.s ~= b.s then return a.s < b.s end return a.r < b.r end)
end

function M.newRound(n, shuffle)
  local d = {}
  for s = 1, 4 do for r = 1, 13 do d[#d + 1] = { r = r, s = s, k = n * 100 + #d + 1 } end end
  shuffle(d)
  local g = { hands = { {}, {}, {}, {} }, stock = d, pile = {}, turn = (n - 1) % 4 + 1, passes = 0, shuffle = shuffle }
  for _ = 1, 5 do for p = 1, 4 do g.hands[p][#g.hands[p] + 1] = table.remove(d) end end
  for p = 1, 4 do M.sort(g.hands[p]) end
  -- la prima carta scoperta non è un 8
  local i = #d
  while d[i].r == 8 do i = i - 1 end
  g.pile[1] = table.remove(d, i)
  g.suit = g.pile[1].s
  return g
end

function M.top(g) return g.pile[#g.pile] end

function M.fits(g, c) return c.r == 8 or c.s == g.suit or c.r == M.top(g).r end

function M.canPlay(g, p)
  for _, c in ipairs(g.hands[p]) do if M.fits(g, c) then return true end end
  return false
end

local function nextTurn(g) g.turn = g.turn % 4 + 1 end

-- p gioca la carta i-esima; con un 8 serve suit
function M.play(g, p, i, suit)
  local c = g.hands[p][i]
  if g.winner or g.turn ~= p or not c or not M.fits(g, c) then return false end
  if c.r == 8 and not suit then return false end
  table.remove(g.hands[p], i)
  g.pile[#g.pile + 1] = c
  g.suit = c.r == 8 and suit or c.s
  g.passes = 0
  if #g.hands[p] == 0 then
    g.winner = p
    local sum = 0
    for q = 1, 4 do for _, x in ipairs(g.hands[q]) do sum = sum + M.points(x) end end
    g.gain = sum
  else
    nextTurn(g)
  end
  return true
end

-- Pesca una carta (solo se non si può giocare). "draw", "pass" o nil
function M.draw(g, p)
  if g.winner or g.turn ~= p or M.canPlay(g, p) then return nil end
  if #g.stock == 0 and #g.pile > 1 then
    local top = table.remove(g.pile)
    g.stock, g.pile = g.pile, { top }
    g.shuffle(g.stock)
  end
  if #g.stock > 0 then
    g.hands[p][#g.hands[p] + 1] = table.remove(g.stock)
    M.sort(g.hands[p])
    return "draw"
  end
  nextTurn(g)
  g.passes = g.passes + 1
  -- tutti fermi: la mano finisce senza punti
  if g.passes >= 4 then g.winner, g.gain = 0, 0 end
  return "pass"
end

-- La mossa del computer: indice e seme, o nil (deve pescare)
-- level 1 = a caso; 2 = tiene gli 8 e resta sul seme in cui è lungo
function M.choose(g, p, level, random)
  local hand = g.hands[p]
  local count = { 0, 0, 0, 0 }
  for _, c in ipairs(hand) do if c.r ~= 8 then count[c.s] = count[c.s] + 1 end end
  local longest = 1
  for s = 2, 4 do if count[s] > count[longest] then longest = s end end
  local list = {}
  for i, c in ipairs(hand) do if M.fits(g, c) then list[#list + 1] = i end end
  if #list == 0 then return nil end
  if level == 1 then return list[random(#list)], random(4) end
  local best, bestV
  for _, i in ipairs(list) do
    local c = hand[i]
    local v = c.r == 8 and (#hand <= 2 and 100 or -100) or count[c.s] * 10 + M.points(c)
    if not bestV or v > bestV then best, bestV = i, v end
  end
  return best, longest
end

return M
