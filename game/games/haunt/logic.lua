-- =========================================================
-- games/haunt/logic.lua – le regole di Haunt, senza grafica
-- Una casa infestata: raccogli tutte le scintille, evita i
-- quattro fantasmi, con una batteria sono loro ad aver paura.
--
-- COME CI SI MUOVE
-- Tutti (tu e i fantasmi) vanno da una casella alla prossima:
--   e.x, e.y   la casella da cui si parte
--   e.dx, e.dy la direzione
--   e.t        quanta strada è fatta, da 0 a 1
-- Le decisioni si prendono solo al centro di una casella (t = 0):
-- niente urti con i muri da calcolare, perché in un muro non si va mai.
--
-- COME PENSANO I FANTASMI
-- Ogni fantasma è una piccola macchina a stati:
--   "wait"  aspetta nella stanza  -> "leave" esce dalla porta
--   "roam"  in giro (ronda o caccia, vedi S.PHASES)
--   "eyes"  preso: gli occhi tornano nella stanza -> "leave"
-- e in più g.power > 0 e ghost.scared: ha paura, va a caso.
-- In giro hanno tutti la STESSA regola: a ogni casella prendi la
-- strada più corta verso il tuo bersaglio, senza mai girarti
-- indietro. Cambia solo il bersaglio (M.target), e basta questo per
-- dare a ognuno il suo carattere.
-- La strada più corta viene da una "mappa delle distanze": una
-- visita in ampiezza (BFS) che parte dal bersaglio e scrive su ogni
-- casella quanti passi mancano. Il labirinto non cambia, quindi ogni
-- mappa si calcola una volta sola e si tiene da parte.
-- =========================================================

local S     = require("games.haunt.settings")
local Mazes = require("games.haunt.mazes")

local M = {}

M.DIRS = { up = { 0, -1 }, left = { -1, 0 }, down = { 0, 1 }, right = { 1, 0 } }
local ORDER = { "up", "left", "down", "right" }
M.DOOR_X, M.DOOR_Y = 10, 9
M.OUT_X, M.OUT_Y = 10, 8        -- appena fuori dalla porta
M.HOME_X, M.HOME_Y = 10, 10     -- in mezzo alla stanza
M.GEM_X, M.GEM_Y = 10, 12

-- I quattro fantasmi: l'ordine è anche quello di uscita
M.GHOSTS = {
  { id = "hunter", name = "HUNTER", corner = { 18, 2 } },
  { id = "sly",    name = "SLY",    corner = { 2, 2 } },
  { id = "twin",   name = "TWIN",   corner = { 18, 20 } },
  { id = "guard",  name = "GUARD",  corner = { 2, 20 } },
}

local function key(x, y) return (y - 1) * S.COLS + x end
M.key = key

-- ---------------------------------------------------------
-- Il labirinto: da righe di testo a tabelle veloci da leggere
-- ---------------------------------------------------------
local parsed = {}

