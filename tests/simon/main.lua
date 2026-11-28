-- =========================================================
-- tests/simon – prova automatica delle regole di Simon
-- Controlla che: la sequenza cresca di un pad a ogni round e
-- tenga i pad già usciti, i pad giusti facciano avanzare e
-- chiudano il round, un pad sbagliato o il tempo scaduto
-- finiscano la partita (e dopo i tasti non contino più), il
-- punteggio sia la sequenza più lunga ripetuta, lo stesso pad non
-- esca più di 2 volte di fila, i tempi accelerino con la lunghezza
-- e il pattern del free play tenga solo gli ultimi passi.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/simon
package.path = "./game/?.lua;" .. package.path
local Logic = require("games.simon.logic")
local S     = require("games.simon.settings")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end

  -- Generatore che restituisce i valori dati, in giro
  local function fixed(list)
    local i = 0
    return function() i = i % #list + 1; return list[i] end
  end

  -- 1) Partita nuova: vuota, niente da premere
  local g = Logic.new()
  check(#g.seq == 0 and g.done == 0 and not g.over, "partita nuova sbagliata")
  check(Logic.press(g, 1) == "ignored", "premere senza sequenza deve essere ignorato")

  -- 2) extend: rng 0 -> pad 1, 0.99 -> pad 4, i pad restano
  local r = fixed({ 0.0, 0.99, 0.5, 0.3 })
  check(Logic.extend(g, r) == 1, "rng 0 deve dare il pad 1")
  check(Logic.extend(g, r) == 4, "rng 0.99 deve dare il pad 4")
  check(Logic.extend(g, r) == 3, "rng 0.5 deve dare il pad 3")
  check(#g.seq == 3 and g.seq[1] == 1 and g.seq[2] == 4 and g.seq[3] == 3, "la sequenza non tiene i pad")
  check(Logic.extend({ seq = {}, pos = 1 }, function() return 1.0 end) == 4, "rng 1.0 non deve uscire dai 4 pad")

  -- 3) Ripetere giusto: ok, ok, round; done = 3
  check(Logic.expected(g) == 1, "il primo pad atteso è il primo della sequenza")
  check(Logic.press(g, 1) == "ok", "pad giusto 1")
  check(Logic.press(g, 4) == "ok", "pad giusto 2")
  check(Logic.press(g, 3) == "round", "ultimo pad giusto deve chiudere il round")
  check(g.done == 3, "done deve valere 3 dopo il round")
  check(Logic.press(g, 1) == "ignored", "dopo il round, finché non si allunga, i tasti non contano")

  -- 4) Il round dopo: si riparte dal primo, la sequenza è più lunga di uno
  Logic.extend(g, r)
  check(#g.seq == 4 and g.pos == 1, "extend deve allungare di uno e ripartire dal primo")
  check(g.seq[1] == 1 and g.seq[2] == 4 and g.seq[3] == 3, "extend non deve cambiare i pad vecchi")

  -- 5) Sbagliare: partita finita, il punteggio resta l'ultimo round riuscito
  check(Logic.press(g, 1) == "ok", "primo giusto del round 4")
  check(Logic.press(g, 2) == "wrong", "pad sbagliato")
  check(g.over and g.wrong == 2, "dopo l'errore la partita è finita e ricorda il pad sbagliato")
  check(g.done == 3, "il punteggio deve restare 3")
  check(Logic.press(g, 4) == "ignored", "a partita finita i tasti non contano")
  check(Logic.expected(g) == nil, "a partita finita non c'è un pad atteso")

  -- 6) Tempo scaduto: come un errore, senza pad sbagliato
  local t = Logic.new()
  Logic.extend(t, r)
  check(Logic.timeout(t) == "timeout" and t.over and t.wrong == nil, "tempo scaduto")
  check(Logic.timeout(t) == "ignored", "il secondo timeout va ignorato")

  -- 7) Mai più di 2 volte di fila lo stesso pad
  local same = Logic.new()
  local zero = function() return 0 end
  for _ = 1, 30 do Logic.extend(same, zero, S.MAX_REPEAT) end
  local run, worst = 1, 1
  for i = 2, #same.seq do
    run = (same.seq[i] == same.seq[i - 1]) and run + 1 or 1
    worst = math.max(worst, run)
  end
  check(worst <= S.MAX_REPEAT, "lo stesso pad è uscito " .. worst .. " volte di fila")
  -- senza limite invece può ripetersi
  local free = Logic.new()
  for _ = 1, 5 do Logic.extend(free, zero) end
  check(free.seq[5] == 1, "senza maxRepeat i pad possono ripetersi")

  -- 8) Con un rng vero: tutti e 4 i pad escono, e una partita lunga si ripete giusta
  local gen = love.math.newRandomGenerator(42)
  local long = Logic.new()
  local seen = {}
  for round = 1, 40 do
    Logic.extend(long, function() return gen:random() end, S.MAX_REPEAT)
    for i = 1, #long.seq do
      local res = Logic.press(long, Logic.expected(long))
      if i < #long.seq then
        if res ~= "ok" then check(false, "round " .. round .. " passo " .. i .. ": " .. res) end
      elseif res ~= "round" then check(false, "round " .. round .. " non chiuso") end
    end
  end
  for _, p in ipairs(long.seq) do seen[p] = true end
  check(long.done == 40 and seen[1] and seen[2] and seen[3] and seen[4], "partita lunga sbagliata")

  -- 9) Tempi: accelerano con la lunghezza, mai più lenti; FAST più veloce di SLOW
  local slow, fast = S.SPEEDS[1], S.SPEEDS[3]
  local on1 = Logic.tempo(slow, 1, S.SPEEDUP)
  check(on1 == slow.on, "alla lunghezza 1 i tempi sono quelli base")
  local last = math.huge
  for len = 1, 30 do
    local on, gap = Logic.tempo(slow, len, S.SPEEDUP)
    check(on <= last and on > 0.1 and gap > 0.05, "tempi sbagliati alla lunghezza " .. len)
    last = on
  end
  check(Logic.tempo(slow, 20, S.SPEEDUP) < slow.on, "la sequenza lunga deve essere più veloce")
  check(Logic.rate(fast, 1, S.SPEEDUP) > Logic.rate(slow, 1, S.SPEEDUP), "FAST deve essere più veloce di SLOW")
  for i = 2, #S.SPEEDS do
    check(S.SPEEDS[i].answer <= S.SPEEDS[i - 1].answer, "il tempo per rispondere non deve crescere con la velocità")
  end

  -- 10) Free play: il pattern tiene solo gli ultimi passi, il loop gira
  local pat = {}
  for i = 1, 20 do Logic.record(pat, (i - 1) % 4 + 1, S.PATTERN) end
  check(#pat == S.PATTERN, "il pattern deve fermarsi a " .. S.PATTERN .. " passi")
  check(pat[1] == 1 and pat[S.PATTERN] == 4, "il pattern deve tenere gli ultimi pad")  -- il 5° suonato è un 1
  check(Logic.nextStep(0, 3) == 1 and Logic.nextStep(3, 3) == 1 and Logic.nextStep(1, 3) == 2, "nextStep")
  check(Logic.nextStep(5, 0) == 0, "nextStep con pattern vuoto")

  -- 11) Le note: quattro, diverse, dalla più acuta (su) alla più grave
  check(#S.NOTES == 4, "servono 4 note")
  for i = 2, 4 do check(S.NOTES[i] < S.NOTES[i - 1], "le note devono scendere in senso orario") end

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
