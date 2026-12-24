-- =========================================================
-- games/swarm/bot.lua – il computer che gioca (demo e bilanciamento)
--
-- Per ogni cosa che si può comprare (una torre in ogni casella, un
-- livello in più a ogni torre) stima "quanto danno in più per ogni
-- moneta" e punta alla migliore; se non bastano i soldi, li aspetta.
--   local bot = Bot.new({ rnd = math.random })
--   Bot.update(bot, g, dt)        -> ciò che ha fatto, o nil
-- Opzioni, per provare strategie diverse (tests/swarm --balance):
--   only   = { dart = true }      usa solo queste torri
--   sloppy = 0..1                 quanto sbaglia le stime (0 = mai)
--   saver  = true                 costruisce solo sopra i 300 (interessi)
--   rush   = true                 chiama ogni ondata appena può (EARLY_BONUS)
--   levels = 1                    non potenzia oltre questo livello
-- =========================================================

local S     = require("games.swarm.settings")
local Logic = require("games.swarm.logic")

local M = {}

local MARGIN = 2      -- difesa voluta: due volte la vita in arrivo

function M.new(opts)
  local bot = { wait = 0, plan = nil }
  for k, v in pairs(opts or {}) do bot[k] = v end
  bot.rnd = bot.rnd or math.random
  return bot
end

-- Quanta strada si vede da una casella, a terra o in volo
local function coverage(g, routes, range, col, row)
  local n = 0
  for _, path in ipairs(routes) do
    for d = 0, path.length, 0.5 do
      local x, y = Logic.pointAt(path, d)
      if (x - col) ^ 2 + (y - row) ^ 2 <= range * range then n = n + 0.5 end
    end
  end
  return n / #routes
end

-- ---------------------------------------------------------
-- La minaccia: chi arriva nelle prossime tre ondate. Per ogni specie
-- quanta vita in tutto, quanta a testa e quanto sono fitti
-- ---------------------------------------------------------
local function threats(g)
  local list = {}
  for w = g.wave + 1, math.min(#S.WAVES, g.wave + 3) do
    for _, group in ipairs(S.WAVES[w]) do
      local info = S.BUGS[group[1]]
      local hp = info.hp * S.hpScale(w) * g.map.info.hp
      list[#list + 1] = { info = info, hp = hp, total = hp * group[2], gap = group[3] * info.speed,
                          -- più la fila è lunga, più a lungo le torri sparano
                          stay = 1 + group[2] * group[3] * info.speed / 6,
                          urgency = 1 - 0.2 * (w - g.wave - 1), have = 0 }
    end
  end
  return list
end

-- Il danno che una torre fa a un insetto di quella specie che passa:
-- niente colpi sprecati (LANCE contro i piccoli), corazza e volo contati
local function harm(g, info, level, col, row, foe)
  if foe.info.flies and not info.air then return 0 end
  local hit = info.pierce and info.damage[level] or math.max(1, info.damage[level] - foe.info.armor)
  hit = math.min(hit, foe.hp)
  if info.splash then hit = hit * math.min(4, 1 + info.splash[level] / foe.gap) end
  local road = coverage(g, foe.info.flies and g.map.air or g.map.paths, info.range[level], col, row)
  return hit / info.every * road / foe.info.speed
end

-- CHILL non ferisce: allunga il tempo che si passa davanti alle altre
local function help(g, info, level, col, row)
  local best = 0
  for _, t in ipairs(g.towers) do
    local dist = math.sqrt((t.col - col) ^ 2 + (t.row - row) ^ 2)
    if t.info.slow and dist < 2.5 and not (t.col == col and t.row == row) then return 0 end
    if not t.info.slow and dist < info.range[level] + 1 then best = best + 1 end
  end
  return best / math.max(4, #g.towers) * info.slow[level]
end

local function choose(bot, g)
  local best
  local foes = threats(g)
  for _, foe in ipairs(foes) do
    for _, t in ipairs(g.towers) do
      if not t.info.slow then foe.have = foe.have + harm(g, t.info, t.level, t.col, t.row, foe) end
    end
  end
  -- Il valore: quanta della vita in arrivo, oggi scoperta, verrebbe coperta
  -- (con un margine); oltre il necessario conta poco
  local function worth(info, level, col, row)
    local sum = 0
    local slow = info.slow and help(g, info, level, col, row)
    for _, foe in ipairs(foes) do
      local add = foe.stay * (slow and foe.have * slow or harm(g, info, level, col, row, foe))
      local missing = math.max(0, MARGIN * foe.total - foe.stay * foe.have)
      sum = sum + (math.min(add, missing) + 0.05 * add) * foe.urgency
    end
    return sum
  end
  local function consider(value, cost, plan)
    value = value / cost
    if bot.sloppy then value = value * (1 - bot.sloppy * bot.rnd()) end
    if not best or value > best.value then
      plan.value, plan.cost = value, cost
      best = plan
    end
  end
  for _, info in ipairs(S.TOWERS) do
    if not bot.only or bot.only[info.id] then
      for row = 1, S.ROWS do
        for col = 1, S.COLS do
          if Logic.canPlace(g, col, row) then
            consider(worth(info, 1, col, row), info.cost[1], { kind = "build", id = info.id, col = col, row = row })
          end
        end
      end
    end
  end
  for _, t in ipairs(g.towers) do
    local cost = Logic.upgradeCost(t)
    if cost and t.level < (bot.levels or 3) then
      consider(worth(t.info, t.level + 1, t.col, t.row) - worth(t.info, t.level, t.col, t.row),
        cost, { kind = "upgrade", tower = t })
    end
  end
  return best
end

function M.update(bot, g, dt)
  bot.wait = bot.wait - dt
  if bot.wait > 0 or Logic.over(g) then return nil end
  bot.wait = 0.5
  bot.plan = bot.plan or choose(bot, g)
  local p = bot.plan
  local reserve = bot.saver and #g.towers >= 4 and S.INTEREST_MAX / S.INTEREST or 0
  if p and g.money >= p.cost + reserve then
    bot.plan = nil
    if p.kind == "build" then
      Logic.build(g, p.id, p.col, p.row)
    else
      Logic.upgrade(g, p.tower)
    end
    return p
  end
  if (g.phase == "build" or bot.rush) and Logic.nextWave(g) then return { kind = "wave" } end
  return nil
end

return M
