-- =========================================================
-- games/yacht/logic.lua – il gioco dei cinque dadi e dei 13 punteggi
--
-- s.card[p][c] = punti segnati nella casella c, -1 se ancora libera.
-- Mosse: { roll = true }, { hold = i }, { cat = c }.
-- I dadi escono da s.seed (core/rng).
-- =========================================================
local Rng = require("core.rng")

local M = {}
M.breathe = function() end

M.CATS = { "ONES", "TWOS", "THREES", "FOURS", "FIVES", "SIXES",
           "3 OF A KIND", "4 OF A KIND", "FULL HOUSE", "SM STRAIGHT", "LG STRAIGHT", "YACHT", "CHANCE" }
local YACHT = 12

function M.new(mode, seed)
  local s = { turn = 1, card = { {}, {} }, bonus = { 0, 0 }, dice = { 1, 2, 3, 4, 5 }, held = { false, false, false, false, false },
              rolls = 0, n = 0,
              seed = Rng.new(seed or (os.time() + math.floor(((love and love.timer.getTime()) or os.clock()) * 1000))).s }
  for p = 1, 2 do for c = 1, 13 do s.card[p][c] = -1 end end
  return s
end

-- Quanto vale il tiro nella casella c
function M.value(c, dice)
  local n, sum = { 0, 0, 0, 0, 0, 0 }, 0
  for i = 1, 5 do n[dice[i]] = n[dice[i]] + 1; sum = sum + dice[i] end
  if c <= 6 then return n[c] * c end
  local most, pair, three, run, best = 0, false, false, 0, 0
  for v = 1, 6 do
    most = math.max(most, n[v])
    if n[v] == 2 then pair = true elseif n[v] == 3 then three = true end
    run = n[v] > 0 and run + 1 or 0
    best = math.max(best, run)
  end
  if c == 7 then return most >= 3 and sum or 0 end
  if c == 8 then return most >= 4 and sum or 0 end
  if c == 9 then return (three and pair or most == 5) and 25 or 0 end
  if c == 10 then return best >= 4 and 30 or 0 end
  if c == 11 then return best >= 5 and 40 or 0 end
  if c == YACHT then return most == 5 and 50 or 0 end
  return sum
end

function M.upper(s, p)
  local u = 0
  for c = 1, 6 do u = u + math.max(0, s.card[p][c]) end
  return u
end

function M.total(s, p)
  local t = s.bonus[p]
  for c = 1, 13 do t = t + math.max(0, s.card[p][c]) end
  if M.upper(s, p) >= 63 then t = t + 35 end
  return t
end

function M.score(s) return M.total(s, 1), M.total(s, 2) end

local function copy(s)
  return { turn = s.turn, n = s.n, rolls = s.rolls, seed = s.seed,
    card = { { unpack(s.card[1]) }, { unpack(s.card[2]) } }, bonus = { s.bonus[1], s.bonus[2] },
    dice = { unpack(s.dice) }, held = { unpack(s.held) } }
end

function M.play(s, mv)
  local n = copy(s)
  local p = n.turn
  if mv.roll then
    if n.rolls >= 3 then return n end
    local r = Rng.wrap({ s = n.seed })
    for i = 1, 5 do
      if n.rolls == 0 or not n.held[i] then n.dice[i] = r:int(1, 6) end
    end
    n.seed, n.rolls, n.n = r.s, n.rolls + 1, n.n + 1
  elseif mv.hold then
    n.held[mv.hold] = not n.held[mv.hold]
  else
    -- un secondo Yacht, con la casella già da 50, vale 100 in più
    if n.card[p][YACHT] == 50 and M.value(YACHT, n.dice) == 50 then n.bonus[p] = n.bonus[p] + 100 end
    n.card[p][mv.cat] = M.value(mv.cat, n.dice)
    n.rolls, n.held, n.turn = 0, { false, false, false, false, false }, 3 - p
  end
  return n
