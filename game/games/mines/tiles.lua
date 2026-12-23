-- =========================================================
-- games/mines/tiles.lua – come si disegnano le caselle
-- Usato dalla partita, dal menu e dall'icona del launcher
-- (come marks.lua per il Tris).
--
-- Stile: le caselle chiuse sono "tasti" bianchi in rilievo,
-- quelle aperte sono incavate nel display. I numeri sono a
-- matrice di punti, le mine nere, le bandierine arancioni.
-- =========================================================

local Ui  = require("core.ui")
local Theme = require("core.theme")
local Dot = require("core.dotfont")

local M = {}

-- ---------------------------------------------------------
-- Casella chiusa: un tasto bianco con un'ombra sotto.
-- ---------------------------------------------------------
function M.closed(x, y, s, highlight)
  love.graphics.setColor(0, 0, 0, 0.10)
  love.graphics.rectangle("fill", x + 1, y + 2, s - 2, s - 2, 2)
  love.graphics.setColor(highlight and Ui.C.panel or Ui.C.white)
  love.graphics.rectangle("fill", x + 1, y + 1, s - 2, s - 2, 2)
  love.graphics.setColor(Ui.C.line)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", x + 1.5, y + 1.5, s - 3, s - 3, 2)
end

-- Colore delle caselle aperte: un grigio appena più scuro del display
local OPEN = Ui.C.sunken

-- ---------------------------------------------------------
-- Casella aperta: un riquadro grigio chiarissimo, più piccolo,
-- così tra le caselle si vede una griglia sottile.
-- color = (opzionale) per la mina esplosa (arancione)
-- ---------------------------------------------------------
function M.open(x, y, s, color)
  love.graphics.setColor(color or OPEN)
  love.graphics.rectangle("fill", x + 1, y + 1, s - 2, s - 2, 1)
end

-- ---------------------------------------------------------
-- Numero a punti, centrato nella casella.
-- 1 grigio, 2 nero, da 3 in su arancione: più è alto, più "scotta".
-- ---------------------------------------------------------
function M.number(n, x, y, s)
  local pitch = math.max(1, math.floor(s / 9))
  local color = (n == 1 and Ui.C.mid) or (n == 2 and Ui.C.ink) or Ui.C.accent
  if Theme.classic then
    -- i colori di sempre: 1 blu, 2 verde, 3 rosso, 4 viola...
    local names = { "blue", "green", "red", "purple", "orange", "teal" }
    color = names[n] and Theme.hue(names[n]) or Ui.C.ink
  end
  local text = tostring(n)
  local w, h = Dot.width(text, pitch), Dot.height(pitch)
  Dot.draw(text, math.floor(x + (s - w) / 2 + 0.5), math.floor(y + (s - h) / 2 + 0.5), pitch, color)
end

-- ---------------------------------------------------------
-- Mina: un cerchio nero con quattro "punte" e un riflesso.
-- ---------------------------------------------------------
function M.mine(x, y, s, color)
  local cx, cy, r = x + s / 2, y + s / 2, s * 0.2
  love.graphics.setColor(color or Ui.C.ink)
  love.graphics.setLineWidth(math.max(1, s / 14))
  for k = 0, 3 do
    local a = k * math.pi / 4
    local dx, dy = math.cos(a) * r * 1.6, math.sin(a) * r * 1.6
    love.graphics.line(cx - dx, cy - dy, cx + dx, cy + dy)
  end
  love.graphics.circle("fill", cx, cy, r, 24)
  love.graphics.setColor(Ui.alpha(Ui.C.sheen, 0.7))
  love.graphics.circle("fill", cx - r * 0.35, cy - r * 0.35, r * 0.3, 12)
  love.graphics.setLineWidth(1)
end

-- ---------------------------------------------------------
-- Bandierina: asta nera e triangolo arancione.
-- progress da 0 a 1: la bandiera "sale" sull'asta.
-- ---------------------------------------------------------
function M.flag(x, y, s, progress, alpha)
  progress = progress or 1
  alpha = alpha or 1
  local px = x + s * 0.38                   -- posizione dell'asta
  local top, bottom = y + s * 0.22, y + s * 0.78
  love.graphics.setColor(Ui.alpha(Ui.C.ink, alpha))
  love.graphics.setLineWidth(math.max(1, s / 16))
  love.graphics.line(px, top, px, bottom)
  love.graphics.line(px - s * 0.12, bottom, px + s * 0.18, bottom)

  -- Il triangolo parte dal basso e sale fino in cima
  local fy = bottom - (bottom - top) * progress
  local fh = s * 0.24
  love.graphics.setColor(Ui.alpha(Ui.C.accent, alpha))
  love.graphics.polygon("fill", px, fy, px + s * 0.34, fy + fh / 2, px, fy + fh)
  love.graphics.setLineWidth(1)
end

-- Bandierina sbagliata (a fine partita): sbiadita e barrata
function M.wrongFlag(x, y, s)
  M.flag(x, y, s, 1, 0.3)
  love.graphics.setColor(Ui.C.accent)
  love.graphics.setLineWidth(math.max(1.5, s / 10))
  local m = s * 0.25
  love.graphics.line(x + m, y + m, x + s - m, y + s - m)
  love.graphics.line(x + s - m, y + m, x + m, y + s - m)
  love.graphics.setLineWidth(1)
end

return M
