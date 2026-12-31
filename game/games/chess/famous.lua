-- =========================================================
-- games/chess/famous.lua – le partite della DEMO
-- Quattro partite celebri (dominio pubblico: una partita è un fatto,
-- non un'opera), tutte finite con lo scacco matto. tests/chessgame le
-- rigioca mossa per mossa con le regole vere.
-- =========================================================
return {
  { white = "MORPHY", black = "DUKE + COUNT", event = "THE OPERA GAME · PARIS 1858",
    moves = "e4 e5 Nf3 d6 d4 Bg4 dxe5 Bxf3 Qxf3 dxe5 Bc4 Nf6 Qb3 Qe7 Nc3 c6 Bg5 b5 Nxb5 cxb5 " ..
      "Bxb5+ Nbd7 O-O-O Rd8 Rxd7 Rxd7 Rd1 Qe6 Bxd7+ Nxd7 Qb8+ Nxb8 Rd8#" },
  { white = "ANDERSSEN", black = "KIESERITZKY", event = "THE IMMORTAL GAME · LONDON 1851",
    moves = "e4 e5 f4 exf4 Bc4 Qh4+ Kf1 b5 Bxb5 Nf6 Nf3 Qh6 d3 Nh5 Nh4 Qg5 Nf5 c6 g4 Nf6 Rg1 cxb5 " ..
      "h4 Qg6 h5 Qg5 Qf3 Ng8 Bxf4 Qf6 Nc3 Bc5 Nd5 Qxb2 Bd6 Bxg1 e5 Qxa1+ Ke2 Na6 Nxg7+ Kd8 " ..
      "Qf6+ Nxf6 Be7#" },
  { white = "ANDERSSEN", black = "DUFRESNE", event = "THE EVERGREEN GAME · BERLIN 1852",
    moves = "e4 e5 Nf3 Nc6 Bc4 Bc5 b4 Bxb4 c3 Ba5 d4 exd4 O-O d3 Qb3 Qf6 e5 Qg6 Re1 Nge7 Ba3 b5 " ..
      "Qxb5 Rb8 Qa4 Bb6 Nbd2 Bb7 Ne4 Qf5 Bxd3 Qh5 Nf6+ gxf6 exf6 Rg8 Rad1 Qxf3 Rxe7+ Nxe7 " ..
      "Qxd7+ Kxd7 Bf5+ Ke8 Bd7+ Kf8 Bxe7#" },
  { white = "D. BYRNE", black = "FISCHER", event = "GAME OF THE CENTURY · NEW YORK 1956",
    moves = "Nf3 Nf6 c4 g6 Nc3 Bg7 d4 O-O Bf4 d5 Qb3 dxc4 Qxc4 c6 e4 Nbd7 Rd1 Nb6 Qc5 Bg4 Bg5 Na4 " ..
      "Qa3 Nxc3 bxc3 Nxe4 Bxe7 Qb6 Bc4 Nxc3 Bc5 Rfe8+ Kf1 Be6 Bxb6 Bxc4+ Kg1 Ne2+ Kf1 Nxd4+ " ..
      "Kg1 Ne2+ Kf1 Nc3+ Kg1 axb6 Qb4 Ra4 Qxb6 Nxd1 h3 Rxa2 Kh2 Nxf2 Re1 Rxe1 Qd8+ Bf8 Nxe1 " ..
      "Bd5 Nf3 Ne4 Qb8 b5 h4 h5 Ne5 Kg7 Kg1 Bc5+ Kf1 Ng3+ Ke1 Bb4+ Kd1 Bb3+ Kc1 Ne2+ Kb1 " ..
      "Nc3+ Kc1 Rc2#" },
}
