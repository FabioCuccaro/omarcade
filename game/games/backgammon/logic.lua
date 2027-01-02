-- =========================================================
-- games/backgammon/logic.lua – le regole e il computer, senza grafica
--
-- Ogni giocatore conta i punti dal SUO lato: s.b[p][k] = quante sue
-- pedine sono a k passi dall'uscita (24 = partenza, 25 = sul bar),
-- s.off[p] = quelle già portate fuori. Il mio punto k è il punto
-- 25 - k dell'avversario.
--
-- Un turno: { roll } -> una mossa per dado { from, die } -> { done }
-- (done passa la mano: finché non si preme, UNDO rifà il turno).
-- I dadi escono da s.seed (core/rng): UNDO non li cambia.
-- =========================================================
local Rng = require("core.rng")

local M = {}
M.breathe = function() end

local START = { [24] = 2, [13] = 5, [8] = 3, [6] = 5 }

function M.new(mode, seed)
  local s = { turn = 1, b = { {}, {} }, off = { 0, 0 }, dice = {}, roll = {}, n = 0, phase = "roll",
              seed = Rng.new(seed or (os.time() + math.floor(((love and love.timer.getTime()) or os.clock()) * 1000))).s }
  for p = 1, 2 do
    for k = 1, 25 do s.b[p][k] = START[k] or 0 end
  end
  return s
end

local function copy(s)
  local n = { turn = s.turn, b = { {}, {} }, off = { s.off[1], s.off[2] }, dice = {}, roll = { s.roll[1], s.roll[2] },
              n = s.n, phase = s.phase, seed = s.seed }
  for p = 1, 2 do for k = 1, 25 do n.b[p][k] = s.b[p][k] end end
  for i, d in ipairs(s.dice) do n.dice[i] = d end
  return n
end

-- Dove arriva una pedina che parte da "from" col dado: 0 = fuori, nil = non si può
local function target(s, p, from, die)
  local b = s.b[p]
  if b[from] == 0 or (b[25] > 0 and from ~= 25) then return nil end
  local to = from - die
  if to >= 1 then
    if s.b[3 - p][25 - to] >= 2 then return nil end
    return to
  end
  -- portare fuori: tutte in casa; col dado più alto del necessario solo la più lontana
  for k = 7, 25 do if b[k] > 0 then return nil end end
  if to < 0 then
    for k = from + 1, 6 do if b[k] > 0 then return nil end end
  end
  return 0
end

-- La mossa sul posto (s già copiato)
local function apply(s, from, die)
  local p = s.turn
  local to = target(s, p, from, die)
  s.b[p][from] = s.b[p][from] - 1
  if to == 0 then
    s.off[p] = s.off[p] + 1
  else
    s.b[p][to] = s.b[p][to] + 1
    local o = 3 - p
    if s.b[o][25 - to] == 1 then            -- colpita: va sul bar
      s.b[o][25 - to] = 0
      s.b[o][25] = s.b[o][25] + 1
    end
  end
  for i, d in ipairs(s.dice) do
    if d == die then table.remove(s.dice, i) break end
  end
end

