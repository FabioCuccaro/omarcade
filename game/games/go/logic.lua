-- =========================================================
-- games/go/logic.lua – Go 9x9, senza grafica
--
-- Punteggio "ad area" (cinese): pietre vive + territorio, con 6,5 punti
-- di compenso (komi) al Bianco. Niente suicidi; ko semplice. Con due
-- PASS di fila la partita finisce: le pietre morte si riconoscono
-- giocando tante partite a caso da quella posizione.
--
-- s.b[i] = 0 | 1 | 2 (i = riga*9 + colonna + 1). Mosse: i, o M.PASS.
-- Il computer è un Monte Carlo Tree Search (UCT con statistiche RAVE).
-- =========================================================
local M = {}
M.N = 9
local N = M.N
local AREA = N * N
M.PASS = 0
M.KOMI = 6.5
M.breathe = function() end

local NB, DG = {}, {}
for i = 1, AREA do
  local x, y = (i - 1) % N, math.floor((i - 1) / N)
  local function list(ds)
    local out = {}
    for _, d in ipairs(ds) do
      local xx, yy = x + d[1], y + d[2]
      if xx >= 0 and xx < N and yy >= 0 and yy < N then out[#out + 1] = yy * N + xx + 1 end
    end
    return out
  end
  NB[i] = list({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } })
  DG[i] = list({ { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } })
end

-- Il gruppo di pietre che contiene i: le pietre e una sua libertà
-- (libs = 0, 1 o 2 = "due o più"); seen evita di ripassare
local mark, stamp, stack = {}, 0, {}
local function group(b, i, out)
  stamp = stamp + 1
  local c, libs, lib, n, top = b[i], 0, 0, 1, 1
  mark[i], out[1], stack[1] = stamp, i, i
  while top > 0 do
    local p = stack[top]
    top = top - 1
    for _, q in ipairs(NB[p]) do
      if mark[q] ~= stamp then
        local v = b[q]
        if v == c then
          mark[q] = stamp
          n, top = n + 1, top + 1
          out[n], stack[top] = q, q
        elseif v == 0 then
          mark[q] = stamp
          libs, lib = libs + 1, q
        end
      end
    end
  end
  return n, libs, lib
end

-- Gioca sul posto. Restituisce false se illegale (e non cambia nulla),
-- altrimenti true, la nuova casella di ko
local tmp = {}
local function place(b, i, p, ko)
  if b[i] ~= 0 or i == ko then return false end
  local o = 3 - p
  b[i] = p
  local taken, one = 0, 0
  for _, q in ipairs(NB[i]) do
    if b[q] == o then
      local n, libs = group(b, q, tmp)
      if libs == 0 then
        for k = 1, n do b[tmp[k]] = 0 end
        taken, one = taken + n, tmp[1]
      end
    end
  end
  local n, libs = group(b, i, tmp)
  if libs == 0 then b[i] = 0 return false end
  return true, (taken == 1 and n == 1 and libs == 1) and one or 0, taken
end

function M.new()
  local s = { turn = 1, b = {}, ko = 0, passes = 0, last = -1, caps = { 0, 0 }, n = 0 }
  for i = 1, AREA do s.b[i] = 0 end
  return s
end

local function board(b)
  local n = {}
  for i = 1, AREA do n[i] = b[i] end
  return n
end

function M.legal(s, i)
  if s.b[i] ~= 0 or i == s.ko then return false end
  return (place(board(s.b), i, s.turn, s.ko))
end

