-- =========================================================
-- tests/delve – prova automatica di DELVE e dei tre moduli nati con lui
-- Controlla: core/rng (ripetibile), core/serial (andata e ritorno, file
-- rovinati), core/dungeon (ogni mappa tutta collegata, vista simmetrica),
-- le regole (colpi, oggetti, nemici, livelli), il salvataggio a metà
-- partita, e che il computer finisca ogni partita senza bloccarsi.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/delve
--   love tests/delve --sim 300 normal   invece dei test: quante partite
--   vince il computer (senza livello: tutti e tre)
package.path = "./game/?.lua;" .. package.path
local Rng     = require("core.rng")
local Serial  = require("core.serial")
local Dungeon = require("core.dungeon")
local Logic   = require("games.delve.logic")
local Bot     = require("games.delve.bot")
local S       = require("games.delve.settings")

local ok = true
local function check(cond, msg)
  if not cond then ok = false; print("FAIL: " .. msg) end
end

-- Una stanza vuota 23 x 13 con l'eroe al centro, per provare le regole
local function arena()
  local g = Logic.new({ seed = 5 })
  for i in ipairs(g.map.cells) do
    local x, y = Dungeon.xy(g.map, i)
    g.map.cells[i] = (x == 1 or y == 1 or x == S.W or y == S.H) and Dungeon.WALL or Dungeon.FLOOR
  end
  g.foes, g.items, g.bag, g.seen = {}, {}, {}, {}
  g.hero.at = Dungeon.index(g.map, 12, 7)
  Logic.look(g)
  return g, function(x, y) return Dungeon.index(g.map, x, y) end
end
local UP, RIGHT, DOWN, LEFT = 1, 2, 3, 4
local function has(g, kind) for _, e in ipairs(g.events) do if e.type == kind then return e end end end

local function kit()
  local a, b = Rng.new(42), Rng.new(42)
  local same, inside = true, true
  for _ = 1, 500 do
    local x, y = a:int(1, 6), b:int(1, 6)
    same = same and x == y
    inside = inside and x >= 1 and x <= 6
  end
  check(same and inside, "rng: stesso seme, stessi numeri, dentro i limiti")
  check(Rng.new(1):next() ~= Rng.new(2):next(), "rng: semi diversi")
  local r = Rng.new(3)
  for _ = 1, 200 do check(r:weighted({ a = 1, b = 0 }, { "b", "a" }) == "a", "rng: peso zero mai scelto") end

  local t = { a = 1, b = "x:y;{", c = { 1, 2, { d = true, e = false } }, [7] = -2.5, f = {} }
  local u = Serial.decode(Serial.encode(t))
  check(u and u.a == 1 and u.b == "x:y;{" and u.c[3].d == true and u.c[3].e == false and u[7] == -2.5
    and next(u.f) == nil, "serial: andata e ritorno")
  local r2 = Rng.new(8)
  for _ = 1, 300 do                      -- tabelle con buchi: nessuna chiave si sposta
    local holes, same = {}, true
    for i = 1, 40 do if r2:chance(0.8) then holes[i] = i end end
    for k, v in pairs(Serial.decode(Serial.encode(holes))) do same = same and k == v end
    check(same, "serial: tabella con buchi")
  end
  local text = Serial.encode(t)
  for cut = 0, #text - 1 do check(Serial.decode(text:sub(1, cut)) == nil, "serial: file troncato a " .. cut) end
  for _, bad in ipairs({ "x", "n;", "s99:a", "{n1;}", "[n1;", "nnan;", "return 1", string.rep("[", 5000) }) do
    check(type(Serial.decode(bad)) ~= "table", "serial: rifiuta " .. bad:sub(1, 12))
  end
end

local function maps()
  for seed = 1, 300 do
    for _, make in ipairs({ "rooms", "cave" }) do
      local map = Dungeon[make](S.W, S.H, Rng.new(seed), { loops = 2 })
      local open, first = 0, nil
      for i, c in ipairs(map.cells) do
        local x, y = Dungeon.xy(map, i)
        if c ~= Dungeon.WALL then
          open, first = open + 1, first or i
          check(x > 1 and y > 1 and x < S.W and y < S.H, make .. " " .. seed .. ": bordo aperto")
        end
      end
      local reach = 0
      for _ in pairs(Dungeon.distances(map, first)) do reach = reach + 1 end
      check(open >= 60 and reach == open, make .. " " .. seed .. ": tutta collegata")
    end
  end
  local map = Dungeon.rooms(S.W, S.H, Rng.new(9))
  local clear = function(i) return map.cells[i] ~= Dungeon.WALL end
  for a = 1, #map.cells, 3 do
    for b = 1, #map.cells, 5 do
      if clear(a) and clear(b) then
        check(Dungeon.sees(map, a, b, clear) == Dungeon.sees(map, b, a, clear), "vista simmetrica")
      end
    end
  end
end

