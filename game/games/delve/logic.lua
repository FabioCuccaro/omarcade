-- =========================================================
-- games/delve/logic.lua – le REGOLE di DELVE, senza love.*
-- Un roguelike a turni: tu fai una cosa, poi la fa ogni nemico.
--
--   local g = Logic.new({ level = "normal", seed = 123 })
--   Logic.act(g, { type = "move", dir = 1..4 })   -- su, destra, giù, sinistra
--   Logic.act(g, { type = "wait" | "descend" })
--   Logic.act(g, { type = "use", slot = 1..n })
--   Logic.act(g, { type = "perk", pick = 1..3 })  -- quando g.choice c'è
--     -> true se la mossa è valida (e il turno è passato)
--
-- Dopo ogni act, g.events è la lista di quello che è successo ("hit",
-- "die", "pick"...): lo schermo la usa per suoni e animazioni. Così le
-- regole non sanno nulla di grafica, e i test e il computer (bot.lua)
-- giocano alla stessa identica partita.
--
-- NIENTE DADI nei combattimenti: il danno è atk - def, almeno 1. Il caso
-- decide la mappa, gli oggetti e chi si sveglia; il resto è una scelta tua.
-- =========================================================
local Dungeon = require("core.dungeon")
local Rng     = require("core.rng")
local S       = require("games.delve.settings")

local M = {}
M.VERSION = 1
local DIRS = Dungeon.DIRS
local WALL, FLOOR, DOOR, STAIRS = Dungeon.WALL, Dungeon.FLOOR, Dungeon.DOOR, Dungeon.STAIRS

