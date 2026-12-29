-- =========================================================
-- games/words/tiles.lua – come si disegnano caselle e tasti
-- Solo colori del tema (core/theme.lua), uguali in chiaro e scuro:
--   exact    arancione pieno, lettera chiara
--   present  arancio tenue con il bordo arancione
--   absent   grigio (Ui.C.absent: nel tema scuro più chiaro delle vuote)
--   (vuota)  superficie in rilievo con un filo
-- Le lettere sono a matrice di punti (core/dotfont.lua).
-- =========================================================

local Ui  = require("core.ui")
local Theme = require("core.theme")
local Dot = require("core.dotfont")

local M = {}

local function colors(mark)
  local C = Ui.C
  if Theme.classic then
    -- verde e giallo, i colori che tutti conoscono
    if mark == "exact" then local h = Theme.hue("green") return h, Theme.onHue(h), nil end
    if mark == "present" then local h = Theme.hue("yellow") return h, Theme.onHue(h), nil end
  end
  if mark == "exact" then return C.accent, C.stoneLight, nil end
  if mark == "present" then return C.trail, C.ink, C.accent end
  if mark == "absent" then return C.absent, C.ink, nil end
  return C.white, C.ink, C.line
end
M.colors = colors

-- Una casella: x, y = angolo; s = lato; mark = nil per una vuota.
-- squash (0..1) la schiaccia in verticale (la casella che si gira),
-- a = trasparenza, edge = colore del bordo per le caselle vuote
function M.tile(letter, mark, x, y, s, squash, a, edge)
  a = a or 1
  local fill, ink, border = colors(mark)
  if edge and not mark then border = edge end
  local h = s * (squash or 1)
  local ty = y + (s - h) / 2
  love.graphics.setColor(Ui.alpha(fill, a))
  love.graphics.rectangle("fill", x, ty, s, h, 3)
  if border then
    love.graphics.setColor(Ui.alpha(border, a))
    love.graphics.setLineWidth(mark == "present" and 2 or 1)
    love.graphics.rectangle("line", x + 0.5, ty + 0.5, s - 1, h - 1, 3)
    love.graphics.setLineWidth(1)
  end
  if letter and letter ~= "" and h > s * 0.5 then
    local pitch = math.max(2, math.floor(s / 10))
    Dot.drawCentered(letter:upper(), x + s / 2 + pitch * 0.1, y + (s - 7 * pitch) / 2 + pitch * 0.1, pitch, Ui.alpha(ink, a))
  end
end

-- Un tasto della tastiera a schermo
function M.key(label, mark, x, y, w, h, a, pressed)
  a = a or 1
  local fill, ink, border = colors(mark)
  if pressed then fill = Ui.C.line end
  love.graphics.setColor(Ui.alpha(fill, a))
  love.graphics.rectangle("fill", x, y, w, h, 4)
  love.graphics.setColor(Ui.alpha(border or Ui.C.line, a))
  love.graphics.setLineWidth(mark == "present" and 2 or 1)
  love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 4)
  love.graphics.setLineWidth(1)
  if #label == 1 then
    local pitch = h > 60 and 4 or 2          -- tasti grandi sul telefono
    Dot.drawCentered(label, x + w / 2, y + (h - 7 * pitch) / 2, pitch, Ui.alpha(ink, a))
  else
    local Fonts = require("core.fonts")
    local f, k = h > 60 and Fonts.bold or Fonts.tiny, Fonts.scale
    -- nel tema classico ENTER è troppo largo per il tasto: si stringe
    local sx = Theme.classic and math.min(1, (w - 8) / Fonts.width(f, label)) or nil
    if sx then
      love.graphics.setFont(f)
      love.graphics.setColor(Ui.alpha(ink, a))
      love.graphics.print(label, x + (w - Fonts.width(f, label) * sx) / 2, y + h / 2 - 7, 0, sx / k, 1 / k)
    else
      Ui.text(label, x, y + h / 2 - (h > 60 and 10 or 6), Ui.alpha(ink, a), f, "center", w)
    end
  end
end

return M
