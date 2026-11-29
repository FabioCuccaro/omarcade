-- =========================================================
-- tests/breakout – prova automatica delle regole di Breakout
-- (games/breakout/logic.lua): mattoni, rimbalzi, combo, vite,
-- bonus, livelli e la "mano" della demo.
-- Avvio dalla cartella della repo:  love tests/breakout
-- =========================================================
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.breakout.logic")
local S     = require("games.breakout.settings")

local DT = 1 / 60

-- Fa girare la partita per "seconds" secondi con lo stesso input
local function run(g, seconds, input, rnd)
  local all = {}
  for _ = 1, math.floor(seconds / DT + 0.5) do
    local ev = Logic.update(g, DT, input and (type(input) == "function" and input(g) or input) or {}, rnd)
    for _, e in ipairs(ev) do all[#all + 1] = e end
  end
  return all
end

local function count(events, name)
  local n = 0
  for _, e in ipairs(events) do if e[1] == name then n = n + 1 end end
  return n
end

-- Una palla in gioco, in un punto e in una direzione precisi
local function place(g, x, y, dx, dy)
  local n = math.sqrt(dx * dx + dy * dy)
  g.balls = { { x = x, y = y, dx = dx / n, dy = dy / n } }
  g.phase, g.timer = "play", 0
end

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) else print("ok   " .. msg) end
  end

  -- 1. I livelli
  for i, st in ipairs(Logic.STAGES) do
    local good = #st <= 9
    for _, line in ipairs(st) do if #line ~= S.COLS or line:find("[^%.123P#]") then good = false end end
    local b = Logic.buildStage(i)
    local breakable = 0
    for _, x in ipairs(b) do if x.kind ~= "#" then breakable = breakable + 1 end end
    check(good and breakable > 0, string.format("livello %d %s: righe da 10, %d mattoni da rompere", i, st.name, breakable))
  end
  local g = Logic.newGame(2)
  local last = g.bricks[#g.bricks]
  check(last.x + last.w <= S.FIELD_W and g.bricks[1].x >= 0, "i mattoni stanno nel campo")

  -- 2. Servizio
  check(g.phase == "serve" and g.lives == S.LIVES and g.score == 0, "si parte con la palla sulla racchetta, 3 vite")
  run(g, 0.5, { dir = 1 })
  check(g.balls[1].x == g.paddle.x and g.paddle.x > S.FIELD_W / 2, "la palla segue la racchetta prima del lancio")
  local ev = run(g, DT, { launch = true })
  check(g.phase == "play" and count(ev, "serve") == 1 and g.balls[1].dy < 0, "il lancio: la palla sale")
  g = Logic.newGame(2)
  run(g, S.AUTO_SERVE + 0.1, {})
  check(g.phase == "play", "dopo " .. S.AUTO_SERVE .. " s la palla parte da sola")

  -- 3. Rimbalzo sulla racchetta: angolo secondo il punto colpito
  g = Logic.newGame(2)
  -- un solo mattone, fuori dal campo: il livello non finisce e la palla non lo tocca
  g.bricks = { { c = 1, r = 1, x = -200, y = 0, w = 30, h = 12, kind = 1, hp = 1 } }
  place(g, g.paddle.x, 250, 0, 1)
  ev = run(g, 0.5, {})
  check(count(ev, "paddle") == 1 and math.abs(g.balls[1].dx) < 0.01 and g.balls[1].dy < 0, "al centro: torna dritta in su")
  g.paddle.x = 160
  place(g, 160 + S.PADDLE_W / 2, 250, 0, 1)
  run(g, 0.5, {})
  check(g.balls[1].dx > 0.8, "sul bordo destro: parte verso destra (dx " .. string.format("%.2f", g.balls[1].dx) .. ")")

  -- 4. Mattoni: colpi, combo e punti
  g = Logic.newGame(2)
  g.bricks = Logic.buildStage(1)
  local before = #g.bricks
  local b3 = g.bricks[1]          -- riga 2 (la 1 è vuota): mattoni da 3 colpi
  g.bricks = { b3, { c = 9, r = 9, x = -200, y = 0, w = 30, h = 12, kind = 1, hp = 1 } }
  check(b3.kind == 3 and b3.hp == 3, "riga in alto del livello 1: mattoni scuri da 3 colpi")
  place(g, b3.x + b3.w / 2, 200, 0, -1)
  g.balls[1].x = b3.x + 15
  ev = run(g, 0.7, {})
  check(count(ev, "brick") == 1 and b3.hp == 2, "un colpo: il mattone scuro scende a 2")
  -- Combo: tanti mattoni senza toccare la racchetta, il moltiplicatore cresce
  check(Logic.multiplier(1) == 1 and Logic.multiplier(3) == 2 and Logic.multiplier(99) == S.COMBO_CAP, "moltiplicatore 1, 2... fino a x" .. S.COMBO_CAP)
  g = Logic.newGame(2)
  place(g, 40, 20, 0.6, 1)
  ev = run(g, 4, {})
  check(g.bestCombo >= 3 and g.score > 0, "tra soffitto e mattoni la combo sale (" .. g.bestCombo .. ")")

  -- Acciaio: non si rompe
  g = Logic.newGame(2)
  g.bricks = { { c = 1, r = 1, x = 100, y = 100, w = 30, h = 12, kind = "#", hp = 1 },
               { c = 2, r = 1, x = -200, y = 0, w = 30, h = 12, kind = 1, hp = 1 } }
  place(g, 115, 160, 0, -1)
  ev = run(g, 0.4, {})
  check(count(ev, "steel") == 1 and #g.bricks == 2 and g.balls[1].dy > 0, "l'acciaio fa rimbalzare e resta")

  -- 5. Palla persa, vite, fine
  g = Logic.newGame(2)
  g.paddle.x = 30
  place(g, 300, 300, 0, 1)
  ev = run(g, 0.5, { dir = -1 })
  check(count(ev, "lost") == 1 and g.lives == S.LIVES - 1 and g.phase == "lost", "palla sotto: una vita in meno")
  run(g, S.LOST_TIME + 0.1, {})
  check(g.phase == "serve", "poi una palla nuova sulla racchetta")
  g.lives = 1
  place(g, 300, 300, 0, 1)
  g.paddle.x = 30
  ev = run(g, 0.5, { dir = -1 })
  check(count(ev, "over") == 1 and g.phase == "over", "ultima vita persa: game over")

  -- 6. Bonus
  g = Logic.newGame(2)
  g.bricks = { { c = 5, r = 3, x = 145, y = 60, w = 30, h = 12, kind = "P", hp = 1 },
               { c = 1, r = 1, x = -200, y = 0, w = 30, h = 12, kind = 1, hp = 1 } }
  place(g, 160, 120, 0, -1)
  ev = run(g, 0.3, {}, function() return 0 end)     -- 0 -> il primo bonus della lista: W
  check(count(ev, "drop") == 1 and #g.powers == 1 and g.powers[1].kind == "W", "il mattone arancione lascia cadere un bonus")
  g.balls[1].y, g.balls[1].dy = 120, -1
  g.paddle.x = 160
  ev = run(g, 4.5, function(gg) return { target = gg.powers[1] and gg.powers[1].x or 160 } end)
  check(count(ev, "power") == 1 and g.wide > 0 and g.paddle.w == S.PADDLE_WIDE, "presa la W: racchetta larga")
  -- M: tre palle
  g = Logic.newGame(2)
  place(g, 160, 200, 0, -1)
  g.powers = { { x = g.paddle.x, y = S.PADDLE_Y - 2, kind = "M" } }
  run(g, DT, {})
  check(#g.balls == 3, "presa la M: tre palle")
  local sl = Logic.newGame(2)
  local v0 = Logic.ballSpeed(sl)
  sl.slow = 5
  check(Logic.ballSpeed(sl) < v0, "S: la palla rallenta")

  -- 7. Livello finito -> il prossimo
  g = Logic.newGame(2)
  g.bricks = { { c = 5, r = 3, x = 145, y = 60, w = 30, h = 12, kind = 1, hp = 1 } }
  place(g, 160, 120, 0, -1)
  ev = run(g, 0.3, {})
  check(count(ev, "clear") == 1 and g.phase == "clear" and g.score >= S.CLEAR_BONUS, "ultimo mattone: STAGE CLEAR e bonus")
  run(g, S.CLEAR_TIME + 0.1, {})
  check(g.stage == 2 and g.phase == "serve" and #g.bricks > 0, "si passa al livello 2")
  g.stage = #Logic.STAGES
  g.bricks = { { c = 5, r = 3, x = 145, y = 60, w = 30, h = 12, kind = 1, hp = 1 } }
  place(g, 160, 120, 0, -1)
  run(g, 0.3 + S.CLEAR_TIME + 0.1, {})
  check(g.stage == 1 and g.loop == 1 and Logic.stageNumber(g) == #Logic.STAGES + 1, "dopo l'ultimo si ricomincia, un giro più veloce")
  local fresh = Logic.newGame(2)
  check(Logic.ballSpeed(g) > Logic.ballSpeed(fresh), "al secondo giro la palla è più veloce")

  -- 8. La demo: gioca da sola (palla SLOW) e prima o poi rompe tutto il livello 1
  local rng = love.math.newRandomGenerator(4)
  local rnd = function() return rng:random() end
  local cleared, stagesMax, lostLives = 0, 1, 0
  for gm = 1, 3 do
    g = Logic.newGame(S.DEMO_SPEED)
    local t = 0
    while g.phase ~= "over" and t < 400 do
      local e = Logic.update(g, DT, Logic.demoInput(g), rnd)
      for _, x in ipairs(e) do
        if x[1] == "clear" then cleared = cleared + 1 end
        if x[1] == "lost" or x[1] == "over" then lostLives = lostLives + 1 end
      end
      t = t + DT
    end
    stagesMax = math.max(stagesMax, Logic.stageNumber(g))
    print(string.format("  demo %d: stage %d, score %d, %s after %d s", gm, Logic.stageNumber(g), g.score, g.phase, t))
  end
  check(cleared >= 1, "la demo finisce almeno un livello in 3 partite (" .. cleared .. ")")
  check(lostLives >= 1, "...ma non è perfetta: perde qualche palla (" .. lostLives .. ")")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
