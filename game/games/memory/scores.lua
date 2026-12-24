-- =========================================================
-- games/memory/scores.lua – i record di MEMORY
-- memory-record.txt (core/levelscores.lua), una riga per chiave:
--   easy-tries, easy-time    da soli: meno tentativi, meno secondi
--   easy-games, easy-wins    contro il computer
-- (e lo stesso per normal e hard)
-- =========================================================
return require("core.levelscores").new("memory-record.txt")
