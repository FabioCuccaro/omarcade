-- =========================================================
-- games/leap/logic.lua – le REGOLE di Leap (senza love.*)
-- La rana salta di casella in casella: sulla strada non deve farsi
-- toccare, sul fiume deve avere SEMPRE qualcosa sotto i piedi.
--
-- L'idea che semplifica tutto: dove si trova un'auto o un tronco è una
-- FORMULA del tempo (M.itemX), non una variabile da aggiornare. Così le
-- stesse funzioni rispondono a "cosa c'è adesso?" e a "cosa ci sarà tra
-- due secondi?": è quello che serve alla demo per pianificare.
--
-- g.phase: "play" · "dead" · "home" (una rana è arrivata) · "clear" · "over"
-- update(g, dt, input, rnd) dà la lista degli EVENTI del passo:
--   { "hop" } { "land", x, riga } { "bonk" } { "dead", causa, x, riga }
--   { "home", indice, punti, lucciola?, piccolo? } { "clear" } { "stage" }
--   { "baby" } { "fly" } { "extra" } { "hurry" } { "over" }
-- =========================================================

local S = require("games.leap.settings")

local M = {}

local floor, abs, max, min = math.floor, math.abs, math.max, math.min

M.DIRS = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }

function M.isRiver(row) return row > S.HOME_ROW and row < S.ISLAND end
function M.isRoad(row) return row > S.ISLAND and row < S.START_ROW end

-- ---------------------------------------------------------
-- Il percorso
-- ---------------------------------------------------------
local function has(list, i)
  for _, v in ipairs(list or {}) do if v == i then return true end end
  return false
end

local function buildLane(spec, k)
  local kind, v, at, len = spec[1], spec[2], spec[3], spec[4]
  local lane = { v = v * k, items = {} }
  for i, x in ipairs(at) do
    local it = { x = x, kind = kind, len = len or S.LEN[kind] }
    if has(spec.gators, i) then it.kind, it.len = "gator", S.LEN.gator end
    if has(spec.dive, i) then it.dive = i * 1.7 end
    lane.items[i] = it
  end
  return lane
end

function M.buildStage(g)
  local n = #S.STAGES
  local def = S.STAGES[(g.stage - 1) % n + 1]
  local loops = floor((g.stage - 1) / n)
  local k = S.SPEEDS[g.speed].k * min(S.MAX_SPEEDUP, 1 + loops * S.LOOP_SPEEDUP)
  g.name = def.name
  g.lanes = {}
  for i = 1, 5 do
    g.lanes[S.HOME_ROW + i] = buildLane(def.river[i], k)
    g.lanes[S.ISLAND + i] = buildLane(def.road[i], k)
  end
  g.homes = { false, false, false, false, false }
  g.fly, g.flyT = nil, S.FLY_EVERY
  g.baby, g.babyT = nil, S.BABY_EVERY
end

local function newFrog(g)
  g.frog = { x = S.COLS / 2, row = S.START_ROW, dir = "up", best = S.START_ROW }
  g.time = S.SPEEDS[g.speed].time
  g.plan, g.planWait = nil, 0
end

function M.newGame(speed)
  local g = { speed = speed or S.DEFAULT_SPEED, stage = 1, score = 0, lives = S.LIVES,
    nextExtra = S.EXTRA_EVERY, clock = 0, phase = "play", phaseT = 0 }
  M.buildStage(g)
  newFrog(g)
  return g
end

-- ---------------------------------------------------------
-- Dove sono le cose al tempo t
-- ---------------------------------------------------------
-- Il bordo sinistro di un oggetto
function M.itemX(lane, it, t)
  return (it.x + lane.v * t) % S.PERIOD - S.PAD
end

-- Quanto è sott'acqua una fila di tartarughe: 0 a galla, 1 sotto
function M.depth(it, t)
  if not it.dive then return 0 end
  local p = (t + it.dive) % S.DIVE_CYCLE
  if p < S.DIVE_WARN then return 0 end
  if p < S.DIVE_UNDER then return (p - S.DIVE_WARN) / (S.DIVE_UNDER - S.DIVE_WARN) end
  if p < S.DIVE_RISE then return 1 end
  return 1 - (p - S.DIVE_RISE) / (S.DIVE_CYCLE - S.DIVE_RISE)
