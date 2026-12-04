-- =========================================================
-- games/blackjack/scores.lua – fiches e record del Blackjack
-- blackjack-record.txt (core/levelscores.lua):
--   bank (le fiches di adesso: si continua la volta dopo), peak (il
--   massimo raggiunto), hands, wins, blackjacks, refills
-- =========================================================
return require("core.levelscores").new("blackjack-record.txt")
