-- =========================================================
-- games/connect4/discs.lua – come si disegna un disco
-- Regola di stile: niente colori diversi per i due giocatori, ma
-- TONO e SEGNO (come le pedine di Checkers):
--   DARK  disco nero pieno, con un anello chiaro appena visibile
--   LIGHT disco bianco con un anello grigio scuro spesso
-- I dischi della fila vincente hanno un anello arancione attorno
-- e un punto arancione al centro (si vede su tutti e due).
-- =========================================================

local Ui = require("core.ui")
local Theme = require("core.theme")

local M = {}

M.DARK_GREY = Ui.C.stoneRing   -- lo stesso grigio scuro di Quatris e Checkers

-- ---------------------------------------------------------
-- side  = 1 (DARK) o -1 (LIGHT)
-- r     = raggio; alpha = trasparenza (dissolvenze, "fantasma")
-- win   = 0..1: il disco fa parte della fila vincente
-- =========================================================
function M.draw(side, cx, cy, r, alpha, win)
  alpha, win = alpha or 1, win or 0

  if side > 0 then
    love.graphics.setColor(Ui.alpha(Ui.C.stoneDark, alpha))
    love.graphics.circle("fill", cx, cy, r, 40)
    love.graphics.setColor(Ui.alpha(Ui.C.stoneEdge, Ui.C.stoneEdge[4] * alpha))
    love.graphics.setLineWidth(1)
    love.graphics.circle("line", cx, cy, r, 40)
    love.graphics.setColor(1, 1, 1, 0.14 * alpha)
    love.graphics.setLineWidth(1.5)
    love.graphics.circle("line", cx, cy, r * 0.66, 40)
  else
    love.graphics.setColor(Ui.alpha(Ui.C.stoneLight, alpha))
    love.graphics.circle("fill", cx, cy, r, 40)
    local lw = math.max(2, r * 0.26)
    love.graphics.setColor(M.DARK_GREY[1], M.DARK_GREY[2], M.DARK_GREY[3], alpha)
    love.graphics.setLineWidth(lw)
    love.graphics.circle("line", cx, cy, r - lw / 2, 40)
  end

  if win > 0 then
    love.graphics.setColor(Ui.alpha(Ui.C.accent, alpha * win))
    love.graphics.circle("fill", cx, cy, r * 0.3, 24)
    love.graphics.setLineWidth(3)
    love.graphics.circle("line", cx, cy, r + 3, 40)
  end
  love.graphics.setLineWidth(1)
end

-- Il "buco" vuoto della griglia: un cerchio chiaro, con il bordo
function M.hole(cx, cy, r)
  -- tema scuro: il buco è grigio, se no la pedina DARK ci sparisce dentro
  love.graphics.setColor(Theme.dark and Ui.C.white or Ui.C.panel)
  love.graphics.circle("fill", cx, cy, r, 40)
  love.graphics.setColor(Ui.C.line)
  love.graphics.setLineWidth(1)
  love.graphics.circle("line", cx, cy, r, 40)
end

return M
