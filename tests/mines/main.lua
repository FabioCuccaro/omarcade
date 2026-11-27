-- =========================================================
-- tests/mines – prova automatica delle regole del Campo minato
-- Controlla che: il primo clic sia sempre sicuro (e apra una zona),
-- le mine siano quante devono, i numeri siano giusti, il flood fill
-- si fermi ai numeri, bandierine e "accordo" funzionino, e che
-- vittoria e sconfitta vengano riconosciute.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/mines
package.path = "./Arcade/?.lua;" .. package.path
local Logic = require("games.mines.logic")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local rnd = love.math.random

  -- 1) Primo clic sicuro, su tutte e tre le misure, in 300 campi
  local sizes = { { 9, 9, 10 }, { 16, 16, 40 }, { 30, 16, 99 } }
  for _, s in ipairs(sizes) do
    for _ = 1, 100 do
      local b = Logic.new(s[1], s[2], s[3])
      local first = math.floor(rnd() * #b.cells) + 1
      local opened = Logic.open(b, first, rnd)
      check(b.state ~= "lost", "il primo clic ha trovato una mina")
      check(b.cells[first].n == 0, "il primo clic non è uno zero")
      check(#opened > 1, "il primo clic non ha aperto una zona")
      local mines = 0
      for _, c in ipairs(b.cells) do if c.mine then mines = mines + 1 end end
      check(mines == s[3], "numero di mine sbagliato")
    end
  end

  -- 2) Campo fatto a mano: 4x3 con due mine (M)
  --      . . . M        i:  1  2  3  4
  --      . . . .            5  6  7  8
  --      M . . .            9 10 11 12
  local b = Logic.new(4, 3, 2)
  b.cells[4].mine, b.cells[9].mine = true, true
  b.placed = true
  for i, cell in ipairs(b.cells) do
    for _, j in ipairs(Logic.neighbours(b, i)) do
      if b.cells[j].mine then cell.n = cell.n + 1 end
    end
  end
  check(#Logic.neighbours(b, 1) == 3, "l'angolo deve avere 3 vicine")
  check(#Logic.neighbours(b, 6) == 8, "una casella interna deve avere 8 vicine")
  check(b.cells[5].n == 1 and b.cells[7].n == 1 and b.cells[2].n == 0, "numeri sbagliati")

  -- Il flood fill da 1 apre la zona di zeri e si ferma ai numeri:
  -- 1 2 (zeri), 3 5 6 7 (numeri). Restano chiuse 8 10 11 12.
  local opened = Logic.open(b, 1)
  check(#opened == 6, "flood fill: aperte " .. #opened .. " caselle invece di 6")
  check(not b.cells[11].open, "flood fill: non doveva arrivare alla 11")

  -- Bandierina sulla mina 4, poi "accordo" sul 3 (che vale 1): apre la 8
  check(Logic.toggleFlag(b, 4) == true, "bandierina non messa")
  check(Logic.minesLeft(b) == 1, "contatore mine sbagliato")
  Logic.chord(b, 3)
  check(b.cells[8].open, "l'accordo non ha aperto la 8")

  -- Accordo dalla bandierina: metto la bandierina sulla mina 9 e la uso.
  -- Intorno alla 9 ci sono i numeri 5 e 6 (aperti): l'accordo apre la 10.
  Logic.toggleFlag(b, 9)
  Logic.chordFlag(b, 9)
  check(b.cells[10].open, "l'accordo dalla bandierina non ha aperto la 10")

  -- Apro le ultime caselle sicure: deve essere vittoria
  Logic.open(b, 11); Logic.open(b, 12)
  check(b.state == "won", "vittoria non riconosciuta (stato " .. b.state .. ")")

  -- 3) Sconfitta: clic su una mina dopo il primo clic
  b = Logic.new(9, 9, 10)
  Logic.open(b, 41, rnd)
  for i, c in ipairs(b.cells) do
    if c.mine then Logic.open(b, i); break end
  end
  check(b.state == "lost" and b.boom, "sconfitta non riconosciuta")

  -- 4) L'aiutante della demo vince almeno qualche partita facile
  local wins = 0
  for _ = 1, 200 do
    b = Logic.new(9, 9, 10)
    local moves = 0
    while b.state == "play" and moves < 500 do
      local action, i = Logic.hint(b, rnd)
      if action == "flag" then Logic.toggleFlag(b, i) else Logic.open(b, i, rnd) end
      moves = moves + 1
    end
    if b.state == "won" then wins = wins + 1 end
  end
  print("demo: vinte " .. wins .. " partite facili su 200")
  check(wins > 60, "l'aiutante vince troppo poco")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
