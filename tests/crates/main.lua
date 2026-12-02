-- =========================================================
-- tests/crates – prova automatica delle regole di CRATES
-- Controlla: passi e spinte (niente due casse insieme, niente muri),
-- la strada più corta del tocco, la storia (UNDO/REDO/RESET), e che
-- OGNI livello si possa finire: il risolutore (BFS) rifà la ricerca,
-- il par scritto deve essere il minimo e la soluzione deve funzionare.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/crates
package.path = "./game/?.lua;" .. package.path
local Logic   = require("games.crates.logic")
local Levels  = require("games.crates.levels")
local History = require("core.history")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end

  -- 1) Passi e spinte
  local lv = Logic.parse({
    "#######",
    "#     #",
    "# @$$.#",
    "#  .  #",
    "#######" })
  local g = Logic.new(lv)
  check(Logic.step(g, "right") == nil, "due casse in fila non si spingono")
  check(g.s.moves == 0, "un passo bloccato non conta")
  check(Logic.step(g, "up") == "move" and g.s.moves == 1 and g.s.pushes == 0, "passo semplice")
  check(Logic.step(g, "up") == nil, "contro il muro non si passa")
  check(lv.dead[Logic.neighbor(lv, lv.player, "up")] and true, "l'angolo senza bersaglio è morto")
  local h = History.new(g.s, Logic.copyState)
  Logic.step(g, "right"); h:push(g.s)
  check(g.s.moves == 2, "due passi")
  g.s = h:undo()
  check(g.s.moves == 1 and g.s.p == Logic.neighbor(lv, lv.player, "up"), "undo rimette il giocatore")
  g.s = h:redo()
  g.s = h:reset()
  check(g.s.moves == 1 and h:canUndo(), "reset torna al primo stato e si può annullare")
  g.s = h:undo()
  check(g.s.moves == 2, "undo dopo reset riporta la partita")

  local lv2 = Logic.parse({ "######", "#@$ .#", "######" })
  local g2 = Logic.new(lv2)
  local res, from, to = Logic.step(g2, "right")
  check(res == "push" and g2.s.pushes == 1 and g2.s.boxes[to] and not g2.s.boxes[from], "spinta")
  Logic.step(g2, "right")
  check(Logic.solved(g2) and Logic.onGoal(g2) == 1, "cassa sul bersaglio = risolto")

  -- 2) Il tocco: strada più corta, mai attraverso le casse
  local g3 = Logic.new(Logic.parse({
    "#######",
    "#@ $  #",
    "#  #  #",
    "#  .  #",
    "#######" }))
  local target = 1 * 7 + 5    -- riga 2, colonna 5
  local path = Logic.pathTo(g3, target)
  check(path and #path == 7, "aggira la cassa (7 passi), invece di " .. tostring(path and #path))
  check(Logic.pathTo(g3, 1 * 7 + 4) == nil, "su una cassa non si cammina")

  -- 3) Ogni livello si risolve, il par è il minimo, la soluzione va
  check(#Levels >= 12, "almeno 12 livelli")
  for n, L in ipairs(Levels) do
    local p = Logic.parse(L.rows)
    local boxes = 0
    for _ in pairs(p.boxes) do boxes = boxes + 1 end
    check(p.player and boxes == p.goals and boxes > 0, "livello " .. n .. ": giocatore e casse = bersagli")
    for i in pairs(p.boxes) do check(not (p.dead[i] and not p.goal[i]), "livello " .. n .. ": cassa già bloccata") end
    local sol = Logic.solve(p)
    check(sol ~= nil, "livello " .. n .. " (" .. L.name .. ") non si può finire")
    if sol then
      if #sol ~= L.par then print(string.format("  livello %d: par = %d, solution = %q", n, #sol, sol)) end
      check(#sol == L.par, "livello " .. n .. ": il par è " .. #sol .. ", non " .. L.par)
      check(Logic.check(p, L.solution) and #L.solution == L.par, "livello " .. n .. ": la soluzione scritta non funziona")
    end
  end

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
