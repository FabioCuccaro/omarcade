-- =========================================================
-- games/swarm/logic.lua – le regole del tower defense, senza love.*
--
--   local g = Logic.newGame(1)            -- 1 = prima mappa
--   Logic.build(g, "dart", col, row)      -- true | false, motivo
--   Logic.upgrade(g, tower), Logic.sell(g, tower)
--   Logic.nextWave(g)
--   local events = Logic.update(g, dt)    -- cosa è successo nel passo
--
-- Tre idee che valgono per ogni gioco con unità su un percorso:
--   1) un insetto è solo una DISTANZA percorsa (d) lungo il sentiero:
--      posizione, direzione e "chi è più avanti" si ricavano da lì;
--   2) le ondate sono dati (settings.lua) consumati da una coda di
--      gruppi, ognuno con il suo orologio;
--   3) la logica non disegna e non suona: racconta EVENTI
--      { "kill", insetto, soldi } che play.lua trasforma in effetti.
-- =========================================================

local S = require("games.swarm.settings")

local M = {}

M.TOWER = {}
for _, t in ipairs(S.TOWERS) do M.TOWER[t.id] = t end

function M.key(col, row) return (row - 1) * S.COLS + col end

-- ---------------------------------------------------------
-- I percorsi: punti + distanza di ognuno dall'inizio
-- ---------------------------------------------------------
function M.newPath(points)
  local p = { points = points, at = { 0 } }
  for i = 2, #points do
    local a, b = points[i - 1], points[i]
    p.at[i] = p.at[i - 1] + math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
  end
  p.length = p.at[#points]
  return p
end

-- Dov'è chi ha percorso d: x, y (in caselle) e angolo di marcia
function M.pointAt(path, d)
  d = math.max(0, math.min(path.length, d))
  local i = 2
  while i < #path.points and path.at[i] < d do i = i + 1 end
  local a, b = path.points[i - 1], path.points[i]
  local k = (d - path.at[i - 1]) / (path.at[i] - path.at[i - 1])
  local dx, dy = b[1] - a[1], b[2] - a[2]
  return a[1] + dx * k, a[2] + dy * k, math.atan2(dy, dx)
end

-- ---------------------------------------------------------
-- La mappa pronta da usare: sentieri, rotte di volo e caselle
--   cell[key] = "path" | "rock" | "core" | nil (si può costruire)
-- ---------------------------------------------------------
function M.newMap(index)
  local info = S.MAPS[index]
  local map = { info = info, paths = {}, air = {}, cell = {} }
  for i, points in ipairs(info.paths) do
    local path = M.newPath(points)
    map.paths[i] = path
    -- chi vola va dritto dall'ingresso al core
    map.air[i] = M.newPath({ points[1], points[#points] })
    for d = 0, path.length do
      local x, y = M.pointAt(path, d)
      if x >= 1 then map.cell[M.key(x, y)] = "path" end
    end
    local last = points[#points]
    map.core = { last[1], last[2] }
  end
  map.cell[M.key(map.core[1], map.core[2])] = "core"
  for _, r in ipairs(info.rocks) do map.cell[M.key(r[1], r[2])] = "rock" end
  return map
end

function M.newGame(mapIndex)
  return {
    map = M.newMap(mapIndex), mapIndex = mapIndex,
    phase = "build",        -- build | wave | won | lost
    wave = 0,               -- l'ultima ondata chiamata
    unpaid = 0,             -- ondate chiamate e non ancora premiate
    money = S.START_MONEY, lives = S.START_LIVES,
    towers = {}, grid = {}, bugs = {}, shots = {}, groups = {},
    kills = 0, time = 0, leaks = {},
  }
end

-- ---------------------------------------------------------
-- Costruire, potenziare, vendere
-- ---------------------------------------------------------
function M.over(g) return g.phase == "won" or g.phase == "lost" end

function M.canPlace(g, col, row)
  if col < 1 or col > S.COLS or row < 1 or row > S.ROWS then return false end
  local k = M.key(col, row)
  return not g.map.cell[k] and not g.grid[k]
end

function M.build(g, id, col, row)
  if M.over(g) then return false, "over" end
  if not M.canPlace(g, col, row) then return false, "blocked" end
  local info = M.TOWER[id]
  if g.money < info.cost[1] then return false, "money" end
  g.money = g.money - info.cost[1]
  local t = { info = info, col = col, row = row, level = 1, wait = 0,
              spent = info.cost[1], angle = -math.pi / 2, dealt = 0 }
  g.towers[#g.towers + 1] = t
  g.grid[M.key(col, row)] = t
  return true, t
end

function M.upgradeCost(t) return t.info.cost[t.level + 1] end

function M.upgrade(g, t)
  local cost = M.upgradeCost(t)
  if M.over(g) or not cost then return false, "max" end
  if g.money < cost then return false, "money" end
  g.money = g.money - cost
  t.level, t.spent = t.level + 1, t.spent + cost
  return true
end

function M.sellValue(t) return math.floor(t.spent * S.SELL_BACK) end

function M.sell(g, t)
  if M.over(g) then return false end
  for i, other in ipairs(g.towers) do
    if other == t then
      table.remove(g.towers, i)
      g.grid[M.key(t.col, t.row)] = nil
      g.money = g.money + M.sellValue(t)
      return true
    end
  end
  return false
end

-- ---------------------------------------------------------
-- Ondate
-- ---------------------------------------------------------
-- Si può chiamare la prossima quando tutti quelli di adesso sono usciti
function M.canCall(g)
  return not M.over(g) and g.wave < #S.WAVES and #g.groups == 0
end

-- Restituisce true e il premio se l'hai chiamata in anticipo
function M.nextWave(g)
  if not M.canCall(g) then return false end
  local early = g.phase == "wave" and S.EARLY_BONUS or 0
  g.money = g.money + early
  g.wave, g.unpaid = g.wave + 1, g.unpaid + 1
  g.phase = "wave"
  for i, w in ipairs(S.WAVES[g.wave]) do
    g.groups[#g.groups + 1] = { kind = w[1], left = w[2], every = w[3], wait = w[4],
      scale = S.hpScale(g.wave) * g.map.info.hp, gate = i }
  end
  return true, early
end

local function spawn(g, kind, scale, gate, d)
  local info = S.BUGS[kind]
  local routes = info.flies and g.map.air or g.map.paths
  local bug = { kind = kind, info = info, path = routes[(gate - 1) % #routes + 1],
                d = d or 0, scale = scale, gate = gate, slow = 0, slowTime = 0, walked = 0 }
  bug.hp = info.hp * scale
  bug.max = bug.hp
  bug.x, bug.y, bug.angle = M.pointAt(bug.path, bug.d)
  g.bugs[#g.bugs + 1] = bug
  return bug
end
M.spawn = spawn

-- ---------------------------------------------------------
-- Combattimento
-- ---------------------------------------------------------
local function speedOf(bug)
  return bug.info.speed * (bug.slowTime > 0 and 1 - bug.slow or 1)
end

local function hurt(g, bug, damage, pierce, tower)
  if bug.hp <= 0 then return end
  local real = pierce and damage or math.max(1, damage - bug.info.armor)
  tower.dealt = tower.dealt + math.min(real, bug.hp)
  bug.hp = bug.hp - real
end

local function near(bug, x, y, r)
  local dx, dy = bug.x - x, bug.y - y
  return dx * dx + dy * dy <= r * r
end

-- Il bersaglio: tra quelli a tiro, a chi manca meno strada (il più pericoloso)
function M.target(g, t)
  local best, bestLeft
  for _, b in ipairs(g.bugs) do
    if b.hp > 0 and (t.info.air or not b.info.flies) and near(b, t.col, t.row, t.info.range[t.level]) then
      local left = (b.path.length - b.d) / b.info.speed
      if not best or left < bestLeft then best, bestLeft = b, left end
    end
  end
  return best
end

local function fire(g, t, bug, events)
  local info, lv = t.info, t.level
  t.angle = math.atan2(bug.y - t.row, bug.x - t.col)
  if info.slow then
    -- CHILL: un'onda che prende tutti quelli intorno
    for _, b in ipairs(g.bugs) do
      if b.hp > 0 and near(b, t.col, t.row, info.range[lv]) then
        hurt(g, b, info.damage[lv], info.pierce, t)
        -- due CHILL non si sommano: vale il più forte
        if b.slowTime <= 0 or info.slow[lv] >= b.slow then b.slow = info.slow[lv] end
        b.slowTime = info.slowTime
      end
    end
  elseif info.speed then
    -- DART insegue; BLAST mira a dove l'insetto SARÀ quando arriva
    local shot = { tower = t, info = info, x = t.col, y = t.row, target = bug, tx = bug.x, ty = bug.y,
                   damage = info.damage[lv], splash = info.splash and info.splash[lv] }
    if shot.splash then
      local flight = math.sqrt((bug.x - t.col) ^ 2 + (bug.y - t.row) ^ 2) / info.speed
      shot.tx, shot.ty = M.pointAt(bug.path, bug.d + speedOf(bug) * flight)
    end
    g.shots[#g.shots + 1] = shot
  else
    hurt(g, bug, info.damage[lv], info.pierce, t)
  end
  events[#events + 1] = { "fire", t, bug.x, bug.y }
end

local function moveShots(g, dt, events)
  for i = #g.shots, 1, -1 do
    local s = g.shots[i]
    if not s.splash and s.target.hp > 0 then s.tx, s.ty = s.target.x, s.target.y end
    local dx, dy = s.tx - s.x, s.ty - s.y
    local dist, step = math.sqrt(dx * dx + dy * dy), s.info.speed * dt
    if dist <= step then
      table.remove(g.shots, i)
      if s.splash then
        for _, b in ipairs(g.bugs) do
          if not b.info.flies and near(b, s.tx, s.ty, s.splash) then hurt(g, b, s.damage, false, s.tower) end
        end
        events[#events + 1] = { "boom", s.tx, s.ty, s.splash }
      else
        hurt(g, s.target, s.damage, false, s.tower)
      end
    else
      s.x, s.y = s.x + dx / dist * step, s.y + dy / dist * step
    end
  end
end

-- ---------------------------------------------------------
-- Un passo di gioco
-- ---------------------------------------------------------
function M.update(g, dt)
  local events = {}
  if g.phase ~= "wave" then return events end
  g.time = g.time + dt

  for i = #g.groups, 1, -1 do
    local q = g.groups[i]
    q.wait = q.wait - dt
    if q.wait <= 0 then
      spawn(g, q.kind, q.scale, q.gate + q.left)   -- con due ingressi, uno a testa
      q.left, q.wait = q.left - 1, q.wait + q.every
      if q.left == 0 then table.remove(g.groups, i) end
    end
  end

  for _, b in ipairs(g.bugs) do
    b.d = b.d + speedOf(b) * dt
    b.slowTime = math.max(0, b.slowTime - dt)
    b.x, b.y, b.angle = M.pointAt(b.path, b.d)
  end

  for _, t in ipairs(g.towers) do
    t.wait = math.max(0, t.wait - dt)
    if t.wait == 0 then
      local bug = M.target(g, t)
      if bug then
        fire(g, t, bug, events)
        t.wait = t.info.every
      end
    end
  end
  moveShots(g, dt, events)

  -- Chi è morto paga, chi è arrivato morde
  for i = #g.bugs, 1, -1 do
    local b = g.bugs[i]
    if b.hp <= 0 then
      table.remove(g.bugs, i)
      g.money, g.kills = g.money + b.info.reward, g.kills + 1
      events[#events + 1] = { "kill", b, b.info.reward }
      if b.info.brood then
        for n = 1, b.info.brood[2] do
          spawn(g, b.info.brood[1], b.scale, b.gate, math.max(0, b.d - (n - 1) * 0.35))
        end
      end
    elseif b.d >= b.path.length then
      table.remove(g.bugs, i)
      g.lives = math.max(0, g.lives - b.info.lives)
      g.leaks[b.kind] = (g.leaks[b.kind] or 0) + 1
      events[#events + 1] = { "leak", b }
    end
  end

  if g.lives == 0 then
    g.phase = "lost"
    events[#events + 1] = { "lost" }
  elseif #g.bugs == 0 and #g.groups == 0 then
    g.shots = {}
    if g.wave == #S.WAVES then
      g.phase = "won"
      events[#events + 1] = { "won" }
    else
      -- Paga per ogni ondata chiusa; gli interessi una volta sola:
      -- chi chiama in anticipo prende EARLY_BONUS ma ne salta uno
      local bonus = 0
      for w = g.wave - g.unpaid + 1, g.wave do bonus = bonus + S.WAVE_BONUS + 2 * w end
      local interest = M.interest(g)
      g.money, g.unpaid, g.phase = g.money + bonus + interest, 0, "build"
      events[#events + 1] = { "clear", bonus, interest }
    end
  end
  return events
end

function M.interest(g)
  return math.min(S.INTEREST_MAX, math.floor(g.money * S.INTEREST))
end

-- Le stelle di una vittoria: 3 senza un graffio, 2 con due terzi delle vite
function M.stars(g)
  if g.phase ~= "won" then return 0 end
  if g.lives == S.START_LIVES then return 3 end
  return g.lives >= S.START_LIVES * 2 / 3 and 2 or 1
end

return M
