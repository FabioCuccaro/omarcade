-- =========================================================
-- games/invaders/sprites.lua – i disegni a punti di Invaders
-- Ogni sprite è una lista di righe: "#" = punto acceso. Due fotogrammi
-- per gli alieni (le zampe si muovono a ogni passo della marcia).
-- Si disegnano a punti da 2 px, un po' staccati, come il display.
-- Solo colori del tema: alieni "ink", nave misteriosa e colpi arancioni.
-- =========================================================

local Ui = require("core.ui")

local M = {}

M.ALIENS = {
  [1] = {
    { " ###### ", "########", "## ## ##", "########", " #    # ", "#      #" },
    { " ###### ", "########", "## ## ##", "########", "  #  #  ", " # ## # " },
  },
  [2] = {
    { "  #  #  ", " ###### ", "## ## ##", "########", "# #  # #", "  #  #  " },
    { "  #  #  ", "# #### #", "## ## ##", "########", "  #  #  ", " #    # " },
  },
  [3] = {
    { "   ##   ", "  ####  ", " ##  ## ", " ###### ", "  #  #  ", " #    # " },
    { "   ##   ", "  ####  ", " ##  ## ", " ###### ", " # ## # ", "#      #" },
  },
}
M.BOOM   = { "# #  # #", " #    # ", "#  ##  #", " #    # ", "# #  # #", "        " }
M.UFO    = { "   ######   ", " ########## ", "# ## ## ## #", "############", "  ##    ##  " }
M.PLAYER = { "    #    ", "   ###   ", " ####### ", "#########", "#########" }
M.WRECK  = { " #  #  # ", "   # #   ", " ## # ## ", "# ##### #", "#########" }

-- Disegna uno sprite con l'angolo in alto a sinistra in (x, y)
function M.draw(rows, x, y, color, px, a)
  px = px or 2
  local size = px * 0.85
  love.graphics.setColor(Ui.alpha(color, a or 1))
  for r, line in ipairs(rows) do
    for c = 1, #line do
      if line:byte(c) == 35 then   -- "#"
        love.graphics.rectangle("fill", x + (c - 1) * px, y + (r - 1) * px, size, size)
      end
    end
  end
end

return M
