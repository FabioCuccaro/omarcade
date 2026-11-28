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
-- Cache per DIMENSIONE IN PIXEL, non per scala.
-- Mentre trascini il bordo della finestra la scala cambia a ogni
-- frame: prima ogni volta si buttavano tutti i font e se ne
-- creavano 4 nuovi (rileggendo il file .ttf), e il ridimensionamento
-- scattava. Ora un font di N pixel si crea una volta sola e resta:
-- scale vicine usano gli stessi font, e i file .ttf si leggono una
-- volta sola all'avvio.
-- ---------------------------------------------------------
local data = {}       -- contenuto dei file .ttf, letto una volta
local bySize = {}     -- bySize["file|pixel"] = font
local count = 0

local function font(file, size)
  local px = math.max(1, math.floor(size * M.scale + 0.5))
  local key = file .. "|" .. px
  local f = bySize[key]
  if not f then
    if count > 120 then bySize, count = {}, 0 end   -- tetto alla memoria
    data[file] = data[file] or love.filesystem.newFileData(file)
    f = love.graphics.newFont(data[file], px)
    bySize[key] = f
    count = count + 1
  end
  return f
end

-- Da chiamare in love.load() e ogni volta che la finestra cambia.
function M.load(scale)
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
