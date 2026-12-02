-- =========================================================
-- tests/chess – prova automatica delle regole degli scacchi (core/chess.lua)
-- Controlla:
--   - FEN letta e riscritta uguale
--   - "perft": il numero di posizioni raggiungibili in N mezze mosse da
--     posizioni famose, confrontato con i valori noti. Se una regola
--     (arrocco, en passant, promozione, inchiodatura) è sbagliata,
--     i numeri non tornano.
--   - notazione (SAN), matto, stallo, il risolutore mateIn
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/chess
package.path = "./game/?.lua;" .. package.path
local Chess = require("core.chess")

local function perft(pos, depth)
  if depth == 0 then return 1 end
  local moves = Chess.moves(pos)
  if depth == 1 then return #moves end
  local n = 0
  for _, mv in ipairs(moves) do n = n + perft(Chess.play(pos, mv), depth - 1) end
  return n
end

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local t0 = love.timer.getTime()

  -- 1) FEN avanti e indietro
  for _, fen in ipairs({ Chess.START,
      "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
      "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
      "rnbqkbnr/pp1ppppp/8/2pP4/8/8/PPP1PPPP/RNBQKBNR w KQkq c6 0 3" }) do
    check(Chess.fen(Chess.parse(fen)) == fen, "FEN andata e ritorno: " .. fen)
  end
  check(Chess.name(1) == "a8" and Chess.name(64) == "h1" and Chess.index("e4") == 37, "nomi delle caselle")

  -- 2) Perft (valori noti, vedi chessprogramming.org/Perft_Results)
  local PERFT = {
    { Chess.START, { 20, 400, 8902 } },
    { "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", { 48, 2039, 97862 } },
    { "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", { 14, 191, 2812, 43238 } },
    { "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", { 6, 264, 9467 } },
    { "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", { 44, 1486, 62379 } },
    { "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10", { 46, 2079 } },
  }
  for _, t in ipairs(PERFT) do
    local pos = Chess.parse(t[1])
    for d, want in ipairs(t[2]) do
      local got = perft(pos, d)
      if d == #t[2] then print("perft", d, got) end
      check(got == want, string.format("perft %d di %s: %d invece di %d", d, t[1], got, want))
    end
  end

  -- 3) Notazione
  local function san(fen, uci) local p = Chess.parse(fen); return Chess.san(p, Chess.find(p, uci)) end
  check(san(Chess.START, "g1f3") == "Nf3", "Nf3")
  check(san("r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4", "h5f7") == "Qxf7#", "matto del barbiere")
  check(san("4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1", "e1g1") == "O-O", "arrocco corto")
  check(san("4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1", "e1c1") == "O-O-O", "arrocco lungo")
  check(san("7k/4P3/8/8/8/8/8/K7 w - - 0 1", "e7e8n") == "e8=N", "sottopromozione")
  check(san("7k/4P3/8/8/8/8/8/K7 w - - 0 1", "e7e8q") == "e8=Q+", "promozione con scacco")
  check(san("k7/8/8/8/8/8/8/KR3R2 w - - 0 1", "b1d1") == "Rbd1", "due torri: la colonna")
  check(san("rnbqkbnr/pp1ppppp/8/2pP4/8/8/PPP1PPPP/RNBQKBNR w KQkq c6 0 3", "d5c6") == "dxc6", "en passant")

  -- 4) Matto, stallo, scacco
  check(Chess.status(Chess.parse("rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3")) == "mate", "matto dell'imbecille")
  check(Chess.status(Chess.parse("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")) == "stalemate", "stallo")
  check(Chess.status(Chess.parse("4k3/8/8/8/8/8/8/4R1K1 b - - 0 1")) == "check", "scacco")
  -- en passant che scopre il proprio re: vietato
  local pin = Chess.parse("8/8/8/KPp4r/8/8/8/7k w - c6 0 1")
  check(Chess.find(pin, "b5c6") == nil, "en passant illegale (re inchiodato)")
  -- arrocco attraverso una casella attaccata: vietato
  check(Chess.find(Chess.parse("4k3/8/8/8/8/8/5r2/4K2R w K - 0 1"), "e1g1") == nil, "arrocco sotto attacco")
  -- la torre mangiata toglie il diritto di arrocco
  local p = Chess.play(Chess.parse("4k3/8/8/8/8/8/6b1/4K2R b K - 0 1"), Chess.find(Chess.parse("4k3/8/8/8/8/8/6b1/4K2R b K - 0 1"), "g2h1"))
  check(not p.castle.K, "torre catturata: niente arrocco")

  -- 5) Il risolutore
  local m1 = Chess.mateIn(Chess.parse("6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1"), 1)
  check(#m1 == 1 and Chess.uci(m1[1]) == "a1a8", "matto del corridoio in 1")
  local m2 = Chess.mateIn(Chess.parse("r1b2k1r/ppppq3/5N1p/4P2Q/4PP2/1B6/PP5P/n2K2R1 w - - 0 1"), 2)
  check(#m2 >= 1, "un matto in 2 c'è")
  check(#Chess.mateIn(Chess.parse(Chess.START), 2) == 0, "dall'inizio niente matto in 2")

  print(string.format("tempo %.2f s", love.timer.getTime() - t0))
  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
