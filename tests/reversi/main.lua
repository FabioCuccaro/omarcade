-- =========================================================
-- tests/reversi – prova automatica delle regole di Reversi
-- (games/reversi/logic.lua) e del computer (core/minimax.lua).
-- Avvio dalla cartella della repo:  love tests/reversi
-- =========================================================
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.reversi.logic")
local S     = require("games.reversi.settings")
local Board = require("core.board")

local D, L = Logic.DARK, Logic.LIGHT
local B8 = { cols = 8, rows = 8 }

-- "d3" -> numero della casella (riga 1 in basso, come negli scacchi)
local function sq(name)
  local c = name:byte(1) - 96
  local r = 9 - tonumber(name:sub(2))
  return (r - 1) * 8 + c
end

-- Gioca una serie di mosse, es. { "f5", "d6", "c3" }
local function playSeq(list, state)
  state = state or Logic.newGame()
  for _, n in ipairs(list) do
    local mv = n == "pass" and Logic.PASS or Logic.moveAt(state, sq(n))
    assert(mv, "mossa non legale nella sequenza: " .. n)
    state = Logic.play(state, mv)
  end
  return state
end

-- Una posizione da un disegno 8x8 (X = DARK, O = LIGHT, . = vuota)
local function fromRows(rows, turn)
  local b = Board.new(8, 8)
  local empty = 0
  for r = 1, 8 do
    for c = 1, 8 do
      local ch = rows[r]:sub(c, c)
      if ch == "X" then b.cells[(r - 1) * 8 + c] = D
      elseif ch == "O" then b.cells[(r - 1) * 8 + c] = L
      else empty = empty + 1 end
    end
  end
  return { board = b, turn = turn or D, ply = 0, empty = empty }
end