-- Un "occhio" vero di p: riempirlo è sempre una cattiva idea
local function eye(b, i, p)
  for _, q in ipairs(NB[i]) do if b[q] ~= p then return false end end
  local bad = 0
  for _, q in ipairs(DG[i]) do if b[q] == 3 - p then bad = bad + 1 end end
  return bad < (#DG[i] == 4 and 2 or 1)
end

-- Area di ciascuno sulla scacchiera com'è (caselle vuote: di chi le circonda)
local function area(b, owner)
  local a, z, done = 0, 0, {}
  for i = 1, AREA do
    local v = b[i]
    if v == 0 then
      if not done[i] then
        local list, k, touch1, touch2 = { i }, 1, false, false
        done[i] = true
        while k <= #list do
          for _, q in ipairs(NB[list[k]]) do
            if b[q] == 1 then touch1 = true elseif b[q] == 2 then touch2 = true
            elseif not done[q] then done[q] = true; list[#list + 1] = q end
          end
          k = k + 1
        end
        local who = touch1 ~= touch2 and (touch1 and 1 or 2) or 0
        if who == 1 then a = a + #list elseif who == 2 then z = z + #list end
        if owner then for _, q in ipairs(list) do owner[q] = who end end
      end
    else
      if v == 1 then a = a + 1 else z = z + 1 end
      if owner then owner[i] = v end
    end
  end
  return a, z
end

-- Partita a caso fino in fondo: prima salva o prende i gruppi in atari
-- vicino all'ultima mossa, poi una casella vuota qualsiasi (mai un occhio)
local function playout(b, p, ko, passes, last, random, played)
  local empties = {}
  for i = 1, AREA do if b[i] == 0 then empties[#empties + 1] = i end end
  for move = 1, AREA * 2 do
    local done, nko = nil, 0
    if last > 0 and b[last] ~= 0 then
      local n, libs, lib = group(b, last, tmp)
      if libs == 1 then
        local ok, k = place(b, lib, p, ko)
        if ok then done, nko = lib, k end
      end
      if not done then
        for _, q in ipairs(NB[last]) do
          if b[q] == p then
            local _, l, save = group(b, q, tmp)
            if l == 1 then
              local ok, k = place(b, save, p, ko)
              if ok then
                local _, after = group(b, save, tmp)
                if after >= 2 then done, nko = save, k break end
                b[save] = 0      -- non si salva (se ha preso qualcosa, pazienza)
              end
            end
          end
        end
      end
    end
    if not done then
      -- si pesca tra le caselle vuote; quelle occupate si tolgono strada facendo
      local count = #empties
      local tries = count
      while tries > 0 and count > 0 do
        local k = random(count)
        local i = empties[k]
        if b[i] ~= 0 then
          empties[k] = empties[count]; empties[count] = nil; count = count - 1
        else
          if not eye(b, i, p) then
            local ok, nk = place(b, i, p, ko)
            if ok then done, nko = i, nk break end
          end
          tries = tries - 1
        end
      end
    end
    if done then
      passes = 0
      if played and played[done] == nil and move < 50 then played[done] = p end
      -- le caselle liberate da una cattura tornano giocabili
      if move % 12 == 0 then
        empties = {}
        for i = 1, AREA do if b[i] == 0 then empties[#empties + 1] = i end end
      end
    else
      passes = passes + 1
      if passes >= 2 then break end
    end
    ko, last, p = nko, done or 0, 3 - p
  end
  local a, z = area(b)
  return a - z - M.KOMI > 0 and 1 or 2
end

-- Chi possiede ogni casella: 60 partite a caso; le pietre che quasi
-- sempre cadono sono morte
local function judge(s)
  local seed = 7
  local function random(n) seed = (seed * 48271) % 2147483647; return seed % n + 1 end
  local sum = {}
  for i = 1, AREA do sum[i] = 0 end
  local owner = {}
  for _ = 1, 60 do
    local b = board(s.b)
    playout(b, s.turn, 0, 0, 0, random)
    area(b, owner)
    for i = 1, AREA do sum[i] = sum[i] + (owner[i] == 1 and 1 or owner[i] == 2 and -1 or 0) end
    M.breathe()
  end
  local alive = board(s.b)
  local dead = {}
  for i = 1, AREA do
    if (alive[i] == 1 and sum[i] < -24) or (alive[i] == 2 and sum[i] > 24) then alive[i] = 0; dead[i] = true end
  end
  local own = {}
  local a, z = area(alive, own)
  s.dead, s.own, s.area = dead, own, { a, z + M.KOMI }
end

function M.play(s, i)
  local n = { turn = 3 - s.turn, b = board(s.b), ko = 0, passes = 0, last = i,
              caps = { s.caps[1], s.caps[2] }, n = s.n + 1 }
  if i == M.PASS then
    n.passes = s.passes + 1
    if n.passes >= 2 or n.n >= 300 then judge(n) end
  else
    local ok, ko, taken = place(n.b, i, s.turn, s.ko)
    assert(ok, "mossa illegale")
    n.ko = ko
    n.caps[s.turn] = n.caps[s.turn] + taken
    if n.n >= 300 then judge(n) end       -- fine d'ufficio (ripetizioni senza fine)
  end
  return n
end

-- Nelle carte dei giocatori: le pietre catturate
function M.score(s) return s.caps[1], s.caps[2] end

function M.result(s)
  if not s.area then return nil end
  local a, z = s.area[1], s.area[2]
  return { winner = a > z and 1 or 2, why = string.format("DARK %d · LIGHT %.1f", a, z) }
end

-- ---------------------------------------------------------
-- Monte Carlo Tree Search
-- ---------------------------------------------------------
-- (HARD pensa 4 secondi a mossa: troppo per le partite dei test)
M.testLevels = { { 1, 1 }, { 2, 1 }, { 1, 2 } }

local LEVELS = { { n = 150 }, { n = 1500, time = 2.5 }, { n = 12000, time = 4 } }

local function node(p)
  return { p = p, wins = 0, visits = 0, kids = nil, amaf = {}, amafN = {} }
end

local function expand(nd, b, ko)
  nd.kids = {}
  for i = 1, AREA do
    if b[i] == 0 and i ~= ko and not eye(b, i, nd.p) then
      local t = board(b)
      local ok, _, taken = place(t, i, nd.p, ko)
      if ok then
        -- un piccolo vantaggio di partenza alle mosse sensate
        local x, y = (i - 1) % N, math.floor((i - 1) / N)
        local line = math.min(x, y, N - 1 - x, N - 1 - y)
        local prior = line == 0 and 0.35 or line == 1 and 0.48 or 0.56
        if taken > 0 then prior = 0.8 end
        local _, libs = group(t, i, tmp)
        if libs == 1 and taken == 0 then prior = 0.15 end
        for _, q in ipairs(NB[i]) do
          if b[q] == nd.p then
            local _, l = group(b, q, tmp)
            if l == 1 and libs >= 2 then prior = 0.75 end
          end
        end
        nd.kids[#nd.kids + 1] = { move = i, prior = prior }
      end
    end
  end
  nd.kids[#nd.kids + 1] = { move = M.PASS, prior = 0.02 }
end

local function select(nd)
  local best, bestV = nil, -math.huge
  local logN = math.log(nd.visits + 1)
  for _, k in ipairs(nd.kids) do
    local c = k.node
    local visits, wins = c and c.visits or 0, c and c.wins or 0
    local q = (wins + k.prior * 12) / (visits + 12)
    local an = nd.amafN[k.move] or 0
    if an > 0 then
      local beta = math.sqrt(300 / (3 * visits + 300))
      q = (1 - beta) * q + beta * (nd.amaf[k.move] / an)
    end
    local v = q + 0.25 * math.sqrt(logN / (visits + 1))
    if v > bestV then best, bestV = k, v end
  end
  return best
end

function M.ai(s, level, random)
  random = random or math.random
  local cfg = LEVELS[level] or LEVELS[2]
  -- l'altro ha passato: se contando adesso si è davanti, si chiude
  if s.passes == 1 then
    local t = { turn = s.turn, b = board(s.b) }
    judge(t)
    local a, z = t.area[1], t.area[2]
    if (s.turn == 1) == (a > z) then return M.PASS end
  end
  local root = node(s.turn)
  expand(root, s.b, s.ko)
  local now = love and love.timer and love.timer.getTime
  local t0 = now and now() or os.clock()
  for sim = 1, cfg.n do
    local b, ko, passes, last = board(s.b), s.ko, s.passes, math.max(0, s.last)
    local nd, path, played = root, { root }, {}
    local moves = {}
    while true do
      if not nd.kids then
        if nd.visits < 2 and nd ~= root then break end
        expand(nd, b, ko)
      end
      local k = select(nd)
      if k.move == M.PASS then
        passes, ko = passes + 1, 0
      else
        local _, nk = place(b, k.move, nd.p, ko)
        passes, ko = 0, nk or 0
        if played[k.move] == nil then played[k.move] = nd.p end
      end
      last = k.move
      k.node = k.node or node(3 - nd.p)
      moves[#path] = k.move
      nd = k.node
      path[#path + 1] = nd
      if passes >= 2 or #path > 60 then break end
    end
    local winner
    if passes >= 2 then
      local a, z = area(b)
      winner = a - z - M.KOMI > 0 and 1 or 2
    else
      winner = playout(b, nd.p, ko, passes, last, random, played)
    end
    for depth, n in ipairs(path) do
      n.visits = n.visits + 1
      if winner ~= n.p then n.wins = n.wins + 1 end      -- vinta da chi ha mosso per arrivarci
      for move, who in pairs(played) do
        if who == n.p then
          n.amaf[move] = (n.amaf[move] or 0) + (winner == who and 1 or 0)
          n.amafN[move] = (n.amafN[move] or 0) + 1
        end
      end
    end
    if sim % 4 == 0 then
      M.breathe()
      if cfg.time and (now and now() or os.clock()) - t0 > cfg.time then break end
    end
  end
  local best, bestV = M.PASS, -1
  for _, k in ipairs(root.kids) do
    local v = k.node and k.node.visits or 0
    if level == 1 then v = v + random() * 6 end
    if v > bestV then best, bestV = k.move, v end
  end
  return best
end

return M
