-- =========================================================
-- games/holdem/scores.lua – i record di Hold'em
-- holdem-record.txt (core/levelscores.lua), per ogni livello
-- (easy, normal, pro):
--   -games tornei finiti, -wins vinti, -second secondi posti,
--   -hands mani giocate, -pot il piatto più grande vinto
-- =========================================================
return require("core.levelscores").new("holdem-record.txt")
