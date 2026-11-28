-- =========================================================
-- tests/quatris – prova automatica delle regole di Quatris
-- Controlla che: le forme e le rotazioni siano giuste, i wall kick
-- SRS funzionino, il sacchetto dia sempre i 7 pezzi, le righe si
-- tolgano con i punti giusti (anche back to back e combo), HOLD
-- valga una volta per pezzo, gravità e lock delay facciano il loro
-- lavoro, la partita finisca quando il pozzo è pieno e la demo
-- giochi bene.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/quatris
package.path = "./Arcade/?.lua;" .. package.path
local Logic = require("games.quatris.logic")
local S     = require("games.quatris.settings")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end

  -- Un generatore fisso: le prove danno sempre lo stesso risultato
  local function seeded(seed)
    local gen = love.math.newRandomGenerator(seed)
    return function() return gen:random() end
  end
  local OPTS = { cols = S.COLS, rows = S.ROWS, hidden = S.HIDDEN,
                 lockDelay = S.LOCK_DELAY, maxResets = S.MAX_RESETS, softStep = S.SOFT_STEP }

  -- Pozzo vuoto con un pezzo scelto da noi
  local function make(kind, rng)
    local s = Logic.new(OPTS, rng or seeded(1))
    Logic.spawn(s, kind)
    return s
  end
  local function fill(s, y, except)
    for x = 1, s.cols do s.grid[y][x] = (x ~= except) and "O" or false end
  end
  local BOTTOM = S.HIDDEN + S.ROWS

  -- 1) Forme: 4 caselle per pezzo in ogni rotazione, 4 rotazioni distinte
  --    (2 sole per I, S, Z come "forma", ma posizioni diverse nel riquadro)
  for _, k in ipairs(Logic.KINDS) do
    for rot = 0, 3 do
      check(#Logic.CELLS[k][rot] == 4, k .. " non ha 4 caselle in rotazione " .. rot)
    end
  end
  -- T in posizione R: verticale con il "naso" a destra (SRS)
  local tR = {}
  for _, c in ipairs(Logic.CELLS.T[1]) do tR[c[1] .. "," .. c[2]] = true end
  check(tR["1,0"] and tR["1,1"] and tR["1,2"] and tR["2,1"], "T ruotata a destra è sbagliata")
  -- I in posizione R: la terza colonna del riquadro
  for _, c in ipairs(Logic.CELLS.I[1]) do check(c[1] == 2, "I verticale fuori colonna") end
  -- O: tutte le rotazioni uguali
  check(Logic.CELLS.O[0] == Logic.CELLS.O[2], "la O non deve cambiare")

  -- 2) Nascita: centrata, sulla prima riga visibile
  local s = make("T")
  check(s.piece.x == 4 and s.piece.y == S.HIDDEN + 1, "T nasce nel posto sbagliato")
  s = make("I")
  local cells = Logic.pieceCells(s)
  check(cells[1][1] == 4 and cells[4][1] == 7 and cells[1][2] == S.HIDDEN + 1, "I nasce nel posto sbagliato")
  s = make("O")
  cells = Logic.pieceCells(s)
  check(cells[1][1] == 5 and cells[2][1] == 6, "O non è centrata")

  -- 3) Movimento e muri
  s = make("T")
  for _ = 1, 20 do Logic.move(s, -1) end
  check(s.piece.x == 1, "la T doveva fermarsi al muro sinistro")
  check(not Logic.move(s, -1), "oltre il muro non si va")
  for _ = 1, 20 do Logic.move(s, 1) end
  check(s.piece.x == S.COLS - 2, "la T doveva fermarsi al muro destro")

  -- 4) Rotazione libera: 4 giri orari tornano alla partenza
  s = make("T")
  s.piece.y = 10
  for _ = 1, 4 do check(Logic.rotate(s, 1) and s.lastKick == 1, "rotazione libera fallita") end
  check(s.piece.rot == 0 and s.piece.x == 4 and s.piece.y == 10, "4 rotazioni non tornano al punto di partenza")
  check(Logic.rotate(s, -1) and s.piece.rot == 3, "rotazione antioraria sbagliata")
  check(not Logic.rotate(make("O"), 1), "la O non ruota")

  -- 5) Wall kick SRS: I verticale contro il muro sinistro (colonna 1)
  --    che torna orizzontale: deve spostarsi di 2 a destra (test 3)
  s = make("I")
  s.piece.rot, s.piece.x, s.piece.y = 1, -1, 10     -- colonna 2 del riquadro = colonna 1 del pozzo
  check(Logic.fits(s, "I", 1, -1, 10), "preparazione del kick sbagliata")
  check(Logic.rotate(s, 1), "il kick della I doveva riuscire")
  check(s.piece.rot == 2 and s.piece.x == 1 and s.lastKick == 3, "kick della I sbagliato: x=" .. s.piece.x .. " kick=" .. tostring(s.lastKick))
  -- T al muro destro in verticale (stato L) che gira: spostata a sinistra
  s = make("T")
  s.piece.rot, s.piece.x, s.piece.y = 3, S.COLS - 1, 10   -- riquadro che "sporge" a destra
  check(Logic.fits(s, "T", 3, S.COLS - 1, 10), "preparazione T sbagliata")
  check(Logic.rotate(s, 1) and s.piece.x == S.COLS - 2 and s.lastKick == 2, "kick della T al muro sbagliato")
  -- Kick verso l'alto dal fondo: T sul pavimento che ruota da 0 a R
  s = make("T")
  s.piece.y = BOTTOM - 1
  check(Logic.onGround(s), "la T doveva essere appoggiata")
  check(Logic.rotate(s, 1), "la T sul fondo doveva poter ruotare")
  for _, c in ipairs(Logic.pieceCells(s)) do check(c[2] <= BOTTOM, "rotazione fuori dal pozzo") end
  -- Incastrato: nessun kick possibile -> la rotazione fallisce e il pezzo non si muove
  s = make("I")
  s.piece.y = 10
  for y = 1, BOTTOM do
    for x = 1, s.cols do s.grid[y][x] = (y ~= 11) and "O" or false end
  end
  check(not Logic.rotate(s, 1) and s.piece.rot == 0 and s.piece.x == 4, "la I incastrata non doveva ruotare")

  -- 6) Sacchetto: ogni gruppo di 7 pezzi contiene tutti i 7
  s = Logic.new(OPTS, seeded(42))
  local seq = { s.piece.kind }
  for _ = 1, 69 do
    Logic.spawn(s)
    seq[#seq + 1] = s.piece.kind
  end
  for b = 0, 9 do
    local seen, n = {}, 0
    for i = b * 7 + 1, b * 7 + 7 do
      if not seen[seq[i]] then seen[seq[i]] = true; n = n + 1 end
    end
    check(n == 7, "il sacchetto " .. (b + 1) .. " non ha tutti i 7 pezzi")
  end
  check(#s.queue >= 3, "la coda NEXT deve avere almeno 3 pezzi")

  -- 7) Caduta secca, blocco, punti
  s = make("O")
  local res = Logic.hardDrop(s)
  check(res and res.dropped == S.ROWS - 2, "la O doveva cadere fino in fondo (" .. tostring(res and res.dropped) .. ")")
  check(s.score == 2 * (S.ROWS - 2), "2 punti per riga di caduta secca")
  check(s.grid[BOTTOM][5] == "O" and s.grid[BOTTOM][6] == "O", "la O non si è bloccata in fondo")
  check(s.piece == nil and Logic.finish(s) and s.piece, "dopo il blocco doveva nascere un pezzo")

  -- 8) Righe: SINGLE con un buco riempito da una I verticale... e un QUATRIS
  s = make("I")
  for y = BOTTOM - 3, BOTTOM do fill(s, y, 10) end    -- 4 righe piene tranne la colonna 10
  s.piece.rot, s.piece.x = 1, 8                       -- verticale in colonna 10
  res = Logic.hardDrop(s)
  check(res.lines == 4 and res.name == "QUATRIS", "doveva essere un QUATRIS")
  check(res.points == 800, "QUATRIS al livello 1 vale 800 (" .. res.points .. ")")
  check(s.clearing and #s.clearing == 4, "le righe da togliere vanno segnate")
  Logic.finish(s)
  local empty = true
  for y = 1, BOTTOM do for x = 1, s.cols do if s.grid[y][x] then empty = false end end end
  check(empty, "dopo il QUATRIS il pozzo doveva essere vuoto")
  check(s.lines == 4 and s.counts[4] == 1, "righe contate male")

  -- 9) Back to back (QUATRIS di fila x1,5) e combo
  for y = BOTTOM - 3, BOTTOM do fill(s, y, 10) end
  Logic.spawn(s, "I")
  s.piece.rot, s.piece.x = 1, 8
  local before = s.score
  res = Logic.hardDrop(s)
  check(res.b2b and res.combo == 1, "doveva essere back to back e combo 1")
  -- 800 x 1,5 = 1200 + combo 50 x 1 x 1 + caduta secca 2 x 16 righe
  check(s.score - before == 1200 + 50 + 2 * res.dropped, "punti back to back sbagliati: " .. (s.score - before))
  Logic.finish(s)
  -- un pezzo senza righe azzera la combo
  Logic.hardDrop(s); Logic.finish(s)
  check(s.combo == -1, "la combo doveva azzerarsi")

  -- 10) Livelli: ogni 10 righe; i punti si moltiplicano per il livello
  s = make("I")
  s.lines = 9
  fill(s, BOTTOM, 10)
  s.piece.rot, s.piece.x = 1, 8
  res = Logic.hardDrop(s)
  check(res.levelUp and s.level == 2, "a 10 righe si passa al livello 2")
  s = Logic.new({ level = 5 }, seeded(3))
  check(s.level == 5, "livello di partenza ignorato")
  fill(s, BOTTOM, 10)
  Logic.spawn(s, "I")
  s.piece.rot, s.piece.x = 1, 8
  res = Logic.hardDrop(s)
  check(res.points == 500 and s.level == 5, "SINGLE al livello 5 vale 500 e il livello resta 5")

  -- 11) Gravità: 1 s al livello 1, sempre più veloce
  check(math.abs(Logic.gravity(1) - 1) < 1e-9, "gravità del livello 1 sbagliata")
  for lv = 2, 20 do check(Logic.gravity(lv) < Logic.gravity(lv - 1), "la gravità non accelera al livello " .. lv) end
  s = make("T")
  local y0 = s.piece.y
  Logic.tick(s, 0.99)
  check(s.piece.y == y0, "prima di 1 s non doveva scendere")
  Logic.tick(s, 0.02)
  check(s.piece.y == y0 + 1, "dopo 1 s doveva scendere di una riga")
  -- caduta veloce: 1 punto a riga
  local sc = s.score
  Logic.tick(s, 0.2, true)
  check(s.piece.y == y0 + 5 and s.score == sc + 4, "caduta veloce sbagliata (y=" .. s.piece.y .. ")")

  -- 12) Lock delay: appoggiato, si blocca dopo mezzo secondo...
  s = make("T")
  s.piece.y = BOTTOM - 1
  check(Logic.tick(s, 0.3) == nil, "troppo presto per bloccarsi")
  check(Logic.tick(s, 0.25) ~= nil, "dopo 0,5 s appoggiato doveva bloccarsi")
  -- ...ma muoversi rinvia il blocco, al massimo 15 volte
  s = make("T")
  s.piece.y = BOTTOM - 1
  local locked, moves = nil, 0
  for i = 1, 40 do
    locked = Logic.tick(s, 0.4)
    if locked then break end
    Logic.move(s, (i % 2 == 0) and 1 or -1)
    moves = moves + 1
  end
  check(locked and moves >= S.MAX_RESETS and moves <= S.MAX_RESETS + 2, "i rinvii del blocco sono sbagliati: " .. moves)

  -- 13) HOLD: una volta per pezzo; il primo scambio prende il prossimo
  s = Logic.new(OPTS, seeded(5))
  local first, nextKind = s.piece.kind, s.queue[1]
  check(Logic.hold(s) and s.hold == first and s.piece.kind == nextKind, "HOLD non ha messo da parte il pezzo")
  check(not Logic.hold(s), "HOLD vale una volta sola per pezzo")
  Logic.hardDrop(s); Logic.finish(s)
  local cur = s.piece.kind
  check(Logic.hold(s) and s.piece.kind == first and s.hold == cur, "il secondo HOLD doveva scambiare")
  local _, sy = Logic.spawnPos(s, first)
  check(s.piece.rot == 0 and s.piece.y == sy, "il pezzo scambiato riparte dall'alto")

  -- 14) Fantasma: la distanza di caduta
  s = make("O")
  check(Logic.dropDistance(s) == S.ROWS - 2, "fantasma della O sbagliato")
  fill(s, BOTTOM, 1)
  check(Logic.dropDistance(s) == S.ROWS - 3, "il fantasma deve fermarsi sulla riga piena")

  -- 15) Fine partita: niente posto per il pezzo nuovo ("top out")
  s = make("T")
  for y = S.HIDDEN + 1, BOTTOM do fill(s, y, (y % 2 == 0) and 1 or 2) end
  check(not Logic.spawn(s, "O") and s.over, "il pozzo pieno doveva chiudere la partita")
  check(not Logic.move(s, 1) and Logic.tick(s, 1) == nil, "a partita finita non si gioca")

  -- 16) Copia indipendente (la demo prova le mosse su una copia)
  s = make("T")
  local c = Logic.copy(s)
  Logic.hardDrop(c)
  check(s.piece and s.grid[BOTTOM][5] == false, "la copia è legata all'originale")

  -- 17) La demo: 3 partite di al massimo 400 pezzi. Deve fare tante righe
  local worst = math.huge
  for seed = 1, 3 do
    s = Logic.new(OPTS, seeded(seed * 17))
    local guard = 0
    while not s.over and s.pieces < 400 and guard < 20000 do
      local plan = Logic.plan(s)
      local act
      repeat
        act = Logic.autoStep(s, plan)
        if act == "hold" then plan = Logic.plan(s) end
        guard = guard + 1
      until act == "drop" or guard > 20000
      Logic.hardDrop(s)
      Logic.finish(s)
    end
    print(string.format("demo %d: %d pezzi, %d righe, %d punti, livello %d%s",
      seed, s.pieces, s.lines, s.score, s.level, s.over and " (persa)" or ""))
    worst = math.min(worst, s.lines)
  end
  check(worst >= 120, "la demo gioca troppo male")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
