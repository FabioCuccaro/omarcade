-- =========================================================
-- dotfont.lua
-- Scopo: scrivere testo a "matrice di punti" 5x7, come i display
-- dei piccoli sintetizzatori. Niente file: ogni lettera è disegnata
-- qui sotto con "#" (punto acceso) e " " (punto spento).
--
-- I punti spenti si possono disegnare molto chiari ("ghost"):
-- è l'effetto dei display LCD veri, dove vedi la griglia anche spenta.
-- =========================================================

local Theme = require("core.theme")
local Fonts = require("core.fonts")

local M = {}

local GLYPHS = {
  ["0"] = {" ### ", "#   #", "#  ##", "# # #", "##  #", "#   #", " ### "},
  ["1"] = {"  #  ", " ##  ", "  #  ", "  #  ", "  #  ", "  #  ", " ### "},
  ["2"] = {" ### ", "#   #", "    #", "   # ", "  #  ", " #   ", "#####"},
  ["3"] = {"#####", "   # ", "  #  ", "   # ", "    #", "#   #", " ### "},
  ["4"] = {"   # ", "  ## ", " # # ", "#  # ", "#####", "   # ", "   # "},
  ["5"] = {"#####", "#    ", "#### ", "    #", "    #", "#   #", " ### "},
  ["6"] = {"  ## ", " #   ", "#    ", "#### ", "#   #", "#   #", " ### "},
  ["7"] = {"#####", "    #", "   # ", "  #  ", " #   ", " #   ", " #   "},
  ["8"] = {" ### ", "#   #", "#   #", " ### ", "#   #", "#   #", " ### "},
  ["9"] = {" ### ", "#   #", "#   #", " ####", "    #", "   # ", " ##  "},
  A = {" ### ", "#   #", "#   #", "#####", "#   #", "#   #", "#   #"},
  B = {"#### ", "#   #", "#   #", "#### ", "#   #", "#   #", "#### "},
  C = {" ### ", "#   #", "#    ", "#    ", "#    ", "#   #", " ### "},
  D = {"#### ", "#   #", "#   #", "#   #", "#   #", "#   #", "#### "},
  E = {"#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#####"},
  F = {"#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#    "},
  G = {" ### ", "#   #", "#    ", "# ###", "#   #", "#   #", " ####"},
  H = {"#   #", "#   #", "#   #", "#####", "#   #", "#   #", "#   #"},
  I = {" ### ", "  #  ", "  #  ", "  #  ", "  #  ", "  #  ", " ### "},
  J = {"  ###", "   # ", "   # ", "   # ", "   # ", "#  # ", " ##  "},
  K = {"#   #", "#  # ", "# #  ", "##   ", "# #  ", "#  # ", "#   #"},
  L = {"#    ", "#    ", "#    ", "#    ", "#    ", "#    ", "#####"},
  M = {"#   #", "## ##", "# # #", "# # #", "#   #", "#   #", "#   #"},
  N = {"#   #", "#   #", "##  #", "# # #", "#  ##", "#   #", "#   #"},
  O = {" ### ", "#   #", "#   #", "#   #", "#   #", "#   #", " ### "},
  P = {"#### ", "#   #", "#   #", "#### ", "#    ", "#    ", "#    "},
  Q = {" ### ", "#   #", "#   #", "#   #", "# # #", "#  # ", " ## #"},
  R = {"#### ", "#   #", "#   #", "#### ", "# #  ", "#  # ", "#   #"},
  S = {" ####", "#    ", "#    ", " ### ", "    #", "    #", "#### "},
  T = {"#####", "  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "  #  "},
  U = {"#   #", "#   #", "#   #", "#   #", "#   #", "#   #", " ### "},
  V = {"#   #", "#   #", "#   #", "#   #", "#   #", " # # ", "  #  "},
  W = {"#   #", "#   #", "#   #", "# # #", "# # #", "# # #", " # # "},
  X = {"#   #", "#   #", " # # ", "  #  ", " # # ", "#   #", "#   #"},
  Y = {"#   #", "#   #", " # # ", "  #  ", "  #  ", "  #  ", "  #  "},
  Z = {"#####", "    #", "   # ", "  #  ", " #   ", "#    ", "#####"},
  ["!"] = {"  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "     ", "  #  "},
  ["-"] = {"     ", "     ", "     ", " ### ", "     ", "     ", "     "},
  [":"] = {"     ", "  #  ", "     ", "     ", "     ", "  #  ", "     "},
  ["."] = {"     ", "     ", "     ", "     ", "     ", "     ", "  #  "},
}
local BLANK = {"     ", "     ", "     ", "     ", "     ", "     ", "     "}

-- Una lettera occupa 5 colonne + 1 di spazio
local COLS, ROWS = 6, 7

-- ---------------------------------------------------------
-- Larghezza in pixel di un testo, dato il passo tra i punti.
-- ---------------------------------------------------------
-- Tema classico: lo stesso testo con un font liscio, alto uguale
-- (7 punti = altezza delle maiuscole) e mai più largo dei punti.
local CAP = 0.727                      -- altezza delle maiuscole di Inter
local function smooth(text, pitch)
  local size = ROWS * pitch / CAP
  local f = Fonts.title(size)
  local w = Fonts.width(f, text)
  local max = (#text * COLS - 1) * pitch
  return f, math.min(w, max), w > max and max / w or 1, size
end

function M.width(text, pitch)
  if Theme.classic then
    local _, w = smooth(string.upper(text), pitch)
    return w
  end
  return (#text * COLS - 1) * pitch
end

function M.height(pitch)
  return ROWS * pitch
end

-- ---------------------------------------------------------
-- Disegna il testo.
--   x, y  = angolo in alto a sinistra
--   pitch = distanza tra un punto e l'altro (pixel)
--   on    = colore dei punti accesi {r, g, b, a}
--   ghost = (opzionale) colore dei punti spenti
-- ---------------------------------------------------------
function M.draw(text, x, y, pitch, on, ghost)
  text = string.upper(text)
  if Theme.classic then
    local f, _, sx = smooth(text, pitch)
    local k = Fonts.scale
    love.graphics.setFont(f)
    love.graphics.setColor(on)
    -- la riga di base sta in fondo ai 7 punti
    love.graphics.print(text, x, y + ROWS * pitch - f:getAscent() / k, 0, sx / k, 1 / k)
    return
  end
  local size = math.max(1, math.floor(pitch * 0.8 + 0.5))  -- il punto è più piccolo del passo

  for i = 1, #text do
    local glyph = GLYPHS[text:sub(i, i)] or BLANK
    local gx = x + (i - 1) * COLS * pitch
    for row = 1, ROWS do
      local line = glyph[row]
      for col = 1, 5 do
        local lit = line:sub(col, col) == "#"
        local color = lit and on or ghost
        if color then
          love.graphics.setColor(color)
          love.graphics.rectangle("fill",
            gx + (col - 1) * pitch, y + (row - 1) * pitch, size, size, size * 0.25)
        end
      end
    end
  end
end

-- ---------------------------------------------------------
-- Come draw(), ma centrato orizzontalmente su cx.
-- ---------------------------------------------------------
function M.drawCentered(text, cx, y, pitch, on, ghost)
  M.draw(text, math.floor(cx - M.width(text, pitch) / 2), y, pitch, on, ghost)
end

return M
