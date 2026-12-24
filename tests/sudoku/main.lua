-- =========================================================
-- tests/sudoku – prova automatica di SUDOKU (games/sudoku/logic.lua)
-- Controlla: il risolutore su schemi noti, che OGNI schema generato
-- abbia una sola soluzione e la difficoltà giusta, i suggerimenti,
-- gli appunti, i contrasti e il salvataggio a metà.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/sudoku
package.path = "./game/?.lua;" .. package.path
local Logic = require("games.sudoku.logic")

local function parse(s)
  local g = {}
  for ch in s:gmatch("%d") do g[#g + 1] = tonumber(ch) end
  return g
end

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local rng = love.math.newRandomGenerator(3)
  local function random(n) return rng:random(n) end

  -- 1) Le unità
  for i = 1, 81 do check(#Logic.PEERS[i] == 20, "ogni casella ne vede 20") end
  for u = 1, 27 do check(#Logic.UNITS[u] == 9, "ogni unità ha 9 caselle") end

  -- 2) Il risolutore (lo schema di esempio più famoso)
  local known = parse("530070000600195000098000060800060003400803001700020006060000280000419005000080079")
  local n, sol = Logic.solve(known)
  check(n == 1 and table.concat(sol) ==
    "534678912672195348198342567859761423426853791713924856961537284287419635345286179", "schema noto")
  local empty = {}
  for i = 1, 81 do empty[i] = 0 end
  check(Logic.solve(empty, 2) == 2, "griglia vuota: più soluzioni")
  local broken = parse("55" .. ("0"):rep(79))
  check(Logic.solve(broken) == 0, "due 5 in fila: nessuna soluzione")

  -- 3) Il generatore
  for level = 1, 3 do
    local worst, total, clues, count = 0, 0, 0, 25
    for _ = 1, count do
      local t = love.timer.getTime()
      local puzzle, solution, c = Logic.generate(level, random)
      t = love.timer.getTime() - t
      worst, total, clues = math.max(worst, t), total + t, clues + c
      local k, s = Logic.solve(puzzle, 2)
      check(k == 1, "una sola soluzione")
      check(table.concat(s) == table.concat(solution), "la soluzione è quella giusta")
      check(Logic.grade(puzzle) == level, "difficoltà " .. level)
      -- seguendo i suggerimenti si arriva in fondo
      local g, steps = Logic.new(puzzle, solution), 0
      while not Logic.solved(g) and steps < 81 do
        local i, d = Logic.hint(g.s.cells, solution)
        check(d == solution[i] and Logic.write(g, i, d), "suggerimento giusto")
        steps = steps + 1
      end
      check(Logic.solved(g), "i suggerimenti risolvono lo schema")
    end
    print(string.format("  livello %d: indizi %.1f, tempo medio %.0f ms, peggiore %.0f ms",
      level, clues / count, 1000 * total / count, 1000 * worst))
  end

  -- 4) Una partita: scrivere, appunti, contrasti
  local g = Logic.new(known, sol)
  check(not Logic.write(g, 1, 9), "gli indizi non si toccano")
  check(Logic.note(g, 3, 4) and Logic.note(g, 4, 4) and Logic.hasNote(g, 3, 4), "appunti")
  check(Logic.write(g, 3, 4) and not Logic.hasNote(g, 4, 4), "scrivere pulisce gli appunti vicini")
  check(not Logic.note(g, 3, 1), "niente appunti sopra una cifra")
  check(next(Logic.conflicts(g.s.cells)) == nil and Logic.mistake(g) == nil, "tutto a posto")
  Logic.write(g, 3, 5)
  local bad = Logic.conflicts(g.s.cells)
  check(bad[1] and bad[3] and Logic.mistake(g) == 3, "due 5 nella stessa riga")
  Logic.write(g, 3, 0)
  Logic.note(g, 3, 1); Logic.note(g, 3, 2)

  -- 5) Salvare e riprendere
  local p, c, m = Logic.encode(g):match("^(%d+)\n(%d+)\n([%d,]+)$")
  local back = Logic.decode(p, c, m)
  check(back and Logic.encode(back) == Logic.encode(g) and Logic.hasNote(back, 3, 2), "andata e ritorno")
  check(Logic.decode("123", c, m) == nil and Logic.decode(p, c, "1,2") == nil and Logic.decode(nil) == nil, "file rovinato: nil")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
