-- =========================================================
-- tests/solitaire – prova automatica delle regole del solitario
-- (games/solitaire/logic.lua): smazzata, regole, punti, undo,
-- pesca 1 e 3, suggerimenti, auto-completamento e la demo.
-- Avvio dalla cartella della repo:  love tests/solitaire
-- =========================================================
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.solitaire.logic")

local function C(r, s) return { r = r, s = s } end
local H, D, Sp, Cl = 1, 2, 3, 4

-- Una partita vuota da riempire a mano
local function blank(draw)
  local g = Logic.newGame(1, draw)
  g.stock, g.waste = {}, {}
  g.found = { {}, {}, {}, {} }
  for c = 1, 7 do g.tab[c] = { cards = {}, down = 0 } end
  return g
end

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) else print("ok   " .. msg) end
  end

  -- 1. Smazzata
  local g = Logic.newGame(4821, 1)
  local seen, n = {}, 0
  local function mark(list) for _, c in ipairs(list) do seen[c.s * 100 + c.r] = true; n = n + 1 end end
  mark(g.stock)
  local downs = 0
  for c = 1, 7 do
    mark(g.tab[c].cards)
    downs = downs + g.tab[c].down
    if #g.tab[c].cards ~= c or g.tab[c].down ~= c - 1 then ok = false end
  end
  local distinct = 0
  for _ in pairs(seen) do distinct = distinct + 1 end
  check(n == 52 and distinct == 52, "52 carte tutte diverse")
  check(#g.stock == 24 and downs == 21, "24 nel mazzo, colonne da 1 a 7 con 21 coperte")
  local g2 = Logic.newGame(4821, 1)
  check(Logic.name(g2.stock[1]) == Logic.name(g.stock[1]) and Logic.name(g2.tab[7].cards[7]) == Logic.name(g.tab[7].cards[7]),
    "lo stesso numero dà la stessa smazzata")

  -- 2. Regole delle colonne e delle fondazioni
  g = blank(1)
  g.tab[1].cards = { C(10, D) }
  check(Logic.canPlace(g, { C(9, Sp) }, "t1"), "9 nero su 10 arancione")
  check(not Logic.canPlace(g, { C(9, H) }, "t1"), "...ma non 9 arancione su 10 arancione")
  check(not Logic.canPlace(g, { C(8, Sp) }, "t1"), "...né 8 su 10")
  check(Logic.canPlace(g, { C(13, Cl) }, "t2") and not Logic.canPlace(g, { C(12, Cl) }, "t2"), "colonna vuota: solo il K")
  check(Logic.canPlace(g, { C(1, H) }, "f1") and not Logic.canPlace(g, { C(1, H) }, "f2"), "l'asso di cuori va nella fondazione dei cuori")
  check(not Logic.canPlace(g, { C(2, H) }, "f1"), "fondazione vuota: solo l'asso")
  check(not Logic.canPlace(g, { C(1, H), C(2, H) }, "f1"), "in fondazione una carta alla volta")

  -- 3. Mossa, carta scoperta, punti, undo
  g = blank(1)
  g.tab[1] = { cards = { C(5, Cl), C(9, Sp) }, down = 1 }
  g.tab[2] = { cards = { C(10, D) }, down = 0 }
  local ev = Logic.move(g, "t1", 2, "t2")
  check(ev and #g.tab[2].cards == 2 and g.tab[1].down == 0, "9 spostato, la carta sotto si scopre")
  check(g.score == 5 and g.moves == 1, "+5 per la carta scoperta, 1 mossa")
  check(Logic.move(g, "t1", 1, "t3") == nil, "un 5 non va su una colonna vuota")
  check(Logic.undo(g) and #g.tab[1].cards == 2 and g.tab[1].down == 1 and g.score == 0 and g.moves == 0,
    "undo rimette tutto com'era, punti e carta coperta compresi")
  check(not Logic.undo(g), "niente da annullare all'inizio")

  g = blank(1)
  g.waste = { C(1, Sp) }
  g.fan = 1
  Logic.move(g, "w", 1, "f3")
  check(g.score == 10 and #g.found[3] == 1 and g.fan == 0, "dagli scarti alla fondazione: +10")
  g.found[1] = { C(1, H), C(2, H) }
  g.tab[1].cards = { C(3, Cl) }
  Logic.move(g, "f1", 2, "t1")
  check(g.score == 0 and #g.found[1] == 1, "dalla fondazione alla colonna: -15 (mai sotto zero)")

  -- 4. Pesca 1 e 3, giro del mazzo
  g = Logic.newGame(7, 3)
  Logic.drawCards(g)
  check(#g.waste == 3 and #g.stock == 21 and g.fan == 3, "DRAW 3: tre carte negli scarti")
  for _ = 1, 7 do Logic.drawCards(g) end
  check(#g.stock == 0 and #g.waste == 24, "dopo 8 pescate il mazzo è vuoto")
  g.score = 50
  local top = g.waste[1]
  Logic.drawCards(g)
  check(#g.stock == 24 and #g.waste == 0 and g.passes == 1 and g.score == 30, "rigirare il mazzo in DRAW 3 costa 20")
  check(g.stock[#g.stock] == top, "...e la prima carta pescata torna in cima")
  Logic.drawCards(g)
  check(g.waste[1] == top, "il secondo giro ripete lo stesso ordine")
  g = Logic.newGame(7, 1)
  for _ = 1, 24 do Logic.drawCards(g) end
  g.score = 150
  Logic.drawCards(g)
  check(g.score == 50 and g.fan == 0, "in DRAW 1 costa 100")

  -- 5. Suggerimenti
  g = blank(1)
  g.tab[1] = { cards = { C(4, Cl), C(1, D) }, down = 1 }
  g.tab[2] = { cards = { C(8, H), C(7, Sp) }, down = 1 }
  g.tab[3] = { cards = { C(8, D) }, down = 0 }
  g.tab[4] = { cards = { C(13, Sp) }, down = 0 }
  local h = Logic.hints(g)
  check(h[1] and h[1].to == "f2", "primo suggerimento: l'asso in fondazione")
  check(h[2] and h[2].from == "t2" and h[2].to == "t3", "poi: il 7 che scopre una carta")
  local kingMove = false
  for _, x in ipairs(h) do if x.from == "t4" then kingMove = true end end
  check(not kingMove, "un K già in fondo alla colonna non viene spostato")
  g = blank(1)
  g.tab[1].cards = { C(5, Cl) }
  check(Logic.stuck(g), "nessuna mossa e mazzo vuoto: bloccata")

  -- 6. Auto-completamento
  g = blank(1)
  for s = 1, 4 do for r = 1, 9 do g.found[s][r] = C(r, s) end end
  g.tab[1].cards = { C(13, Sp), C(12, H), C(11, Cl), C(10, D) }
  g.tab[2].cards = { C(13, H), C(12, Sp), C(11, D), C(10, Cl) }
  g.tab[3].cards = { C(13, D), C(12, Cl), C(11, H), C(10, Sp) }
  g.tab[4].cards = { C(13, Cl), C(12, D), C(11, Sp), C(10, H) }
  check(Logic.autoReady(g), "tutto scoperto e mazzo vuoto: parte l'auto-completamento")
  local steps = 0
  while Logic.autoStep(g) do steps = steps + 1 end
  check(steps == 16 and Logic.won(g), "16 passi e la partita è vinta")
  check(Logic.timeBonus(100) == 600 and Logic.timeBonus(900) == 0, "bonus tempo: 700 - secondi")

  -- 7. Demo: la prima mossa suggerita, sempre. Finisce sempre (vinta o bloccata)
  --    e ne vince almeno qualcuna.
  local wins, maxMoves = 0, 0
  for seed = 1, 60 do
    g = Logic.newGame(seed, 1)
    local guard = 0
    while not Logic.won(g) and guard < 3000 do
      if Logic.autoReady(g) then Logic.autoStep(g)
      elseif not Logic.botStep(g) then break end
      guard = guard + 1
    end
    if Logic.won(g) then wins = wins + 1 end
    maxMoves = math.max(maxMoves, guard)
  end
  check(maxMoves < 3000, "la demo non gira mai in tondo (al massimo " .. maxMoves .. " mosse)")
  check(wins >= 5, "la demo vince " .. wins .. " partite su 60 in DRAW 1")
  local w3 = 0
  for seed = 1, 60 do
    g = Logic.newGame(seed, 3)
    local guard = 0
    while not Logic.won(g) and guard < 3000 do
      if Logic.autoReady(g) then Logic.autoStep(g) elseif not Logic.botStep(g) then break end
      guard = guard + 1
    end
    if Logic.won(g) then w3 = w3 + 1 end
  end
  print("  DRAW 3: la demo vince " .. w3 .. " su 60")

  -- 8. Doppio clic: dove va la carta
  g = blank(1)
  g.found[2] = { C(1, D) }
  g.tab[1].cards = { C(2, D) }
  g.tab[2].cards = { C(3, Sp) }
  check(Logic.bestTarget(g, "t1", 1) == "f2", "doppio clic: prima la fondazione")
  g.found[2] = {}
  check(Logic.bestTarget(g, "t1", 1) == "t2", "...altrimenti una colonna")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