local function names(moves)
  local out = {}
  for _, mv in ipairs(moves) do out[#out + 1] = Logic.notation(mv) end
  table.sort(out)
  return table.concat(out, ",")
end

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) else print("ok   " .. msg) end
  end

  -- 1. Inizio
  local g = Logic.newGame()
  check(g.turn == D and g.ply == 0 and g.empty == 60, "inizia DARK, 60 caselle vuote")
  check(g.board.cells[sq("d5")] == D and g.board.cells[sq("e4")] == D, "d5 ed e4 scuri")
  check(g.board.cells[sq("d4")] == L and g.board.cells[sq("e5")] == L, "d4 ed e5 chiari")
  check(names(Logic.moves(g)) == "c4,d3,e6,f5", "4 mosse d'apertura: c4 d3 e6 f5 (" .. names(Logic.moves(g)) .. ")")
  check(Logic.result(g) == nil, "all'inizio la partita non è finita")

  -- 2. Girare i dischi
  g = playSeq({ "d3" })
  check(g.board.cells[sq("d3")] == D and g.board.cells[sq("d4")] == D, "d3 gira d4")
  check(Logic.count(g.board, D) == 4 and Logic.count(g.board, L) == 1, "dopo d3: 4 scuri e 1 chiaro")
  check(g.turn == L and g.empty == 59, "tocca a LIGHT")
  check(names(Logic.moves(g)) == "c3,c5,e3", "risposte di LIGHT: c3 c5 e3 (" .. names(Logic.moves(g)) .. ")")
  check(Logic.moveAt(g, sq("a1")) == nil and Logic.moveAt(g, sq("d3")) == nil, "caselle non legali: niente mossa")

  -- Più direzioni in una volta
  g = fromRows({
    "........",
    "...X....",
    "...O....",
    ".XOO.OX.",
    "....O...",
    "....X...",
    "........",
    "........" }, D)
  local mv = Logic.moveAt(g, sq("a1"))
  check(mv == nil, "a1 qui non gira niente")
  mv = Logic.moveAt(g, sq("e5"))            -- colonna e, quarta riga dall'alto
  check(mv and #mv.flips == 4, "e5 gira in 3 direzioni: 4 dischi (" .. (mv and #mv.flips or 0) .. ")")
  local after = Logic.play(g, mv)
  check(Logic.count(after.board, L) == 1, "resta 1 solo disco chiaro (d6, non chiuso)")

  -- 3. Passare: LIGHT non ha mosse ma DARK sì
  g = fromRows({
    "XXXXXXXX",
    "XXXXXXXX",
    "XXXXXXXX",
    "XXXXXXXX",
    "XXXXXXXX",
    "XXXXXXO.",
    "XXXXXX..",
    "XXXXXX.." }, L)
  local ms = Logic.moves(g)
  check(#ms == 1 and ms[1].pass, "LIGHT senza mosse: deve passare")
  g = Logic.play(g, ms[1])
  check(g.turn == D and #Logic.moves(g) > 0, "dopo il pass tocca a DARK, che ha mosse")

  -- 4. Fine: nessuno può muovere
  g = fromRows({
    "XXX.....", "........", "........", "........",
    "........", "........", "........", "......OO" }, D)
  check(#Logic.moves(g) == 0, "nessuno può muovere (dischi lontani): finita")
  check(Logic.result(g) == D, "3 a 2: vince DARK")
  g = fromRows({
    "XXXXXXXX", "XXXXXXXX", "XXXXXXXX", "XXXXXXXX",
    "OOOOOOOO", "OOOOOOOO", "OOOOOOOO", "OOOOOOOO" }, D)
  check(Logic.result(g) == 0, "32 a 32: patta")
  -- Si può finire anche prima: un giocatore senza più dischi
  g = fromRows({
    "XXX.....", "........", "........", "........",
    "........", "........", "........", "........" }, L)
  check(Logic.result(g) == D, "LIGHT senza dischi: vince DARK con la scacchiera quasi vuota")

  -- 5. Il voto: dalla parte di chi muove, simmetrico
  g = Logic.newGame()
  check(Logic.evaluate(g) == 0, "posizione iniziale: voto 0")
  local a = playSeq({ "d3" })
  local b = Logic.play(Logic.newGame(), Logic.moveAt(Logic.newGame(), sq("e6")))
  check(Logic.evaluate(a) == Logic.evaluate(b), "aperture speculari: stesso voto")

  -- 6. Il computer
  local rnd = function() return 0.99 end      -- mai "distratto"
  -- Prende l'angolo quando può
  g = fromRows({
    "........",
    ".O......",
    "..O.....",
    "...XO...",
    "...OX...",
    "........",
    "........",
    "........" }, D)
  for _, lv in ipairs(S.LEVELS) do
    local m = Logic.cpuMove(g, lv, rnd)
    check(m and m.i == 1, lv.name .. " prende l'angolo a8")
  end
  check(Logic.cpuMove(g, S.LEVELS[1], function() return 0 end).i == 1, "anche EASY distratto prende l'angolo")
  -- Finale perfetto: HARD conta fino in fondo
  g = fromRows({
    "XXXXXXXX", "XXXXXXXX", "OOOOOOOO", "OOOOOOOO",
    "XXOOOOOO", "XXXOOOOO", "XXXXO...", "XXXXX..." }, D)
  local t0 = love.timer.getTime()
  local m = Logic.cpuMove(g, S.LEVELS[3], rnd)
  check(m ~= nil and not m.pass, string.format("HARD gioca il finale (%s, %d ms)", m and Logic.notation(m) or "-", (love.timer.getTime() - t0) * 1000))

  -- Tempi (informativi): dalla mossa 20 di una partita
  local rng = love.math.newRandomGenerator(5)
  local r1 = function() return rng:random() end
  local mid = Logic.newGame()
  for _ = 1, 20 do mid = Logic.play(mid, Logic.cpuMove(mid, S.LEVELS[1], r1)) end
  local Minimax = require("core.minimax")
  for _, lv in ipairs(S.LEVELS) do
    t0 = love.timer.getTime()
    local best, score, nodes = Minimax.best(Logic.rules, mid, { depth = lv.depth })
    print(string.format("%-6s depth %d: %7d positions, %5d ms", lv.name, lv.depth, nodes, (love.timer.getTime() - t0) * 1000))
  end
  -- Il finale perfetto più lungo (HARD: 10 caselle vuote)
  local late = Logic.newGame()
  while late.empty > S.LEVELS[3].exact and #Logic.moves(late) > 0 do
    late = Logic.play(late, Logic.cpuMove(late, S.LEVELS[1], r1))
  end
  t0 = love.timer.getTime()
  local _, _, nodes = Minimax.best(Logic.exactRules, late, { depth = late.empty + 2 })
  print(string.format("HARD exact %d empty: %d positions, %d ms", late.empty, nodes, (love.timer.getTime() - t0) * 1000))

  -- Partite intere: tutte finiscono, 64 dischi o nessuno che muove
  local rng2 = love.math.newRandomGenerator(3)
  local r2 = function() return rng2:random() end
  local lostHard, lostMed = 0, 0
  for gm = 1, 6 do
    local s = Logic.newGame()
    local strong = gm % 2 == 1 and D or L
    local weak = gm <= 4 and S.LEVELS[1] or S.LEVELS[2]
    local plies = 0
    while Logic.result(s) == nil do
      s = Logic.play(s, Logic.cpuMove(s, s.turn == strong and S.LEVELS[3] or weak, r2))
      plies = plies + 1
      assert(plies < 200, "partita infinita")
    end
    local w = Logic.result(s)
    print(string.format("  game %d: HARD %s vs %s -> %d-%d", gm, strong == D and "dark" or "light", weak.name,
      Logic.count(s.board, D), Logic.count(s.board, L)))
    if w == -strong then
      if weak == S.LEVELS[1] then lostHard = lostHard + 1 else lostMed = lostMed + 1 end
    end
  end
  check(lostHard == 0, "HARD non perde contro EASY (perse " .. lostHard .. " su 4)")
  check(lostMed <= 1, "HARD batte quasi sempre MEDIUM (perse " .. lostMed .. " su 2)")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
