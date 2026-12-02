-- =========================================================
-- games/lights/scores.lua – i record di LIGHTS
--   lights-record.txt: una riga per livello finito, "livello pressioni"
--   (il minimo di pressioni con cui l'hai spento). La demo non conta.
-- Il livello dopo l'ultimo finito è sbloccato.
-- =========================================================

return require("core.levelscores").new("lights-record.txt")
