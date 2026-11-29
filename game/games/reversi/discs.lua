-- =========================================================
-- games/reversi/discs.lua – come si disegna un disco di Reversi
-- Regola di stile: niente colori diversi per i due giocatori, ma
-- TONO e SEGNO (come le pedine di Checkers e i dischi di Connect 4):
--   DARK  disco nero pieno, con un anello chiaro appena visibile
--   LIGHT disco bianco con un anello grigio scuro spesso
-- Un disco che si GIRA si stringe in orizzontale (come una moneta
-- vista di taglio) e a metà giro cambia faccia.
-- =========================================================

local Ui = require("core.ui")

local M = {}

M.DARK_GREY = Ui.C.stoneRing   -- lo stesso grigio scuro di Checkers e Connect 4

-- ---------------------------------------------------------
-- side  = 1 (DARK) o -1 (LIGHT)
-- r     = raggio; alpha = trasparenza (fantasma, dissolvenze)
-- sx    = 0..1 larghezza (1 = disco pieno, 0 = di taglio)
-- lift  = 0..1 quanto è "sollevato" mentre si gira (ombra più larga)
-- =========================================================
function M.draw(side, cx, cy, r, alpha, sx, lift)
  alpha, sx, lift = alpha or 1, sx or 1, lift or 0
  local rx = math.max(0.6, r * sx)
  local up = lift * r * 0.25

  love.graphics.setColor(0, 0, 0, (0.12 + lift * 0.06) * alpha)
  love.graphics.ellipse("fill", cx, cy + 2 + up * 0.3, rx + lift * 1.5, r + lift * 1.5, 40)
  cy = cy - up

  if side > 0 then
    love.graphics.setColor(Ui.alpha(Ui.C.stoneDark, alpha))
    love.graphics.ellipse("fill", cx, cy, rx, r, 40)
    love.graphics.setColor(Ui.alpha(Ui.C.stoneEdge, Ui.C.stoneEdge[4] * alpha))
    love.graphics.setLineWidth(1)
    love.graphics.ellipse("line", cx, cy, rx, r, 40)
    love.graphics.setColor(1, 1, 1, 0.14 * alpha)
    love.graphics.setLineWidth(1.5)
    love.graphics.ellipse("line", cx, cy, rx * 0.66, r * 0.66, 40)
  else
    love.graphics.setColor(Ui.alpha(Ui.C.stoneLight, alpha))
    love.graphics.ellipse("fill", cx, cy, rx, r, 40)
    local lw = math.max(2, r * 0.26)
    love.graphics.setColor(M.DARK_GREY[1], M.DARK_GREY[2], M.DARK_GREY[3], alpha)
    love.graphics.setLineWidth(math.max(1, lw * sx))
    love.graphics.ellipse("line", cx, cy, math.max(0.5, rx - lw * sx / 2), r - lw / 2, 40)
  end
  love.graphics.setLineWidth(1)
end

return M
