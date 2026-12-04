-- =========================================================
-- tests/mill – prova automatica delle regole del Mulino
-- (games/mill/logic.lua) e del computer (core/minimax.lua).
-- Avvio dalla cartella della repo:  love tests/mill
-- =========================================================
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.mill.logic")
local S     = require("games.mill.settings")

local D, L = Logic.DARK, Logic.LIGHT

-- "a7" -> numero del punto
local BY_NAME = {}
for i = 1, Logic.POINTS do BY_NAME[Logic.name(i)] = i end
local function pt(n) return assert(BY_NAME[n], "punto sconosciuto " .. n) end

-- Una posizione: liste di punti per DARK e LIGHT, pedine in mano, chi muove
local function position(dark, light, turn, handD, handL)
  local st = Logic.newGame()
  st.hand[D], st.hand[L] = handD or 0, handL or 0
  for _, n in ipairs(dark) do st.cells[pt(n)] = D end
  for _, n in ipairs(light) do st.cells[pt(n)] = L end
  st.onb[D], st.onb[L] = #dark, #light
  st.turn = turn or D
  return st
end

local function find(moves, from, to, take)
  for _, mv in ipairs(moves) do
    if mv.from == (from and pt(from)) and mv.to == pt(to) and mv.take == (take and pt(take)) then return mv end
  end
end