end

-- Cosa regge la rana in (x, riga) al tempo t? L'oggetto, oppure
-- nil e il perché: "water" o "jaws". care = margine in più (la demo)
function M.support(g, row, x, t, care)
  local lane = g.lanes[row]
  local grip = S.GRIP - (care or 0)
  for _, it in ipairs(lane.items) do
    local x0 = M.itemX(lane, it, t)
    if x >= x0 - grip and x <= x0 + it.len + grip then
      if it.kind == "gator" then
        local head = lane.v > 0 and x0 + it.len - x or x - x0
        if head < S.JAWS + (care or 0) then return nil, "jaws" end
      end
      if M.depth(it, t) < 0.85 - (care or 0) then return it end
    end
  end
  return nil, "water"
end

-- Un veicolo tocca la rana? row può essere una frazione (a metà salto)
function M.hit(g, row, x, t, care)
  local half = S.FROG_HALF + (care or 0)
  for r = floor(row), floor(row) + 1 do
    if M.isRoad(r) and abs(row - r) < S.HIT_Y then
      local lane = g.lanes[r]
      for _, it in ipairs(lane.items) do
        local x0 = M.itemX(lane, it, t)
        if x + half > x0 and x - half < x0 + it.len then return it end
      end
    end
  end
  return nil
end

-- La tana davanti a x: il suo numero e se è libera
function M.homeAt(g, x)
  for i, h in ipairs(S.HOMES) do
    if abs(x - h) <= S.HOME_REACH then return i, not g.homes[i] end
  end
  return nil, false
end

-- Dove porta un salto da (x, riga)? nil se non si può
function M.target(g, x, row, dir)
  local d = M.DIRS[dir]
  local nx, nr = x + d[1], row + d[2]
  if nr > S.START_ROW then return nil end
  if nr == S.HOME_ROW then
    local i, free = M.homeAt(g, nx)
    if not free then return nil end
    return S.HOMES[i], nr
  end
  if not M.isRiver(nr) then
    nx = floor(nx) + 0.5                  -- a terra si sta in mezzo alla casella
    if nx < 0 or nx > S.COLS then return nil end
  elseif nx < 0.3 or nx > S.COLS - 0.3 then
    return nil
  end
  return nx, nr
end

-- Dove si vede la rana adesso (a metà salto è tra due caselle)
function M.frogPos(g)
  local f = g.frog
  if not f.hop then return f.x, f.row, 0 end
  local k = min(1, f.hop.t / S.HOP)
  return f.x + (f.hop.x - f.x) * k, f.row + (f.hop.row - f.row) * k, k
end

