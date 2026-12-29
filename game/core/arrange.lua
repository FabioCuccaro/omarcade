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
-- Sulla tela VERTICALE (telefono dritto, vedi core/layout.lua) è
-- sempre "alto": griglia in cima, larga quasi quanto il display, e
-- le due colonne affiancate sotto, rimpicciolite se non ci stanno
-- (lay.k). Un gioco che usa Arrange per tutto il disegno può quindi
-- mettere portrait = true nei suoi stati senza altro lavoro.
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
-- Margine attorno alla griglia (pixel della tela): sul telefono poco,
-- così le caselle da toccare sono più grandi
function M.pad() return L.PHONE and 6 or 18 end
local pad = M.pad
local MAX_K = 1.25        -- telefono dritto: quanto si ingrandiscono le colonne
local INNER_W = 224       -- le scritte di una colonna larga stanno qui dentro

-- ---------------------------------------------------------
-- board = { x, y, w, h }: il rettangolo della griglia sulla tela
--         (coordinate del display 880x360, come lo disegna il gioco)
-- sideW = larghezza di ogni colonna laterale (la sinistra va da
--         x = 0 a sideW, la destra da 880 - sideW a 880; alte 360)
-- Restituisce una tabella con zoom e spostamenti dei tre pezzi.
-- ---------------------------------------------------------
-- Altezza delle colonne laterali (sono disegnate per la tela 880x360)
M.SIDE_H = 360

-- In verticale: griglia in alto, colonne sotto (vedi sopra)
local function layoutTall(board, sideW, sideH, maxK)
  local fx, fy, fw, fh = Screen.field()
  local px, py = fx - L.FIELD_X, fy - L.FIELD_Y
  local bw, bh = board.w + 2 * pad(), board.h + 2 * pad()
  -- colonne rimpicciolite? Sul telefono anche ingrandite, per leggerle
  -- meglio, ma senza togliere posto alla griglia
  local k = math.min(1, (fw / 2 - 6) / sideW)
  if L.PHONE then
    local free = (fh - bh * math.min(fw / bw, 3)) / (sideH or M.SIDE_H)
    k = math.max(k, math.min(maxK or MAX_K, (fw / 2 - 6) / math.min(sideW, INNER_W), free))
  end
  local colH = (sideH or M.SIDE_H) * k
  local areaH = fh - colH
  local z = math.min(fw / bw, areaH / bh, 3)
  if z < 1 and z > 0.9 then z = 1 end
  local lay = { board = board, zoom = z, mode = "alto", tall = true, k = k }
  lay.bx = px + (fw - board.w * z) / 2
  lay.by = py + (areaH - board.h * z) / 2
  local sy = py + fh - colH
  lay.left  = { x = px + fw / 4 - sideW * k / 2, y = sy, k = k }
  -- la colonna destra è disegnata da x = 880 - sideW: la riportiamo a 0
  lay.right = { x = px + 3 * fw / 4 - sideW * k / 2 - (880 - sideW) * k, y = sy, k = k }
  return lay
end

-- sideH (facoltativo, solo in verticale): quanto sono alte davvero
-- le colonne, se il gioco sotto non disegna tutti i 360 px
-- maxK (facoltativo): quanto si possono ingrandire al massimo
function M.layout(board, sideW, sideH, maxK)
  if Screen.portrait then return layoutTall(board, sideW, sideH, maxK) end
  local W, H = L.FIELD_W, L.FIELD_H
  local fx, fy, fw, fh = Screen.field()
  -- Il display allargato in coordinate del display (0, 0 = angolo
  -- in alto a sinistra della tela 880x360)
  fx, fy = fx - L.FIELD_X, fy - L.FIELD_Y

  local bw, bh = board.w + 2 * pad(), board.h + 2 * pad()
  local function fit(areaW, areaH)
    local z = math.min(areaW / bw, areaH / bh)
    if z < (L.PHONE and 1.02 or 1.1) then z = 1 end     -- poco più grande? meglio la misura originale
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
    local k = lay[part].k
    if k and k ~= 1 then
      love.graphics.scale(k)
      Fonts.use(Screen.scale * k)   -- testo nitido anche rimpicciolito
    end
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

-- =========================================================
-- Schermate "da menu" (lista al centro, disegnate per 880x360):
-- in verticale si spostano e si ingrandiscono come un blocco solo,
-- così la parte centrale (larga contentW) riempie il display stretto.
-- In orizzontale non cambia nulla (solo lo spostamento di sempre).
--   Arrange.pushFrame(480) ... disegno come prima ... Arrange.pop()
--   local x, y = Arrange.toFrame(480, x, y)   -- per mouse e dita
-- =========================================================
local function frame(contentW)
  if not Screen.portrait then return L.FIELD_X, L.FIELD_Y, 1 end
  local fx, fy, fw, fh = Screen.field()
  local k = math.min(1.25, (fw - 24) / contentW, fh / (M.SIDE_H + 40))
  local ox = fx + fw / 2 - 440 * k
  local oy = fy + math.max(0, (fh - M.SIDE_H * k) * 0.4)
  return ox, oy, k
end

function M.pushFrame(contentW)
  local ox, oy, k = frame(contentW)
  love.graphics.push()
  love.graphics.translate(ox, oy)
  if k ~= 1 then
    love.graphics.scale(k)
    Fonts.use(Screen.scale * k)
  end
end

function M.toFrame(contentW, x, y)
  local ox, oy, k = frame(contentW)
  return (x - ox) / k, (y - oy) / k
end

return M
