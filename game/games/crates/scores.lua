-- =========================================================
-- games/crates/scores.lua – i record di CRATES
--   crates-record.txt: una riga per livello finito, "livello passi"
--   (il minimo di passi con cui l'hai finito). La demo non conta.
-- Il livello dopo l'ultimo finito è sbloccato.
-- =========================================================

return require("core.levelscores").new("crates-record.txt")