end

function M.result(s)
  for p = 1, 2 do for c = 1, 13 do if s.card[p][c] < 0 then return nil end end end
  local a, b = M.score(s)
  return { winner = a > b and 1 or b > a and 2 or 0, why = a .. " - " .. b .. " POINTS" }
end

-- ---------------------------------------------------------
-- Il computer. "Valore" di un tiro = la casella libera che rende di
-- più rispetto a quanto rende di solito (PAR): così non butta le buone
-- per pochi punti. HARD guarda tutti i rilanci, fino a due di fila.
-- ---------------------------------------------------------
local PAR = { 1.9, 5.3, 8.6, 12.2, 15.7, 19.2, 21.7, 13.1, 22.6, 29.5, 32.7, 16.9, 22 }

local function worth(s, dice)
  local card, best, cat = s.card[s.turn], -math.huge, nil
  for c = 1, 13 do
    if card[c] < 0 then
      local pts = M.value(c, dice)
      local v = pts - PAR[c] * 0.85
      if c <= 6 then v = v + (pts - 3 * c) * 1.2 + c * 0.4 end   -- il premio dei 63
      if v > best then best, cat = v, c end
    end
  end
  return best, cat
end

-- Valore medio di ogni gruppo di dadi tenuti: da cinque in giù, ogni
-- gruppo è la media dei sei gruppi con un dado in più. f = valore di un
-- tiro di cinque dadi. Sono solo 462 gruppi: si fa in un attimo.
local function averages(f)
  local memo = {}
  local function avg(kept)
    local k = table.concat(kept)
    local v = memo[k]
    if v then return v end
    if #kept == 5 then
      v = f(kept)
      M.breathe()
    else
      v = 0
      for d = 1, 6 do
        local more = { unpack(kept) }
        more[#more + 1] = d
        table.sort(more)
        v = v + avg(more)
      end
      v = v / 6
    end
    memo[k] = v
    return v
  end
  return avg
end

-- La maschera migliore (bit i = tieni il dado i) e il suo valore
local function bestMask(dice, avg)
  local best, mask = -math.huge, 31
  for m = 0, 31 do
    local kept = {}
    for i = 1, 5 do if math.floor(m / 2 ^ (i - 1)) % 2 == 1 then kept[#kept + 1] = dice[i] end end
    table.sort(kept)
    local v = avg(kept)
    if v > best + 1e-9 or (m == 31 and v >= best - 1e-9) then best, mask = v, m end
  end
  return mask, best
end

function M.ai(s, level, random)
  random = random or math.random
  if s.rolls == 0 then return { roll = true } end
  local _, cat = worth(s, s.dice)
  if s.rolls < 3 then
    local mask
    if level == 1 then
      -- tiene il numero che ha più volte (e a volte si ferma prima)
      local n, top = { 0, 0, 0, 0, 0, 0 }, 1
      for i = 1, 5 do n[s.dice[i]] = n[s.dice[i]] + 1 end
      for v = 2, 6 do if n[v] >= n[top] then top = v end end
      mask = 0
      for i = 1, 5 do if s.dice[i] == top then mask = mask + 2 ^ (i - 1) end end
      if M.value(11, s.dice) == 40 or (M.value(9, s.dice) == 25 and random() < 0.7) then mask = 31 end
    else
      local one = averages(function(d) return (worth(s, d)) end)
      if level == 3 and s.rolls == 1 then      -- mancano due lanci
        local last = one
        one = averages(function(d) return select(2, bestMask(d, last)) end)
      end
      mask = bestMask(s.dice, one)
    end
    if mask ~= 31 then
      -- un dado alla volta, così si vede quali tiene; poi rilancia
      for i = 1, 5 do
        if s.held[i] ~= (math.floor(mask / 2 ^ (i - 1)) % 2 == 1) then return { hold = i } end
      end
      return { roll = true }
    end
  end
  return { cat = cat }
end

return M
