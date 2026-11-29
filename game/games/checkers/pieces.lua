-- =========================================================
-- games/checkers/pieces.lua – come si disegna una pedina
-- Regola di stile: niente colori diversi per i due giocatori, ma
-- TONO e SEGNO (come i pezzi di Quatris):
--   DARK  (nere)    disco nero pieno, con un riflesso chiaro
--   LIGHT (bianche) disco bianco con un anello grigio scuro spesso
--   dama (king)     un punto arancione al centro, con un anello
--                   sottile: si vede su tutte e due
-- =========================================================

local Ui = require("core.ui")

local M = {}

M.DARK_GREY = Ui.C.stoneRing   -- lo stesso grigio scuro di Quatris

-- ---------------------------------------------------------
-- v     = valore della casella (1, 2, -1, -2: vedi logic.lua)
-- r     = raggio; alpha = trasparenza (dissolvenze)
-- lift  = 0..1: la pedina "sollevata" (selezionata) sale e fa ombra
-- ---------------------------------------------------------
function M.draw(v, cx, cy, r, alpha, lift)
  alpha, lift = alpha or 1, lift or 0
  local king = v == 2 or v == -2
  local up = lift * r * 0.25

  -- Ombra: con la pedina sollevata si allarga e si sposta
  love.graphics.setColor(0, 0, 0, (0.12 + lift * 0.08) * alpha)
  love.graphics.circle("fill", cx, cy + 2 + up * 0.4, r + lift * 1.5, 40)
  cy = cy - up

  if v > 0 then
    love.graphics.setColor(Ui.alpha(Ui.C.stoneDark, alpha))
    love.graphics.circle("fill", cx, cy, r, 40)
    love.graphics.setColor(Ui.alpha(Ui.C.stoneEdge, Ui.C.stoneEdge[4] * alpha))
    love.graphics.setLineWidth(1)
    love.graphics.circle("line", cx, cy, r, 40)
    love.graphics.setColor(1, 1, 1, 0.14 * alpha)
    love.graphics.setLineWidth(1.5)
    love.graphics.circle("line", cx, cy, r * 0.68, 40)
  else
    love.graphics.setColor(Ui.alpha(Ui.C.stoneLight, alpha))
    love.graphics.circle("fill", cx, cy, r, 40)
    local lw = math.max(2, r * 0.26)
    love.graphics.setColor(M.DARK_GREY[1], M.DARK_GREY[2], M.DARK_GREY[3], alpha)
    love.graphics.setLineWidth(lw)
    love.graphics.circle("line", cx, cy, r - lw / 2, 40)
  end
  love.graphics.setLineWidth(1)

  if king then
    love.graphics.setColor(Ui.alpha(Ui.C.accent, alpha))
    love.graphics.circle("fill", cx, cy, r * 0.3, 24)
    love.graphics.setLineWidth(1.5)
    love.graphics.circle("line", cx, cy, r * 0.5, 24)
    love.graphics.setLineWidth(1)
  end
end

return M
