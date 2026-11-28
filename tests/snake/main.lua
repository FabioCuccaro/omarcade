-- =========================================================
-- tests/snake – prova automatica delle regole di Snake
-- Controlla che: il serpente avanzi e giri, non possa tornare
-- indietro, le svolte veloci vengano tenute in coda, muoia contro
-- i muri e contro se stesso (ma possa inseguire la coda), cresca
-- mangiando, il cibo non nasca mai sul serpente, il wrap funzioni,
-- la velocità salga con i livelli e la demo giochi bene.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/snake
package.path = "./Arcade/?.lua;" .. package.path
local Logic = require("games.snake.logic")
local S     = require("games.snake.settings")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local function zero() return 0 end

  -- Serpente fatto a mano: celle { {x,y}, ... } dalla testa alla coda
  local function make(cells, dir, cols, rows, wrap)
    local s = Logic.new(cols or 10, rows or 10, { len = 1, wrap = wrap }, zero)
    s.snake, s.occ = {}, {}
    for i, c in ipairs(cells) do
      s.snake[i] = { x = c[1], y = c[2] }
      s.occ[c[2] * s.cols + c[1]] = true
    end
    s.dir = dir or "right"
    s.food = { x = 0, y = (rows or 10) - 1 }  -- lontano, nell'angolo
    return s
  end

  -- 1) Partenza: lunghezza giusta, a metà campo, verso destra
  local s = Logic.new(30, 20, { len = 4 }, zero)
  check(#s.snake == 4 and s.dir == "right", "partenza sbagliata")
  check(s.snake[1].x == 16 and s.snake[1].y == 10 and s.snake[4].x == 13, "posizione iniziale sbagliata")
  check(s.food and not s.occ[s.food.y * 30 + s.food.x], "il cibo è nato sul serpente")

  -- 2) Un passo avanti: la testa avanza, la coda segue
  check(Logic.step(s, zero) == "move", "il passo doveva essere un move")
  check(s.snake[1].x == 17 and #s.snake == 4 and s.snake[4].x == 14, "il passo non sposta bene")

  -- 3) Niente retromarcia, niente doppioni, coda di 2 svolte
  check(not Logic.turn(s, "left"), "la retromarcia doveva essere rifiutata")
  check(not Logic.turn(s, "right"), "la stessa direzione non serve in coda")
  check(Logic.turn(s, "up"), "su doveva valere")
  check(not Logic.turn(s, "down"), "giù subito dopo su è una retromarcia")
  check(Logic.turn(s, "left"), "sinistra dopo su doveva valere")
  check(not Logic.turn(s, "down"), "la coda tiene al massimo 2 svolte")
  Logic.step(s, zero)
  check(s.dir == "up" and s.snake[1].y == 9, "prima svolta non eseguita")
  Logic.step(s, zero)
  check(s.dir == "left" and s.snake[1].x == 16, "seconda svolta non eseguita")

  -- 4) Muro: senza wrap si muore e si ricorda dove
  s = make({ { 9, 5 }, { 8, 5 } }, "right")
  check(Logic.step(s, zero) == "die" and not s.alive, "il muro doveva uccidere")
  check(s.hit.x == 10 and s.hit.y == 5, "punto dell'urto sbagliato")
  check(not Logic.turn(s, "up"), "da morto non si gira")

  -- 5) Wrap: si esce a destra e si rientra a sinistra (e sopra/sotto)
  s = make({ { 9, 5 }, { 8, 5 } }, "right", 10, 10, true)
  check(Logic.step(s, zero) == "move" and s.snake[1].x == 0, "il wrap a destra non funziona")
  s = make({ { 3, 0 }, { 3, 1 } }, "up", 10, 10, true)
  Logic.step(s, zero)
  check(s.snake[1].y == 9, "il wrap in alto non funziona")

  -- 6) Morso: a "U" contro il proprio corpo si muore...
  s = make({ { 5, 5 }, { 5, 4 }, { 6, 4 }, { 6, 5 }, { 6, 6 } }, "down")
  Logic.turn(s, "right")
  check(Logic.step(s, zero) == "die", "mordersi doveva uccidere")
  -- ...ma la casella della coda si libera nello stesso passo: si può inseguirla
  s = make({ { 5, 5 }, { 5, 4 }, { 6, 4 }, { 6, 5 } }, "down")
  Logic.turn(s, "right")
  check(Logic.step(s, zero) == "move", "inseguire la coda doveva essere permesso")
  -- ...tranne quando il serpente sta crescendo (la coda resta lì)
  s = make({ { 5, 5 }, { 5, 4 }, { 6, 4 }, { 6, 5 } }, "down")
  s.grow = 1
  Logic.turn(s, "right")
  check(Logic.step(s, zero) == "die", "crescendo, la coda non si libera")

  -- 7) Mangiare: punti, cibo nuovo, e il serpente cresce di 1 al passo dopo
  s = make({ { 2, 2 }, { 1, 2 }, { 0, 2 } }, "right")
  s.food = { x = 3, y = 2 }
  local ev, gained = Logic.step(s, zero, 5, 10)
  check(ev == "eat" and gained == 10 and s.score == 10 and s.eaten == 1, "mangiare non conta")
  check(s.food and not s.occ[s.food.y * s.cols + s.food.x], "il cibo nuovo è sul serpente")
  check(#s.snake == 3, "la lunghezza cambia al passo dopo")
  Logic.step(s, zero)
  check(#s.snake == 4, "il serpente non è cresciuto")

  -- 8) Il cibo non nasce mai sul serpente, anche a campo quasi pieno
  local rng = love.math.newRandomGenerator(7)
  local function random() return rng:random() end
  s = make({ { 0, 0 } }, "right", 4, 4)
  for y = 0, 3 do for x = 0, 3 do s.occ[y * 4 + x] = true end end
  s.occ[3 * 4 + 2] = nil                      -- una sola casella libera: (2, 3)
  for _ = 1, 20 do
    local f = Logic.placeFood(s, random)
    check(f and f.x == 2 and f.y == 3, "il cibo doveva andare nell'unica casella libera")
  end
  s.occ[3 * 4 + 2] = true
  check(Logic.placeFood(s, random) == nil, "a campo pieno non c'è cibo")

  -- 9) Livelli e velocità: più cibi, passi più brevi, mai sotto il minimo
  check(Logic.level(0, 5) == 1 and Logic.level(4, 5) == 1 and Logic.level(5, 5) == 2, "livelli sbagliati")
  check(Logic.interval(0, S) == S.BASE_STEP, "velocità iniziale sbagliata")
  check(Logic.interval(5, S) < Logic.interval(4, S), "la velocità non sale")
  check(Logic.interval(10000, S) == S.MIN_STEP, "la velocità supera il massimo")
  -- i punti salgono col livello: il sesto cibo vale doppio
  s = make({ { 2, 2 }, { 1, 2 } }, "right")
  s.eaten, s.food = 5, { x = 3, y = 2 }
  local _, g2 = Logic.step(s, zero, 5, 10)
  check(g2 == 20, "al livello 2 un cibo vale 20")

  -- 10) Copia indipendente (la demo prova le mosse su una copia)
  s = Logic.new(10, 10, { len = 3 }, zero)
  local c = Logic.copy(s)
  Logic.step(c, zero)
  check(s.snake[1].x == 6 and c.snake[1].x == 7, "la copia è legata all'originale")

  -- 11) La demo: 4 partite sul campo vero, con e senza wrap, di al
  -- massimo 1500 passi l'una. Deve mangiare parecchio senza morire presto.
  for _, wrap in ipairs({ false, true }) do
    rng = love.math.newRandomGenerator(wrap and 99 or 42)
    local total, worst = 0, math.huge
    for _ = 1, 4 do
      s = Logic.new(S.COLS, S.ROWS, { len = S.START_LEN, wrap = wrap }, random)
      local guard = 0
      while s.alive and guard < 1500 do
        Logic.turn(s, Logic.autoDir(s))
        Logic.step(s, random)
        guard = guard + 1
      end
      total = total + s.eaten
      worst = math.min(worst, s.eaten)
    end
    print(string.format("demo%s: media %.1f cibi, peggiore %d", wrap and " (wrap)" or "", total / 4, worst))
    check(worst >= 30, "la demo gioca troppo male" .. (wrap and " (wrap)" or ""))
  end

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
