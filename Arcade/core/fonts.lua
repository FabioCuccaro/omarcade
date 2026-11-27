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
-- I gruppi di font già creati, uno per ogni scala usata
local cache = {}

function M.load(scale)
  cache = {}          -- finestra cambiata: le vecchie scale non servono più
  M.use(scale)
end

-- ---------------------------------------------------------
-- Usa i font per questa scala (li crea solo la prima volta).
-- Serve a chi ingrandisce una parte dello schermo, come il
-- launcher: prima di disegnarla chiama M.use(scala * zoom),
-- dopo torna a M.use(scala).
-- ---------------------------------------------------------
function M.use(scale)
  M.scale = scale or 1
  local key = math.floor(M.scale * 100 + 0.5)
  if not cache[key] then
    local function font(file, size)
      return love.graphics.newFont(file, math.max(1, math.floor(size * M.scale + 0.5)))
    end
    cache[key] = {
      tiny   = font(REGULAR, 12),
      small  = font(REGULAR, 15),
      medium = font(REGULAR, 18),
      bold   = font(BOLD, 18),
    }
  end
  local set = cache[key]
  M.tiny, M.small, M.medium, M.bold = set.tiny, set.small, set.medium, set.bold
end

-- ---------------------------------------------------------
-- Larghezza di un testo in coordinate "virtuali" (960x540).
-- Usare questa al posto di font:getWidth().
-- ---------------------------------------------------------
function M.width(font, text)
  return font:getWidth(text) / M.scale
end

return M
