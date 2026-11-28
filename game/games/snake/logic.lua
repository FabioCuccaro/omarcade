-- =========================================================
-- games/snake/logic.lua – le regole di Snake
-- Niente love.* qui dentro: si prova da sola (love tests/snake).
--
-- Il campo è una griglia di cols x rows caselle, con x da 0 a
-- cols-1 e y da 0 a rows-1. Il serpente è una lista di caselle
-- { x, y }: snake[1] è la testa, snake[#snake] la coda.
--
-- Idee chiave:
--   - il serpente si muove a PASSI (step), non a pixel: a ogni
--     passo la testa avanza di una casella e la coda la segue
--   - per "crescere" basta NON togliere la coda per un passo
--   - occ[chiave] dice se una casella è occupata, così il controllo
--     "mi sono morso?" è immediato (chiave = y * cols + x)
--   - le svolte vanno in una piccola coda (max 2): se premi
--     su + sinistra velocissimo, il serpente fa tutte e due le
--     svolte nei due passi successivi invece di perderne una
-- =========================================================

local M = {}

M.DIRS = {
  up    = { 0, -1 },
  down  = { 0,  1 },
  left  = { -1, 0 },
  right = { 1,  0 },
}
M.OPPOSITE = { up = "down", down = "up", left = "right", right = "left" }
local ORDER = { "up", "right", "down", "left" }   -- ordine fisso: demo ripetibile

local QUEUE_MAX = 2

local function key(s, x, y)
  return y * s.cols + x
end

-- ---------------------------------------------------------
-- Mette il cibo in una casella libera a caso.
-- rng() restituisce un numero tra 0 e 1 (come love.math.random()).
-- Se non c'è più posto il cibo è nil: hai riempito il campo!
-- ---------------------------------------------------------
function M.placeFood(s, rng)
  local free = {}
  for y = 0, s.rows - 1 do
    for x = 0, s.cols - 1 do
      if not s.occ[key(s, x, y)] then free[#free + 1] = { x = x, y = y } end
    end
  end
  if #free == 0 then
    s.food = nil
  else
    s.food = free[math.floor(rng() * #free) + 1]
  end
  return s.food
end

-- ---------------------------------------------------------
-- Nuova partita.
--   opts.wrap = true: chi esce da un bordo rientra da quello opposto
--   opts.len  = lunghezza iniziale
-- Il serpente parte a metà campo, orizzontale, verso destra.
-- ---------------------------------------------------------
function M.new(cols, rows, opts, rng)
  opts = opts or {}
  local s = {
    cols = cols, rows = rows,
    wrap = opts.wrap or false,
    snake = {}, occ = {},
    dir = "right", queue = {},
    grow = 0,
    eaten = 0, score = 0, steps = 0,
    alive = true, won = false,
  }
  local len = opts.len or 4
  local hx, hy = math.floor(cols / 2) + 1, math.floor(rows / 2)
  for i = 0, len - 1 do
    local c = { x = hx - i, y = hy }
    s.snake[#s.snake + 1] = c
    s.occ[key(s, c.x, c.y)] = true
  end
  M.placeFood(s, rng or math.random)
  return s
end

-- Copia profonda (per la demo, che prova le mosse "per finta")
function M.copy(s)
  local c = {}
  for k, v in pairs(s) do c[k] = v end
  c.snake, c.occ, c.queue = {}, {}, {}
  for i, p in ipairs(s.snake) do c.snake[i] = { x = p.x, y = p.y } end
  for k, v in pairs(s.occ) do c.occ[k] = v end
  for i, d in ipairs(s.queue) do c.queue[i] = d end
  if s.food then c.food = { x = s.food.x, y = s.food.y } end
  return c
end

-- ---------------------------------------------------------
-- Chiede una svolta. Restituisce true se è stata accettata.
-- Non vale tornare indietro su se stessi, né ripetere la
-- direzione che si sta già per prendere.
-- ---------------------------------------------------------
function M.turn(s, dir)
  if not M.DIRS[dir] or not s.alive then return false end
  local last = s.queue[#s.queue] or s.dir
  if dir == last or dir == M.OPPOSITE[last] then return false end
  if #s.queue >= QUEUE_MAX then return false end
  s.queue[#s.queue + 1] = dir
  return true
end

-- ---------------------------------------------------------
-- Dove finisce la testa con la direzione dir? (con il wrap
-- la casella "rientra" dal lato opposto). Restituisce x, y e
-- false se si esce dal campo senza wrap.
-- ---------------------------------------------------------
function M.ahead(s, dir)
  local d = M.DIRS[dir]
  local head = s.snake[1]
  local x, y = head.x + d[1], head.y + d[2]
  if s.wrap then
    return x % s.cols, y % s.rows, true
  end
  local inside = x >= 0 and x < s.cols and y >= 0 and y < s.rows
  return x, y, inside
end

-- La casella (x, y) è un passo sicuro? La coda si sposta nello
-- stesso passo, quindi la sua casella è libera (se non stiamo crescendo).
local function safe(s, x, y, inside)
  if not inside then return false end
  if not s.occ[key(s, x, y)] then return true end
  local tail = s.snake[#s.snake]
  return s.grow == 0 and tail.x == x and tail.y == y and #s.snake > 1
end

-- ---------------------------------------------------------
-- UN passo del serpente. Restituisce cosa è successo:
--   "move" | "eat" | "die" | "win"
-- e, per "eat", i punti guadagnati.
-- level(eaten) serve per i punti: lo passa chi chiama (vedi M.level).
-- ---------------------------------------------------------
function M.step(s, rng, foodPerLevel, points)
  if not s.alive then return "die" end
  if #s.queue > 0 then s.dir = table.remove(s.queue, 1) end

  local x, y, inside = M.ahead(s, s.dir)
  if not safe(s, x, y, inside) then
    s.alive = false
    s.hit = { x = x, y = y }   -- dove ha sbattuto (per il disegno)
    return "die"
  end

  -- Prima la coda (se non cresce), poi la testa: così inseguirsi
  -- la coda è permesso, come nel gioco vero.
  if s.grow > 0 then
    s.grow = s.grow - 1
  else
    local tail = table.remove(s.snake)
    s.occ[key(s, tail.x, tail.y)] = nil
  end
  table.insert(s.snake, 1, { x = x, y = y })
  s.occ[key(s, x, y)] = true
  s.steps = s.steps + 1

  if s.food and s.food.x == x and s.food.y == y then
    s.eaten = s.eaten + 1
    s.grow = s.grow + 1
    local gained = (points or 10) * M.level(s.eaten - 1, foodPerLevel)
    s.score = s.score + gained
    if not M.placeFood(s, rng or math.random) then
      s.won, s.alive = true, false
      return "win", gained
    end
    return "eat", gained
  end
  return "move"
end

-- ---------------------------------------------------------
-- Livello (da 1) e velocità in base ai cibi mangiati.
-- cfg = la tabella settings (BASE_STEP, LEVEL_STEP, MIN_STEP, FOOD_PER_LEVEL)
-- ---------------------------------------------------------
function M.level(eaten, foodPerLevel)
  return math.floor(eaten / (foodPerLevel or 5)) + 1
end

function M.interval(eaten, cfg)
  local lv = M.level(eaten, cfg.FOOD_PER_LEVEL)
  return math.max(cfg.MIN_STEP, cfg.BASE_STEP - (lv - 1) * cfg.LEVEL_STEP)
end

-- =========================================================
-- Demo: il computer gioca da solo.
--   1) cerca la strada più corta verso il cibo (BFS, una
--      "macchia d'olio" che si allarga di una casella alla volta)
--   2) prima di seguirla, la percorre PER FINTA su una copia:
--      se dopo aver mangiato riesce ancora a raggiungere la
--      propria coda, non si è chiuso in trappola -> vai
--   3) altrimenti insegue la coda (prende tempo e resta sicuro)
--   4) se nemmeno quello, la mossa sicura con più spazio libero
-- =========================================================

-- Vicini "camminabili" di una casella, nell'ordine ORDER
local function neighbours(s, x, y)
  local out = {}
  for _, dir in ipairs(ORDER) do
    local d = M.DIRS[dir]
    local nx, ny = x + d[1], y + d[2]
    local inside = nx >= 0 and nx < s.cols and ny >= 0 and ny < s.rows
    if s.wrap then nx, ny, inside = nx % s.cols, ny % s.rows, true end
    if inside then out[#out + 1] = { x = nx, y = ny, dir = dir } end
  end
  return out
end

-- BFS dalla testa: restituisce la prima direzione della strada più
-- corta verso (tx, ty), e la lunghezza. Il corpo è un muro, tranne
-- la coda se freeTail (si sarà spostata quando ci arriviamo).
local function bfs(s, tx, ty, freeTail)
  local head = s.snake[1]
  local tail = s.snake[#s.snake]
  local seen = { [key(s, head.x, head.y)] = true }
  local list = { { x = head.x, y = head.y, first = nil, dist = 0 } }
  local i = 1
  while i <= #list do
    local cur = list[i]
    i = i + 1
    for _, n in ipairs(neighbours(s, cur.x, cur.y)) do
      local k = key(s, n.x, n.y)
      if not seen[k] then
        seen[k] = true
        local isTarget = n.x == tx and n.y == ty
        local blocked = s.occ[k] and not (freeTail and n.x == tail.x and n.y == tail.y)
        if isTarget and not blocked then
          return cur.first or n.dir, cur.dist + 1
        end
        if not blocked then
          list[#list + 1] = { x = n.x, y = n.y, first = cur.first or n.dir, dist = cur.dist + 1 }
        end
      end
    end
  end
  return nil
end

-- Quante caselle libere si raggiungono dalla testa (flood fill)
local function space(s)
  local head = s.snake[1]
  local seen = { [key(s, head.x, head.y)] = true }
  local list = { head }
  local i, n = 1, 0
  while i <= #list do
    local cur = list[i]
    i = i + 1
    for _, nb in ipairs(neighbours(s, cur.x, cur.y)) do
      local k = key(s, nb.x, nb.y)
      if not seen[k] and not s.occ[k] then
        seen[k] = true
        n = n + 1
        list[#list + 1] = nb
      end
    end
  end
  return n
end

-- Dopo aver preso la direzione dir, la coda resta raggiungibile?
local function tailReachable(s)
  if #s.snake < 3 then return true end
  local tail = s.snake[#s.snake]
  return bfs(s, tail.x, tail.y, true) ~= nil
end

function M.autoDir(s)
  if not s.alive then return nil end

  -- 1 + 2: strada verso il cibo, provata per finta fino in fondo
  if s.food then
    local dir = bfs(s, s.food.x, s.food.y, false)
    if dir then
      local sim = M.copy(s)
      sim.queue = {}
      local guard = sim.cols * sim.rows
      repeat
        local d = bfs(sim, sim.food.x, sim.food.y, false)
        if not d then break end
        sim.queue = { d }
        local ev = M.step(sim, function() return 0 end)
        guard = guard - 1
      until ev ~= "move" or guard <= 0
      if sim.won or (sim.alive and tailReachable(sim)) then return dir end
    end
  end

  -- 3 + 4: tra le mosse sicure, la migliore "per sopravvivere":
  -- prima quelle da cui si vede la coda, poi quella con più spazio
  local best, bestScore = nil, -1
  for _, dir in ipairs(ORDER) do
    if dir ~= M.OPPOSITE[s.dir] then
      local x, y, inside = M.ahead(s, dir)
      if safe(s, x, y, inside) then
        local sim = M.copy(s)
        sim.queue = { dir }
        M.step(sim, function() return 0 end)
        if sim.alive or sim.won then
          local score = space(sim)
          if tailReachable(sim) then score = score + 10000 end
          if score > bestScore then best, bestScore = dir, score end
        end
      end
    end
  end
  return best or s.dir
end

return M
