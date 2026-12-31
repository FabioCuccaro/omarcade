-- =========================================================
-- tests/chessgame – una partita intera di Chess (games/chess/logic.lua)
-- Le mosse dei pezzi le prova già tests/chess; qui: la fine della
-- partita (matto, stallo, le patte, la resa), UNDO, i pezzi presi, il
-- salvataggio e le partite celebri della demo.
-- Avvio dalla cartella della repo:  love tests/chessgame
-- =========================================================
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
function love.errorhandler(msg)
  print(debug.traceback("ERRORE: " .. tostring(msg), 2))
  return function() return 1 end
end
local Chess  = require("core.chess")
local Logic  = require("games.chess.logic")
local Famous = require("games.chess.famous")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local function run(g, text)
    for san in text:gmatch("%S+") do
      local mv = Logic.find(g, san)
      check(mv, "mossa non trovata: " .. san)
      if not mv then return g end
      Logic.play(g, mv)
    end
    return g
  end
  local function reason(g) return g.result and g.result.reason end

  -- Matto e stallo
  local g = run(Logic.new(), "f3 e5 g4 Qh4#")
  check(reason(g) == "mate" and g.result.winner == "b", "matto dell'imbecille: vince il Nero")
  check(g.list[4].san == "Qh4#", "la notazione del matto")
  check(not Logic.play(g, g.list[1].mv), "a partita finita non si muove")
  check(#Logic.from(g, Chess.index("e2")) == 0, "a partita finita nessuna mossa")
  check(reason(Logic.new("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")) == "stalemate", "stallo")

  -- Materiale insufficiente
  local function dead(fen) return reason(Logic.new(fen)) == "material" end
  check(dead("8/8/4k3/8/8/3K4/8/8 w - - 0 1"), "re contro re")
  check(dead("8/8/4k3/8/8/3KN3/8/8 w - - 0 1"), "re e cavallo contro re")
  check(dead("8/8/4k3/8/8/3K1b2/8/8 w - - 0 1"), "re e alfiere contro re")
  check(dead("5b2/8/4k3/8/8/3K4/8/2B5 w - - 0 1"), "alfieri dello stesso colore")
  check(not dead("2b5/8/4k3/8/8/3K4/8/2B5 w - - 0 1"), "alfieri di colore diverso: si gioca")
  check(not dead("8/8/4k3/8/8/2NKN3/8/8 w - - 0 1"), "due cavalli: il matto esiste")
  check(not dead("5n2/8/4k3/8/8/3KN3/8/8 w - - 0 1"), "cavallo contro cavallo: il matto esiste")
  check(not dead("8/8/4k3/8/8/3KP3/8/8 w - - 0 1"), "con un pedone si gioca")
  g = Logic.new("8/8/4k3/8/8/3Kp3/8/8 w - - 0 1")
  run(g, "Kxe3")
  check(reason(g) == "material", "l'ultima presa chiude la partita")

  -- Ripetizione: la posizione iniziale conta come la prima volta
  g = run(Logic.new(), "Nf3 Nf6 Ng1 Ng8 Nf3 Nf6 Ng1")
  check(not g.result, "due volte: si gioca")
  run(g, "Ng8")
  check(reason(g) == "repetition", "tre volte: patta")
  check(Logic.undo(g) == "move" and not g.result, "UNDO riapre la partita")
  run(g, "Ng8")
  check(reason(g) == "repetition", "UNDO non sbaglia il conto delle ripetizioni")
  -- l'arrocco perso cambia la posizione, anche con i pezzi uguali
  g = run(Logic.new("4k3/8/8/8/8/8/P7/4K2R w K - 0 1"), "Rg1 Kd8 Rh1 Ke8 Rg1 Kd8 Rh1 Ke8")
  check(not g.result, "con e senza arrocco sono posizioni diverse")
  -- un passo doppio che nessuno può prendere non cambia la posizione
  g = run(Logic.new(), "e4 Nf6 Nf3 Ng8 Ng1 Nf6 Nf3 Ng8 Ng1")
  check(reason(g) == "repetition", "l'en passant impossibile non conta")

  -- 50 mosse
  g = run(Logic.new("4k3/8/8/8/8/8/8/R3K3 w - - 98 80"), "Ra2")
  check(not g.result, "99 mezze mosse: si gioca")
  run(g, "Kd8")
  check(reason(g) == "fifty", "100 mezze mosse: patta")
  g = run(Logic.new("7k/8/6K1/8/8/8/8/R7 w - - 99 80"), "Ra8#")
  check(reason(g) == "mate", "il matto vince sulle 50 mosse")

  -- Promozione, en passant, arrocco
  g = Logic.new("8/P6k/8/8/8/8/8/K7 w - - 0 1")
  check(#Logic.options(g, Chess.index("a7"), Chess.index("a8")) == 4, "quattro promozioni")
  run(g, "a8=N")
  check(g.pos.board[Chess.index("a8")] == "N", "promosso a cavallo")
  g = run(Logic.new(), "e4 a6 e5 d5 exd6")
  check(Logic.taken(g, "w")[1] == "p" and Logic.lead(g, "w") == 1, "en passant: un pedone preso")
  check(not g.pos.board[Chess.index("d5")], "en passant: il pedone sparisce")
  g = run(Logic.new(), "e4 e5 Nf3 Nc6 Bc4 Bc5 O-O")
  check(g.pos.board[Chess.index("f1")] == "R" and g.pos.kings.w == Chess.index("g1"), "arrocco corto")

  -- Resa e patta d'accordo, e UNDO su entrambe
  g = run(Logic.new(), "e4")
  check(Logic.resign(g) and g.result.winner == "w", "il Nero si arrende: vince il Bianco")
  check(not Logic.agreeDraw(g), "a partita finita niente patta")
  check(Logic.undo(g) == "result" and not g.result and #g.list == 1, "UNDO toglie la resa, non la mossa")
  check(Logic.agreeDraw(g) and not g.result.winner, "patta d'accordo")

  -- UNDO fino all'inizio, e le partite della demo
  for _, f in ipairs(Famous) do
    g = run(Logic.new(), f.moves)
    check(reason(g) == "mate", f.event .. ": finisce col matto")
    local i = 0
    for san in f.moves:gmatch("%S+") do
      i = i + 1
      check(g.list[i] and g.list[i].san == san, f.event .. ": mossa " .. i .. " " .. san)
    end
    -- il salvataggio rifà la stessa partita
    local copy = Logic.decode(Logic.encode(g))
    check(copy and Chess.fen(copy.pos) == Chess.fen(g.pos) and reason(copy) == "mate", f.event .. ": salva e riprendi")
    while Logic.undo(g) do end
    check(Chess.fen(g.pos) == Chess.START and #g.list == 0, f.event .. ": UNDO fino all'inizio")
    local n = 0
    for _, c in pairs(g.keys) do n = n + c end
    check(n == 1, f.event .. ": il conto delle ripetizioni torna a 1")
  end

  -- File rovinati
  check(Logic.decode("e2e4 e2e4") == nil, "mossa illegale nel file")
  check(Logic.decode("e2e4 ciao") == nil, "testo a caso nel file")
  check(Logic.decode("e2e9") == nil, "casella che non esiste")
  check(#Logic.decode("").list == 0, "file vuoto: partita nuova")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
