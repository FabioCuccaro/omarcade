-- =========================================================
-- games/swarm/scores.lua – i record di SWARM
-- swarm-record.txt (core/levelscores.lua), una riga per chiave:
--   garden-games, garden-wins, garden-wave (ondata più lontana),
--   garden-stars (0-3)          e lo stesso per crossing e gates
-- =========================================================
return require("core.levelscores").new("swarm-record.txt")
