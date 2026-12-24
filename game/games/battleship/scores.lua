-- =========================================================
-- games/battleship/scores.lua – i record di BATTLESHIP
-- battleship-record.txt (core/levelscores.lua), una riga per chiave:
--   easy-games, easy-wins, easy-shots (meno colpi in una vittoria)
-- (e lo stesso per medium e hard)
-- =========================================================
return require("core.levelscores").new("battleship-record.txt")