local function rules()
  local g, at = arena()
  check(not Logic.act(arena(), { type = "descend" }), "senza scale non si scende")
  -- colpo e contrattacco
  local rat = Logic.spawnFoe(g, "goblin", at(13, 7), true)
  check(Logic.act(g, { type = "move", dir = RIGHT }) and rat.hp == S.FOES.goblin.hp - 2, "colpo da 2")
  check(g.hero.hp == g.hero.max - S.FOES.goblin.atk, "il goblin risponde")
  Logic.act(g, { type = "move", dir = RIGHT }); Logic.act(g, { type = "move", dir = RIGHT })
  check(#g.foes == 0 and g.xp == 2 and g.hero.at == at(12, 7), "morto: esperienza, e non ci si sposta")
  -- muro: niente turno
  g = arena(); g.hero.at = at(2, 2)
  check(not Logic.act(g, { type = "move", dir = UP }) and g.turn == 0, "contro il muro il turno non passa")
  -- chi dorme prende il doppio
  g = arena(); local f = Logic.spawnFoe(g, "ogre", at(13, 7))
  Logic.act(g, { type = "move", dir = RIGHT })
  check(f.hp == S.FOES.ogre.hp - 4 and f.awake, "colpo doppio a chi dorme")
  -- il rumore di un colpo sveglia chi è vicino
  g = arena(); Logic.spawnFoe(g, "goblin", at(13, 7)); f = Logic.spawnFoe(g, "ogre", at(15, 7))
  Logic.act(g, { type = "move", dir = RIGHT })
  check(f.awake, "il rumore sveglia i vicini")
  -- l'orco si annuncia: se ti sposti manca
  g = arena(); f = Logic.spawnFoe(g, "ogre", at(13, 7), true)
  Logic.act(g, { type = "wait" })
  check(Logic.danger(g)[g.hero.at] == S.FOES.ogre.atk and g.hero.hp == g.hero.max, "orco: prima mira")
  Logic.act(g, { type = "move", dir = LEFT })
  check(g.hero.hp == g.hero.max and has(g, "smash"), "orco: schivato")
  g = arena(); Logic.spawnFoe(g, "ogre", at(13, 7), true)
  Logic.act(g, { type = "wait" }); Logic.act(g, { type = "wait" })
  check(g.hero.hp == g.hero.max - S.FOES.ogre.atk, "orco: chi resta fermo le prende")
  -- arciere: linea annunciata, si schiva di lato; colpisce chi c'è in mezzo
  g = arena(); Logic.spawnFoe(g, "archer", at(16, 7), true)
  Logic.act(g, { type = "wait" })
  check(Logic.danger(g)[g.hero.at] == S.FOES.archer.atk, "arciere: mira")
  Logic.act(g, { type = "move", dir = UP })
  check(g.hero.hp == g.hero.max and has(g, "arrow"), "arciere: schivato")
  g = arena(); Logic.spawnFoe(g, "archer", at(16, 7), true)
  Logic.act(g, { type = "wait" })
  f = Logic.spawnFoe(g, "ogre", at(14, 7))
  Logic.act(g, { type = "wait" })
  check(f.hp == S.FOES.ogre.hp - S.FOES.archer.atk and g.hero.hp == g.hero.max, "la freccia colpisce il primo che trova")
  -- slime
  g = arena(); f = Logic.spawnFoe(g, "slime", at(13, 7), true)
  Logic.act(g, { type = "move", dir = RIGHT })
  check(#g.foes == 2 and g.foes[1].hp == 1 and g.foes[2].hp == 1, "lo slime si divide")
  -- spettro attraverso i muri
  g = arena()
  for y = 2, S.H - 1 do g.map.cells[at(14, y)] = Dungeon.WALL end
  f = Logic.spawnFoe(g, "ghost", at(16, 7), true)
  for _ = 1, 4 do Logic.act(g, { type = "wait" }) end
  check(g.hero.hp < g.hero.max, "lo spettro passa il muro")
  -- oggetti: non si sprecano
  g = arena(); g.bag = { "potion", "fire", "knife", "freeze" }
  for i = 1, 4 do check(not Logic.act(g, { type = "use", slot = i }) and #g.bag == 4, "oggetto inutile: resta " .. i) end
  g.hero.hp = 1
  check(Logic.act(g, { type = "use", slot = 1 }) and g.hero.hp == 1 + S.HEAL and #g.bag == 3, "pozione")
  f = Logic.spawnFoe(g, "ogre", at(14, 7), true); Logic.look(g)
  Logic.act(g, { type = "use", slot = 1 })
  check(f.hp == S.FOES.ogre.hp - 3, "fuoco: 3 danni")
  Logic.act(g, { type = "use", slot = 1 })
  check(f.hp == S.FOES.ogre.hp - 7, "coltello: 4 danni")
  local hp, where = g.hero.hp, f.at
  Logic.act(g, { type = "use", slot = 1 })
  for _ = 1, S.FREEZE - 1 do Logic.act(g, { type = "wait" }) end
  check(g.hero.hp == hp and f.at == where, "gelo: fermo per 4 turni")
  g = arena(); g.bag = { "blink" }
  Logic.act(g, { type = "use", slot = 1 })
  check(Logic.dist(g, g.hero.at, at(12, 7)) >= 5, "blink porta lontano")
  -- borsa piena, spada, scudo
  g = arena(); g.bag = { "blink", "blink", "blink", "blink" }
  g.items = { { kind = "potion", at = at(13, 7) }, { kind = "sword", at = at(14, 7) }, { kind = "shield", at = at(15, 7) } }
  Logic.act(g, { type = "move", dir = RIGHT })
  check(#g.bag == 4 and #g.items == 3 and has(g, "full"), "borsa piena: resta a terra")
  Logic.act(g, { type = "move", dir = RIGHT }); Logic.act(g, { type = "move", dir = RIGHT })
  check(Logic.attack(g) == 3 and g.hero.def == 1, "spada e scudo")
  check(Logic.damage(g, 1) == 1 and Logic.damage(g, 2) == 1, "la difesa lascia passare almeno 1")
  -- livello: si sceglie, e intanto il gioco è fermo
  g = arena(); g.xp = S.XP[1] - 1
  Logic.spawnFoe(g, "bat", at(13, 7), true)
  Logic.act(g, { type = "move", dir = RIGHT })
  check(g.choice and #g.choice == 3 and not Logic.act(g, { type = "wait" }), "livello: 3 scelte")
  g.choice = { "tough", "sweep", "charge" }
  check(Logic.act(g, { type = "perk", pick = 1 }) and g.hero.max == 15 and not g.choice, "TOUGH: +3 vita")
  g.perks.sweep = 1
  Logic.spawnFoe(g, "bat", at(13, 7), true); Logic.spawnFoe(g, "bat", at(11, 7), true)
  Logic.act(g, { type = "move", dir = RIGHT })
  check(#g.foes == 0, "SWEEP colpisce tutti i vicini")
  g = arena(); g.perks.charge = 1
  f = Logic.spawnFoe(g, "ogre", at(14, 7), true); f.frozen = 9
  Logic.act(g, { type = "move", dir = RIGHT }); Logic.act(g, { type = "move", dir = RIGHT })
  check(f.hp == S.FOES.ogre.hp - 4, "CHARGE: +2 dopo un passo avanti")
  g = arena(); g.perks.thorns = 1; g.hero.hp = 1
  Logic.spawnFoe(g, "rat", at(13, 7), true)
  Logic.act(g, { type = "wait" })
  check(g.over == "dead" and g.killer == "rat" and not Logic.act(g, { type = "wait" }), "morte: fine")
  -- amuleto
  g = arena(); g.items = { { kind = "amulet", at = at(13, 7) } }
  Logic.act(g, { type = "move", dir = RIGHT })
  check(g.over == "won" and Logic.score(g) >= S.POINTS.win, "amuleto: vinto")
end

-- Il computer gioca; a metà partita si salva e si ricarica: deve
-- continuare in modo identico (caso compreso)
local function run(level, seed, reload)
  local g = Logic.new({ level = level, seed = seed })
  local n = 0
  while not g.over and n < 2500 do
    n = n + 1
    if reload and n % 97 == 0 then
      g = Logic.unpack(Serial.decode(Serial.encode(Logic.pack(g))))
      if not g then return nil, n end
    end
    Logic.act(g, Bot.think(g))
  end
  return g, n
end

local function runs()
  for seed = 1, 40 do
    local a, n = run("normal", seed)
    local b = run("normal", seed, true)
    check(a.over, "seme " .. seed .. ": il computer si blocca al piano " .. a.depth .. " dopo " .. n)
    check(b and a.over == b.over and a.turn == b.turn and Logic.score(a) == Logic.score(b),
      "seme " .. seed .. ": ricaricando cambia la partita")
  end
  check(Logic.unpack(nil) == nil and Logic.unpack({ v = 1 }) == nil and Logic.unpack({ v = 99 }) == nil, "salvataggi non validi")
end

local function sim(count, only)
  for _, l in ipairs(S.LEVELS) do if not only or only == l.id then
    local wins, turns, depth, killers, ranks = 0, 0, {}, {}, 0
    for seed = 1001, 1000 + count do
      local g = run(l.id, seed)
      turns, ranks = turns + g.turn, ranks + g.rank
      if g.over == "won" then wins = wins + 1
      else
        depth[g.depth] = (depth[g.depth] or 0) + 1
        killers[g.killer or "?"] = (killers[g.killer or "?"] or 0) + 1
      end
    end
    local d, k = {}, {}
    for i = 1, S.FLOORS do d[i] = depth[i] or 0 end
    for _, id in ipairs(S.FOE_ORDER) do k[#k + 1] = id .. " " .. (killers[id] or 0) end
    print(string.format("%-7s vince %3d%% · turni %d · livello %.1f · morti per piano %s · uccisori: %s", l.name,
      100 * wins / count, turns / count, ranks / count, table.concat(d, "/"), table.concat(k, ", ")))
  end end
end

function love.load(args)
  if args[1] == "--sim" then sim(tonumber(args[2]) or 200, args[3])
  else kit(); maps(); rules(); runs() end
  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