local function emit(g, e) g.events[#g.events + 1] = e end

-- ---------------------------------------------------------
-- Domande
-- ---------------------------------------------------------
function M.foeAt(g, i)
  for _, f in ipairs(g.foes) do if f.at == i then return f end end
end
function M.itemAt(g, i)
  for _, it in ipairs(g.items) do if it.at == i then return it end end
end
function M.bagSize(g) return S.BAG + 2 * (g.perks.pockets or 0) end
function M.attack(g) return g.hero.atk + (g.perks.sharp or 0) end
function M.damage(g, atk) return math.max(1, atk - g.hero.def) end
function M.isOver(g) return g.over ~= nil end

function M.score(g)
  local p = S.POINTS
  return g.gold * p.gold + g.xp * p.xp + (g.depth - 1) * p.floor + (g.over == "won" and p.win or 0)
end

local function occupied(g, i) return i == g.hero.at or M.foeAt(g, i) ~= nil end

-- Una porta chiusa ferma lo sguardo; con qualcuno sopra è aperta
local function transparent(g)
  local cells = g.map.cells
  return function(i)
    local c = cells[i]
    return c ~= WALL and (c ~= DOOR or occupied(g, i))
  end
end

-- Il nemico si vede? (uno SPETTRO dentro un muro sì, se il muro è in vista)
function M.visible(g, f) return g.vis[f.at] == true end

function M.inSight(g)
  local out = {}
  for _, f in ipairs(g.foes) do if M.visible(g, f) then out[#out + 1] = f end end
  return out
end

local function dist(g, a, b)
  local ax, ay = Dungeon.xy(g.map, a)
  local bx, by = Dungeon.xy(g.map, b)
  return math.abs(ax - bx) + math.abs(ay - by)
end
M.dist = dist

function M.look(g)
  g.vis = Dungeon.fov(g.map, g.hero.at, S.SIGHT, transparent(g))
  for i in pairs(g.vis) do g.seen[i] = true end
end

-- ---------------------------------------------------------
-- Le caselle in pericolo al prossimo turno: { [i] = danno }
-- Orchi e arcieri si "annunciano" un turno prima: chi guarda, scansa.
-- ---------------------------------------------------------
local function arrowLine(g, f)
  local out, i, see = {}, f.at, transparent(g)
  for _ = 1, S.SIGHT do
    i = Dungeon.step(g.map, i, DIRS[f.aim])
    if not i or not see(i) then break end
    out[#out + 1] = i
  end
  return out
end
function M.danger(g)
  local out = {}
  for _, f in ipairs(g.foes) do
    if f.aim and not (f.frozen and f.frozen > 0) then
      local cells = f.kind == "ogre" and { f.aim } or arrowLine(g, f)
      for _, i in ipairs(cells) do out[i] = (out[i] or 0) + M.damage(g, S.FOES[f.kind].atk) end
    end
  end
  return out
end

-- ---------------------------------------------------------
-- Un piano nuovo
-- ---------------------------------------------------------
local function spawnFoe(g, kind, at, awake)
  g.nextId = g.nextId + 1
  local f = { id = g.nextId, kind = kind, at = at, hp = S.FOES[kind].hp, awake = awake or false }
  g.foes[#g.foes + 1] = f
  return f
end
M.spawnFoe = spawnFoe

function M.floor(g)
  local rng = g.rng
  local map
  -- stanze quasi sempre; i piani 3 e 5 sono grotte
  if g.depth == 3 or g.depth == 5 then map = Dungeon.cave(S.W, S.H, rng)
  else map = Dungeon.rooms(S.W, S.H, rng, { cols = 3, rows = 2, loops = 2 }) end
  g.map, g.foes, g.items, g.seen = map, {}, {}, {}
  g.hunt, g.dodged = nil, 0  -- memoria del computer (bot.lua)

  local free = {}
  for i, c in ipairs(map.cells) do if c == FLOOR then free[#free + 1] = i end end
  rng:shuffle(free)
  -- si parte in un punto a caso; le scale nel più lontano da lì
  g.hero.at = table.remove(free)
  local far = Dungeon.distances(map, g.hero.at)
  local goal
  for _, i in ipairs(free) do if not goal or far[i] > far[goal] then goal = i end end
  local function take(minDist)
    for k = #free, 1, -1 do
      local i = free[k]
      if i ~= goal and far[i] >= (minDist or 0) then return table.remove(free, k) end
    end
  end

  if g.depth < S.FLOORS then map.cells[goal] = STAIRS
  else g.items[1] = { kind = "amulet", at = goal } end

  local function put(kind, n) g.items[#g.items + 1] = { kind = kind, at = take(3), n = n } end
  if S.POTION_FLOORS[g.depth] then put("potion") end
  if S.GEAR[g.depth] then put(S.GEAR[g.depth]) end
  local weights = {}
  for k, it in pairs(S.ITEMS) do weights[k] = it.weight end
  for _ = 1, S.ITEM_COUNT do put(rng:weighted(weights, S.ITEM_ORDER)) end
  for _ = 1, S.GOLD_COUNT do put("gold", rng:int(1, 3) + g.depth) end

  weights = {}
  for k, f in pairs(S.FOES) do
    if g.depth >= f.from and g.depth <= f.to then weights[k] = f.weight end
  end
  for _ = 1, S.FOE_COUNT[g.depth] do
    local at = take(7)
    if at then spawnFoe(g, rng:weighted(weights, S.FOE_ORDER), at, not rng:chance(S.ASLEEP)) end
  end
  -- l'amuleto ha un guardiano, sveglio solo quando ti vede
  if g.depth == S.FLOORS then
    for _, d in ipairs(DIRS) do
      local n = Dungeon.step(map, goal, d)
      if n and map.cells[n] ~= WALL and not occupied(g, n) then spawnFoe(g, "ogre", n) break end
    end
  end

  if g.perks.scout then
    for i, c in ipairs(map.cells) do if c == STAIRS then g.seen[i] = true end end
    for _, it in ipairs(g.items) do g.seen[it.at] = true end
  end
  M.look(g)
end

function M.new(opts)
  opts = opts or {}
  local lv = S.LEVELS[S.DEFAULT_LEVEL]
  for _, l in ipairs(S.LEVELS) do if l.id == opts.level then lv = l end end
  local seed = opts.seed or 1
  local g = {
    v = M.VERSION, level = lv.id, seed = seed, rng = Rng.new(seed),
    depth = 1, turn = 0, gold = 0, xp = 0, rank = 1, kills = 0, nextId = 0,
    hero = { at = 1, hp = lv.hp, max = lv.hp, atk = 1, def = 0 },
    bag = {}, perks = {}, events = {},
  }
  g.hero.atk = 2
  for _ = 1, lv.potions do g.bag[#g.bag + 1] = "potion" end
  M.floor(g)
  return g
end

-- ---------------------------------------------------------
-- Danni
-- ---------------------------------------------------------
local function offerPerks(g)
  local list = {}
  for _, k in ipairs(S.PERK_ORDER) do
    if (g.perks[k] or 0) < S.PERKS[k].max then list[#list + 1] = k end
  end
  g.rng:shuffle(list)
  g.choice = { list[1], list[2], list[3] }
  emit(g, { type = "levelup" })
end

local function checkRank(g)
  if not g.choice and not g.over and S.XP[g.rank] and g.xp >= S.XP[g.rank] then
    g.rank = g.rank + 1
    offerPerks(g)
  end
end

function M.hurtFoe(g, f, n, how)
  f.hp = f.hp - n
  f.awake = true
  emit(g, { type = "hit", id = f.id, at = f.at, n = n, how = how })
  if f.hp <= 0 then
    for k, o in ipairs(g.foes) do if o == f then table.remove(g.foes, k) break end end
    g.xp = g.xp + S.FOES[f.kind].xp
    g.kills = g.kills + 1
    emit(g, { type = "die", id = f.id, kind = f.kind, at = f.at })
    if g.perks.leech and g.kills % 2 == 0 and g.hero.hp < g.hero.max then
      g.hero.hp = g.hero.hp + 1
      emit(g, { type = "heal", n = 1 })
    end
  elseif f.kind == "slime" and f.hp >= 2 then
    -- si divide: metà vita a ciascuno, se accanto c'è posto
    for _, d in ipairs(DIRS) do
      local n2 = Dungeon.step(g.map, f.at, d)
      if n2 and g.map.cells[n2] ~= WALL and not occupied(g, n2) then
        local half = math.floor(f.hp / 2)
        f.hp = f.hp - half
        local twin = spawnFoe(g, "slime", n2, true)
        twin.hp, twin.new = half, true
        emit(g, { type = "split", id = twin.id, from = f.at, at = n2 })
        break
      end
    end
  end
end

local function hurtHero(g, f, how)
  local n = M.damage(g, S.FOES[f.kind].atk)
  g.hero.hp = g.hero.hp - n
  emit(g, { type = "hurt", n = n, by = f.kind, from = f.at, id = f.id, how = how })
  if g.hero.hp <= 0 then
    g.hero.hp = 0
    g.over, g.killer = "dead", f.kind
    emit(g, { type = "dead", by = f.kind })
  elseif g.perks.thorns and how ~= "arrow" then
    M.hurtFoe(g, f, 1, "thorns")
  end
end

-- ---------------------------------------------------------
-- I nemici. Ogni "cervello" fa UNA cosa a turno.
--   way = mappa delle distanze da te: scendere di uno = avvicinarsi
-- ---------------------------------------------------------
local function moveFoe(g, f, i)
  emit(g, { type = "walk", id = f.id, from = f.at, to = i })
  f.at = i
end

local function approach(g, f, way)
  local best
  for _, d in ipairs(DIRS) do
    local n = Dungeon.step(g.map, f.at, d)
    if n and way[n] and not occupied(g, n) and way[n] < (way[best or f.at] or math.huge) then best = n end
  end
  if best then moveFoe(g, f, best) end
  return best
end

local function near(g, f) return dist(g, f.at, g.hero.at) == 1 end

-- Riga o colonna libera fino a te: la direzione, o nil
local function lineTo(g, f)
  local fx, fy = Dungeon.xy(g.map, f.at)
  local hx, hy = Dungeon.xy(g.map, g.hero.at)
  if fx ~= hx and fy ~= hy then return nil end
  local see = transparent(g)
  for k, d in ipairs(DIRS) do
    local i = f.at
    for _ = 1, S.SIGHT do
      i = Dungeon.step(g.map, i, d)
      if not i or not see(i) then break end
      if i == g.hero.at then return k end
      if M.foeAt(g, i) then break end      -- non spara addosso agli amici
    end
  end
end

local BRAINS = {}

function BRAINS.rat(g, f, way)
  if near(g, f) then hurtHero(g, f) else approach(g, f, way) end
end
BRAINS.goblin, BRAINS.slime = BRAINS.rat, BRAINS.rat

function BRAINS.bat(g, f, way)
  if g.rng:chance(0.4) then
    local d = DIRS[g.rng:int(1, 4)]
    local n = Dungeon.step(g.map, f.at, d)
    if n and g.map.cells[n] ~= WALL and not occupied(g, n) then moveFoe(g, f, n) end
    return
  end
  BRAINS.rat(g, f, way)
end

function BRAINS.archer(g, f, way)
  if f.aim then
    -- la freccia parte lungo la linea annunciata e colpisce il primo
    local last
    for _, i in ipairs(arrowLine(g, f)) do
      last = i
      if occupied(g, i) then break end
    end
    f.aim = nil
    emit(g, { type = "arrow", from = f.at, to = last or f.at })
    if last == g.hero.at then hurtHero(g, f, "arrow")
    elseif last and M.foeAt(g, last) then M.hurtFoe(g, M.foeAt(g, last), S.FOES.archer.atk, "arrow") end
    return
  end
  local d = lineTo(g, f)
  if d then
    f.aim = d
    emit(g, { type = "aim", id = f.id })
  else approach(g, f, way) end
end

function BRAINS.ogre(g, f, way)
  if f.aim then
    local at = f.aim
    f.aim = nil
    emit(g, { type = "smash", id = f.id, from = f.at, at = at })
    if at == g.hero.at then hurtHero(g, f) end
  elseif near(g, f) then
    f.aim = g.hero.at
    emit(g, { type = "aim", id = f.id })
  else approach(g, f, way) end
end

-- Lo spettro ignora i muri: la distanza è quella in linea d'aria
function BRAINS.ghost(g, f)
  if near(g, f) then hurtHero(g, f) return end
  local best, bestD = nil, dist(g, f.at, g.hero.at)
  for _, d in ipairs(DIRS) do
    local n = Dungeon.step(g.map, f.at, d)
    if n and not occupied(g, n) and dist(g, n, g.hero.at) < bestD then best, bestD = n, dist(g, n, g.hero.at) end
  end
  if best then moveFoe(g, f, best) end
end

local function foesTurn(g)
  local way = Dungeon.distances(g.map, g.hero.at)
  local list = {}
  for k, f in ipairs(g.foes) do list[k] = f end    -- copia: possono morire a metà
  -- prima i più vicini: così chi sta davanti libera il posto a chi segue
  table.sort(list, function(a, b)
    local da, db = way[a.at] or 99, way[b.at] or 99
    if da ~= db then return da < db end
    return a.id < b.id
  end)
  local see = transparent(g)
  for _, f in ipairs(list) do
    if g.over then return end
    if f.hp > 0 then
      if f.new then f.new = nil                    -- appena nato: aspetta
      elseif (f.frozen or 0) > 0 then f.frozen = f.frozen - 1
      elseif not f.awake then
        -- chi dorme si sveglia solo se sei in vista, e non subito
        local d = dist(g, f.at, g.hero.at)
        if d <= S.SIGHT and Dungeon.sees(g.map, f.at, g.hero.at, see) and g.rng:chance(d <= 2 and 0.35 or 0.15) then
          f.awake = true
          emit(g, { type = "wake", id = f.id, at = f.at })
        end
      else BRAINS[f.kind](g, f, way) end
    end
  end
end

-- ---------------------------------------------------------
-- Le tue azioni
-- ---------------------------------------------------------
local function pick(g)
  local it = M.itemAt(g, g.hero.at)
  if not it then return end
  local def = S.ITEMS[it.kind]
  if def.slot then
    if #g.bag >= M.bagSize(g) then emit(g, { type = "full", kind = it.kind }) return end
    g.bag[#g.bag + 1] = it.kind
  elseif it.kind == "sword" then g.hero.atk = g.hero.atk + 1
  elseif it.kind == "shield" then g.hero.def = g.hero.def + 1
  elseif it.kind == "gold" then g.gold = g.gold + it.n
  elseif it.kind == "amulet" then
    g.over = "won"
    emit(g, { type = "won" })
  end
  for k, o in ipairs(g.items) do if o == it then table.remove(g.items, k) break end end
  emit(g, { type = "pick", kind = it.kind, n = it.n })
end

local function strike(g, f, bonus)
  local n = M.attack(g) + (bonus or 0)
  local sneak = not f.awake
  if sneak then n = n * 2 end                    -- chi dorme prende il doppio
  M.hurtFoe(g, f, n, sneak and "sneak" or nil)
end

-- Combattere fa rumore: chi dorme entro pochi passi si sveglia. Senza,
-- i nemici arriverebbero uno alla volta e basterebbe aspettarli.
local function noise(g)
  local way = Dungeon.distances(g.map, g.hero.at)
  for _, f in ipairs(g.foes) do
    if not f.awake and (way[f.at] or 99) <= S.NOISE then
      f.awake = true
      emit(g, { type = "wake", id = f.id, at = f.at })
    end
  end
end

local ACTIONS = {}

function ACTIONS.move(g, a)
  local d = DIRS[a.dir]
  local to = d and Dungeon.step(g.map, g.hero.at, d)
  if not to then return false end
  local f = M.foeAt(g, to)
  -- lo spettro nel muro si può colpire, ma solo se lo si vede
  if f and (g.map.cells[to] ~= WALL or M.visible(g, f)) then
    emit(g, { type = "swing", dir = a.dir })
    local bonus = g.perks.charge and g.lastDir == a.dir and 2 or 0
    g.lastDir = nil
    strike(g, f, bonus)
    if g.perks.sweep then
      for _, d2 in ipairs(DIRS) do
        local o = M.foeAt(g, Dungeon.step(g.map, g.hero.at, d2) or 0)
        if o and o ~= f and not o.new then strike(g, o) end
      end
    end
    noise(g)
    return true
  end
  if g.map.cells[to] == WALL then return false end
  emit(g, { type = "step", from = g.hero.at, to = to, door = g.map.cells[to] == DOOR })
  g.hero.at = to
  g.lastDir = a.dir
  pick(g)
  return true
end

function ACTIONS.wait(g) g.lastDir = nil return true end

function ACTIONS.descend(g)
  if g.map.cells[g.hero.at] ~= STAIRS then return false end
  g.depth = g.depth + 1
  g.lastDir = nil
  M.floor(g)
  emit(g, { type = "descend" })
  return true, true       -- i nemici del piano nuovo non giocano subito
end

local USE = {}
function USE.potion(g)
  if g.hero.hp >= g.hero.max then return false end
  local n = math.min(S.HEAL, g.hero.max - g.hero.hp)
  g.hero.hp = g.hero.hp + n
  emit(g, { type = "heal", n = n })
  return true
end
function USE.fire(g)
  local list = M.inSight(g)
  if #list == 0 then return false end
  emit(g, { type = "fire" })
  for _, f in ipairs(list) do M.hurtFoe(g, f, S.FIRE, "fire") end
  return true
end
function USE.freeze(g)
  local list = M.inSight(g)
  if #list == 0 then return false end
  emit(g, { type = "freeze" })
  for _, f in ipairs(list) do f.frozen, f.aim = S.FREEZE, nil end
  return true
end
function USE.blink(g)
  -- lontano da qui e, se si può, lontano da tutti
  local best, bestScore
  for i, c in ipairs(g.map.cells) do
    if c == FLOOR and not occupied(g, i) then
      local v = math.min(12, dist(g, i, g.hero.at)) + g.rng:next() * 4
      for _, f in ipairs(g.foes) do
        if f.awake then v = v - math.max(0, 7 - dist(g, i, f.at)) end
      end
      if not best or v > bestScore then best, bestScore = i, v end
    end
  end
  if not best then return false end
  emit(g, { type = "blink", from = g.hero.at, to = best })
  g.hero.at = best
  pick(g)
  return true
end
function USE.knife(g)
  local best, bestD
  for _, f in ipairs(M.inSight(g)) do
    local d = dist(g, f.at, g.hero.at)
    if not best or d < bestD then best, bestD = f, d end
  end
  if not best then return false end
  emit(g, { type = "knife", from = g.hero.at, to = best.at })
  M.hurtFoe(g, best, S.KNIFE, "knife")
  return true
end

-- Se l'oggetto adesso non serve (vita piena, nessuno in vista) non si
-- spreca: la mossa non vale e resta nella borsa
function ACTIONS.use(g, a)
  local kind = g.bag[a.slot]
  if not kind then return false end
  table.remove(g.bag, a.slot)
  if not USE[kind](g) then
    table.insert(g.bag, a.slot, kind)
    emit(g, { type = "useless", kind = kind })
    return false
  end
  g.lastDir = nil
  return true
end

local function takePerk(g, k)
  local id = g.choice and g.choice[k]
  if not id then return false end
  g.perks[id] = (g.perks[id] or 0) + 1
  g.choice = nil
  if id == "tough" then
    g.hero.max, g.hero.hp = g.hero.max + 3, g.hero.hp + 3
  elseif id == "scout" then
    for i, c in ipairs(g.map.cells) do if c == STAIRS then g.seen[i] = true end end
    for _, it in ipairs(g.items) do g.seen[it.at] = true end
  end
  emit(g, { type = "perk", id = id })
  checkRank(g)
  return true
end

function M.act(g, a)
  g.events = {}
  if g.over then return false end
  if a.type == "perk" then return takePerk(g, a.pick) end
  if g.choice then return false end
  local ok, quiet = ACTIONS[a.type](g, a)
  if not ok then return false end
  g.turn = g.turn + 1
  if not g.over and not quiet then
    M.look(g)              -- con la porta aperta cambia chi ti vede
    foesTurn(g)
  end
  if not g.over then checkRank(g) end
  M.look(g)
  return true
end

-- ---------------------------------------------------------
-- Camminare da soli: quello che sai della mappa, non quello che c'è
-- ---------------------------------------------------------
local function known(g)
  return function(i) return g.map.cells[i] ~= WALL and g.seen[i] == true end
end

-- La direzione (1..4) del primo passo verso "to", o nil
function M.dirTo(g, to)
  if to == g.hero.at or g.map.cells[to] == WALL then return nil end
  local walk = known(g)
  local path = Dungeon.path(g.map, g.hero.at, to, function(i)
    local f = M.foeAt(g, i)
    return walk(i) and (i == to or not (f and M.visible(g, f)))
  end)
  if not path then return nil end
  for k, d in ipairs(DIRS) do if Dungeon.step(g.map, g.hero.at, d) == path[1] then return k end end
end

-- Dove andare per esplorare: l'oggetto visto o la casella più vicina
-- accanto al buio; finito tutto, le scale. Restituisce casella, motivo.
function M.exploreTarget(g)
  local walk = known(g)
  local way = Dungeon.distances(g.map, g.hero.at, walk)
  local full = #g.bag >= M.bagSize(g)
  local best, why
  local function try(i, reason)
    if way[i] and i ~= g.hero.at and (not best or way[i] < way[best]) then best, why = i, reason end
  end
  for _, it in ipairs(g.items) do
    if g.seen[it.at] and it.kind ~= "amulet" and not (full and S.ITEMS[it.kind].slot) then try(it.at, "item") end
  end
  for i in pairs(way) do
    for _, d in ipairs(DIRS) do
      local n = Dungeon.step(g.map, i, d)
      if n and not g.seen[n] then
        -- parità: vince l'indice più basso, così pairs() non decide lui
        if best and way[i] == way[best] and why == "dark" and i < best and i ~= g.hero.at then best = i
        else try(i, "dark") end
      end
    end
  end
  if best then return best, why end
  for i, c in ipairs(g.map.cells) do
    if c == STAIRS and g.seen[i] then return i, "stairs" end
  end
  for _, it in ipairs(g.items) do if it.kind == "amulet" and g.seen[it.at] then return it.at, "amulet" end end
end

-- ---------------------------------------------------------
-- Salvataggio: lo stato è già una tabella semplice; la vista si ricalcola
-- ---------------------------------------------------------
function M.pack(g)
  local out = {}
  for k, v in pairs(g) do if k ~= "vis" and k ~= "events" then out[k] = v end end
  out.rng = { s = g.rng.s }
  return out
end

local function int(v, a, b) return type(v) == "number" and v == math.floor(v) and v >= a and v <= b end

-- nil se il salvataggio è rovinato o di una versione vecchia
function M.unpack(t)
  if type(t) ~= "table" or t.v ~= M.VERSION then return nil end
  local ok, good = pcall(function()
    local n = S.W * S.H
    assert(t.map.w == S.W and t.map.h == S.H and #t.map.cells == n)
    for _, c in ipairs(t.map.cells) do assert(int(c, 0, 3)) end
    assert(int(t.depth, 1, S.FLOORS) and int(t.hero.at, 1, n) and int(t.hero.hp, 1, 99) and int(t.hero.max, 1, 99))
    assert(int(t.hero.atk, 1, 99) and int(t.hero.def, 0, 99) and int(t.rng.s, 1, 2147483646))
    for _, k in ipairs({ "turn", "gold", "xp", "rank", "kills", "nextId", "seed" }) do assert(int(t[k], 0, 2 ^ 31)) end
    for _, f in ipairs(t.foes) do assert(S.FOES[f.kind] and int(f.at, 1, n) and int(f.hp, 1, 99) and int(f.id, 1, 2 ^ 31)) end
    for _, it in ipairs(t.items) do assert(S.ITEMS[it.kind] and int(it.at, 1, n)) end
    for _, k in ipairs(t.bag) do assert(S.ITEMS[k].slot) end
    for k, v in pairs(t.perks) do assert(S.PERKS[k] and int(v, 1, 9)) end
    for _, k in ipairs(t.choice or {}) do assert(S.PERKS[k]) end
    assert(type(t.seen) == "table" and not t.over)
    local known = false
    for _, l in ipairs(S.LEVELS) do known = known or l.id == t.level end
    return known
  end)
  if not ok or not good then return nil end
  t.rng = Rng.wrap(t.rng)
  t.events = {}
  M.look(t)
  return t
end

return M
