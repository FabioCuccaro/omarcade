-- =========================================================
-- games/hearts/scores.lua – i record di Hearts
-- hearts-record.txt (core/levelscores.lua): games, wins,
-- best (il punteggio più basso in una partita vinta), moons
-- =========================================================
return require("core.levelscores").new("hearts-record.txt")