function M.maze(index)
  index = (index - 1) % #Mazes + 1
  if parsed[index] then return parsed[index] end
  local src = Mazes[index]
  local m = { index = index, name = src.name, open = {}, room = {}, sparks = {}, batteries = {},
              cells = {}, total = 0, dist = {}, distRoom = {} }
  for y = 1, S.ROWS do
    for x = 1, S.COLS do
      local ch = src.rows[y]:sub(x, x)
      local k = key(x, y)
      if ch == "=" or ch == "H" then
        m.room[k] = true
      elseif ch ~= "#" then
        m.open[k] = true
        m.cells[#m.cells + 1] = { x, y }
        if ch == "." then m.sparks[k] = true; m.total = m.total + 1 end
        if ch == "o" then m.batteries[k] = true; m.total = m.total + 1 end
        if ch == "P" then m.startX, m.startY = x, y end
      end
    end
  end
  parsed[index] = m
  return m
end

-- La casella vicina in una direzione (la riga 10 passa da un lato all'altro)
local function neighbor(x, y, d)
  local nx, ny = x + d[1], y + d[2]
  if nx < 1 then nx = S.COLS elseif nx > S.COLS then nx = 1 end
  return nx, ny
end
M.neighbor = neighbor

-- Si può entrare in (x, y)? inRoom = anche porta e stanza
local function canEnter(m, x, y, inRoom)
  local k = key(x, y)
  return m.open[k] or (inRoom and m.room[k]) or false
end
M.canEnter = canEnter

-- ---------------------------------------------------------
-- Mappa delle distanze da (tx, ty) a ogni casella (BFS)
-- ---------------------------------------------------------
function M.distances(m, tx, ty, inRoom)
  local cache = inRoom and m.distRoom or m.dist
  local tk = key(tx, ty)
  if cache[tk] then return cache[tk] end
  local dist = { [tk] = 0 }
  local queue, head = { { tx, ty } }, 1
  while queue[head] do
    local x, y = queue[head][1], queue[head][2]
    head = head + 1
    local n = dist[key(x, y)] + 1
    for _, name in ipairs(ORDER) do
      local nx, ny = neighbor(x, y, M.DIRS[name])
      if not dist[key(nx, ny)] and canEnter(m, nx, ny, inRoom) then
        dist[key(nx, ny)] = n
        queue[#queue + 1] = { nx, ny }
      end
    end
  end
  cache[tk] = dist
  return dist
end

-- ---------------------------------------------------------
-- Partita, casa, vita
-- ---------------------------------------------------------

-- Tutti al loro posto (inizio casa e dopo ogni vita persa)
local function place(g)
  local m = g.maze
  g.player = { x = m.startX, y = m.startY, dx = 0, dy = 0, t = 0, face = "left" }
  g.want = nil
  g.ghosts = {}
  for i, info in ipairs(M.GHOSTS) do
    local gh = { kind = i, id = info.id, dx = 0, dy = 0, t = 0, scared = false, face = "left" }
    if i == 1 then
      gh.x, gh.y, gh.state = M.OUT_X, M.OUT_Y, "roam"
    else
      gh.x, gh.y, gh.state = M.HOME_X + i - 3, M.HOME_Y, "wait"
      gh.wait = S.RELEASE[i]
    end
    g.ghosts[i] = gh
  end
  g.power, g.chain, g.freeze = 0, 0, 0
  g.phaseIdx, g.phaseLeft = 1, S.PHASES[1]
  g.gem = nil
  g.phase, g.timer = "ready", 0
end

local function newStage(g, stage)
  g.stage = stage
  g.maze = M.maze(stage)
  g.sparks, g.batteries = {}, {}
  for k in pairs(g.maze.sparks) do g.sparks[k] = true end
  for k in pairs(g.maze.batteries) do g.batteries[k] = true end
  g.left = g.maze.total
  g.gems = 0
  place(g)
end

function M.newGame(speed, stage)
  local g = { speed = speed or S.DEFAULT_SPEED, score = 0, lives = S.LIVES, extraGiven = false,
              caught = 0 }
  newStage(g, stage or 1)
  return g
end

-- Ronda o caccia? Le fasi dispari di S.PHASES sono ronde.
function M.hunting(g) return g.phaseIdx % 2 == 0 or g.phaseIdx > #S.PHASES end

function M.powerTime(stage)
  return math.max(S.POWER_MIN, S.POWER_TIME - S.POWER_LESS * (stage - 1))
end

function M.gemPoints(stage) return math.min(S.GEM_MAX, S.GEM * stage) end

function M.position(e) return e.x + e.dx * e.t, e.y + e.dy * e.t end

-- Velocità di un fantasma in questo momento
function M.ghostSpeed(g, gh)
  if gh.state == "eyes" then return S.EYES_SPEED end
  if gh.state == "leave" then return S.LEAVE_SPEED end
  if gh.scared then return S.SCARED_SPEED end
  local v = S.GHOST_SPEED * S.SPEEDS[g.speed].k * S.GHOST_SPEEDUP ^ (g.stage - 1)
  v = math.min(v, S.PLAYER_SPEED * S.GHOST_MAX)
  if gh.y == 10 and (gh.x <= 3 or gh.x >= S.COLS - 2) and gh.dy == 0 then v = v * S.TUNNEL_K end
  return v
end

-- ---------------------------------------------------------
-- Movimento
-- ---------------------------------------------------------
local function setDir(e, name)
  local d = name and M.DIRS[name]
  e.dx, e.dy = d and d[1] or 0, d and d[2] or 0
  if name then e.face = name end
end

-- Dietrofront a metà strada: si riparte dalla casella davanti.
-- Proprio al centro (t = 0) dietro potrebbe esserci un muro.
local function reverse(m, e)
  if e.dx == 0 and e.dy == 0 then return end
  if e.t == 0 then
    local bx, by = neighbor(e.x, e.y, { -e.dx, -e.dy })
    if not canEnter(m, bx, by) then return end
  else
    e.x, e.y = neighbor(e.x, e.y, { e.dx, e.dy })
    e.t = 1 - e.t
  end
  for _, name in ipairs(ORDER) do
    local d = M.DIRS[name]
    if d[1] == -e.dx and d[2] == -e.dy then setDir(e, name) return end
  end
end

-- Avanza di "dist" caselle; a ogni centro chiama choose(e, arrived)
local function advance(e, dist, choose)
  if e.dx == 0 and e.dy == 0 then choose(e, false) end
  if e.dx == 0 and e.dy == 0 then return end
  e.t = e.t + dist
  while e.t >= 1 do
    e.x, e.y = neighbor(e.x, e.y, { e.dx, e.dy })
    e.t = e.t - 1
    choose(e, true)
    if e.dx == 0 and e.dy == 0 then e.t = 0 return end
  end
end

-- ---------------------------------------------------------
-- I bersagli: qui sta il carattere dei fantasmi
-- ---------------------------------------------------------
-- La casella di corridoio più vicina a un punto qualunque
local function nearestOpen(m, x, y)
  local best, bx, by = math.huge, nil, nil
  for _, c in ipairs(m.cells) do
    local d = math.abs(c[1] - x) + math.abs(c[2] - y)
    if d < best then best, bx, by = d, c[1], c[2] end
  end
  return bx, by
end

-- Restituisce x, y del bersaglio, oppure nil = vai a caso
function M.target(g, gh)
  local p, m = g.player, g.maze
  if not M.hunting(g) then
    local c = M.GHOSTS[gh.kind].corner
    return c[1], c[2]
  end
  if gh.id == "sly" then
    -- SLY ti taglia la strada: qualche casella davanti a te
    local x, y = p.x, p.y
    for _ = 1, S.SLY_AHEAD do
      local nx, ny = neighbor(x, y, M.DIRS[p.face])
      if not m.open[key(nx, ny)] then break end
      x, y = nx, ny
    end
    -- già lì? allora viene a prenderti
    if x == gh.x and y == gh.y then return p.x, p.y end
    return x, y
  elseif gh.id == "twin" then
    -- TWIN arriva dal lato opposto a HUNTER: lo specchio, con te in mezzo
    -- (se HUNTER è già addosso si allarga lo stesso, se no lo seguirebbe)
    local h = g.ghosts[1]
    local ox, oy = p.x - h.x, p.y - h.y
    local len = math.abs(ox) + math.abs(oy)
    local k = (len > 0 and len < S.TWIN_WIDE) and S.TWIN_WIDE / len or 1
    local x, y = nearestOpen(m, p.x + ox * k, p.y + oy * k)
    if x == gh.x and y == gh.y then return p.x, p.y end
    return x, y
  elseif gh.id == "guard" then
    -- GUARD protegge le batterie; se passi vicino, insegue
    local d = M.distances(m, p.x, p.y)
    if (d[key(gh.x, gh.y)] or math.huge) <= S.GUARD_SEES then return p.x, p.y end
    local best, bx, by = math.huge, nil, nil
    for k in pairs(g.batteries) do
      if d[k] < best or (d[k] == best and k < key(bx, by)) then
        best, bx, by = d[k], (k - 1) % S.COLS + 1, math.floor((k - 1) / S.COLS) + 1
      end
    end
    return bx, by               -- finite le batterie: nil, gira a caso
  end
  return p.x, p.y               -- HUNTER: dove sei tu
end

-- Al centro di una casella: che strada prende il fantasma?
local function chooseGhost(g, gh, rng)
  local m = g.maze
  if gh.state == "leave" and gh.x == M.OUT_X and gh.y == M.OUT_Y then
    gh.state = "roam"
  elseif gh.state == "eyes" and gh.x == M.HOME_X and gh.y == M.HOME_Y then
    gh.state = "leave"
  end

  -- (nei labirinti non ci sono vicoli ciechi: una strada c'è sempre)
  local inRoom = gh.state ~= "roam"
  local options = {}
  for _, name in ipairs(ORDER) do
    local d = M.DIRS[name]
    local back = (gh.dx ~= 0 or gh.dy ~= 0) and d[1] == -gh.dx and d[2] == -gh.dy
    local nx, ny = neighbor(gh.x, gh.y, d)
    if (inRoom or not back) and canEnter(m, nx, ny, inRoom) then
      options[#options + 1] = { name = name, k = key(nx, ny) }
    end
  end

  local tx, ty
  if gh.state == "leave" then tx, ty = M.OUT_X, M.OUT_Y
  elseif gh.state == "eyes" then tx, ty = M.HOME_X, M.HOME_Y
  elseif not gh.scared then tx, ty = M.target(g, gh) end

  if not tx then
    setDir(gh, options[math.floor(rng() * #options) + 1].name)
    return
  end
  local dist = M.distances(m, tx, ty, inRoom)
  local best, pick = math.huge, options[1]
  for _, o in ipairs(options) do
    local d = dist[o.k] or math.huge
    if d < best then best, pick = d, o end
  end
  setDir(gh, pick.name)
end

-- ---------------------------------------------------------
-- Punti e raccolta
-- ---------------------------------------------------------
local function addScore(g, points, events)
  g.score = g.score + points
  if not g.extraGiven and g.score >= S.EXTRA_AT then
    g.extraGiven = true
    if g.lives < S.MAX_LIVES then
      g.lives = g.lives + 1
      events[#events + 1] = { "extra" }
    end
  end
end

local function turnAround(g)
  for _, gh in ipairs(g.ghosts) do
    if gh.state == "roam" then reverse(g.maze, gh) end
  end
end

local function pickUp(g, events)
  local p = g.player
  local k = key(p.x, p.y)
  if g.sparks[k] then
    g.sparks[k] = nil
    g.left = g.left - 1
    addScore(g, S.SPARK, events)
    events[#events + 1] = { "spark" }
  elseif g.batteries[k] then
    g.batteries[k] = nil
    g.left = g.left - 1
    addScore(g, S.BATTERY, events)
    g.power, g.chain = M.powerTime(g.stage), 0
    turnAround(g)
    for _, gh in ipairs(g.ghosts) do gh.scared = gh.state ~= "eyes" end
    events[#events + 1] = { "battery" }
  else
    return
  end
  local when = S.GEM_WHEN[g.gems + 1]
  if when and g.maze.total - g.left >= when * g.maze.total then
    g.gems = g.gems + 1
    g.gem = S.GEM_TIME
    events[#events + 1] = { "gem_on" }
  end
end

local function movePlayer(g, dt, events)
  local p = g.player
  -- dietrofront: subito, anche a metà casella
  local w = g.want and M.DIRS[g.want]
  if w and (p.dx ~= 0 or p.dy ~= 0) and w[1] == -p.dx and w[2] == -p.dy then
    reverse(g.maze, p)
    g.want = nil
  end
  advance(p, S.PLAYER_SPEED * dt, function(e, arrived)
    if arrived then pickUp(g, events) end
    -- la svolta chiesta resta "in memoria" finché non si può fare
    if g.want then
      local nx, ny = neighbor(e.x, e.y, M.DIRS[g.want])
      if canEnter(g.maze, nx, ny) then
        setDir(e, g.want)
        g.want = nil
        return
      end
    end
    if e.dx ~= 0 or e.dy ~= 0 then
      local nx, ny = neighbor(e.x, e.y, { e.dx, e.dy })
      if not canEnter(g.maze, nx, ny) then setDir(e, nil) end
    end
  end)
end

-- Distanza tra due che si muovono (attraverso il passaggio segreto)
local function apart(a, b)
  local ax, ay = M.position(a)
  local bx, by = M.position(b)
  local dx = math.abs(ax - bx)
  dx = math.min(dx, math.abs(S.COLS - dx))
  return math.sqrt(dx * dx + (ay - by) ^ 2)
end

-- Restituisce true se il passo finisce qui (preso, o fermo un attimo)
local function touchGhosts(g, events)
  for _, gh in ipairs(g.ghosts) do
    if gh.state == "roam" and apart(g.player, gh) < S.TOUCH_DIST then
      if gh.scared then
        g.chain = math.min(#S.CATCH, g.chain + 1)
        g.caught = g.caught + 1
        gh.scared, gh.state = false, "eyes"
        g.freeze = S.CATCH_TIME
        local x, y = M.position(gh)
        addScore(g, S.CATCH[g.chain], events)
        events[#events + 1] = { "catch", S.CATCH[g.chain], x, y }
        return true
      else
        g.lives = g.lives - 1
        g.phase, g.timer = "hit", 0
        events[#events + 1] = { "hit", gh.id }
        return true
      end
    end
  end
end

-- ---------------------------------------------------------
-- UN passo della partita. dir = direzione appena chiesta (o nil).
-- Restituisce la lista degli eventi, che play.lua trasforma in suoni:
--   start, spark, battery, calm, gem_on, gem, catch, extra, hit, clear, over
-- ---------------------------------------------------------
function M.update(g, dt, dir, rng)
  local events = {}
  if dir then g.want = dir end
  g.timer = g.timer + dt

  if g.phase == "ready" then
    if g.timer >= S.READY_TIME then
      g.phase, g.timer = "play", 0
      events[1] = { "start" }
    end
    return events
  elseif g.phase == "hit" then
    if g.timer >= S.HIT_TIME then
      if g.lives <= 0 then
        g.phase, g.timer = "over", 0
        events[1] = { "over" }
      else
        place(g)
      end
    end
    return events
  elseif g.phase == "clear" then
    if g.timer >= S.CLEAR_TIME then newStage(g, g.stage + 1) end
    return events
  elseif g.phase == "over" then
    return events
  end

  if g.freeze > 0 then
    g.freeze = g.freeze - dt
    return events
  end

  -- Gli orologi: la paura ferma quello di ronda e caccia
  if g.power > 0 then
    g.power = g.power - dt
    if g.power <= 0 then
      g.power, g.chain = 0, 0
      for _, gh in ipairs(g.ghosts) do gh.scared = false end
      events[#events + 1] = { "calm" }
    end
  elseif g.phaseIdx <= #S.PHASES then
    g.phaseLeft = g.phaseLeft - dt
    if g.phaseLeft <= 0 then
      g.phaseIdx = g.phaseIdx + 1
      g.phaseLeft = S.PHASES[g.phaseIdx] or 0
      turnAround(g)             -- il dietrofront avvisa che cambia aria
    end
  end
  if g.gem then
    g.gem = g.gem - dt
    if g.gem <= 0 then g.gem = nil end
  end

  movePlayer(g, dt, events)
  local px, py = M.position(g.player)
  if g.gem and math.abs(px - M.GEM_X) + math.abs(py - M.GEM_Y) < 0.6 then
    g.gem = nil
    local pts = M.gemPoints(g.stage)
    addScore(g, pts, events)
    events[#events + 1] = { "gem", pts, M.GEM_X, M.GEM_Y }
  end
  if g.left <= 0 then
    g.phase, g.timer, g.power = "clear", 0, 0
    events[#events + 1] = { "clear" }
    return events
  end
  -- Si controlla due volte, dopo di te e dopo di loro
  if touchGhosts(g, events) then return events end

  for _, gh in ipairs(g.ghosts) do
    if gh.state == "wait" then
      gh.wait = gh.wait - dt
      if gh.wait <= 0 then gh.state = "leave" end
    else
      advance(gh, M.ghostSpeed(g, gh) * dt, function(e) chooseGhost(g, e, rng) end)
    end
  end
  touchGhosts(g, events)
  return events
end

-- ---------------------------------------------------------
-- La demo: il computer gioca. Per ognuna delle direzioni possibili
-- visita le caselle (BFS), ma solo quelle dove arriva PRIMA dei
-- fantasmi, e annota:
--   goal   quanto è lontana la prima cosa da prendere
--   depth  fin dove si può scappare da quella parte
-- Poi va verso la cosa più vicina, ma mai in una strada senza uscita
-- (depth piccola): meglio un giro più lungo che una trappola.
-- ---------------------------------------------------------
local SAFE_DEPTH = 9

-- In quanti passi un fantasma arriva a ogni casella, sapendo che non
-- può girarsi indietro: chi ti segue non chiude la strada davanti.
local function arrivals(g)
  local m, time = g.maze, {}
  local queue, head = {}, 1
  for _, gh in ipairs(g.ghosts) do
    if gh.state == "roam" and not (gh.scared and g.power > 0.6) then
      queue[#queue + 1] = { gh.x, gh.y, gh.dx, gh.dy, 0 }
      time[key(gh.x, gh.y)] = 0
    elseif gh.state == "leave" then
      queue[#queue + 1] = { M.OUT_X, M.OUT_Y, 0, 0, 1 }
      time[key(M.OUT_X, M.OUT_Y)] = 1
    end
  end
  while queue[head] do
    local x, y, dx, dy, n = unpack(queue[head])
    head = head + 1
    for _, name in ipairs(ORDER) do
      local d = M.DIRS[name]
      local forward = n > 0 or (dx == 0 and dy == 0) or (d[1] == dx and d[2] == dy)
      local back = d[1] == -dx and d[2] == -dy and (dx ~= 0 or dy ~= 0)
      local nx, ny = neighbor(x, y, d)
      local k = key(nx, ny)
      if forward and not back and m.open[k] and not time[k] then
        time[k] = n + 1
        queue[#queue + 1] = { nx, ny, d[1], d[2], n + 1 }
      end
    end
  end
  return time
end

function M.demoDir(g)
  local p, m = g.player, g.maze
  if g.phase ~= "play" then return nil end
  g.demoTick = (g.demoTick or 0) + 1
  -- Si ragiona dalla casella dove si può svoltare: a metà strada è la
  -- prossima (tornare indietro invece si può sempre)
  local hx, hy = p.x, p.y
  if p.dx ~= 0 or p.dy ~= 0 then hx, hy = neighbor(hx, hy, { p.dx, p.dy }) end
  local here = key(hx, hy)
  -- una decisione per casella, e comunque non più di una ogni 8 passi
  -- (se no, circondato, tremerebbe avanti e indietro)
  if g.demoTick < (g.demoNext or 0) then return nil end
  if g.demoCell == here and g.demoTick < g.demoNext + 4 then return nil end
  g.demoCell, g.demoNext = here, g.demoTick + 8

  local danger = arrivals(g)
  local prey = {}
  for _, gh in ipairs(g.ghosts) do
    if gh.state == "roam" and gh.scared and g.power > 1 then prey[key(gh.x, gh.y)] = true end
  end
  local pressed = (danger[here] or 99) <= 7

  local function look(first)
    local seen = { [here] = true }
    local queue, head = { { hx, hy, 0 } }, 1
    local goal, depth = nil, 0
    while queue[head] do
      local x, y, n = queue[head][1], queue[head][2], queue[head][3]
      head = head + 1
      for _, name in ipairs(n == 0 and { first } or ORDER) do
        local nx, ny = neighbor(x, y, M.DIRS[name])
        local k = key(nx, ny)
        if m.open[k] and not seen[k] and (danger[k] or 99) > n + 2 then
          seen[k] = true
          depth = n + 1
          if not goal and (g.sparks[k] or prey[k] or (g.gem and nx == M.GEM_X and ny == M.GEM_Y)
             or (g.batteries[k] and (pressed or g.left <= 12))) then
            goal = n + 1
          end
          queue[#queue + 1] = { nx, ny, n + 1 }
        end
      end
    end
    return goal, depth
  end

  local best, pick = -math.huge, nil
  for _, name in ipairs(ORDER) do
    local nx, ny = neighbor(hx, hy, M.DIRS[name])
    if m.open[key(nx, ny)] then
      local goal, depth = look(name)
      local score = 100 * math.min(depth, SAFE_DEPTH) - (goal or 40)
      if depth == 0 then score = (danger[key(nx, ny)] or 99) - 100 end
      if name == p.face then score = score + 0.5 end   -- a pari merito, dritto
      if score > best then best, pick = score, name end
    end
  end
  return pick
end

return M
