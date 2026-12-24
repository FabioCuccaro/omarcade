-- =========================================================
-- tests/swarm – le regole di SWARM, senza grafica
--   love tests/swarm              controlla le regole
--   love tests/swarm --balance    in più, partite intere del computer con
--                                 strategie diverse: serve a bilanciare
-- =========================================================
package.path = "./game/?.lua;" .. package.path
local S     = require("games.swarm.settings")
local Logic = require("games.swarm.logic")
local Bot   = require("games.swarm.bot")

local ok = true
local function check(cond, msg)
  if not cond then ok = false; print("FAIL: " .. msg) end
end

local STEP = 1 / 60
local function run(g, seconds)
  local seen = {}
  for _ = 1, seconds * 60 do
    for _, e in ipairs(Logic.update(g, STEP)) do seen[e[1]] = (seen[e[1]] or 0) + 1 end
  end
  return seen
end

local function maps()
  for i, info in ipairs(S.MAPS) do
    local map = Logic.newMap(i)
    for _, path in ipairs(info.paths) do
      for k = 2, #path do
        check(path[k][1] == path[k - 1][1] or path[k][2] == path[k - 1][2], info.id .. ": tratti dritti")
      end
      check(path[1][1] == 0, info.id .. ": si entra da fuori")
      check(path[#path][1] == map.core[1] and path[#path][2] == map.core[2], info.id .. ": un core solo")
    end
    for _, r in ipairs(info.rocks) do
      local clean = Logic.newMap(i)
      check(clean.cell[Logic.key(r[1], r[2])] == "rock", info.id .. ": sasso")
      for _, p in ipairs(clean.paths) do
        for d = 0, p.length do
          local x, y = Logic.pointAt(p, d)
          check(not (x == r[1] and y == r[2]), info.id .. ": sasso sul sentiero")
        end
      end
    end
  end
  local p = Logic.newPath({ { 0, 1 }, { 4, 1 }, { 4, 3 } })
  local x, y = Logic.pointAt(p, 5)
  check(p.length == 6 and x == 4 and y == 2, "pointAt dopo una svolta")
end

local function economy()
  local g = Logic.newGame(1)
  check(not Logic.build(g, "dart", 5, 2), "non si costruisce sul sentiero")
  check(not Logic.build(g, "dart", 6, 3), "non si costruisce sui sassi")
  check(not Logic.build(g, "dart", 12, 8), "non si costruisce sul core")
  local _, t = Logic.build(g, "dart", 5, 3)
  check(g.money == S.START_MONEY - 50, "costo della torre")
  check(not Logic.build(g, "dart", 5, 3), "casella occupata")
  g.money = 10
  check(select(2, Logic.build(g, "dart", 5, 4)) == "money" and select(2, Logic.upgrade(g, t)) == "money", "senza soldi")
  g.money = 1000
  check(Logic.upgrade(g, t) and Logic.upgrade(g, t) and not Logic.upgrade(g, t), "tre livelli e basta")
  local before = g.money
  Logic.sell(g, t)
  check(g.money == before + math.floor(185 * S.SELL_BACK) and Logic.canPlace(g, 5, 3), "vendere libera la casella")
  g.money = 100
  check(Logic.interest(g) == 10, "interessi")
  g.money = 5000
  check(Logic.interest(g) == S.INTEREST_MAX, "tetto degli interessi")
end

-- Una torre sola e un insetto solo, sul primo rettilineo
local function duel(id, kind, level)
  local g = Logic.newGame(1)
  g.money = 9999
  local _, t = Logic.build(g, id, 5, 3)
  while t.level < (level or 1) do Logic.upgrade(g, t) end
  g.phase = "wave"
  local b = Logic.spawn(g, kind, 1, 1, 4)
  b.hp, b.max = 1e6, 1e6
  if b.info.flies then b.path = Logic.newPath({ { 0, 2 }, { 11, 2 } }) end
  run(g, 2)
  return 1e6 - b.hp, b, t
end

local function combat()
  check(duel("dart", "ant") > 0, "DART colpisce")
  check(duel("dart", "beetle") < duel("dart", "ant"), "la corazza protegge dai DART")
  check(duel("lance", "beetle") == S.TOWERS[4].damage[1], "LANCE ignora la corazza")
  check(duel("blast", "moth") == 0 and duel("blast", "ant") > 0, "BLAST non prende chi vola")
  local _, b = duel("chill", "ant")
  check(b.d < 4 + 2 * 1.2 - 0.3, "CHILL rallenta")
  local hit, _, t = duel("dart", "ant")
  check(math.abs(hit - t.dealt) < 1e-6, "il danno è contato alla torre")

  -- BLAST prende il gruppo
  local g = Logic.newGame(1)
  Logic.build(g, "blast", 5, 3)
  g.phase = "wave"
  for k = 1, 4 do
    local a = Logic.spawn(g, "ant", 1, 1, 4 + k * 0.1)
    a.hp = 1e6
  end
  run(g, 1)
  local hurt = 0
  for _, a in ipairs(g.bugs) do if a.hp < 1e6 then hurt = hurt + 1 end end
  check(hurt == 4, "BLAST colpisce tutto il gruppo")

  -- La regina libera i piccoli dov'è morta
  g = Logic.newGame(1)
  g.phase = "wave"
  Logic.spawn(g, "queen", 1, 1, 10).hp = 0
  run(g, 0.02)
  check(#g.bugs == S.BUGS.queen.brood[2] and g.bugs[1].kind == "mite" and g.bugs[1].d > 9, "la covata")
end

local function waves()
  local g = Logic.newGame(1)
  check(not next(run(g, 3)), "finché non chiami l'ondata non succede niente")
  check(Logic.nextWave(g) and not Logic.nextWave(g), "una alla volta finché escono")
  local seen = run(g, 9)
  check(#g.groups == 0 and #g.bugs == S.WAVES[1][1][2], "sono usciti tutti")
  local money = g.money
  local called, early = Logic.nextWave(g)
  check(called and early == S.EARLY_BONUS and g.money == money + early, "premio per chi anticipa")
  seen = run(g, 60)
  check(g.phase == "lost" and g.lives == 0 and seen.lost == 1, "senza torri si perde")
  check(not Logic.nextWave(g) and not Logic.build(g, "dart", 5, 3), "a partita finita non si fa più nulla")

  -- premio di fine ondata, contato giusto anche dopo un anticipo
  g = Logic.newGame(1)
  g.money, g.wave, g.unpaid, g.phase = 100, 3, 2, "wave"
  run(g, 0.02)
  check(g.phase == "build" and g.money == 100 + 2 * S.WAVE_BONUS + 2 * (2 + 3) + 10, "premio di due ondate")

  -- due ingressi: gli insetti si dividono
  g = Logic.newGame(3)
  Logic.nextWave(g)
  run(g, 8)
  local top = 0
  for _, b in ipairs(g.bugs) do if b.path == g.map.paths[1] then top = top + 1 end end
  check(top == 4, "metà per ingresso")
end

-- ---------------------------------------------------------
-- Partite intere
-- ---------------------------------------------------------
local function play(map, opts)
  local seed = 7 * (opts.seed or 1)
  opts.rnd = function() seed = (seed * 16807) % 2147483647; return seed / 2147483647 end
  local g, bot = Logic.newGame(map), Bot.new(opts)
  while not Logic.over(g) and g.time < 3000 do
    Bot.update(bot, g, STEP)
    Logic.update(g, STEP)
  end
  return g
end

local STRATEGIES = {
  { "careful", {} },              { "casual", { sloppy = 0.8 } },
  { "rusher", { rush = true } },
  { "saver", { saver = true } },  { "no upgrades", { levels = 1 } },
  { "only dart", { only = { dart = true } } },   { "only blast", { only = { blast = true } } },
  { "only lance", { only = { lance = true } } },
  { "no dart", { only = { blast = true, chill = true, lance = true } } },
  { "no blast", { only = { dart = true, chill = true, lance = true } } },
  { "no chill", { only = { dart = true, blast = true, lance = true } } },
  { "no lance", { only = { dart = true, blast = true, chill = true } } },
}

local function balance()
  for m, info in ipairs(S.MAPS) do
    print("== " .. info.name)
    for _, s in ipairs(STRATEGIES) do
      local games, wins, wave, lives, time, dealt, count, leaks = 5, 0, 0, 0, 0, {}, 0, {}
      for n = 1, games do
        local opts = { seed = n, sloppy = 0.25 }
        for k, v in pairs(s[2]) do opts[k] = v end
        local g = play(m, opts)
        if g.phase == "won" then wins = wins + 1 end
        wave, lives, time, count = wave + g.wave, lives + g.lives, time + g.time, count + #g.towers
        for _, t in ipairs(g.towers) do dealt[t.info.id] = (dealt[t.info.id] or 0) + t.dealt end
        for k, v in pairs(g.leaks) do leaks[k] = (leaks[k] or 0) + v end
      end
      local total, parts = 0, {}
      for _, v in pairs(dealt) do total = total + v end
      for _, t in ipairs(S.TOWERS) do
        if dealt[t.id] then parts[#parts + 1] = string.format("%s %d%%", t.id, 100 * dealt[t.id] / total) end
      end
      parts[#parts + 1] = "| leaks"
      for k, v in pairs(leaks) do parts[#parts + 1] = string.format("%s %.1f", k, v / games) end
      print(string.format("%-12s won %d/%d  wave %4.1f  lives %4.1f  %4.1f min  %4.1f towers  %s",
        s[1], wins, games, wave / games, lives / games, time / games / 60, count / games, table.concat(parts, " ")))
    end
  end
end

function love.load(args)
  maps(); economy(); combat(); waves()
  local g = play(1, {})
  check(g.phase == "won", "il computer attento vince GARDEN")
  g = play(1, { only = { blast = true } })
  check(g.phase == "lost", "una torre sola che non prende chi vola non basta")
  if args[1] == "--balance" then balance() end
  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
