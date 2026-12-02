-- =========================================================
-- tests/slide – prova automatica delle regole di SLIDE
-- Controlla: lo scorrimento (anche di più tessere), le frecce, la
-- regola della parità, che il mescolamento sia sempre risolvibile
-- (anche risolvendolo davvero con IDA* sul 3x3) e la storia.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/slide
package.path = "./game/?.lua;" .. package.path
local Logic   = require("games.slide.logic")
local History = require("core.history")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local gen = love.math.newRandomGenerator(15)
  local function rng() return gen:random() end

  -- 1) Scorrere
  local g = Logic.new(4, Logic.goal(4))
  check(Logic.solved(g) and Logic.solvable(g.s.tiles, 4), "la griglia in ordine")
  check(Logic.slide(g, 1) == 0, "fuori riga e colonna non scorre")
  check(Logic.slide(g, 13) == 3 and g.s.tiles[13] == 0 and g.s.tiles[16] == 15 and g.s.moves == 3, "tre tessere insieme")
  check(Logic.slide(g, 1) == 3 and g.s.tiles[1] == 0 and g.s.tiles[13] == 9, "in colonna")
  check(Logic.tileFor(g, "down") == nil and Logic.tileFor(g, "up") == 5 and Logic.tileFor(g, "left") == 2, "frecce")
  check(Logic.solvable(g.s.tiles, 4), "scorrere non rompe la parità")

  -- 2) La parità: scambiare due tessere rende impossibile
  local bad = Logic.goal(4); bad[14], bad[15] = bad[15], bad[14]
  check(not Logic.solvable(bad, 4), "15-14 scambiati è impossibile")
  local bad3 = Logic.goal(3); bad3[1], bad3[2] = bad3[2], bad3[1]
  check(not Logic.solvable(bad3, 3), "anche sul 3x3")

  -- 3) Il mescolamento: sempre risolvibile e mai già risolto
  for _, n in ipairs({ 3, 4, 5 }) do
    for _ = 1, 300 do
      local t = Logic.shuffle(n, rng)
      check(Logic.solvable(t, n) and not Logic.isSolved(t), "mescolamento " .. n .. "x" .. n)
      local seen = {}
      for _, v in ipairs(t) do check(not seen[v], "tessera doppia"); seen[v] = true end
      check(#t == n * n, "tessere mancanti")
    end
  end
  -- risolverlo davvero: IDA* sul 3x3
  local longest = 0
  for k = 1, 30 do
    local t = Logic.shuffle(3, rng)
    local path = Logic.solve(t, 3)
    check(path ~= nil, "3x3 numero " .. k .. " non risolto")
    if path then
      local s = Logic.new(3, t)
      for _, c in ipairs(path) do check(Logic.slide(s, c) == 1, "mossa della soluzione") end
      check(Logic.solved(s), "la soluzione del 3x3 funziona")
      check(#path <= 31, "il 3x3 si risolve sempre in 31 mosse o meno")
      longest = math.max(longest, #path)
    end
  end
  -- e un 4x4 poco mescolato (come nella demo)
  local s4 = Logic.new(4, Logic.goal(4))
  local prev
  for _ = 1, 30 do
    local opts = {}
    for _, d in ipairs({ "up", "down", "left", "right" }) do
      local c = Logic.tileFor(s4, d)
      if c and c ~= prev then opts[#opts + 1] = c end
    end
    prev = Logic.blank(s4.s.tiles)
    Logic.slide(s4, opts[math.floor(rng() * #opts) + 1])
  end
  local p4 = Logic.solve(s4.s.tiles, 4, 3000000)
  check(p4 and #p4 <= 30, "4x4 mescolato con 30 mosse")
  print(string.format("  3x3: la più lunga %d mosse · 4x4 demo: %s mosse", longest, p4 and #p4 or "--"))

  -- 4) La storia
  local h4 = Logic.new(4, Logic.goal(4))
  local h = History.new(h4.s, Logic.copyState)
  Logic.slide(h4, 15); h:push(h4.s)
  Logic.slide(h4, 11); h:push(h4.s)
  h4.s = h:undo()
  check(h4.s.moves == 1 and h4.s.tiles[15] == 0, "undo")
  h4.s = h:redo()
  check(h4.s.moves == 2 and h4.s.tiles[11] == 0, "redo")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
