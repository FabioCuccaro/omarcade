-- =========================================================
-- tests/2048 – prova automatica delle regole di 2048
-- Controlla che: le tessere scivolino e si fondano bene in tutte
-- e 4 le direzioni, una tessera si fonda una sola volta per mossa,
-- il punteggio salga del valore delle fusioni, una mossa che non
-- sposta nulla non valga, la fine partita venga riconosciuta e
-- che la demo arrivi abbastanza lontano.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/2048
package.path = "./Arcade/?.lua;" .. package.path
local Logic = require("games.2048.logic")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end

  -- Crea una griglia da una lista di 16 numeri
  local function board(cells)
    local b = Logic.new(4)
    for i, v in ipairs(cells) do b.cells[i] = v end
    return b
  end
  local function same(b, cells)
    for i, v in ipairs(cells) do
      if b.cells[i] ~= v then return false end
    end
    return true
  end

  -- 1) Una riga verso sinistra, i casi classici
  local rows = {
    { { 2, 2, 0, 0 }, { 4, 0, 0, 0 }, 4 },
    { { 2, 2, 2, 0 }, { 4, 2, 0, 0 }, 4 },
    { { 2, 2, 2, 2 }, { 4, 4, 0, 0 }, 8 },   -- due fusioni, non una sola 8
    { { 2, 2, 4, 0 }, { 4, 4, 0, 0 }, 4 },   -- la 4 nuova non si fonde di nuovo
    { { 0, 0, 0, 2 }, { 2, 0, 0, 0 }, 0 },
    { { 4, 0, 4, 8 }, { 8, 8, 0, 0 }, 8 },
    { { 2, 4, 8, 16 }, nil, 0 },             -- niente si muove: mossa non valida
  }
  for n, r in ipairs(rows) do
    local b = board({ r[1][1], r[1][2], r[1][3], r[1][4], 0,0,0,0, 0,0,0,0, 0,0,0,0 })
    local moves, gained = Logic.move(b, "left")
    if r[2] then
      check(moves ~= nil, "riga " .. n .. ": la mossa doveva valere")
      check(same(b, r[2]), "riga " .. n .. ": risultato sbagliato " .. table.concat(b.cells, " ", 1, 4))
      check(gained == r[3] and b.score == r[3], "riga " .. n .. ": punti sbagliati")
    else
      check(moves == nil, "riga " .. n .. ": la mossa NON doveva valere")
    end
  end

  -- 2) Le altre direzioni, con la stessa griglia
  local start = {
    2, 0, 0, 2,
    0, 0, 0, 0,
    2, 0, 0, 0,
    4, 0, 0, 2,
  }
  local b = board(start); Logic.move(b, "right")
  check(same(b, { 0,0,0,4, 0,0,0,0, 0,0,0,2, 0,0,4,2 }), "destra sbagliata")
  b = board(start); Logic.move(b, "up")
  check(same(b, { 4,0,0,4, 4,0,0,0, 0,0,0,0, 0,0,0,0 }), "su sbagliato")
  b = board(start); Logic.move(b, "down")
  check(same(b, { 0,0,0,0, 0,0,0,0, 4,0,0,0, 4,0,0,4 }), "giù sbagliato")

  -- 3) I movimenti per l'animazione: da dove a dove
  b = board({ 0, 2, 0, 2, 0,0,0,0, 0,0,0,0, 0,0,0,0 })
  local moves = Logic.move(b, "left")
  check(#moves == 2, "dovevano esserci 2 movimenti")
  check(moves[1].from == 2 and moves[1].to == 1 and not moves[1].merge, "primo movimento sbagliato")
  check(moves[2].from == 4 and moves[2].to == 1 and moves[2].merge, "la fusione doveva andare in 1")

  -- 4) Tessere nuove e fine partita
  b = Logic.new(4)
  Logic.addRandom(b); Logic.addRandom(b)
  local count = 0
  for _, v in ipairs(b.cells) do if v > 0 then count = count + 1; check(v == 2 or v == 4, "tessera nuova strana") end end
  check(count == 2, "dovevano esserci 2 tessere")

  local full = board({ 2,4,2,4, 4,2,4,2, 2,4,2,4, 4,2,4,2 })
  check(not Logic.canMove(full), "griglia bloccata non riconosciuta")
  check(Logic.addRandom(full) == nil, "su una griglia piena non c'è posto")
  full.cells[16] = 4   -- ora 4 4 vicini in basso: si può muovere
  check(Logic.canMove(full), "c'era ancora una mossa")
  check(Logic.maxTile(board({ 2,0,0,0, 0,64,0,0, 0,0,0,0, 0,0,0,8 })) == 64, "maxTile sbagliato")

  -- 5) Copia indipendente (per "annulla")
  b = board(start)
  local saved = Logic.copy(b)
  Logic.move(b, "up")
  check(same(saved, start), "la copia è cambiata insieme all'originale")

  -- 6) La demo gioca 10 partite: deve arrivare almeno a 512 quasi sempre
  local rng = love.math.newRandomGenerator(42)
  local function random() return rng:random() end
  local reached, best = 0, 0
  for _ = 1, 10 do
    b = Logic.new(4)
    Logic.addRandom(b, random); Logic.addRandom(b, random)
    while true do
      local dir = Logic.bestMove(b)
      if not dir then break end
      Logic.move(b, dir)
      Logic.addRandom(b, random)
    end
    local top = Logic.maxTile(b)
    best = math.max(best, top)
    if top >= 512 then reached = reached + 1 end
  end
  print("demo: arrivata a 512 in " .. reached .. " partite su 10, tessera migliore " .. best)
  check(reached >= 8, "la demo gioca troppo male")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
