-- =========================================================
-- tests/codebreaker – prova automatica delle regole di Codebreaker
-- Controlla che: la risposta (exact / near) conti bene anche con i
-- simboli ripetuti, il codice segreto rispetti il livello (senza
-- ripetizioni a EASY), il cursore e la cancellazione si comportino,
-- un tentativo incompleto non conti, si vinca indovinando e si perda
-- a tentativi finiti, e che la demo trovi sempre il codice in tempo.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/codebreaker
package.path = "./game/?.lua;" .. package.path
local Logic = require("games.codebreaker.logic")
local S     = require("games.codebreaker.settings")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local gen = love.math.newRandomGenerator(3)
  local function rng() return gen:random() end
  local function sc(a, b) local e, n = Logic.score(a, b); return e * 10 + n end

  -- 1) La risposta
  check(sc({ 1, 2, 3, 4 }, { 1, 2, 3, 4 }) == 40, "tutto giusto")
  check(sc({ 1, 2, 3, 4 }, { 4, 3, 2, 1 }) == 4, "tutto al posto sbagliato")
  check(sc({ 1, 2, 3, 4 }, { 5, 6, 5, 6 }) == 0, "niente in comune")
  check(sc({ 1, 1, 2, 2 }, { 1, 2, 1, 2 }) == 22, "ripetuti: 2 giusti e 2 vicini")
  check(sc({ 1, 2, 3, 4 }, { 1, 1, 1, 1 }) == 10, "un 1 solo nel segreto: 1 giusto, nessun vicino")
  check(sc({ 1, 1, 5, 6 }, { 2, 3, 1, 1 }) == 2, "due 1 fuori posto")
  check(sc({ 6, 6, 6, 6, 1 }, { 1, 6, 2, 2, 2 }) == 11, "5 pioli")

  -- 2) Il codice segreto segue il livello
  for _, lv in ipairs(S.LEVELS) do
    for _ = 1, 200 do
      local c = Logic.secret(lv, rng)
      check(#c == lv.pegs, "lunghezza del codice a " .. lv.id)
      local seen = {}
      for _, s in ipairs(c) do
        check(s >= 1 and s <= lv.symbols, "simbolo fuori dal livello a " .. lv.id)
        if not lv.repeats then check(not seen[s], "ripetizione a " .. lv.id) end
        seen[s] = true
      end
    end
  end
  check(#Logic.secret(S.LEVELS[1], function() return 0.999999 end) == 4, "rng al limite")

  -- 3) Cursore e cancellazione
  local g = Logic.new(S.LEVELS[2], rng, { 1, 2, 3, 4 })
  Logic.put(g, 5); Logic.put(g, 6)
  check(g.current[1] == 5 and g.current[2] == 6 and g.cursor == 3, "put deve avanzare il cursore")
  check(Logic.submit(g) == "invalid", "tentativo incompleto non vale")
  check(#g.rows == 0, "un tentativo non valido non usa una riga")
  Logic.delete(g)
  check(g.current[2] == nil and g.cursor == 2, "delete su vuoto cancella quello prima")
  g.cursor = 1; Logic.put(g, 3)
  check(g.current[1] == 3 and g.cursor == 2, "put su un piolo pieno lo cambia e va al primo vuoto")

  -- 4) EASY: niente ripetizioni nei tentativi
  local e = Logic.new(S.LEVELS[1], rng, { 1, 2, 3, 4 })
  for _, s in ipairs({ 1, 1, 2, 3 }) do Logic.put(e, s) end
  local res, why = Logic.submit(e)
  check(res == "invalid" and why, "a EASY un tentativo con ripetizioni non vale")

  -- 5) Vincere e perdere
  g = Logic.new(S.LEVELS[2], rng, { 1, 2, 3, 4 })
  for _, s in ipairs({ 4, 3, 2, 1 }) do Logic.put(g, s) end
  check(Logic.submit(g) == "row" and g.rows[1].exact == 0 and g.rows[1].near == 4, "riga normale")
  for _, s in ipairs({ 1, 2, 3, 4 }) do Logic.put(g, s) end
  check(Logic.submit(g) == "won" and g.won and g.over, "indovinare vince")
  check(not Logic.put(g, 1), "a partita finita put non conta")

  g = Logic.new(S.LEVELS[2], rng, { 1, 2, 3, 4 })
  local last
  for _ = 1, S.LEVELS[2].tries do
    for _, s in ipairs({ 5, 5, 5, 5 }) do Logic.put(g, s) end
    last = Logic.submit(g)
  end
  check(last == "lost" and g.over and not g.won, "tentativi finiti = persa")

  -- 6) La demo trova sempre il codice entro i tentativi
  for _, lv in ipairs(S.LEVELS) do
    local worst, total = 0, 0
    for n = 1, 30 do
      g = Logic.new(lv, rng)
      local r
      repeat
        local guess = Logic.demoGuess(g, rng)
        for i, s in ipairs(guess) do g.current[i] = s end
        r = Logic.submit(g)
      until r == "won" or r == "lost"
      check(r == "won", "la demo deve vincere a " .. lv.id)
      worst = math.max(worst, #g.rows)
      total = total + #g.rows
      local _ = n
    end
    print(string.format("demo %s: media %.1f tentativi, peggiore %d", lv.id, total / 30, worst))
  end

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