function love.load()
  local ok = true
  local function check(cond, msg)
    print((cond and "ok   " or "FAIL ") .. msg)
    if not cond then ok = false end
  end

  -- Il tavoliere
  local links, deg = 0, {}
  for i = 1, 24 do links = links + #Logic.ADJ[i]; deg[#Logic.ADJ[i]] = (deg[#Logic.ADJ[i]] or 0) + 1 end
  check(links / 2 == 32, "32 linee tra punti vicini")
  check(#Logic.MILLS == 16, "16 mulini possibili")
  check(deg[2] == 12 and deg[3] == 8 and deg[4] == 4, "12 angoli, 8 punti a 3 vicini, 4 incroci")
  check(Logic.name(1) == "a7" and Logic.name(24) == "c4", "nomi dei punti come sui libri")

  -- Posa
  local st = Logic.newGame()
  check(#Logic.moves(st) == 24, "all'inizio 24 posate possibili")
  st = Logic.play(st, Logic.moves(st)[1])
  check(st.hand[D] == 8 and st.onb[D] == 1 and st.turn == L, "posata: una in meno in mano, tocca all'altro")

  -- Mulino in posa: le mosse con cattura vengono prima
  st = position({ "a7", "d7" }, { "a1", "g1", "g4" }, D, 7, 6)
  local mv = Logic.moves(st)[1]
  check(mv.to == pt("g7") and mv.take, "chiudere il mulino a7-d7-g7 è la prima mossa (con cattura)")
  local after = Logic.play(st, find(Logic.moves(st), nil, "g7", "a1"))
  check(after.cells[pt("a1")] == nil and after.onb[L] == 2, "la cattura toglie la pedina")

  -- Le pedine dentro un mulino sono protette (se ce ne sono fuori)
  st = position({ "a7", "d7" }, { "a1", "d1", "g1", "b4" }, D, 5, 5)
  local takes = {}
  for _, m in ipairs(Logic.moves(st)) do if m.to == pt("g7") then takes[#takes + 1] = m.take end end
  check(#takes == 1 and takes[1] == pt("b4"), "mulino nemico protetto: si può prendere solo b4")
  st = position({ "a7", "d7" }, { "a1", "d1", "g1" }, D, 5, 6)
  takes = {}
  for _, m in ipairs(Logic.moves(st)) do if m.to == pt("g7") then takes[#takes + 1] = m.take end end
  check(#takes == 3, "tutte nel mulino: si può prendere una qualsiasi")

  -- Muovi: solo verso i vicini liberi
  st = position({ "a7", "d6", "b2" }, { "d7", "g7", "f6", "a4" }, D, 0, 0)
  -- DARK ha 3 pedine: vola
  check(Logic.phase(st) == "fly", "con 3 pedine si vola")
  st.cells[pt("e4")] = D; st.onb[D] = 4
  check(Logic.phase(st) == "move", "con 4 pedine si scivola")
  local list = Logic.moves(st)
  check(find(list, "a7", "a4") == nil and find(list, "a7", "b6") == nil, "a7 è bloccata (d7 e a4 occupati)")
  check(find(list, "d6", "d5") ~= nil and find(list, "d6", "b6") ~= nil, "d6 scivola su d5 e b6")
  check(find(list, "b2", "g1") == nil, "niente salti senza volo")

  -- Volo
  st = position({ "a7", "d7", "b2" }, { "a1", "d1", "g4", "c3" }, D, 0, 0)
  check(find(Logic.moves(st), "b2", "g7", "a1") ~= nil, "volando si chiude il mulino da lontano")

  -- Fine partita
  st = position({ "a7", "d7", "b2" }, { "a1", "d1" }, D, 0, 0)
  check(Logic.result(st) == D, "l'avversario con 2 pedine ha perso")
  st = position({ "a7", "d6", "b6", "f6", "a4", "b4" }, { "d7", "g7", "f4", "a1" }, L, 0, 0)
  -- LIGHT: d7 (vicini a7 D, g7 L, d6 D) bloccata; g7 (d7, g4 libera) -> libera. Chiudiamo g4
  st.cells[pt("g4")] = D; st.onb[D] = st.onb[D] + 1
  st.cells[pt("f4")] = nil; st.onb[L] = 3
  st.cells[pt("e4")] = nil
  -- con 3 pedine LIGHT vola: mai bloccata
  check(Logic.result(st) == nil, "chi vola non resta mai bloccato")
  st = position({ "a7", "d6", "g4", "a4" }, { "d7", "g7", "a1", "d1" }, L, 0, 0)
  st.cells[pt("b2")] = D; st.cells[pt("d2")] = D; st.cells[pt("g1")] = D; st.onb[D] = 7
  check(#Logic.moves(st) == 0 and Logic.result(st) == D, "LIGHT bloccata con 4 pedine: vince DARK")
  st = position({ "a7", "d7", "b2", "f2" }, { "a1", "d1", "g4", "c3" }, D, 0, 0)
  st.quiet = S.DRAW_PLIES
  check(Logic.result(st) == 0, string.format("%d mezze mosse senza catture: patta", S.DRAW_PLIES))

  -- Il computer chiude il mulino quando può (MEDIUM senza distrazioni)
  local SURE = { depth = S.LEVELS[2].depth, placeDepth = S.LEVELS[2].placeDepth, blunder = 0 }
  st = position({ "a7", "d7", "b4" }, { "a1", "d1", "e3", "c4" }, D, 4, 5)
  local found = 0
  for _ = 1, 5 do
    local m = Logic.cpuMove(st, SURE, love.math.random)
    if m.to == pt("g7") and m.take then found = found + 1 end
  end
  check(found == 5, "MEDIUM chiude sempre il mulino in una mossa")
  -- ...e blocca quello dell'avversario
  st = position({ "a1", "b4" }, { "a7", "d7", "c4" }, D, 7, 6)
  found = 0
  for _ = 1, 5 do
    local m = Logic.cpuMove(st, SURE, love.math.random)
    if m.to == pt("g7") then found = found + 1 end
  end
  check(found == 5, "MEDIUM chiude il mulino aperto dell'avversario")

  -- Partite intere: HARD contro EASY
  local lost, slowest = 0, 0
  love.math.setRandomSeed(3)
  for g = 1, 4 do
    local s = Logic.newGame()
    local hardSide = g % 2 == 1 and D or L
    while not Logic.result(s) and s.ply < 400 do
      local t = love.timer.getTime()
      s = Logic.play(s, Logic.cpuMove(s, s.turn == hardSide and S.LEVELS[3] or S.LEVELS[1], love.math.random))
      slowest = math.max(slowest, love.timer.getTime() - t)
    end
    if Logic.result(s) == -hardSide then lost = lost + 1 end
  end
  check(lost == 0, string.format("HARD non perde contro EASY (perse %d su 4)", lost))
  check(slowest < 3, string.format("la mossa più lenta di HARD: %.2f s", slowest))

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
