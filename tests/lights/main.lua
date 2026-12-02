-- =========================================================
-- tests/lights – prova automatica delle regole di LIGHTS
-- Controlla: la croce che si accende, il risolutore (Gauss modulo 2)
-- su griglie note, e che OGNI livello si possa spegnere davvero
-- seguendo la soluzione, con il par che cresce piano.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/lights
package.path = "./game/?.lua;" .. package.path
local Logic   = require("games.lights.logic")
local History = require("core.history")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local n = Logic.SIZE

  -- 1) La croce
  local g = Logic.new({}, n)
  Logic.press(g, 13)
  check(Logic.litCount(g.s.on) == 5 and g.s.on[8] and g.s.on[12] and g.s.on[14] and g.s.on[18], "croce in mezzo")
  Logic.press(g, 13)
  check(Logic.solved(g) and g.s.presses == 2, "ripremere spegne")
  Logic.press(g, 1)
  check(Logic.litCount(g.s.on) == 3, "nell'angolo la croce è di 3")

  -- 2) Il risolutore
  local on = {}
  for i = 1, n * n do on[i] = false end
  Logic.toggle(on, n, 7); Logic.toggle(on, n, 19)
  local sol = Logic.solve(on, n)
  check(sol and #sol == 2, "due pressioni nascoste = par 2")
  -- 5x5 non tutte le griglie si spengono: una luce sola nell'angolo no
  local one = {}
  for i = 1, n * n do one[i] = (i == 1) end
  check(Logic.solve(one, n) == nil, "una luce sola nell'angolo è impossibile")
  local empty = {}
  for i = 1, n * n do empty[i] = false end
  check(#Logic.solve(empty, n) == 0, "griglia spenta: niente da premere")

  -- 3) Ogni livello: risolvibile, la soluzione spegne tutto, par giusto
  local lastPar, total = 0, 0
  for level = 1, Logic.LEVELS do
    local lights, par = Logic.level(level)
    local s = Logic.solve(lights, n)
    check(s ~= nil, "livello " .. level .. " non si spegne")
    if s then
      check(#s == par, "livello " .. level .. ": par sbagliato")
      local t = Logic.new(lights, n)
      local hist = History.new(t.s, Logic.copyState)
      for _, i in ipairs(s) do Logic.press(t, i); hist:push(t.s) end
      check(Logic.solved(t) and t.s.presses == par, "livello " .. level .. ": la soluzione non spegne tutto")
      for _ = 1, #s do t.s = hist:undo() end
      check(Logic.litCount(t.s.on) == Logic.litCount(lights) and t.s.presses == 0, "livello " .. level .. ": undo fino all'inizio")
    end
    local again = Logic.level(level)
    for i = 1, n * n do check(again[i] == lights[i], "livello " .. level .. " sempre uguale") end
    check(par >= lastPar - 2, "livello " .. level .. ": il par non deve crollare")
    lastPar = math.max(lastPar, par)
    total = total + par
  end
  print(string.format("  %d livelli, par medio %.1f, ultimo %d", Logic.LEVELS, total / Logic.LEVELS, lastPar))

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
