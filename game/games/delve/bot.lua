-- =========================================================
-- games/delve/bot.lua – il computer che gioca a DELVE
-- Serve a due cose: la DEMO, e misurare la difficoltà (tests/delve --sim
-- gli fa giocare centinaia di partite in pochi secondi).
-- Non bara: usa solo le caselle viste e i nemici in vista.
--
--   local azione = Bot.think(g)     -- una tabella per Logic.act
-- È una lista di regole in ordine di urgenza: vince la prima che vale.
-- =========================================================
local Dungeon = require("core.dungeon")
local Logic   = require("games.delve.logic")
local S       = require("games.delve.settings")

local M = {}

local LIKES = { "sharp", "tough", "leech", "sweep", "thorns", "charge", "pockets", "scout" }

local function slot(g, kind)
  for i, k in ipairs(g.bag) do if k == kind then return i end end
end

function M.think(g)
  if g.choice then
    for _, want in ipairs(LIKES) do
      for i, k in ipairs(g.choice) do if k == want then return { type = "perk", pick = i } end end
    end
  end
  local h, map = g.hero, g.map
  local foes, awake = Logic.inSight(g), {}
  local danger = Logic.danger(g)
  -- quanto si può perdere nel prossimo turno, restando qui
  local threat = danger[h.at] or 0
  for _, f in ipairs(foes) do
    if f.awake and (f.frozen or 0) == 0 then
      awake[#awake + 1] = f
      if Logic.dist(g, f.at, h.at) <= 2 and f.kind ~= "ogre" and f.kind ~= "archer" then
        threat = threat + Logic.damage(g, S.FOES[f.kind].atk)
      end
    end
  end

  -- 1) ferite gravi
  if #awake > 0 and (h.hp <= threat or h.hp <= h.max * 0.3) then
    for _, k in ipairs({ "potion", "fire", "freeze", "knife", "blink" }) do
      local i = slot(g, k)
      if i then return { type = "use", slot = i } end
    end
  end
  if #awake == 0 and h.max - h.hp >= S.HEAL and slot(g, "potion") and #g.bag >= Logic.bagSize(g) then
    return { type = "use", slot = slot(g, "potion") }
  end
  -- 2) in mezzo al bersaglio: spostarsi, se non si può uccidere chi mira
  -- (una freccia ogni tanto si accetta: a forza di scansare non si
  -- arriverebbe mai dall'arciere)
  if g.dodgeKills ~= g.kills then g.dodged, g.dodgeKills = 0, g.kills end
  if danger[h.at] and (g.dodged or 0) < 3 then
    for k, d in ipairs(Dungeon.DIRS) do
      local f = Logic.foeAt(g, Dungeon.step(map, h.at, d) or 0)
      if f and f.aim and f.hp <= Logic.attack(g) then return { type = "move", dir = k } end
    end
    local best, bestV
    for k, d in ipairs(Dungeon.DIRS) do
      local n = Dungeon.step(map, h.at, d)
      if n and map.cells[n] ~= Dungeon.WALL and not danger[n] and not Logic.foeAt(g, n) then
        local v = 0
        for _, f in ipairs(awake) do if Logic.dist(g, f.at, n) == 1 then v = v + 1 end end
        if not best or v < bestV then best, bestV = k, v end
      end
    end
    if best then
      g.dodged = (g.dodged or 0) + 1
      return { type = "move", dir = best }
    end
  end
  -- 3) in tanti: gli oggetti forti
  if #awake >= 3 then
    for _, k in ipairs({ "fire", "freeze" }) do
      if slot(g, k) then return { type = "use", slot = slot(g, k) } end
    end
  end
  for _, f in ipairs(awake) do
    if (f.kind == "ogre" or f.kind == "archer") and slot(g, "knife") then return { type = "use", slot = slot(g, "knife") } end
  end
  -- 4) chi è accanto: prima il più debole
  local target, dir
  for k, d in ipairs(Dungeon.DIRS) do
    local f = Logic.foeAt(g, Dungeon.step(map, h.at, d) or 0)
    if f and Logic.visible(g, f) and (not target or f.hp < target.hp) then target, dir = f, k end
  end
  if target then return { type = "move", dir = dir } end
  -- 5) aspettare chi arriva: chi fa l'ultimo passo prende il primo colpo
  local walker, shooter, sleeper
  for _, f in ipairs(foes) do
    if (f.frozen or 0) > 0 or f.kind == "archer" then shooter = shooter or f
    elseif not f.awake then sleeper = sleeper or f
    elseif Logic.dist(g, f.at, h.at) <= 3 then walker = f end
  end
  if walker and (g.waited or 0) < 4 then
    g.waited = (g.waited or 0) + 1
    return { type = "wait" }
  end
  g.waited = 0
  -- 6) arcieri, congelati e addormentati si vanno a prendere. La casella
  -- si ricorda (g.hunt): dietro un angolo spariscono dalla vista, e
  -- senza memoria il computer farebbe avanti e indietro per sempre
  local prey = shooter or walker or sleeper
  if prey and (prey.awake or not g.hunt) then g.hunt = prey.at end
  if g.hunt then
    local k = g.hunt ~= h.at and Logic.dirTo(g, g.hunt)
    if k then
      local n = Dungeon.step(map, h.at, Dungeon.DIRS[k])
      if not danger[n] or (g.dodged or 0) >= 3 then return { type = "move", dir = k } end
      return { type = "wait" }
    end
    g.hunt = nil
  end
  -- 7) esplorare, e poi giù
  local to = Logic.exploreTarget(g)
  if map.cells[h.at] == Dungeon.STAIRS and (not to or to == h.at) then return { type = "descend" } end
  local k = to and Logic.dirTo(g, to)
  return k and { type = "move", dir = k } or { type = "wait" }
end

return M
