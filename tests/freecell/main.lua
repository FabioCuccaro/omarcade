-- =========================================================
-- tests/freecell – prova automatica delle regole di FreeCell
-- (games/freecell/logic.lua): smazzata numerata, regole, file di
-- carte, undo, carte sicure, bot.
-- Avvio dalla cartella della repo:  love tests/freecell
-- =========================================================
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.freecell.logic")

local function C(r, s) return { r = r, s = s } end
local H, D, Sp, Cl = 1, 2, 3, 4

local function blank()
  local g = Logic.newGame(1)
  g.cells = { false, false, false, false }
  g.found = { {}, {}, {}, {} }
  for t = 1, 8 do g.tab[t] = {} end
  return g
end

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) else print("ok   " .. msg) end
  end

  -- 1. Smazzata #1, come il FreeCell storico
  local g = Logic.newGame(1)
  local row = {}
  for t = 1, 8 do row[t] = Logic.name(g.tab[t][1]) end
  check(table.concat(row, " ") == "JD 2D 9H JC 5D 7H 7C 5H", "deal #1 first row: " .. table.concat(row, " "))
  local n, seen = 0, {}
  for t = 1, 8 do
    for _, c in ipairs(g.tab[t]) do n = n + 1; seen[Logic.name(c)] = true end
    check(#g.tab[t] == (t <= 4 and 7 or 6), "column " .. t .. " has " .. #g.tab[t] .. " cards")
  end
  local distinct = 0
  for _ in pairs(seen) do distinct = distinct + 1 end
  check(n == 52 and distinct == 52, "52 different cards")

  -- 2. Regole
  g = blank()
  g.tab[1] = { C(9, Sp), C(8, H), C(7, Cl) }
  g.tab[2] = { C(10, D) }
  g.tab[3] = { C(1, H) }
  check(Logic.movable(g, "t1", 1), "a 9-8-7 alternating run can be taken")
  check(Logic.legal(g, "t1", 1, "t2"), "9S on 10D")
  check(not Logic.legal(g, "t1", 2, "t2"), "8H not on 10D")
  check(Logic.legal(g, "t3", 1, "f1"), "AH to its foundation")
  check(not Logic.legal(g, "t3", 1, "f2"), "AH not to the diamonds")
  check(Logic.capacity(g) == 5 * 2 ^ 5, "capacity with 4 cells and 5 empty columns")
  g.cells = { C(2, Cl), C(3, Cl), C(4, Cl), C(5, Cl) }
  for t = 4, 8 do g.tab[t] = { C(13, Cl) } end
  check(Logic.capacity(g) == 1, "no cells, no empty columns: one card at a time")
  check(not Logic.legal(g, "t1", 1, "t2"), "the run of 3 does not fit")
  check(Logic.legal(g, "t1", 3, "c1") == false, "no free cell")
  g.cells[2] = false
  check(Logic.capacity(g) == 2 and Logic.legal(g, "t1", 2, "t2") == false, "two cards with one cell (8H still wrong)")
  check(Logic.legal(g, "t1", 3, "c2"), "7C into the free cell")

  -- 3. Mossa, undo, carte sicure
  g = blank()
  g.tab[1] = { C(5, Sp), C(1, H) }
  g.tab[2] = { C(2, H) }
  g.tab[3] = { C(6, D) }
  local ev = Logic.move(g, "t1", 2, "c1")
  check(ev and ev[1][1] == "cell" and g.cells[1].r == 1 and g.moves == 1, "AH to a cell")
  check(Logic.move(g, "t1", 1, "t3") and #g.tab[3] == 2, "5S on 6D")
  local steps = 0
  while Logic.autoStep(g) do steps = steps + 1 end
  check(steps == 2 and #g.found[1] == 2 and g.moves == 2, "AH and 2H go home by themselves")
  check(Logic.undo(g) and #g.tab[1] == 1 and #g.found[1] == 0 and g.cells[1] and g.cells[1].r == 1,
    "undo also puts back the automatic cards")
  g = blank()
  g.found = { { C(1, H), C(2, H) }, {}, { C(1, Sp) }, {} }
  g.tab[1] = { C(3, H) }
  check(Logic.autoStep(g) == nil, "3H waits: the black 2s are not home yet")

  -- 4. Il risolutore della demo finisce le partite (e le mosse valgono)
  local wins, t0 = 0, os.clock()
  for deal = 1, 12 do
    g = Logic.newGame(deal)
    local path, nodes = Logic.solve(g, 20000)
    if path then
      while Logic.autoStep(g) do end
      local good = true
      for _, m in ipairs(path) do
        if not Logic.move(g, m.from, m.index, m.to) then good = false break end
        while Logic.autoStep(g) do end
      end
      if good and Logic.won(g) then wins = wins + 1 end
      print(string.format("     deal #%d: %d moves, %d positions", deal, #path, nodes))
    else
      print(string.format("     deal #%d: not solved (%d positions)", deal, nodes))
    end
  end
  print(string.format("     solver: %d of 12 deals in %.1f s", wins, os.clock() - t0))
  check(wins >= 10, "the solver finishes at least 10 of the first 12 deals")

  print(ok and "ALL TESTS PASSED" or "SOME TESTS FAILED")
  love.event.quit(ok and 0 or 1)
end
