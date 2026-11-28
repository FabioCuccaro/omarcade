-- =========================================================
-- games/breakout/bricks.lua – come si disegnano mattoni e capsule
-- Regola di stile: niente arcobaleno. I mattoni si riconoscono dal
-- TONO (più scuro = più duro) e da un SEGNO:
--   1  bianco con il bordo grigio
--   2  grigio chiaro;   3  quasi nero
--   P  arancione, con un punto bianco: lascia cadere un bonus
--   #  acciaio: grigio medio a righe oblique, non si rompe
-- Un mattone già colpito schiarisce e mostra i colpi che restano
-- come puntini.
-- =========================================================

local Ui    = require("core.ui")
local Fonts = require("core.fonts")

local M = {}

M.DARK_GREY = { 0.330, 0.330, 0.322, 1 }   -- lo stesso di Quatris, Checkers e Reversi
M.LIGHT_GREY = { 0.800, 0.800, 0.784, 1 }  -- quello delle caselle di core/boardview.lua

-- Il tono di un mattone da "hp" colpi rimasti
local TONES = { [1] = Ui.C.white, [2] = M.LIGHT_GREY, [3] = Ui.C.ink }

-- ---------------------------------------------------------
-- kind = 1, 2, 3, "P", "#";  hp = colpi rimasti (se nil: pieno)
-- flash = 0..1 lampo bianco appena colpito
-- =========================================================
function M.draw(kind, x, y, w, h, hp, flash, alpha)
  alpha = alpha or 1
  local r = math.min(2, h * 0.2)
  if kind == "P" then
    love.graphics.setColor(Ui.alpha(Ui.C.accent, alpha))
    love.graphics.rectangle("fill", x, y, w, h, r)
    love.graphics.setColor(Ui.alpha(Ui.C.white, alpha))
    love.graphics.circle("fill", x + w / 2, y + h / 2, math.max(1, h * 0.18), 12)
  elseif kind == "#" then
    love.graphics.setColor(Ui.alpha(Ui.C.mid, alpha))
    love.graphics.rectangle("fill", x, y, w, h, r)
    love.graphics.setColor(1, 1, 1, 0.35 * alpha)
    love.graphics.setLineWidth(1)
    for k = -h, w, h * 0.7 do
      local x1, x2 = math.max(x, x + k), math.min(x + w, x + k + h)
      if x2 > x1 then
        love.graphics.line(x1, y + h - (x1 - x - k), x2, y + h - (x2 - x - k))
      end
    end
  else
    local tone = TONES[hp or kind] or Ui.C.white
    love.graphics.setColor(Ui.alpha(tone, alpha))
    love.graphics.rectangle("fill", x, y, w, h, r)
    if (hp or kind) == 1 then
      love.graphics.setColor(Ui.alpha(Ui.C.line, alpha))
      love.graphics.setLineWidth(1)
      love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, r)
    end
    -- già colpito: i colpi che restano, come puntini
    if hp and hp < kind then
      local dark = hp >= 3
      love.graphics.setColor(dark and Ui.alpha(Ui.C.white, 0.7 * alpha) or Ui.alpha(M.DARK_GREY, alpha))
      for k = 1, hp do
        love.graphics.circle("fill", x + w / 2 + (k - (hp + 1) / 2) * 5, y + h / 2, 1.3, 8)
      end
    end
  end
  if flash and flash > 0 then
    love.graphics.setColor(1, 1, 1, 0.8 * flash * alpha)
    love.graphics.rectangle("fill", x, y, w, h, r)
  end
  love.graphics.setLineWidth(1)
end

-- Capsula di un bonus: pillola arancione con la lettera bianca
function M.capsule(kind, cx, cy)
  local w, h = 18, 10
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", cx - w / 2, cy - h / 2, w, h, h / 2)
  Ui.text(kind, cx - w / 2, cy - 7.5, Ui.C.white, Fonts.tiny, "center", w)
end

return M