local function single(s)
  local out, seen = {}, {}
  for _, die in ipairs(s.dice) do
    if not seen[die] then
      seen[die] = true
      for from = 25, 1, -1 do
        if target(s, s.turn, from, die) then out[#out + 1] = { from = from, die = die } end
      end
    end
  end
  return out
end

-- Quanti dadi si riescono ancora a usare (al massimo)
local function depth(s, memo)
  if #s.dice == 0 then return 0 end
  local key = table.concat(s.b[s.turn], ",") .. "|" .. table.concat(s.b[3 - s.turn], ",") .. "|" .. table.concat(s.dice, ",")
  if memo[key] then return memo[key] end
  local best = 0
  for _, mv in ipairs(single(s)) do
    local n = copy(s)
    apply(n, mv.from, mv.die)
    best = math.max(best, 1 + depth(n, memo))
    if best == #s.dice then break end
  end
  memo[key] = best
  return best
end

-- Le mosse legali adesso: vanno usati più dadi possibile; se se ne può
-- usare uno solo su due, quello più alto
function M.moves(s)
  if s.phase ~= "move" then return {} end
  local all, memo, best, out = single(s), {}, 0, {}
  local d = {}
  for i, mv in ipairs(all) do
    local n = copy(s)
    apply(n, mv.from, mv.die)
    d[i] = 1 + depth(n, memo)
    best = math.max(best, d[i])
  end
  local high = 0
  for i, mv in ipairs(all) do if d[i] == best then high = math.max(high, mv.die) end end
  for i, mv in ipairs(all) do
    if d[i] == best and (best > 1 or #s.dice ~= 2 or s.dice[1] == s.dice[2] or mv.die == high) then out[#out + 1] = mv end
  end
  return out
end

M.target = target

function M.play(s, mv)
  local n = copy(s)
  if mv.roll then
    local r = Rng.wrap({ s = n.seed })
    local a, b = r:int(1, 6), r:int(1, 6)
    n.seed, n.n = r.s, n.n + 1
    n.roll = { a, b }
    n.dice = a == b and { a, a, a, a } or { a, b }
    n.phase = "move"
    if #M.moves(n) == 0 then n.phase = "done" end
  elseif mv.done then
    n.turn, n.phase, n.dice = 3 - n.turn, "roll", {}
  else
    apply(n, mv.from, mv.die)
    if #n.dice == 0 or #single(n) == 0 then n.phase = "done" end
  end
  return n
end

function M.pips(s, p)
  local n = 0
  for k = 1, 25 do n = n + k * s.b[p][k] end
  return n
end

-- Nelle carte dei giocatori: le pedine portate fuori
function M.score(s) return s.off[1], s.off[2] end

function M.result(s)
  for p = 1, 2 do
    if s.off[p] == 15 then return { winner = p, why = s.off[3 - p] == 0 and "GAMMON!" or "ALL 15 BORNE OFF" } end
  end
end

function M.undoable(before, now) return before.n == now.n and before.phase == "move" and before.turn == now.turn end

-- ---------------------------------------------------------
-- Il computer: prova tutti i modi di usare i dadi e tiene la
-- posizione finale col voto migliore
-- ---------------------------------------------------------

-- Su 36 tiri, quanti colpiscono una pedina a distanza d (1..24), circa
local HITS = { 11, 12, 14, 15, 15, 17, 6, 6, 5, 3, 2, 3, 0, 0, 1, 1, 0, 1, 0, 1, 0, 0, 0, 1 }

local function evaluate(s, p, level)
  local mine, his, o = s.b[p], s.b[3 - p], 3 - p
  local score = (M.pips(s, o) - M.pips(s, p)) + s.off[p] * 6 - s.off[o] * 2 + his[25] * 14
  if s.off[p] == 15 then return 1e6 end
  -- c'è ancora contatto? la mia pedina più indietro dietro la sua
  local far, hisFar = 0, 0
  for k = 25, 1, -1 do
    if mine[k] > 0 and far == 0 then far = k end
    if his[k] > 0 and hisFar == 0 then hisFar = k end
  end
  if far + hisFar <= 25 then return score + s.off[p] * 10 - mine[1] - mine[2] * 0.5 end
  local run = 0
  for k = 1, 24 do
    if mine[k] >= 2 then
      score = score + (k <= 6 and 5 or k <= 11 and 4 or k >= 18 and 3 or 2)
      run = run + 1
      if level >= 3 and run >= 2 then score = score + run * 2 end
    else
      run = 0
    end
    if mine[k] > 4 then score = score - (mine[k] - 4) end
    if mine[k] == 1 then
      -- probabilità che una sua pedina davanti la colpisca
      local here, worst = 25 - k, 0                -- il punto nei SUOI numeri
      for d = 1, 24 do
        local from = here + d
        if from <= 25 and his[from] > 0 then worst = math.max(worst, HITS[d]) end
      end
      score = score - worst / 36 * (6 + (25 - k) * (level >= 3 and 1.2 or 0.7))
    end
  end
  return score
end

function M.ai(s, level, random)
  random = random or math.random
  if s.phase == "roll" then return { roll = true } end
  if s.phase == "done" then return { done = true } end
  local moves = M.moves(s)
  if #moves == 1 then return moves[1] end
  if level == 1 and random() < 0.35 then return moves[random(#moves)] end
  local best, bestScore, seen = moves[1], -math.huge, {}
  local function walk(n, first)
    local list = n.phase == "move" and M.moves(n) or {}
    if #list == 0 then
      local v = evaluate(n, s.turn, level) + (level == 1 and random() * 20 or random() * 0.1)
      if v > bestScore then bestScore, best = v, first end
      return
    end
    for _, mv in ipairs(list) do
      local nx = copy(n)
      apply(nx, mv.from, mv.die)
      if #nx.dice == 0 then nx.phase = "done" end
      local key = table.concat(nx.b[s.turn], ",") .. "|" .. table.concat(nx.b[3 - s.turn], ",") .. "|" .. #nx.dice
      if not seen[key] then
        seen[key] = true
        M.breathe()
        walk(nx, first or mv)
      end
    end
  end
  walk(s, nil)
  return best
end

return M
