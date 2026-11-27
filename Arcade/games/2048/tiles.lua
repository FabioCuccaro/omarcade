-- =========================================================
-- games/2048/tiles.lua – come si disegnano le tessere
-- Usato dalla partita, dal menu e dall'icona del launcher.
--
-- Stile: ogni valore ha il SUO colore, come i tasti e le manopole
-- colorate dei piccoli synth. Si parte dal bianco e grigio (2, 4),
-- poi giallo, arancione, rosso, rosa, blu, azzurro, verde, viola.
-- Il 2048 è nero con il numero arancione: la tessera "speciale".
-- I numeri sono a matrice di punti, come sul display.
-- =========================================================

local Ui  = require("core.ui")
local Dot = require("core.dotfont")

local M = {}

-- valore -> { colore della tessera, colore del numero }
-- (colori in 0..1; accanto il valore esadecimale, comodo da cercare)
local INK, WHITE = Ui.C.ink, Ui.C.white
local COLORS = {
  [2]    = { Ui.C.white,               INK },    -- bianco
  [4]    = { {0.880, 0.880, 0.865, 1}, INK },    -- #E0E0DD grigio chiaro
  [8]    = { {1.000, 0.780, 0.180, 1}, INK },    -- #FFC72E giallo
  [16]   = { Ui.C.accent,              WHITE },  -- #FF5D17 arancione
  [32]   = { {0.900, 0.200, 0.180, 1}, WHITE },  -- #E6332E rosso
  [64]   = { {0.940, 0.420, 0.640, 1}, WHITE },  -- #F06BA3 rosa
  [128]  = { {0.180, 0.400, 0.950, 1}, WHITE },  -- #2E66F2 blu
  [256]  = { {0.130, 0.690, 0.800, 1}, WHITE },  -- #21B0CC azzurro
  [512]  = { {0.220, 0.720, 0.420, 1}, WHITE },  -- #38B86B verde
  [1024] = { {0.470, 0.360, 0.950, 1}, WHITE },  -- #785CF2 viola
  [2048] = { Ui.C.ink,                 Ui.C.accent },  -- nero, numero arancione
}
-- Oltre il 2048: nero con il numero bianco
local BEYOND = { Ui.C.ink, WHITE }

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
