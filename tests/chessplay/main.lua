-- =========================================================
-- tests/chessplay – Chess giocato con dita, mouse e tasti finti:
-- toccare, trascinare, promuovere, UNDO, patta e resa in due tocchi, la
-- scacchiera che si gira, uscire e riprendere, i pulsanti per il dito.
-- Avvio dalla cartella della repo:  love tests/chessplay
-- =========================================================
package.path = "./game/?.lua;./game/?/init.lua;" .. package.path
io.stdout:setvbuf("no")
-- Font, immagini e shader stanno in game/: li leggiamo dal disco
local realNew = love.filesystem.newFileData
love.filesystem.newFileData = function(path, ...)
  local f = io.open("game/" .. path, "rb")
  if f then
    local data = f:read("*a"); f:close()
    return realNew(data, path)
  end
  return realNew(path, ...)
end
function love.errorhandler(msg)
  print(debug.traceback("ERRORE: " .. tostring(msg), 2))
  return function() return 1 end
end

function love.load()
  love.filesystem.setIdentity("omarcade-test-chess")
  love.filesystem.remove("chess-run.txt")
  love.filesystem.remove("chess-record.txt")
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  require("core.platform").fakePhone()
  local Screen       = require("core.screen")
  local StateManager = require("core.state_manager")
  local Ui           = require("core.ui")
  local Chess        = require("core.chess")
  local Logic        = require("games.chess.logic")
  local Scores       = require("games.chess.scores")
  local Game         = require("games.chess")
  Game.load()
  local Play = require("games.chess.states.play")

  local function wait(t) for _ = 1, math.ceil((t or 1.2) * 60) do Play.update(1 / 60) end end
  local function draw() love.graphics.push(); Play.draw(); love.graphics.pop() end
  local function at(name) return Play.squareCenter(Chess.index(name)) end
  local function finger(x, y) Screen.fakeFinger = x and { x = x, y = y } or nil end
  local function tapAt(x, y)
    finger(x, y)
    Screen.lastFinger = Screen.fakeFinger
    Play.mousepressed(x, y, 1, true); Play.update(1 / 60)
    finger(); Play.update(1 / 60)
  end
  local function tap(name) tapAt(at(name)) end
  local function move(from, to) tap(from); tap(to); wait() end
  -- che cosa c'è nel salvataggio: le mosse della partita in corso
  local function saved() return ((love.filesystem.read("chess-run.txt") or ""):gsub("%s+$", "")) end
  local function open(size, params)
    love.window.setMode(size[1], size[2])
    StateManager.switch(Play, params or { mode = "2p" })
    Screen.update()
    draw()
  end

  for _, size in ipairs({ { 1200, 540 }, { 540, 1200 } }) do
    local where = Screen.portrait and "verticale" or "orizzontale"
    for v = 1, 3 do          -- FIXED, TURN, FACING
      Scores.set("view", v)
      open(size)
      where = (Screen.portrait and "verticale" or "orizzontale") .. ", vista " .. v
      move("e2", "e4")
      check(saved() == "e2e4", where .. ": tocco e tocco (" .. saved() .. ")")
      tap("d2"); wait(0.1)
      check(saved() == "e2e4", where .. ": il Bianco non muove due volte")
      move("e7", "e5")
      check(saved() == "e2e4 e7e5", where .. ": risponde il Nero")
      -- trascinato
      local x, y = at("g1")
      finger(x, y); Play.mousepressed(x, y, 1, true); Play.update(1 / 60)
      local tx, ty = at("f3")
      finger((x + tx) / 2, (y + ty) / 2); Play.update(1 / 60); draw()
      finger(tx, ty); Play.update(1 / 60)
      Screen.lastFinger = Screen.fakeFinger
      finger(); wait()
      check(saved() == "e2e4 e7e5 g1f3", where .. ": trascinato (" .. saved() .. ")")
      -- due tocchi sullo stesso pezzo lo posano
      tap("b8"); tap("b8"); tap("c6"); wait(0.1)
      check(saved() == "e2e4 e7e5 g1f3", where .. ": il secondo tocco posa il pezzo")
      Play.keypressed("z"); wait()
      check(saved() == "e2e4 e7e5", where .. ": UNDO")
      draw()
    end

    -- la casella e i pulsanti sono abbastanza grandi per il dito
    local x1 = at("a1"); local x2 = at("b1")
    check(math.abs(x2 - x1) >= 50, where .. ": casella di " .. math.abs(x2 - x1))
  end

  -- La promozione, col dito: si tocca il cavallo (il quarto)
  Scores.set("view", 1)
  open({ 1200, 540 }, { mode = "2p", saved = Logic.decode("e2e4 d7d5 e4d5 c7c6 d5c6 g8f6 c6b7 b8d7") })
  tap("b7"); tap("a8"); draw()
  local before = saved()
  tap("h1")
  check(saved() == before, "promozione: toccare fuori la annulla")
  tap("b7"); tap("a8"); draw()
  Play.keypressed("n"); wait()
  check(saved():match("b7a8n$"), "promozione a cavallo: " .. saved())

  -- DRAW e RESIGN vogliono la conferma; UNDO toglie il risultato e il punto
  Play.keypressed("d")
  check(Scores.best.draws == 0, "un tocco solo su DRAW non basta")
  wait(3.2)
  Play.keypressed("d")
  check(Scores.best.draws == 0, "la conferma scade")
  Play.keypressed("d")
  check(Scores.best.draws == 1 and saved() == "", "patta d'accordo, salvataggio tolto")
  draw()
  Play.keypressed("z")
  check(Scores.best.draws == 0 and saved() ~= "", "UNDO: si torna a giocare")
  Play.keypressed("r"); Play.keypressed("r")
  check(Scores.best.white == 1, "il Nero si arrende: un punto al Bianco")

  -- Matto, uscire e riprendere
  open({ 540, 1200 })
  move("f2", "f3"); move("e7", "e5"); move("g2", "g4")
  local run = Scores.loadRun()
  check(run and #run.list == 3, "la partita in corso si riprende")
  open({ 540, 1200 }, { mode = "2p", saved = run })
  move("d8", "h4")
  check(Scores.best.black == 1 and not Scores.loadRun(), "matto: un punto al Nero")
  draw()
  love.filesystem.write("chess-run.txt", "e2e4 e2e4")
  check(Scores.loadRun() == nil and not love.filesystem.getInfo("chess-run.txt"), "file rovinato: via")

  -- La demo gioca le quattro partite fino in fondo, senza segnare punti
  open({ 1200, 540 }, { mode = "demo" })
  wait(420)
  check(Scores.best.white == 1 and Scores.best.black == 1, "la demo non conta")

  love.filesystem.remove("chess-run.txt")
  love.filesystem.remove("chess-record.txt")
  -- Contro il computer: risponde da solo, UNDO toglie le due mezze mosse,
  -- e la partita si riprende col suo livello
  for _, side in ipairs({ "w", "b" }) do
    love.filesystem.remove("chess-run.txt")
    open({ 1200, 540 }, { mode = "cpu", level = 1, side = side })
    local function count() local n = 0; for _ in saved():gmatch("%S+") do n = n + 1 end return n end
    if side == "w" then move("e2", "e4") end
    wait(3); draw()
    local mine = side == "w" and 2 or 1
    check(count() == mine, "cpu " .. side .. ": il computer non ha mosso (" .. saved() .. ")")
    check(Scores.best.runlevel == 1, "cpu: livello salvato")
    if side == "b" then
      Play.keypressed("z"); wait()
      check(count() == 1, "cpu b: senza mosse proprie UNDO non fa nulla")
      move("e7", "e5"); wait(3)
      check(count() == 3, "cpu b: risposta (" .. saved() .. ")")
    end
    Play.keypressed("z"); wait()
    check(count() == mine - (side == "w" and 2 or 0), "cpu " .. side .. ": UNDO (" .. saved() .. ")")
  end
  Play.keypressed("r"); Play.keypressed("r")

  print(ok and "PLAY OK" or "PLAY FAIL")
  love.event.quit(ok and 0 or 1)
end
