-- =========================================================
-- tests/words – prova automatica delle regole di WORDS
-- Controlla che: le liste siano sane (ogni segreto è anche un
-- tentativo valido, niente doppioni, solo 5 lettere minuscole), i
-- colori contino bene anche con le lettere doppie, un tentativo
-- corto o fuori lista non usi una riga, HARD obblighi a usare gli
-- indizi, si vinca e si perda, i tasti prendano il colore migliore,
-- una partita salvata a metà torni uguale, e che la demo vinca quasi
-- sempre.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/words
package.path = "./game/?.lua;" .. package.path
local Logic = require("games.words.logic")
local S     = require("games.words.settings")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local gen = love.math.newRandomGenerator(5)
  local function rng() return gen:random() end
  local function code(guess, secret)
    local m = Logic.score(guess, secret)
    local out = ""
    for i = 1, #m do out = out .. (m[i] == "exact" and "X" or (m[i] == "present" and "o" or ".")) end
    return out
  end

  -- 1) Le liste
  local seen, nValid = {}, 0
  for _, w in ipairs(Logic.answers) do
    check(w:match("^%l%l%l%l%l$"), "segreto di 5 lettere: " .. w)
    check(not seen[w], "segreto doppio: " .. w)
    check(Logic.isWord(w), "segreto non valido come tentativo: " .. w)
    seen[w] = true
  end
  for w in pairs(Logic.valid) do
    nValid = nValid + 1
    check(w:match("^%l%l%l%l%l$"), "parola valida strana: " .. w)
  end
  check(#Logic.answers >= 500, "almeno 500 segreti")
  check(nValid >= 4000, "almeno 4000 parole valide")
  check(not Logic.isWord("zzzzz") and not Logic.isWord("abcde"), "parole inventate non valgono")
  print(string.format("liste: %d segreti, %d parole valide", #Logic.answers, nValid))

  -- 2) I colori, con le lettere doppie
  check(code("crane", "crane") == "XXXXX", "tutto giusto")
  check(code("stone", "notes") == "ooooo", "tutte al posto sbagliato")
  check(code("pilot", "crane") == ".....", "niente in comune")
  check(code("speed", "abide") == "..o.o", "una sola E nel segreto: una sola marcata")
  check(code("eerie", "there") == "o.o.X", "tre E, il segreto ne ha due")
  check(code("llama", "hello") == "oo...", "due L al posto sbagliato")
  check(code("hello", "llama") == "..oo.", "due L, il segreto ne ha due")
  check(code("geese", "eagle") == "oo..X", "E esatta più una presente")
  check(code("sassy", "class") == "oo.X.", "tre S, due nel segreto: le esatte vincono")

  -- 3) Scrivere, cancellare, tentativi che non contano
  local lv = S.LEVELS[2]
  local g = Logic.new(lv, rng, "stone")
  for c in ("abcdef"):gmatch(".") do Logic.type(g, c) end
  check(g.current == "abcde", "al massimo 5 lettere")
  check(not Logic.type(g, "1") and g.current == "abcde", "solo lettere")
  local res, why = Logic.submit(g)
  check(res == "invalid" and why == "NOT IN WORD LIST" and #g.rows == 0, "parola fuori lista non usa una riga")
  Logic.delete(g); Logic.delete(g)
  check(g.current == "abc", "delete toglie l'ultima")
  res, why = Logic.submit(g)
  check(res == "invalid" and why == "NOT ENOUGH LETTERS", "parola corta non vale")
  g.current = "STONE"
  g.current = g.current:lower()
  check(Logic.submit(g) == "won" and g.won and g.over, "indovinare vince al primo colpo")
  check(not Logic.type(g, "a") and Logic.submit(g) == "ignored", "a partita finita non si scrive")

  -- 4) Perdere a tentativi finiti (EASY ha 7 righe)
  for _, level in ipairs(S.LEVELS) do
    g = Logic.new(level, rng, "stone")
    local last
    for _ = 1, level.tries do
      g.current = level.hard and "crane" or "pilot"
      last = Logic.submit(g)
    end
    check(last == "lost" and g.over and not g.won and #g.rows == level.tries, "tentativi finiti a " .. level.id)
  end

  -- 5) HARD: gli indizi vanno usati
  local hard = S.LEVELS[3]
  g = Logic.new(hard, rng, "stone")
  g.current = "crane"; Logic.submit(g)                  -- N ed E esatte
  g.current = "pilot"; res, why = Logic.submit(g)
  check(res == "invalid" and why == "4TH LETTER MUST BE N", "HARD: la N esatta resta: " .. tostring(why))
  g = Logic.new(hard, rng, "stone")
  g.current = "shout"; Logic.submit(g)                  -- S e O esatte, T presente
  g.current = "sweep"; res, why = Logic.submit(g)
  check(res == "invalid" and why == "3RD LETTER MUST BE O", "HARD: la O esatta resta")
  g.current = "scoop"; res, why = Logic.submit(g)
  check(res == "invalid" and why == "GUESS MUST CONTAIN T", "HARD: le presenti vanno usate")
  g.current = "stoop"; res = Logic.submit(g)
  check(res == "row", "HARD: un tentativo che usa tutto vale")
  g = Logic.new(S.LEVELS[2], rng, "stone")
  g.current = "crane"; Logic.submit(g)
  g.current = "pilot"
  check(Logic.submit(g) == "row", "NORMAL: gli indizi non sono obbligatori")

  -- 6) Il colore dei tasti: il meglio che si sa
  g = Logic.new(lv, rng, "stone")
  g.current = "eerie"; Logic.submit(g)    -- E: presente, assente, ... esatta in fondo
  local ks = Logic.keyStates(g)
  check(ks.e == "exact" and ks.r == "absent" and ks.i == "absent", "tasti col colore migliore")
  check(next(Logic.keyStates(g, 0)) == nil, "upto 0: nessun colore")

  -- 7) Salvare e riprendere una partita a metà
  g = Logic.new(lv, rng, "stone")
  g.current = "crane"; Logic.submit(g)
  g.current = "shout"; Logic.submit(g)
  local text = Logic.encode(g)
  check(text == "stone crane shout", "encode: " .. text)
  local back = Logic.decode(lv, text)
  check(back and back.secret == "stone" and #back.rows == 2 and back.rows[2].marks[1] == "exact", "decode riprende la partita")
  check(Logic.decode(lv, "stone zzzzz") == nil, "decode rifiuta parole strane")
  check(Logic.decode(lv, "stone stone") == nil, "decode rifiuta partite già finite")
  check(Logic.decode(lv, "") == nil and Logic.decode(lv, nil) == nil, "decode di niente")

  -- 8) Le parole ancora possibili, e la demo
  g = Logic.new(lv, rng, "stone")
  g.current = "crane"; Logic.submit(g)
  local cands = Logic.candidates(g)
  local has = false
  for _, w in ipairs(cands) do has = has or (w == "stone"); check(code("crane", w) == code("crane", "stone"), "candidato coerente") end
  check(has and #cands < #Logic.answers / 5, "i candidati restringono e tengono il segreto")
  local won, total, worst = 0, 0, 0
  local N = 150
  for _ = 1, N do
    g = Logic.new(lv, rng)
    local r
    repeat
      g.current = Logic.demoGuess(g, rng)
      r = Logic.submit(g)
      check(r ~= "invalid", "la demo scrive sempre parole valide")
    until r == "won" or r == "lost" or r == "invalid"
    if r == "won" then won = won + 1 end
    total = total + #g.rows
    worst = math.max(worst, #g.rows)
  end
  print(string.format("demo: vinte %d su %d, media %.2f tentativi", won, N, total / N))
  check(won >= N * 0.9, "la demo vince almeno 9 volte su 10")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
