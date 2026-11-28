-- =========================================================
-- tests/connect4 – prova automatica delle regole di Connect 4
-- (games/connect4/logic.lua) e del computer (core/minimax.lua).
-- Avvio dalla cartella della repo:  love tests/connect4
-- =========================================================
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.connect4.logic")
local S     = require("games.connect4.settings")

local D, L = Logic.DARK, Logic.LIGHT

-- Gioca una serie di colonne, es. "4455" (un carattere per mossa)
local function playSeq(seq, state)
  state = state or Logic.newGame()
  for k = 1, #seq do state = Logic.play(state, tonumber(seq:sub(k, k))) end
  return state
end

local function idx(col, row) return (row - 1) * S.COLS + col end

local function sameSet(a, b)
  if #a ~= #b then return false end
  for k = 1, #a do if a[k] ~= b[k] then return false end end
  return true
end

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) else print("ok   " .. msg) end
  end

  -- 1. Inizio
  local g = Logic.newGame()
  check(g.turn == D and g.ply == 0, "inizia DARK, nessuna mossa")
  check(#Logic.moves(g) == 7, "7 colonne libere")
  check(Logic.moves(g)[1] == 4, "il computer prova prima la colonna centrale")
  check(#Logic.WINDOWS == 69, "69 finestre di 4 caselle (" .. #Logic.WINDOWS .. ")")

  -- 2. Gravità: il disco cade in fondo, poi si impila
  g = playSeq("4")
  check(g.board.cells[idx(4, 6)] == D, "il primo disco cade in fondo (riga 6)")
  check(g.turn == L and g.last.col == 4 and g.last.row == 6, "tocca a LIGHT, ultima mossa registrata")
  g = playSeq("44")
  check(g.board.cells[idx(4, 5)] == L, "il secondo disco si posa sopra il primo")
  local before = playSeq("4")
  Logic.play(before, 3)
  check(before.board.cells[idx(3, 6)] == nil and before.ply == 1, "play non tocca lo stato di prima")

  -- 3. Colonna piena
  g = playSeq("111111")
  check(not Logic.canDrop(g, 1) and Logic.dropRow(g, 1) == nil, "colonna piena: niente più dischi")
  check(#Logic.moves(g) == 6, "una colonna piena non è tra le mosse")
  check(not pcall(Logic.play, g, 1), "giocare una colonna piena è un errore")
  check(not Logic.canDrop(g, 0) and not Logic.canDrop(g, 8), "fuori dalla griglia non si gioca")

  -- 4. Quattro in fila, nelle quattro direzioni
  g = playSeq("1122334")                 -- DARK: 1,2,3,4 in fondo
  check(g.winner == D and Logic.result(g) == D, "orizzontale: vince DARK")
  check(sameSet(g.line, { idx(1, 6), idx(2, 6), idx(3, 6), idx(4, 6) }), "orizzontale: la fila vincente")
  check(#Logic.moves(g) == 0 and not Logic.canDrop(g, 5), "a partita vinta non si gioca più")

  g = playSeq("1212121")                 -- DARK: 4 nella colonna 1
  check(g.winner == D and #g.line == 4, "verticale: vince DARK")

  g = playSeq("1223433464")
  check(not g.winner, "nessun vincitore prima della diagonale")
  g = Logic.play(g, 4)                     -- DARK chiude la diagonale /
  check(g.winner == D, "diagonale /: vince DARK")
  check(sameSet(g.line or {}, { idx(4, 3), idx(3, 4), idx(2, 5), idx(1, 6) }), "diagonale /: la fila vincente")

  g = playSeq("76654554244")               -- lo specchio: diagonale \
  check(g.winner == D, "diagonale \\: vince DARK")

  g = playSeq("717273")                    -- DARK 7,7,7 in colonna, LIGHT 1,2,3
  g = Logic.play(g, 4)                     -- ... ma DARK gioca il 4
  check(not g.winner, "tre in colonna e uno lontano: niente vittoria")
  g = Logic.play(g, 7)                     -- LIGHT mette il 7: blocca
  check(not g.winner and g.board.cells[idx(7, 3)] == L, "il blocco sopra tre dischi")

  -- Fila più lunga di 4: tutte le caselle evidenziate
  g = playSeq("11223355")                -- DARK 1,2,3,5 in fondo; LIGHT sopra
  check(not g.winner, "1,2,3,5: ancora niente")
  g = Logic.play(Logic.play(g, 6), 6)    -- DARK 6, LIGHT 6
  g = Logic.play(g, 4)                   -- DARK chiude 1-6: fila da 6
  check(g.winner == D and #g.line == 6, "fila da 6: evidenzia tutte le 6 caselle (" .. #(g.line or {}) .. ")")

  -- 5. Patta: griglia piena senza 4 in fila
  -- Schema a blocchi di 2 righe che non fa mai 4 in fila
  -- Cerca a caso (con seme fisso) una partita che finisce patta
  local rng = love.math.newRandomGenerator(7)
  local found
  for _ = 1, 4000 do
    local s = Logic.newGame()
    while not Logic.result(s) do
      local mv = Logic.moves(s)
      s = Logic.play(s, mv[rng:random(#mv)])
    end
    if Logic.result(s) == 0 then found = s; break end
  end
  check(found ~= nil, "esiste una partita a caso che finisce patta")
  if found then
    check(found.ply == 42 and not found.winner, "patta: 42 dischi e nessuna fila")
    check(#Logic.moves(found) == 0, "patta: nessuna colonna libera")
    check(Logic.count(found, D) == 21 and Logic.count(found, L) == 21, "21 dischi a testa")
  end

  -- 6. Il voto: simmetrico e dalla parte di chi muove
  g = playSeq("4")
  check(Logic.evaluate(g) < 0, "dopo un disco al centro di DARK, LIGHT (che muove) è sotto")
  g = playSeq("3534")                    -- DARK ha 3 e 4 in fondo e una finestra aperta
  local mirror = playSeq("5354")
  check(Logic.evaluate(g) == Logic.evaluate(mirror), "voto uguale per posizioni speculari")

  -- 7. Il computer
  local lv = S.LEVELS
  local rnd = function() return 0.99 end      -- mai "distratto"
  -- Vince subito se può (DARK: 1,2,3 in fondo, tocca a DARK)
  g = playSeq("112233")
  check(Logic.cpuMove(g, lv[1], function() return 0 end) == 4, "anche EASY distratto vince subito se può")
  -- Blocca una vittoria immediata dell'avversario (LIGHT deve fermare la colonna 4)
  g = playSeq("15253")                         -- DARK 1,2,3 in fondo, LIGHT 5,5; tocca a LIGHT
  for _, l in ipairs(lv) do
    check(Logic.cpuMove(g, l, rnd) == 4, l.name .. " blocca il 4 in fila")
  end
  -- Vede la doppia minaccia: DARK con 3 e 4 in fondo, colonne 2 e 5 libere -> mettere 2 o 5 vince
  g = playSeq("3747")                          -- DARK 3,4 in fondo, LIGHT 7,7; tocca a DARK
  local mv = Logic.cpuMove(g, lv[2], rnd)
  check(mv == 2 or mv == 5, "MEDIUM crea la doppia minaccia (colonna " .. tostring(mv) .. ")")
  -- E LIGHT la previene se tocca a lui prima
  g = playSeq("374")                           -- DARK 3,4; LIGHT 7; tocca a LIGHT
  mv = Logic.cpuMove(g, lv[3], rnd)
  check(mv == 2 or mv == 5, "HARD previene la doppia minaccia (colonna " .. tostring(mv) .. ")")

  -- Tempi di ricerca (informativi) dalla posizione iniziale
  local Minimax = require("core.minimax")
  for _, l in ipairs(lv) do
    local t0 = love.timer.getTime()
    local best, score, nodes = Minimax.best(Logic.rules, Logic.newGame(), { depth = l.depth })
    print(string.format("%-6s depth %d: %7d positions, %5d ms, best %s",
      l.name, l.depth, nodes, (love.timer.getTime() - t0) * 1000, table.concat(best, ",")))
  end

  -- HARD contro EASY: HARD non deve perdere (10 partite)
  local rng2 = love.math.newRandomGenerator(3)
  local r2 = function() return rng2:random() end
  local lost = 0
  for gm = 1, 10 do
    local s = Logic.newGame()
    local hardSide = gm % 2 == 1 and D or L
    while not Logic.result(s) do
      s = Logic.play(s, Logic.cpuMove(s, s.turn == hardSide and lv[3] or lv[1], r2))
    end
    if Logic.result(s) == -hardSide then lost = lost + 1 end
  end
  check(lost == 0, "HARD non perde contro EASY (perse " .. lost .. " su 10)")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
