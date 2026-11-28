-- =========================================================
-- core/arrange.lua
-- Scopo: sfruttare il display allargato nei giochi "da tavolo"
-- (Tris, Campo minato, 2048), fatti così:
--
--     [ colonna sinistra ] [  griglia  ] [ colonna destra ]
--
-- I giochi continuano a disegnare come prima, sulla tela 880x360.
-- Questo modulo decide solo DOVE spostare i tre pezzi e QUANTO
-- ingrandire la griglia, in uno di due modi:
--
--   "largo": colonne ai bordi, griglia ingrandita nel mezzo
--   "alto":  griglia ingrandita in alto, colonne affiancate sotto
--            (finestre alte e strette)
--
-- Sceglie il modo che dà la griglia più grande. Con una finestra
-- 16:9 lo zoom è 1 e tutto resta dove stava.
--
-- Uso tipico in draw():
--   local lay = Arrange.layout(boardRect, SIDE_W)
--   Arrange.push(lay, "left");  drawLeft();  Arrange.pop()
--   Arrange.push(lay, "board"); drawBoard(); Arrange.pop()
-- e per il mouse: x, y = Arrange.toBoard(lay, x - L.FIELD_X, y - L.FIELD_Y)
-- =========================================================

local L      = require("core.layout")
local Screen = require("core.screen")
local Fonts  = require("core.fonts")

local M = {}

M.MAX_ZOOM = 2     -- oltre, le caselle diventano enormi
M.PAD = 18         -- margine attorno alla griglia (pixel della tela)

-- ---------------------------------------------------------
-- board = { x, y, w, h }: il rettangolo della griglia sulla tela
--         (coordinate del display 880x360, come lo disegna il gioco)
-- sideW = larghezza di ogni colonna laterale (la sinistra va da
--         x = 0 a sideW, la destra da 880 - sideW a 880; alte 360)
-- Restituisce una tabella con zoom e spostamenti dei tre pezzi.
-- ---------------------------------------------------------
function M.layout(board, sideW)
  local W, H = L.FIELD_W, L.FIELD_H
  local fx, fy, fw, fh = Screen.field()
  -- Il display allargato in coordinate del display (0, 0 = angolo
  -- in alto a sinistra della tela 880x360)
  fx, fy = fx - L.FIELD_X, fy - L.FIELD_Y

  local bw, bh = board.w + 2 * M.PAD, board.h + 2 * M.PAD
  local function fit(areaW, areaH)
    local z = math.min(areaW / bw, areaH / bh)
    if z < 1.1 then z = 1 end     -- poco più grande? meglio la misura originale
    return math.min(M.MAX_ZOOM, z)
  end

  -- Modo "largo": colonne ai bordi, centrate in altezza
  local wideArea = fw - 2 * sideW
  local zWide = fit(wideArea, fh)

  -- Modo "alto": colonne in basso, griglia sopra
  local tallH = fh - H
  local zTall = (2 * sideW <= fw and tallH > 0) and fit(fw, tallH) or 0

  local lay = { board = board }
  local areaX, areaY, areaW, areaH
  if zTall > zWide then
    lay.mode, lay.zoom = "alto", zTall
    local sy = fy + fh - H
    -- ogni colonna al centro della sua metà del display
    lay.left  = { x = fx + fw / 4 - sideW / 2, y = sy }
    lay.right = { x = fx + 3 * fw / 4 - sideW / 2 - (W - sideW), y = sy }
    areaX, areaY, areaW, areaH = fx, fy, fw, tallH
  else
    lay.mode, lay.zoom = "largo", zWide
    local sy = fy + (fh - H) / 2
    lay.left  = { x = fx, y = sy }
    lay.right = { x = fx + fw - W, y = sy }
    areaX, areaY, areaW, areaH = fx + sideW, fy, wideArea, fh
  end

  -- Dove finisce l'angolo della griglia: centrata nella sua area
  local z = lay.zoom
  lay.bx = areaX + (areaW - board.w * z) / 2
  lay.by = areaY + (areaH - board.h * z) / 2
  return lay
end

-- ---------------------------------------------------------
-- Inizio del disegno di un pezzo ("board", "left", "right").
-- Va chiamato con l'origine già in L.FIELD_X, L.FIELD_Y.
-- ---------------------------------------------------------
function M.push(lay, part)
  love.graphics.push()
  if part == "board" then
    local b, z = lay.board, lay.zoom
    -- sposta l'angolo della griglia, ingrandisci, e riparti dalle
    -- coordinate di sempre (così il gioco disegna come prima)
    love.graphics.translate(lay.bx, lay.by)
    love.graphics.scale(z)
    love.graphics.translate(-b.x, -b.y)
    Fonts.use(Screen.scale * z)   -- testo nitido anche ingrandito
  else
    love.graphics.translate(lay[part].x, lay[part].y)
  end
end

function M.pop()
  Fonts.use(Screen.scale)
  love.graphics.pop()
end

-- ---------------------------------------------------------
-- Mouse: da coordinate del display (già senza L.FIELD_X/Y) alle
-- coordinate "di sempre" della griglia. Il contrario di push.
-- ---------------------------------------------------------
function M.toBoard(lay, x, y)
  local b, z = lay.board, lay.zoom
  return b.x + (x - lay.bx) / z, b.y + (y - lay.by) / z
end

return M
