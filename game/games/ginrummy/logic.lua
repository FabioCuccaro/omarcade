-- =========================================================
-- games/ginrummy/logic.lua – Gin Rummy in due (tu contro il computer)
--   10 carte a testa. A turno si pesca (mazzo o scarto) e si scarta.
--   Combinazioni: 3-4 carte uguali, o 3+ in fila dello stesso seme
--   (A basso). Le carte fuori valgono punti morti (A 1, figure 10).
--   Con 10 o meno si può "bussare": l'altro attacca le sue carte alle
--   combinazioni (non se è GIN, zero punti morti).
--   GIN = 25 + i punti dell'altro; se chi risponde ha meno o uguale
--   è UNDERCUT: 25 + la differenza. Si arriva a 100.
--   giocatori: 1 tu, 2 computer.
-- Niente love.* qui dentro (tests/ginrummy).
-- =========================================================
local M = {}
M.END, M.BONUS, M.KNOCK = 100, 25, 10

function M.value(c) return math.min(10, c.r) end

-- Tutte le combinazioni della mano, come liste di indici
local function melds(hand)
  local out = {}
  local byRank, bySuit = {}, { {}, {}, {}, {} }
  for i, c in ipairs(hand) do
    byRank[c.r] = byRank[c.r] or {}
    table.insert(byRank[c.r], i)
    bySuit[c.s][c.r] = i
  end
  for _, l in pairs(byRank) do
    if #l >= 3 then out[#out + 1] = { unpack(l) } end
    if #l == 4 then
      for skip = 1, 4 do
        local m = {}
        for k = 1, 4 do if k ~= skip then m[#m + 1] = l[k] end end
        out[#out + 1] = m
      end
    end
  end
  for s = 1, 4 do
    for first = 1, 11 do
      local run = {}
      for r = first, 13 do
        if not bySuit[s][r] then break end
        run[#run + 1] = bySuit[s][r]
        if #run >= 3 then out[#out + 1] = { unpack(run) } end
      end
    end
  end
  return out
end

-- La divisione migliore: punti morti, combinazioni (liste di carte),
-- carte fuori
function M.split(hand)
  local list = melds(hand)
  local best, bestSet = -1, {}
  local used, chosen = {}, {}
  local function try(from, value)
    if value > best then best, bestSet = value, { unpack(chosen) } end
    for k = from, #list do
      local m, free, v = list[k], true, 0
      for _, i in ipairs(m) do
        if used[i] then free = false break end
        v = v + M.value(hand[i])
      end
      if free then
        for _, i in ipairs(m) do used[i] = true end
        chosen[#chosen + 1] = m
        try(k + 1, value + v)
        chosen[#chosen] = nil
        for _, i in ipairs(m) do used[i] = nil end
      end
    end
  end
  try(1, 0)
  local groups, inside, dead, rest = {}, {}, 0, {}
  for _, m in ipairs(bestSet) do
    local g = {}
    for _, i in ipairs(m) do g[#g + 1] = hand[i]; inside[i] = true end
    groups[#groups + 1] = g
  end
  for i, c in ipairs(hand) do
    if not inside[i] then rest[#rest + 1] = c; dead = dead + M.value(c) end
  end
  table.sort(rest, function(a, b) if a.s ~= b.s then return a.s < b.s end return a.r < b.r end)
  return dead, groups, rest
end

-- La mano in ordine: prima le combinazioni, poi le carte fuori
function M.arrange(hand)
  local _, groups, rest = M.split(hand)
  local i = 0
  for _, g in ipairs(groups) do for _, c in ipairs(g) do i = i + 1; hand[i] = c end end
  for _, c in ipairs(rest) do i = i + 1; hand[i] = c end
  return groups
end

function M.deadwood(hand) return (M.split(hand)) end

function M.newRound(n, shuffle)
  local d = {}
  for s = 1, 4 do for r = 1, 13 do d[#d + 1] = { r = r, s = s, k = n * 100 + #d + 1 } end end
  shuffle(d)
  local g = { hands = { {}, {} }, stock = d, pile = {}, turn = (n - 1) % 2 + 1, phase = "draw" }
  for _ = 1, 10 do for p = 1, 2 do g.hands[p][#g.hands[p] + 1] = table.remove(d) end end
  M.arrange(g.hands[1]); M.arrange(g.hands[2])
  g.pile[1] = table.remove(d)
  return g
end

function M.draw(g, fromPile)
  if g.over or g.phase ~= "draw" then return false end
  local c
  if fromPile then c = table.remove(g.pile); g.taken = c
  else c = table.remove(g.stock); g.taken = nil end
  if not c then return false end
  table.insert(g.hands[g.turn], c)
  g.drawn, g.phase = c, "discard"
  return true
end

-- Punti morti se si scartasse la carta i
function M.without(hand, i)
  local h = {}
  for k, c in ipairs(hand) do if k ~= i then h[#h + 1] = c end end
  return M.deadwood(h)
end

function M.canDiscard(g, i)
  local c = g.hands[g.turn][i]
  return g.phase == "discard" and c ~= nil and c ~= g.taken
end

-- Le carte di hand che si attaccano alle combinazioni (che crescono)
local function layoff(groups, rest)
  local gone = {}
  local again = true
  while again do
    again = false
    for i = #rest, 1, -1 do
      local c = rest[i]
      for _, g in ipairs(groups) do
        local fits = false
        if g[1].r == g[2].r then
          fits = c.r == g[1].r
        elseif c.s == g[1].s then
          local lo, hi = 99, 0
          for _, x in ipairs(g) do lo, hi = math.min(lo, x.r), math.max(hi, x.r) end
          fits = c.r == lo - 1 or c.r == hi + 1
        end
        if fits then
          g[#g + 1] = c
          gone[#gone + 1] = table.remove(rest, i)
          again = true
          break
        end
      end
    end
  end
  return gone
end

local function score(g, knocker)
  local other = 3 - knocker
  local dead, groups = M.split(g.hands[knocker])
  local _, _, rest = M.split(g.hands[other])
  local laid = dead > 0 and layoff(groups, rest) or {}
  local theirs = 0
  for _, c in ipairs(rest) do theirs = theirs + M.value(c) end
  local r = { knocker = knocker, dead = { [knocker] = dead, [other] = theirs }, laid = #laid }
  if dead == 0 then r.kind, r.winner, r.points = "GIN", knocker, M.BONUS + theirs
  elseif theirs <= dead then r.kind, r.winner, r.points = "UNDERCUT", other, M.BONUS + dead - theirs
  else r.kind, r.winner, r.points = "KNOCK", knocker, theirs - dead end
  return r
end

-- Scarta la carta i; knock = bussare
function M.discard(g, i, knock)
  if g.over or not M.canDiscard(g, i) then return false end
  if knock and M.without(g.hands[g.turn], i) > M.KNOCK then return false end
  local p = g.turn
  g.pile[#g.pile + 1] = table.remove(g.hands[p], i)
  M.arrange(g.hands[p])
  g.drawn, g.taken = nil, nil
  if knock then
    g.over = score(g, p)
  elseif #g.stock <= 2 then
    g.over = { kind = "DRAW", points = 0 }
  else
    g.turn, g.phase = 3 - p, "draw"
  end
  return true
end

-- Il computer: da dove pescare
function M.wantsPile(g, level, random)
  local top = g.pile[#g.pile]
  if not top then return false end
  if level == 1 and random(3) == 1 then return false end
  local h = { unpack(g.hands[g.turn]) }
  local now = M.deadwood(h)
  h[#h + 1] = top
  local best
  for i = 1, 10 do
    local d = M.without(h, i)
    if not best or d < best then best = d end
  end
  return best < now - (level == 1 and 0 or 1)
end

-- Il computer: che cosa scartare e se bussare
function M.choose(g, level, random)
  local hand = g.hands[g.turn]
  local best, bestD, bestV
  for i = 1, #hand do
    if M.canDiscard(g, i) then
      local d = M.without(hand, i)
      local v = d * 100 - M.value(hand[i])
      -- NORMAL tiene volentieri le coppie e le carte vicine
      if level == 2 then
        for k, x in ipairs(hand) do
          local c = hand[i]
          if k ~= i and (x.r == c.r or (x.s == c.s and math.abs(x.r - c.r) <= 2)) then v = v + 40 end
        end
      else v = v + random(900) end
      if not bestV or v < bestV then best, bestD, bestV = i, d, v end
    end
  end
  return best, bestD <= (level == 1 and 5 or M.KNOCK)
end

return M