-- ---------------------------------------------------------
-- Cosa succede
-- ---------------------------------------------------------
local function addScore(g, n, ev)
  g.score = g.score + n
  while g.score >= g.nextExtra do
    g.nextExtra = g.nextExtra + S.EXTRA_EVERY
    if g.lives < S.MAX_LIVES then
      g.lives = g.lives + 1
      ev[#ev + 1] = { "extra" }
    end
  end
end

local function setPhase(g, phase) g.phase, g.phaseT = phase, 0 end

local function die(g, why, ev)
  local x, row = M.frogPos(g)
  g.lives = g.lives - 1
  if g.frog.baby then g.babyT = S.BABY_EVERY end
  ev[#ev + 1] = { "dead", why, x, row }
  setPhase(g, "dead")
end

local function arrive(g, ev)
  local i = M.homeAt(g, g.frog.x)
  local secs = max(0, floor(g.time))
  local points = S.HOME_POINTS + S.TIME_POINTS * secs
  local fly = g.fly and g.fly.home == i
  if fly then points = points + S.FLY_POINTS; g.fly, g.flyT = nil, S.FLY_EVERY end
  local baby = g.frog.baby
  if baby then points = points + S.BABY_POINTS; g.babyT = S.BABY_EVERY end
  g.homes[i] = true
  if g.fly and g.homes[g.fly.home] then g.fly = nil end
  ev[#ev + 1] = { "home", i, points, fly, baby }
  addScore(g, points, ev)
  for _, full in ipairs(g.homes) do
    if not full then setPhase(g, "home") return end
  end
  addScore(g, S.CLEAR_POINTS, ev)
  ev[#ev + 1] = { "clear" }
  setPhase(g, "clear")
end

-- Il piccolo sta su un tronco e viaggia con lui
function M.babyX(g, t)
  local lane = g.lanes[g.baby.row]
  return M.itemX(lane, lane.items[g.baby.item], t or g.clock) + g.baby.at
end

local function surprises(g, dt, rnd, ev)
  if g.fly then
    g.fly.t = g.fly.t - dt
    if g.fly.t <= 0 then g.fly, g.flyT = nil, S.FLY_EVERY end
  else
    g.flyT = g.flyT - dt
    if g.flyT <= 0 then
      local free = {}
      for i, full in ipairs(g.homes) do if not full then free[#free + 1] = i end end
      if #free > 0 then
        g.fly = { home = free[floor(rnd() * #free) + 1], t = S.FLY_TIME }
        ev[#ev + 1] = { "fly" }
      end
    end
  end
  if not g.baby and not g.frog.baby then
    g.babyT = g.babyT - dt
    if g.babyT <= 0 then
      -- sale su un tronco che è ancora fuori dal campo
      local list = {}
      for row = S.HOME_ROW + 1, S.ISLAND - 1 do
        for i, it in ipairs(g.lanes[row].items) do
          local x0 = M.itemX(g.lanes[row], it, g.clock)
          if it.kind == "log" and (x0 + it.len < 0 or x0 > S.COLS) then
            list[#list + 1] = { row = row, item = i, at = it.len / 2 }
          end
        end
      end
      if #list > 0 then g.baby = list[floor(rnd() * #list) + 1] end
    end
  end
end

local function land(g, ev)
  local f = g.frog
  f.x, f.row, f.hop = f.hop.x, f.hop.row, nil
  if f.row < f.best then
    addScore(g, S.ROW_POINTS * (f.best - f.row), ev)
    f.best = f.row
  end
  if f.row == S.HOME_ROW then arrive(g, ev) return end
  if M.isRiver(f.row) then
    local on, why = M.support(g, f.row, f.x, g.clock)
    if not on then die(g, why, ev) return end
  end
  ev[#ev + 1] = { "land", f.x, f.row }
end

-- input.dir = "up" | "down" | "left" | "right" | nil (un salto chiesto ora).
-- Se la rana è ancora in volo il salto si mette in coda: uno solo.
function M.update(g, dt, input, rnd)
  local ev = {}
  g.clock = g.clock + dt
  g.phaseT = g.phaseT + dt
  if g.phase == "dead" then
    if g.phaseT >= S.DEAD_TIME then
      if g.lives <= 0 then
        setPhase(g, "over")
        ev[#ev + 1] = { "over" }
      else
        newFrog(g)
        setPhase(g, "play")
      end
    end
    return ev
  elseif g.phase == "home" then
    if g.phaseT >= S.HOME_TIME then newFrog(g); setPhase(g, "play") end
    return ev
  elseif g.phase == "clear" then
    if g.phaseT >= S.CLEAR_TIME then
      g.stage = g.stage + 1
      M.buildStage(g)
      newFrog(g)
      setPhase(g, "play")
      ev[#ev + 1] = { "stage" }
    end
    return ev
  elseif g.phase == "over" then
    return ev
  end

  local f = g.frog
  local before = g.time
  g.time = g.time - dt
  if before > S.HURRY and g.time <= S.HURRY then ev[#ev + 1] = { "hurry" } end
  if g.time <= 0 then die(g, "time", ev) return ev end
  surprises(g, dt, rnd, ev)

  local dir = input.dir
  if f.hop then
    if dir then f.queue = dir end
  else
    dir = dir or f.queue
    f.queue = nil
    if dir then
      f.dir = dir
      local nx, nr = M.target(g, f.x, f.row, dir)
      if nx then
        f.hop = { t = 0, x = nx, row = nr }
        ev[#ev + 1] = { "hop" }
      else
        ev[#ev + 1] = { "bonk" }
      end
    end
  end

  if f.hop then
    f.hop.t = f.hop.t + dt
    if f.hop.t >= S.HOP - 1e-6 then land(g, ev) end
  elseif M.isRiver(f.row) then
    f.x = f.x + g.lanes[f.row].v * dt
    local on, why = M.support(g, f.row, f.x, g.clock)
    if not on then
      die(g, why, ev)
    elseif f.x < 0 or f.x > S.COLS then
      die(g, "edge", ev)                  -- portata via dalla corrente
    end
  end
  if g.phase ~= "play" then return ev end

  local x, row = M.frogPos(g)
  if M.hit(g, row, x, g.clock) then die(g, "car", ev) return ev end

  if g.baby then
    if g.baby.row == f.row and not f.hop and abs(M.babyX(g) - f.x) < 0.75 then
      g.baby, f.baby = nil, true
      ev[#ev + 1] = { "baby" }
    end
  end
  return ev
end

-- =========================================================
-- La DEMO: cerca una strada nello SPAZIO E NEL TEMPO.
-- Un nodo è (x, riga, istante); da ognuno si può aspettare o saltare in
-- quattro direzioni, e ogni mossa dura S.HOP. È un A*: si prova sempre
-- prima il nodo con "mosse fatte + righe che mancano" più basso.
-- =========================================================
local MOVES = { "up", "wait", "left", "right", "down" }
local CARE = 0.10

-- La mossa da questo nodo riesce? Restituisce x, riga di arrivo o nil
local function try(g, x, row, t, move)
  local nx, nr = x, row
  if move ~= "wait" then
    nx, nr = M.target(g, x, row, move)
    if not nx then return nil end
  end
  local river = move == "wait" and M.isRiver(row)
  if river then nx = x + g.lanes[row].v * S.HOP end
  for i = 1, 4 do                         -- quattro controlli lungo la mossa
    local k = i / 4
    local cx, cr = x + (nx - x) * k, row + (nr - row) * k
    if M.hit(g, cr, cx, t + S.HOP * k, CARE) then return nil end
  end
  if M.isRiver(nr) then
    if nx < 0.3 or nx > S.COLS - 0.3 then return nil end
    if not M.support(g, nr, nx, t + S.HOP, CARE) then return nil end
  end
  return nx, nr
end

-- Restituisce la lista delle mosse, e se arriva davvero a casa
function M.findPlan(g)
  local start = { x = g.frog.x, row = g.frog.row, n = 0 }
  local open, seen = { [start.row] = { start } }, {}
  local lowest, highest = start.row, start.row
  local best = start
  local tried = 0
  while tried < S.DEMO_NODES do
    local list = open[lowest]
    while not list or #list == 0 do
      lowest = lowest + 1
      if lowest > highest then break end
      list = open[lowest]
    end
    if lowest > highest then break end
    local node = table.remove(list)
    tried = tried + 1
    if node.row == S.HOME_ROW then best = node break end
    -- in mancanza di meglio: la riga di terra più avanti
    if not M.isRiver(node.row) and node.row < best.row then best = node end
    for i = #MOVES, 1, -1 do
      local x, row = try(g, node.x, node.row, g.clock + node.n * S.HOP, MOVES[i])
      if x then
        local key = (node.n + 1) * 10000 + row * 200 + floor(x * 4)
        if not seen[key] then
          seen[key] = true
          local f = node.n + 1 + row
          open[f] = open[f] or {}
          table.insert(open[f], { x = x, row = row, n = node.n + 1, from = node, move = MOVES[i] })
          lowest, highest = min(lowest, f), max(highest, f)
        end
      end
    end
  end
  local plan = {}
  local node = best
  while node.from do
    table.insert(plan, 1, node.move)
    node = node.from
  end
  return plan, best.row == S.HOME_ROW
end

-- Il tasto che la demo preme in questo passo (o nil). slip = quanto
-- spesso si distrae: aspetta un attimo e poi segue un piano ormai vecchio
function M.demoInput(g, rnd, slip)
  local f = g.frog
  if g.phase ~= "play" or f.hop then return nil end
  if g.planWait > 0 then
    g.planWait = g.planWait - 1
    if g.planWait > 0 then return nil end
  end
  if not g.plan or #g.plan == 0 then
    g.plan = M.findPlan(g)
    if #g.plan == 0 then g.plan = { "wait" } end
  end
  local steps = floor(S.HOP * 60 + 0.5)
  if slip and rnd() < slip then
    g.planWait = steps + 1
    return nil
  end
  local move = table.remove(g.plan, 1)
  if move == "wait" then g.planWait = steps return nil end
  return move
end

return M
