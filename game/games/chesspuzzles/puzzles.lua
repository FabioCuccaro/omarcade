-- =========================================================
-- games/chesspuzzles/puzzles.lua – i problemi di Chess Puzzles
--
-- Ogni problema: chi muove dà matto in n mosse sue, qualunque cosa
-- risponda l'altro.
--   id    nome del salvataggio (non cambiarlo: perderebbe i progressi)
--   name  il titolo mostrato (inglese, maiuscolo)
--   n     matto in 1, 2 o 3
--   fen   la posizione (core/chess.lua); chi muove è scritto nella FEN:
--         quasi sempre il Bianco, qualche volta il Nero (si gira la scacchiera)
--   line  la soluzione principale in notazione "da computer" (e2e4,
--         e7e8q): tua mossa, risposta, tua mossa... fino al matto
--
-- Da dove vengono: posizioni libere da diritti. Le trappole e le
-- partite famose (Opera 1858, Partita Immortale 1851, Réti 1910,
-- Légal 1750, ...) sono ricostruite mossa per mossa; gli schemi
-- classici (Anastasia, arabo, corridoio, Boden...) e gli studi senza
-- nome sono composti per OMARCADE. tests/chesspuzzles controlla con
-- il risolutore di core/chess.lua che ogni soluzione finisca davvero
-- in matto, che non ci sia un matto più corto e che la prima mossa
-- sia l'UNICA che matta in n.
-- =========================================================

