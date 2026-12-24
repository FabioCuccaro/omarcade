-- =========================================================
-- games/haunt/mazes.lua – le case infestate
-- Tre labirinti disegnati per questo gioco; dopo il terzo si
-- ricomincia dal primo, con i fantasmi più svelti.
--
-- Qui c'è solo la metà SINISTRA (10 colonne): la decima è quella
-- centrale e le altre nove si copiano allo specchio -> 19 x 21.
--   #  muro            .  scintilla       o  batteria
--   _  corridoio vuoto H  stanza dei fantasmi
--   =  la sua porta (sempre in colonna 10, riga 9)
--   P  da dove parti   (sempre in colonna 10)
-- La riga 10 è aperta ai lati: è il passaggio segreto.
-- Per aggiungerne uno: niente vicoli ciechi e tutto collegato
-- (tests/haunt controlla ogni labirinto).
-- =========================================================

local HALF = {
  { name = "THE HALL",
    "##########",
    "#.........",
    "#.##.###.#",
    "#o##.###.#",
    "#.........",
    "#.##.#.###",
    "#....#.###",
    "####.#____",
    "####.#_##=",
    "____.__#HH",
    "####.#_###",
    "####.#____",
    "####.#.###",
    "#.........",
    "#.##.###.#",
    "#o.#.....P",
    "##.#.#.###",
    "#....#....",
    "#.######.#",
    "#.........",
    "##########",
  },
  { name = "THE CELLAR",
    "##########",
    "#...#.....",
    "#.#.#.###.",
    "#.#...#...",
    "#o###.#.##",
    "#.....#.##",
    "#.###.#.##",
    "#.#...____",
    "#.#.##_##=",
    "_.#.##_#HH",
    "#.#.##_###",
    "#.#...____",
    "#...#.###.",
    "###.#.#...",
    "#...#.#.##",
    "#.###.#.##",
    "#.o......P",
    "#.###.##.#",
    "#.###.##.#",
    "#.........",
    "##########",
  },
  { name = "THE ATTIC",
    "##########",
    "#......#..",
    "#.####.#.#",
    "#.#....#.#",
    "#.#.##...#",
    "#...##.###",
    "#o#.##.###",
    "#.....____",
    "###.##_##=",
    "___.##_#HH",
    "###.##_###",
    "#.....____",
    "#.##.#.##.",
    "#.##.#....",
    "#....####.",
    "##.#.....P",
    "#o.#.###.#",
    "#.##.....#",
    "#.######.#",
    "#.........",
    "##########",
  },
}

local M = {}

for i, half in ipairs(HALF) do
  local rows = {}
  for y, line in ipairs(half) do
    rows[y] = line .. line:sub(1, 9):reverse()
  end
  M[i] = { name = half.name, rows = rows }
end

return M
