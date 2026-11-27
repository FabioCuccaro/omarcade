-- =========================================================
-- fonts.lua
-- Scopo: creare i font UNA volta sola e riusarli.
-- Creare un font dentro love.draw() ogni frame consuma memoria!
--
-- Usiamo JetBrains Mono (monospace, licenza libera, vedi
-- assets/fonts/LICENSE-JetBrainsMono.txt): ogni carattere è largo
-- uguale, quindi colonne e numeri restano allineati come su un display.
-- I titoli grandi invece sono a punti (dotfont.lua).
--
-- Scala: il gioco è disegnato su una tela "virtuale" di 960x540 che
-- viene ingrandita per riempire la finestra. Un font ingrandito
-- diventerebbe sfocato, quindi lo RICREIAMO alla dimensione vera
-- (size * scala) e poi lo disegniamo rimpicciolito di 1/scala:
-- occupa lo stesso spazio ma resta nitido.
-- =========================================================

local M = {}

local REGULAR = "assets/fonts/JetBrainsMono-Regular.ttf"
local BOLD    = "assets/fonts/JetBrainsMono-Bold.ttf"

-- Scala attuale (1 = finestra 960x540)
M.scale = 1

-- ---------------------------------------------------------
-- Da chiamare in love.load() e ogni volta che la finestra cambia.
-- ---------------------------------------------------------
function M.load(scale)
  M.scale = scale or 1
  local function font(file, size)
    return love.graphics.newFont(file, math.max(1, math.floor(size * M.scale + 0.5)))
  end
  M.tiny   = font(REGULAR, 12)
  M.small  = font(REGULAR, 15)
  M.medium = font(REGULAR, 18)
  M.bold   = font(BOLD, 18)
end

-- ---------------------------------------------------------
-- Larghezza di un testo in coordinate "virtuali" (960x540).
-- Usare questa al posto di font:getWidth().
-- ---------------------------------------------------------
function M.width(font, text)
  return font:getWidth(text) / M.scale
end

return M
