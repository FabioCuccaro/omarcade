-- =========================================================
-- tests/flap – prova automatica delle regole di Flap
-- Controlla che: la partita parta col primo battito, la gravità
-- tiri giù e il battito spinga su, il cielo fermi senza finire,
-- la terra e le colonne finiscano la partita, passare una porta
-- dia un punto, i varchi stiano sempre nel campo e non saltino
-- troppo, e che la demo (senza errori apposta) passi tante porte
-- a ogni velocità: cioè che il gioco sia giocabile.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/flap
package.path = "./game/?.lua;" .. package.path
local Logic = require("games.flap.logic")
local S     = require("games.flap.settings")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local gen = love.math.newRandomGenerator(7)
  local function rng() return gen:random() end
  local DT = 1 / 60
  local floorY = S.FIELD_H - S.GROUND

  -- 1) Partita nuova: aspetta, non cade, le porte sono a destra
  local g = Logic.new(S.SPEEDS[2], rng)
  check(g.phase == "ready" and g.score == 0, "partita nuova sbagliata")
  for _ = 1, 120 do Logic.update(g, DT, rng) end
  check(g.phase == "ready" and g.y < floorY - 50, "in attesa non deve cadere")
  check(g.gates[1].x > S.FIELD_W, "la prima porta deve partire fuori dal campo")

  -- 2) Primo battito: parte, sale; poi la gravità lo tira giù
  check(Logic.flap(g) and g.phase == "play" and g.vy < 0, "il primo battito deve far partire la partita")
  local y0 = g.y
  for _ = 1, 10 do Logic.update(g, DT, rng) end
  check(g.y < y0, "dopo il battito deve salire")
  for _ = 1, 30 do Logic.update(g, DT, rng) end
  check(g.vy > 0, "poi deve scendere")

  -- 3) Il cielo ferma ma non finisce la partita
  g = Logic.new(S.SPEEDS[2], rng)
  Logic.flap(g)
  for _ = 1, 40 do Logic.flap(g); Logic.update(g, DT, rng) end
  check(g.y >= S.BIRD_R and g.phase ~= "over", "il cielo non deve finire la partita")

  -- 4) La terra finisce la partita (con un "hit")
  g = Logic.new(S.SPEEDS[2], rng)
  Logic.flap(g)
  local hit = false
  for _ = 1, 300 do
    for _, e in ipairs(Logic.update(g, DT, rng)) do if e == "hit" then hit = true end end
  end
  check(g.phase == "over" and hit, "toccare terra deve finire la partita")
  check(not Logic.flap(g), "a partita finita il battito non conta")

  -- 5) Colonna: un varco lontano dal punto = urto
  g = Logic.new(S.SPEEDS[2], rng)
  Logic.flap(g)
  local gate = { x = S.BIRD_X - 4, y = g.y + 200, passed = false }
  check(Logic.hits(g, gate), "il punto fuori dal varco deve urtare la colonna")
  gate.y = g.y
  check(not Logic.hits(g, gate), "il punto in mezzo al varco non deve urtare")
  gate.x = S.BIRD_X + S.BIRD_R + 1
  gate.y = g.y + 200
  check(not Logic.hits(g, gate), "una colonna ancora davanti non deve urtare")

  -- 6) Varchi: sempre nel campo, mai più di MAX_SHIFT tra due porte
  --    (una partita lunga giocata dalla demo: guardiamo ogni porta nuova)
  for _, sp in ipairs(S.SPEEDS) do
    g = Logic.new(sp, rng)
    Logic.flap(g)
    local seen, prev = {}, nil
    for _ = 1, 60 * 60 do
      if Logic.demoWants(g) then Logic.flap(g) end
      Logic.update(g, DT, rng)
      for _, p in ipairs(g.gates) do
        if not seen[p] then
          seen[p] = true
          local half = sp.gap / 2
          check(p.y - half >= S.GAP_MARGIN - 0.01 and p.y + half <= floorY - S.GAP_MARGIN + 0.01,
            "varco fuori dal campo a " .. sp.id)
          if prev then check(math.abs(p.y - prev) <= S.MAX_SHIFT + 0.01, "il varco salta troppo a " .. sp.id) end
          prev = p.y
        end
      end
    end
  end

  -- 7) La demo (senza errori apposta) passa tante porte, a ogni velocità
  for _, sp in ipairs(S.SPEEDS) do
    g = Logic.new(sp, rng)
    Logic.flap(g)
    local scored = 0
    for _ = 1, 60 * 240 do
      if Logic.demoWants(g) then Logic.flap(g) end
      for _, e in ipairs(Logic.update(g, DT, rng)) do if e == "score" then scored = scored + 1 end end
      if g.phase ~= "play" then break end
    end
    print(string.format("demo %s: %d porte", sp.id, g.score))
    check(g.score >= 40, "la demo deve passare almeno 40 porte a " .. sp.id .. " (ne ha passate " .. g.score .. ")")
    check(scored == g.score, "ogni porta passata deve dare un evento score")
  end

  -- 8) Lo scorrimento accelera con le porte, ma non oltre MAX_RAMP
  g = Logic.new(S.SPEEDS[1], rng)
  local v0 = Logic.scrollSpeed(g)
  g.score = 10
  check(Logic.scrollSpeed(g) > v0, "dopo 10 porte deve accelerare")
  g.score = 1000
  check(Logic.scrollSpeed(g) <= v0 * S.MAX_RAMP + 0.01, "l'accelerazione deve avere un tetto")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
