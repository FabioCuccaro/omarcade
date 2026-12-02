-- =========================================================
-- games/slide/scores.lua – i record di SLIDE
--   slide-record.txt
--     4x4-moves 112
--     4x4-time 1534      (decimi di secondo: 153,4 s)
--     4x4-solved 7
-- Per ogni misura: meno mosse, tempo migliore, partite risolte.
-- La demo non conta.
-- =========================================================

local Rec = require("core.levelscores").new("slide-record.txt")

function Rec.solvedCount(n) return Rec.best[n .. "x" .. n .. "-solved"] or 0 end

-- Una partita risolta: aggiorna i tre record, restituisce true se
-- mosse o tempo sono un record
function Rec.finish(n, moves, tenths)
  local k = n .. "x" .. n
  local a = Rec.submit(k .. "-moves", moves)
  local b = Rec.submit(k .. "-time", tenths)
  Rec.set(k .. "-solved", Rec.solvedCount(n) + 1)
  return a or b
end

return Rec