return {
  { id = "backrank", name = "BACK RANK", n = 1, fen = "6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1",
          line = "d1d8" },
  { id = "scholar", name = "SCHOLAR'S MATE", n = 1, fen = "r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4",
          line = "h5f7" },
  { id = "fool", name = "FOOL'S MATE", n = 1, fen = "rnbqkbnr/pppp1ppp/8/4p3/6P1/5P2/PPPPP2P/RNBQKBNR b KQkq g3 0 2",
          line = "d8h4" },
  { id = "smoth", name = "SMOTHERED", n = 1, fen = "6rk/6pp/8/6N1/8/8/8/6K1 w - - 0 1",
          line = "g5f7" },
  { id = "ladder", name = "LADDER", n = 1, fen = "k7/2R5/8/8/8/8/8/6KR w - - 0 1",
          line = "h1h8" },
  { id = "revfool", name = "REVERSED FOOL", n = 1, fen = "rnbqkbnr/ppppp2p/5p2/6p1/3PP3/8/PPP2PPP/RNBQKBNR w KQkq - 0 3",
          line = "d1h5" },
  { id = "arab1", name = "ARABIAN MATE", n = 1, fen = "7k/1R6/5N2/8/8/8/8/6K1 w - - 0 1",
          line = "b7h7" },
  { id = "damiano", name = "DAMIANO'S MATE", n = 1, fen = "5rk1/5p2/6P1/8/8/8/8/6KQ w - - 0 1",
          line = "h1h7" },
  { id = "caro", name = "CARO-KANN TRAP", n = 1, fen = "r1bqkb1r/pp1npppp/2p2n2/8/3PN3/8/PPP1QPPP/R1B1KBNR w KQkq - 3 6",
          line = "e4d6" },
  { id = "anast1", name = "ANASTASIA'S MATE", n = 1, fen = "8/4Nppk/8/8/8/8/8/1K1R4 w - - 0 1",
          line = "d1h1" },
  { id = "epaul", name = "EPAULETTE", n = 1, fen = "3rkr2/8/8/8/8/1Q6/8/6K1 w - - 0 1",
          line = "b3e6" },
  { id = "promo", name = "PROMOTION", n = 1, fen = "7k/5Ppp/8/8/8/8/8/6K1 w - - 0 1",
          line = "f7f8q" },
  { id = "shilling1", name = "SHILLING GAMBIT", n = 1, fen = "r1b1kbnr/pppp1Npp/8/8/3nq3/8/PPPPBP1P/RNBQKR2 b Qkq - 1 7",
          line = "d4f3" },
  { id = "legal1", name = "LEGAL'S MATE", n = 1, fen = "rn1q1bnr/ppp1kB1p/3p2p1/4N3/4P3/2N5/PPPP1PPP/R1BbK2R w KQ - 1 7",
          line = "c3d5" },
  { id = "boden1", name = "BODEN'S MATE", n = 1, fen = "2kr4/p2n4/8/8/5B2/8/4B3/K7 w - - 0 1",
          line = "e2a6" },
  { id = "budapest", name = "KIENINGER TRAP", n = 1, fen = "r1b1k2r/ppppqppp/2n5/4n3/1PP2B2/5N2/1P1NPPPP/R2QKB1R b KQkq - 0 8",
          line = "e5d3" },
  { id = "corr2", name = "CORRIDOR", n = 2, fen = "6k1/R4ppp/8/8/8/8/5PPP/1r1R2K1 w - - 0 1",
          line = "a7a8 b1b8 a8b8" },
  { id = "arab2", name = "ARABIAN NIGHTS", n = 2, fen = "7k/6pp/R3rN2/8/8/8/1K6/8 w - - 0 1",
          line = "a6a8 e6e8 a8e8" },
  { id = "phil2", name = "PHILIDOR'S LEGACY", n = 2, fen = "4r2k/6pp/7N/3Q4/8/8/8/6K1 w - - 0 1",
          line = "d5g8 e8g8 h6f7" },
  { id = "anast2", name = "ANASTASIA", n = 2, fen = "5r1k/4Nppp/8/7Q/8/8/8/K2R4 w - - 0 1",
          line = "h5h7 h8h7 d1h1" },
  { id = "legal2", name = "LEGAL 1750", n = 2, fen = "rn1qkbnr/ppp2p1p/3p2p1/4N3/2B1P3/2N5/PPPP1PPP/R1BbK2R w KQkq - 0 6",
          line = "c4f7 e8e7 c3d5" },
  { id = "opera", name = "OPERA GAME 1858", n = 2, fen = "4kb1r/p2n1ppp/4q3/4p1B1/4P3/1Q6/PPP2PPP/2KR4 w k - 0 16",
          line = "b3b8 d7b8 d1d8" },
  { id = "teed", name = "TEED 1896", n = 2, fen = "rnbqkbn1/ppppp3/7r/6pp/3P1p2/3BP1B1/PPP2PPP/RN1QK1NR w KQq - 2 7",
          line = "d1h5 h6h5 d3g6" },
  { id = "stafford", name = "STAFFORD TRAP", n = 2, fen = "r1bBk2r/ppp2ppp/2p5/2b5/4n3/3P4/PPP2PPP/RN1QKB1R b KQkq - 0 7",
          line = "c5f2 e1e2 c8g4" },
  { id = "quiet2", name = "QUIET QUEEN", n = 2, fen = "5Bk1/5p1p/6p1/4np1Q/8/4P3/4K3/8 w - - 0 1",
          line = "h5h6 g8h8 h6g7" },
  { id = "knight2", name = "KNIGHT FORK", n = 2, fen = "6k1/5p1p/2N3pQ/5r1P/8/8/8/4K3 w - - 0 1",
          line = "c6e7 g8h8 h6f8" },
  { id = "f7", name = "WEAK F7", n = 2, fen = "4r1k1/5p1p/6p1/3Q1RN1/8/8/K7/8 w - - 0 1",
          line = "d5f7 g8h8 f7h7" },
  { id = "damiano2", name = "DAMIANO DEFENCE", n = 2, fen = "rn3bnr/pbp1qQ2/7k/6pp/3PP2P/8/PPP2PP1/RNB1K2R w KQ - 2 13",
          line = "h4g5 e7g5 h1h5" },
  { id = "boden", name = "SCHULDER-BODEN", n = 2, fen = "2k1rb1r/ppp3pp/2n2q2/3B1b2/5P2/2P1BQ2/PP1N1P1P/2KR3R b - - 0 14",
          line = "f6c3 b2c3 f8a3" },
  { id = "phil3", name = "SMOTHERED MATE", n = 3, fen = "4r1k1/5Npp/8/3Q4/8/8/8/6K1 w - - 0 1",
          line = "f7h6 g8h8 d5g8 e8g8 h6f7" },
  { id = "anast3", name = "ANASTASIA AGAIN", n = 3, fen = "5rk1/1p3ppp/8/3N3Q/8/8/PP6/K2R4 w - - 0 1",
          line = "d5e7 g8h8 h5h7 h8h7 d1h1" },
  { id = "quiet3", name = "QUIET BISHOP", n = 3, fen = "1B2k3/3p1p2/5p2/2R5/8/5P2/8/K7 w - - 0 1",
          line = "b8d6 e8d8 c5b5 d8e8 b5b8" },
  { id = "g6", name = "KNIGHT ON G6", n = 3, fen = "6rk/2R3pp/Q7/8/5N2/P5P1/8/K7 w - - 0 1",
          line = "f4g6 h7g6 a6g6 g8f8 g6g7" },
  { id = "e8", name = "BACK DOOR", n = 3, fen = "6k1/5rpp/4Qp2/3N4/8/8/1K6/8 w - - 0 1",
          line = "e6e8 f7f8 d5e7 g8h8 e8f8" },
  { id = "c8", name = "ROOK AND BISHOP", n = 3, fen = "6k1/2R2ppp/4nB2/8/3Q4/6P1/2K5/8 w - - 0 1",
          line = "c7c8 e6f8 c8f8 g8f8 d4d8" },
  { id = "d7", name = "PINNED QUEEN", n = 3, fen = "7k/3qRBpp/6p1/8/8/2P3P1/1P6/4K3 w - - 0 1",
          line = "e7d7 h7h6 f7g6 h8g8 d7d8" },
  { id = "a8", name = "LONG FILE", n = 3, fen = "6k1/5ppp/1Q6/2b5/8/7P/R7/7K w - - 0 1",
          line = "a2a8 c5f8 a8f8 g8f8 b6d8" },
  { id = "h7", name = "FAR CORNER", n = 3, fen = "2k5/ppp5/8/2R5/2p5/N7/2Q5/2K5 w - - 0 1",
          line = "c2h7 c8d8 c5g5 d8e8 g5g8" },
  { id = "reti", name = "RETI 1910", n = 3, fen = "rnb1kb1r/pp3ppp/2p5/4q3/4n3/3Q4/PPPB1PPP/2KR1BNR w kq - 0 9",
          line = "d3d8 e8d8 d2g5 d8e8 d1d8" },
  { id = "immortal", name = "IMMORTAL GAME", n = 3, fen = "r1b1k1nr/p2p1ppp/n2B4/1p1NPN1P/6P1/3P1Q2/P1P1K3/q5b1 w kq - 2 21",
          line = "f5g7 e8d8 f3f6 g8f6 d6e7" },
}
