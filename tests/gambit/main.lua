-- =========================================================
-- tests/gambit – i problemi e la corsa di Gambit Run, senza grafica
-- Avvio dalla cartella della repo:  love tests/gambit
-- =========================================================
package.path = "./game/?.lua;" .. package.path
local Logic = require("games.gambit.logic")
local Run   = require("games.gambit.run")
local S     = require("games.gambit.settings")
local Chess = require("core.chess")

local DT = 1 / 60

-- I font stanno in game/: la cartella del test non li vede (vedi tests/rules)
local realNew = love.filesystem.newFileData
love.filesystem.newFileData = function(path, ...)
  local f = io.open("game/" .. path, "rb")
  if not f then return realNew(path, ...) end
  local data = f:read("*a")
  f:close()
  return realNew(data, path)
end

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local gen = love.math.newRandomGenerator(4)
  local function rnd(k) return gen:random(k) end

  -- Il generatore: una sola mossa giusta, ricontata da capo
  for _, kind in ipairs({ "take", "flee" }) do
    local worst, slowest = 0, 0
    for level = 0, 30 do
      for _ = 1, 25 do
        local t0 = love.timer.getTime()
        local p, tries = Logic.generate(kind, level, rnd)
        worst, slowest = math.max(worst, tries), math.max(slowest, love.timer.getTime() - t0)
        local good = 0
        for _, f in ipairs(Logic.own(p.board)) do
          for _, j in ipairs(Logic.moves(p.board, p.n, f)) do
            if (kind == "flee" or p.board[j] ~= "") and not Logic.taker(p.board, p.n, f, j) then
              good = good + 1
              check(f == p.from and j == p.to, kind .. ": la soluzione è un'altra")
            end
          end
        end
        check(good == 1, kind .. ": " .. good .. " mosse giuste")
      end
    end
    print(string.format("%s: al massimo %d tentativi, %.1f ms", kind, worst, slowest * 1000))
  end

  -- I matti: con le regole vere, la mossa dà matto ed è l'unica
  for i, m in ipairs(Logic.MATES) do
    local pos = Chess.parse(m[1] .. " " .. m[2] .. " - - 0 1")
    local mates, found = 0, false
    for _, mv in ipairs(Chess.moves(pos)) do
      if (mv.promo or "q") == "q" and Chess.isMate(Chess.play(pos, mv)) then
        mates = mates + 1
        found = found or Chess.uci(mv):sub(1, 4) == m[3]
      end
    end
    check(found and mates == 1, "matto " .. i .. ": " .. mates .. " mosse di matto")
    for _, mirror in ipairs({ false, true }) do
      local p = Logic.mateBoard(m, mirror)
      check(#p.board == 64, "matto " .. i .. ": scacchiera di " .. #p.board)
      check(Logic.mine(p.board[p.from]) and not Logic.mine(p.board[p.to]), "matto " .. i .. ": mossa fuori posto")
      check(Logic.has(Logic.moves(p.board, 8, p.from), p.to), "matto " .. i .. ": mossa non raggiungibile")
    end
  end

  local function step(r, seconds)
    local all = {}
    for _ = 1, math.ceil(seconds / DT) do
      for _, e in ipairs(Run.update(r, DT)) do all[e[1]] = (all[e[1]] or 0) + 1 end
    end
    return all
  end
  local function solve(r)
    Run.tap(r, r.puzzle.from)
    Run.tap(r, r.puzzle.to)
  end
  local function miss(r)
    Run.tap(r, r.puzzle.from)
    for _, j in ipairs(Run.legal(r)) do
      if j ~= r.puzzle.to then Run.tap(r, j) return end
    end
    error("nessuna mossa sbagliata")
  end

  -- Prima del primo tocco il tempo è fermo
  local r = Run.new("rush", rnd)
  step(r, 5)
  check(r.phase == "wait" and r.dist == 1, "il tempo parte da solo")

  -- Dieci ostacoli risolti: due portoni, terza zona, serie al massimo
  for k = 1, 10 do
    check((r.puzzle.kind == "mate") == (k % 5 == 0), "ostacolo " .. k .. ": " .. r.puzzle.kind)
    solve(r)
    check(r.phase == "solve", "la mossa giusta non passa")
    local ev = step(r, r.dashT + S.PASS_TIME + 0.05)
    check(ev.pass == 1 and ev.puzzle == 1, "ostacolo " .. k .. " non superato")
  end
  check(r.passed == 10 and r.area == 3 and r.streak == 10 and r.lives == 3, "conti sbagliati dopo 10 ostacoli")

  -- Sbagliare in RUSH: strada più corta, niente vite perse, scacchiera rimessa
  local before, board = r.dist, table.concat(r.puzzle.board, ",")
  miss(r)
  check(r.phase == "wrong" and r.streak == 0, "la mossa sbagliata non conta")
  step(r, S.WRONG_TIME + 0.05)
  check(r.phase == "think" and r.lives == 3 and r.dist < before - S.SLIP * 0.9, "RUSH: penalità sbagliata")
  check(table.concat(r.board, ",") == board, "la scacchiera non torna come prima")

  -- Tempo finito: tre urti e la partita finisce
  local n = 0
  while r.phase ~= "over" and n < 60 * 300 do
    Run.update(r, DT)
    n = n + 1
  end
  check(r.phase == "over" and r.lives == 0, "la partita non finisce")

  -- CALM: l'ostacolo aspetta, ogni errore costa una vita
  r = Run.new("calm", rnd)
  Run.tap(r, r.puzzle.from)
  step(r, 120)
  check(r.phase == "think" and r.dist == S.CALM_STOP and r.lives == 3, "CALM: il tempo non deve scadere")
  for k = 1, 3 do
    miss(r)
    check(r.lives == 3 - k, "CALM: vite sbagliate")
    step(r, S.WRONG_TIME + 0.05)
  end
  check(r.phase == "crash" and r.lives == 0, "CALM: alla terza finisce")
  check(step(r, S.CRASH_TIME + 0.05).over == 1, "CALM: manca la fine")

  -- La demo gioca da sola, senza incepparsi
  r = Run.new("rush", rnd)
  for _ = 1, 60 * 120 do
    Run.demo(r, DT)
    Run.update(r, DT)
  end
  check(r.passed > 15, "la demo passa solo " .. r.passed .. " ostacoli")
  print("demo: " .. r.passed .. " ostacoli in 2 minuti")

  -- La schermata vera: dito, trascinamento, tastiera, pausa, in verticale
  -- e in orizzontale
  local Screen, Sfx = require("core.screen"), require("core.sfx")
  local SM = require("core.state_manager")
  local Play = require("games.gambit.states.play")
  Sfx.load()
  local function frames(k) for _ = 1, k do SM.update(DT) end SM.draw() end
  local function centre(i)
    local b = Play.board()
    local row, col = Logic.rowCol(i, b.n)
    return b.x + (col + 0.5) * b.s, b.y + (row + 0.5) * b.s
  end
  local function press(x, y)
    Screen.fakeFinger = { x = x, y = y }
    SM.mousepressed(x, y, 1, true)
  end
  local function lift()
    Screen.lastFinger, Screen.fakeFinger = Screen.fakeFinger, nil
    frames(1)
  end
  for _, size in ipairs({ { 540, 1170 }, { 960, 540 } }) do
    local name = size[1] .. "x" .. size[2] .. ": "
    love.window.setMode(size[1], size[2])
    SM.switch(Play, { mode = "rush" })
    Screen.update()
    frames(30)
    r = Play.run()
    check(r.phase == "wait", name .. "parte senza toccare")
    press(centre(r.puzzle.from)) lift()
    check(r.phase == "think" and r.sel == r.puzzle.from, name .. "il tocco non sceglie il pezzo")
    press(centre(r.puzzle.to)) lift()
    check(r.phase == "solve", name .. "il tocco non muove")
    frames(100)
    check(r.passed == 1 and r.phase == "think", name .. "non arriva il secondo ostacolo")
    press(centre(r.puzzle.from))
    frames(2)
    Screen.fakeFinger.x, Screen.fakeFinger.y = centre(r.puzzle.to)
    frames(3)
    check(r.phase == "think", name .. "il trascinamento muove prima di lasciare")
    lift()
    check(r.phase == "solve", name .. "il trascinamento non muove")
    frames(100)
    -- tastiera: dal centro alle due caselle giuste
    SM.keypressed("right") SM.keypressed("left")
    local n, at = r.puzzle.n, r.sel or 13
    if at % n == 0 then at = at - 1 end               -- a destra c'era il bordo
    for _, goal in ipairs({ r.puzzle.from, r.puzzle.to }) do
      local r1, c1 = Logic.rowCol(at, n)
      local r2, c2 = Logic.rowCol(goal, n)
      for _ = 1, math.abs(r2 - r1) do SM.keypressed(r2 > r1 and "down" or "up") end
      for _ = 1, math.abs(c2 - c1) do SM.keypressed(c2 > c1 and "right" or "left") end
      SM.keypressed("return")
      at = goal
    end
    check(r.phase == "solve", name .. "la tastiera non muove")
    frames(100)
    local d = r.dist
    SM.keypressed("escape")
    frames(60)
    check(r.dist == d, name .. "in pausa il tempo corre")
    SM.keypressed("return")
    frames(10)
    check(r.dist < d, name .. "la pausa non finisce")
  end

  print(ok and "GAMBIT OK" or "GAMBIT FAIL")
  love.event.quit(ok and 0 or 1)
end
