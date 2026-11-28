-- =========================================================
-- games/2048/tiles.lua – come si disegnano le tessere
-- Usato dalla partita, dal menu e dall'icona del launcher.
--
-- Stile: solo i colori della piattaforma (grigi, arancioni, nero),
-- ma ALTERNATI: due valori vicini non hanno mai colori simili,
-- così 8 e 16 si distinguono a colpo d'occhio. Il 2048 è nero
-- con il numero arancione: la tessera "speciale".
-- I numeri sono a matrice di punti, come sul display.
-- =========================================================

local Ui  = require("core.ui")
local Dot = require("core.dotfont")

local M = {}

-- valore -> { colore della tessera, colore del numero }
-- (colori in 0..1; accanto il valore esadecimale, comodo da cercare)
local INK, WHITE, ORANGE = Ui.C.ink, Ui.C.white, Ui.C.accent
local COLORS = {
  [2]    = { Ui.C.white,               INK },     -- bianco
  [4]    = { {0.880, 0.880, 0.865, 1}, INK },     -- #E0E0DD grigio chiaro
  [8]    = { Ui.C.mid,                 WHITE },   -- #8F8F8B grigio
  [16]   = { {1.000, 0.800, 0.680, 1}, INK },     -- #FFCCAD arancio chiaro
  [32]   = { ORANGE,                   WHITE },   -- #FF5D17 arancione
  [64]   = { INK,                      WHITE },   -- #1C1C1C nero
  [128]  = { {0.360, 0.360, 0.350, 1}, WHITE },   -- #5C5C59 grigio scuro
  [256]  = { {1.000, 0.620, 0.420, 1}, INK },     -- #FF9E6B arancio medio
  [512]  = { {0.780, 0.270, 0.050, 1}, WHITE },   -- #C7450D arancio bruciato
  [1024] = { {0.360, 0.360, 0.350, 1}, ORANGE },  -- grigio scuro, numero arancione
  [2048] = { INK,                      ORANGE },  -- nero, numero arancione
}
-- Oltre il 2048: arancione con il numero nero
local BEYOND = { ORANGE, INK }

function M.colors(value)
  local c = COLORS[value] or BEYOND
  return c[1], c[2]
end

-- Colore delle caselle vuote: un grigio appena più scuro del display
local EMPTY = { 0.905, 0.905, 0.890, 1 }

-- ---------------------------------------------------------
-- Casella vuota: un incavo grigio chiarissimo.
-- ---------------------------------------------------------
function M.empty(x, y, s)
  love.graphics.setColor(EMPTY)
  love.graphics.rectangle("fill", x, y, s, s, 3)
end

-- ---------------------------------------------------------
-- Una tessera.
--   x, y, s = angolo e lato
--   value   = 2, 4, 8...
--   scale   = (opzionale) 1 normale, <1 più piccola, >1 gonfia;
--             la tessera resta centrata nella sua casella
--   alpha   = (opzionale) trasparenza, per le dissolvenze
-- ---------------------------------------------------------
function M.tile(x, y, s, value, scale, alpha)
  scale, alpha = scale or 1, alpha or 1
  local size = s * scale
  local tx, ty = x + (s - size) / 2, y + (s - size) / 2
  local body, ink = M.colors(value)

  -- Ombra sotto, come i tasti del Campo minato
  love.graphics.setColor(0, 0, 0, 0.10 * alpha)
  love.graphics.rectangle("fill", tx, ty + 2, size, size, 3)
  love.graphics.setColor(Ui.alpha(body, alpha))
  love.graphics.rectangle("fill", tx, ty, size, size, 3)
  if value == 2 then
    -- La tessera bianca ha bisogno di un bordo per staccarsi dal display
    love.graphics.setColor(Ui.alpha(Ui.C.line, alpha))
    love.graphics.setLineWidth(1)
    love.graphics.rectangle("line", tx + 0.5, ty + 0.5, size - 1, size - 1, 3)
  end

  -- Il numero: più cifre ha, più piccoli sono i punti
  local text = tostring(value)
  local cols = #text * 6 - 1                       -- colonne di punti
  local pitch = math.min(size / 13, (size - 14) / cols)
  pitch = math.max(1, math.floor(pitch))            -- pixel interi: punti regolari
  local w, h = Dot.width(text, pitch), Dot.height(pitch)
  Dot.draw(text, math.floor(tx + (size - w) / 2), math.floor(ty + (size - h) / 2), pitch,
    Ui.alpha(ink, alpha))
end

return M
