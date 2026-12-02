-- =========================================================
-- tests/history – prova automatica di core/history.lua
-- Controlla: undo/redo, il "futuro" buttato via da una mossa nuova,
-- le copie (cambiare lo stato in gioco non tocca le fotografie),
-- reset che si può annullare, seek/at e il limite di stati.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/history
package.path = "./game/?.lua;" .. package.path
local History = require("core.history")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end

  local s = { n = 0, list = { 1 } }
  local h = History.new(s)
  check(not h:canUndo() and not h:canRedo() and h:size() == 1, "pila nuova")
  check(h:undo() == nil and h:redo() == nil, "niente undo/redo all'inizio")
  for i = 1, 3 do s.n = i; s.list[#s.list + 1] = i; h:push(s) end
  s.n = 99; s.list[1] = 99
  check(h:current().n == 3 and h:current().list[1] == 1, "le fotografie sono copie")
  local u = h:undo()
  check(u.n == 2 and #u.list == 3, "undo torna allo stato 2")
  u.n = 77
  check(h:current().n == 2, "lo stato restituito è una copia")
  check(h:undo().n == 1 and h:undo().n == 0 and h:undo() == nil, "undo fino all'inizio")
  check(h:redo().n == 1 and h:redo().n == 2 and h:canRedo(), "redo")
  h:push({ n = 50, list = {} })
  check(not h:canRedo() and h:size() == 4 and h:current().n == 50, "mossa nuova butta il futuro")

  local r = h:reset()
  check(r.n == 0 and h:size() == 5, "reset = stato iniziale in cima")
  h:reset()
  check(h:size() == 5, "due reset di fila non fotografano due volte")
  check(h:undo().n == 50, "reset si annulla")
  check(h:at(1).n == 0 and h:index() == 4, "at non muove il cursore")
  check(h:seek(2).n == 1 and h:index() == 2, "seek")
  check(h:seek(100).n == 0 and h:index() == 5, "seek oltre la fine si ferma")

  local lim = History.new({ v = 0 }, nil, 3)
  for i = 1, 10 do lim:push({ v = i }) end
  check(lim:size() == 3 and lim:current().v == 10, "limite")
  check(lim:reset().v == 0, "reset con limite ricorda l'inizio")

  local custom = History.new({ 1, 2 }, function(t) return { t[1], t[2] } end)
  custom:push({ 3, 4 })
  check(custom:undo()[1] == 1, "copia personalizzata")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
