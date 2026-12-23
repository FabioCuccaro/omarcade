-- =========================================================
-- games/quatris/tiles.lua – come si disegna una casella
-- Regola di stile della piattaforma: solo grigi, nero, bianco e
-- UN arancione. Quindi i 7 pezzi non si distinguono col colore
-- "arcobaleno" ma con TONO (nero, grigio scuro, grigio, arancio)
-- e SEGNO dentro la casella (pieno, foro, anello):
--
--   I  arancio pieno       (il pezzo che fa i QUATRIS)
--   O  nero pieno
--   T  nero con foro
--   J  nero ad anello
--   S  grigio scuro pieno
--   Z  grigio scuro con foro
--   L  grigio pieno
--
-- Come i led di un display a matrice: ogni casella è un "punto"
-- un po' più piccolo del passo della griglia.
-- =========================================================

local Ui    = require("core.ui")
local Theme = require("core.theme")
local Logic = require("games.quatris.logic")

local M = {}

-- Il grigio scuro è un tono in più tra ink e mid (sempre neutro)
M.DARK = Ui.C.dark

M.STYLE = {
  I = { tone = "accent", mark = "fill" },
  O = { tone = "ink",    mark = "fill" },
  T = { tone = "ink",    mark = "hole" },
  J = { tone = "ink",    mark = "ring" },
  S = { tone = "dark",   mark = "fill" },
  Z = { tone = "dark",   mark = "hole" },
  L = { tone = "mid",    mark = "fill" },
}

-- Nei temi classici ogni pezzo ha il suo colore, pieno e senza segni
local HUES = { I = "teal", O = "yellow", T = "purple", J = "blue", S = "green", Z = "red", L = "orange" }

local function tone(name)
  if name == "dark" then return M.DARK end
  return Ui.C[name]
end

-- ---------------------------------------------------------
-- Una casella del pezzo kind, con angolo in (x, y) e lato size.
-- alpha (opzionale) per le dissolvenze; color forza un colore
-- (es. il grigio della fine partita) mantenendo il segno.
-- ---------------------------------------------------------
function M.cell(x, y, size, kind, alpha, color)
  local st = M.STYLE[kind] or M.STYLE.O
  local c = color or (Theme.classic and Theme.hue(HUES[kind] or "yellow")) or tone(st.tone)
  local a = alpha or 1
  local inset = math.max(1, math.floor(size / 8))
  local d = size - 2 * inset
  local r = math.max(1, size / 8)
  love.graphics.setColor(c[1], c[2], c[3], (c[4] or 1) * a)
  if st.mark == "ring" and not Theme.classic then
    -- anello: bordo spesso e un punto al centro
    local lw = math.max(1.5, size / 6)
    love.graphics.setLineWidth(lw)
    love.graphics.rectangle("line", x + inset + lw / 2, y + inset + lw / 2, d - lw, d - lw, r)
    love.graphics.setLineWidth(1)
    local k = math.max(2, math.floor(size / 5))
    love.graphics.rectangle("fill", x + (size - k) / 2, y + (size - k) / 2, k, k)
  else
    love.graphics.rectangle("fill", x + inset, y + inset, d, d, r)
    if st.mark == "hole" and not Theme.classic then
      local k = math.max(2, math.floor(size / 4))
      local w = Ui.C.panel
      love.graphics.setColor(w[1], w[2], w[3], a)
      love.graphics.rectangle("fill", x + (size - k) / 2, y + (size - k) / 2, k, k)
    end
  end
end

-- ---------------------------------------------------------
-- Il "fantasma": dove cadrà il pezzo. Solo un contorno sottile.
-- ---------------------------------------------------------
function M.ghost(x, y, size, alpha)
  local inset = math.max(1, math.floor(size / 8))
  love.graphics.setColor(Ui.alpha(Ui.C.mid, alpha or 0.7))
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", x + inset + 0.5, y + inset + 0.5, size - 2 * inset - 1, size - 2 * inset - 1, 2)
end

-- ---------------------------------------------------------
-- Un pezzo intero (rotazione 0), centrato nel rettangolo
-- (bx, by, bw, bh), con caselle da size px. Per HOLD, NEXT, menu.
-- ---------------------------------------------------------
function M.piece(kind, bx, by, bw, bh, size, alpha, color)
  local cells = Logic.CELLS[kind][0]
  local minX, maxX, minY, maxY = 9, -9, 9, -9
  for _, c in ipairs(cells) do
    minX, maxX = math.min(minX, c[1]), math.max(maxX, c[1])
    minY, maxY = math.min(minY, c[2]), math.max(maxY, c[2])
  end
  local w, h = (maxX - minX + 1) * size, (maxY - minY + 1) * size
  local ox = math.floor(bx + (bw - w) / 2)
  local oy = math.floor(by + (bh - h) / 2)
  for _, c in ipairs(cells) do
    M.cell(ox + (c[1] - minX) * size, oy + (c[2] - minY) * size, size, kind, alpha, color)
  end
end

return M
