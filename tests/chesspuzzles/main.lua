-- =========================================================
-- tests/chesspuzzles – i problemi sono VERI?
-- Per ognuno dei problemi in games/chesspuzzles/puzzles.lua:
--   - la FEN è una posizione possibile (un re per parte, chi non muove
--     non è sotto scacco, niente pedoni sulla prima o ultima riga)
--   - la soluzione scritta è fatta di mosse legali e finisce in matto
--     dopo esattamente n mosse di chi risolve
--   - non c'è un matto più corto (un "matto in 3" non si fa in 2)
--   - la prima mossa è l'UNICA che dà matto in n (per n >= 2: il gioco
--     accetta solo quella)
--   - ogni mossa di chi risolve nella linea mantiene il matto forzato
-- Poi prova logic.lua: mossa sbagliata, matto diverso da quello
-- scritto, risposta dell'avversario, suggerimento.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/chesspuzzles
package.path = "./game/?.lua;" .. package.path
local Chess   = require("core.chess")
local Puzzles = require("games.chesspuzzles.puzzles")
local Logic   = require("games.chesspuzzles.logic")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local t0 = love.timer.getTime()

  check(#Puzzles >= 30 and #Puzzles <= 50, "tra 30 e 50 problemi (sono " .. #Puzzles .. ")")
  local ids, per = {}, { 0, 0, 0 }
  for _, p in ipairs(Puzzles) do
    local tag = p.id .. ": "
    check(not ids[p.id], tag .. "id ripetuto")
    ids[p.id] = true
    check(p.n >= 1 and p.n <= 3, tag .. "n deve essere 1, 2 o 3")
    per[p.n] = (per[p.n] or 0) + 1
    check(#p.name <= 18 and p.name == p.name:upper(), tag .. "nome corto e maiuscolo")
    local good, pos = pcall(Chess.parse, p.fen)
    check(good, tag .. "FEN non valida")
    if good then
      -- posizione possibile
      local kings = { K = 0, k = 0 }
      for i = 1, 64 do
        local q = pos.board[i]
        if q == "K" or q == "k" then kings[q] = kings[q] + 1 end
        if (q == "P" or q == "p") then check(i > 8 and i <= 56, tag .. "pedone sulla prima/ultima riga") end
      end
      check(kings.K == 1 and kings.k == 1, tag .. "un re per parte")
      check(not Chess.inCheck(pos, Chess.other(pos.turn)), tag .. "chi non muove è sotto scacco")

      -- la linea
      local line = {}
      for u in p.line:gmatch("%S+") do line[#line + 1] = u end
      check(#line == 2 * p.n - 1, tag .. "la linea deve avere 2n-1 mezze mosse")
      local cur = pos
      for k, u in ipairs(line) do
        local mv = Chess.find(cur, u)
        check(mv ~= nil, tag .. "mossa illegale " .. u)
        if not mv then break end
        if k % 2 == 1 then
          local left = p.n - (k - 1) / 2
          check(Chess.forced(cur, mv, left), tag .. u .. " non forza il matto in " .. left)
        end
        cur = Chess.play(cur, mv)
        if k < #line then check(not Chess.isMate(cur), tag .. "matto prima della fine della linea") end
      end
      check(Chess.isMate(cur), tag .. "la linea non finisce in matto")

      -- niente matto più corto, chiave unica
      if p.n > 1 then
        check(not Chess.wins(pos, p.n - 1), tag .. "c'è un matto più corto")
        local keys = Chess.mateIn(pos, p.n)
        check(#keys == 1 and Chess.uci(keys[1]) == line[1],
          tag .. "la chiave non è unica (" .. #keys .. " mosse mattano in " .. p.n .. ")")
      end
    end
  end
  check(per[1] >= 10 and per[2] >= 10 and per[3] >= 8, "abbastanza problemi per gruppo")
  print(string.format("problemi: %d (matto in 1: %d, in 2: %d, in 3: %d)", #Puzzles, per[1], per[2], per[3]))

  -- logic.lua
  local function byId(id) for _, p in ipairs(Puzzles) do if p.id == id then return p end end end
  local I = Chess.index

  -- mossa sbagliata, poi la chiave, risposta scritta, matto
  local s = Logic.new(byId("phil2"))
  check(Logic.try(s, I("h6"), I("f7")) == "wrong", "Nf7+ non è la chiave di Philidor")
  check(s.mistakes == 1 and s.step == 0, "un errore non muove niente")
  check(Logic.try(s, I("a1"), I("a2")) == "illegal", "da una casella vuota: illegale")
  check(Chess.uci(Logic.hint(s)) == "d5g8", "il suggerimento è la chiave")
  check(Logic.try(s, I("d5"), I("g8")) == "ok", "la chiave Qg8+")
  check(not Logic.myTurn(s), "dopo la chiave tocca all'avversario")
  local r = Logic.reply(s)
  check(Chess.uci(r) == "e8g8", "la risposta scritta Rxg8")
  Logic.apply(s, r)
  check(Logic.try(s, I("h6"), I("f7")) == "solved" and s.done, "Nf7# risolve")
  check(s.history[1] == "Qg8+" and s.history[3] == "Nf7#", "la notazione delle mosse")

  -- un altro matto all'ultima mossa (Teed: dopo Rg6 ci sono Qxg6# e Bxg6#)
  s = Logic.new(byId("teed"))
  check(Logic.try(s, I("d1"), I("h5")) == "ok", "Teed: Qxh5+")
  Logic.apply(s, Chess.find(s.pos, "h6g6"))      -- una difesa diversa da quella scritta
  check(not s.onLine, "fuori dalla linea scritta")
  check(Logic.try(s, I("h5"), I("g6")) == "solved", "Teed: anche Qxg6# va bene")

  -- promozione: f8=Q# o f8=R#, tutte e due vanno bene
  s = Logic.new(byId("promo"))
  check(Logic.try(s, I("f7"), I("f8")) == "solved", "promozione con matto")

  -- matto in 3 fuori linea: l'avversario sceglie da solo e il suggerimento c'è
  s = Logic.new(byId("reti"))
  check(Logic.try(s, I("d3"), I("d8")) == "ok", "Réti: Qd8+")
  Logic.apply(s, Logic.reply(s))
  check(Logic.try(s, I("d2"), I("g5")) == "ok", "Réti: Bg5++")
  Logic.apply(s, Chess.find(s.pos, "d8c7"))      -- Kc7 invece di Ke8
  check(not s.onLine and Logic.hint(s) ~= nil, "suggerimento anche fuori linea")
  local h = Logic.hint(s)
  check(Logic.try(s, h.from, h.to) == "solved", "Réti: il suggerimento matta (Bd8#)")

  -- Un file di progressi rovinato non rompe niente
  local Scores0 = require("games.chesspuzzles.scores")
  love.filesystem.write("chesspuzzles-progress.txt", "backrank 3\nopera 9\njunk\nfool 0\n")
  Scores0.load()
  check(Scores0.get("backrank") == 3 and Scores0.get("opera") == 0 and Scores0.get("fool") == 0, "stati fuori da 1-3 ignorati")
  love.filesystem.remove("chesspuzzles-progress.txt")

  -- Salvataggio che fallisce: non si perde in silenzio (core/save.lua)
  local Scores = require("games.chesspuzzles.scores")
  local Ui = require("core.ui")
  local realWrite = love.filesystem.write
  love.filesystem.write = function() return false, "disk full" end
  Ui.toastText = nil
  check(Scores.submit("test-fail", Scores.CLEAN) == true, "lo stato in memoria sale comunque")
  check(Ui.toastText == "SAVE FAILED", "un salvataggio fallito mostra SAVE FAILED")
  love.filesystem.write = realWrite
  check(require("core.save").write("chesspuzzles-test.txt", "ok\n"), "un salvataggio riuscito restituisce true")
  check(love.filesystem.read("chesspuzzles-test.txt") == "ok\n" and not love.filesystem.getInfo("chesspuzzles-test.txt.tmp"),
    "salvataggio atomico: file giusto, niente .tmp rimasto")
  check(require("core.save").write("chesspuzzles-test.txt", "two\n") and love.filesystem.read("chesspuzzles-test.txt") == "two\n",
    "salvataggio atomico sopra un file che c'è già")
  love.filesystem.remove("chesspuzzles-test.txt")

  print(string.format("tempo %.1f s", love.timer.getTime() - t0))
  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
