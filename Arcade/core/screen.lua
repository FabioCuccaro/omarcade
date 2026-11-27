-- =========================================================
-- core/screen.lua
-- Scopo: far stare la tela virtuale (960x540) in qualsiasi finestra.
--
-- Idea: scala = min(larghezza / 960, altezza / 540).
-- Così la tela si ingrandisce il più possibile SENZA deformarsi
-- (resta 16:9); lo spazio che avanza resta del colore del corpo.
-- Serve anche al contrario: il mouse dà coordinate della finestra,
-- toVirtual() le riporta sulla tela (utile per cliccare nel Tris).
-- =========================================================

local L     = require("core.layout")
local Fonts = require("core.fonts")

local M = { scale = 1, ox = 0, oy = 0 }

-- ---------------------------------------------------------
-- Ricalcola scala e margini. Da chiamare all'avvio e in love.resize.
-- ---------------------------------------------------------
function M.update()
  local w, h = love.graphics.getDimensions()
  M.scale = math.min(w / L.WIDTH, h / L.HEIGHT)
  M.ox = math.floor((w - L.WIDTH * M.scale) / 2)
  M.oy = math.floor((h - L.HEIGHT * M.scale) / 2)
  -- I font si ricreano alla nuova dimensione, così restano nitidi
  Fonts.load(M.scale)
end

-- ---------------------------------------------------------
-- All'avvio: finestra grande circa l'80% dello schermo, in 16:9.
-- Così su un monitor grande il gioco non è un francobollo.
-- ---------------------------------------------------------
function M.fitToDesktop()
  local dw, dh = love.window.getDesktopDimensions()
  local k = math.min(dw * 0.8 / L.WIDTH, dh * 0.8 / L.HEIGHT)
  if k > 1 then
    local w, h = math.floor(L.WIDTH * k), math.floor(L.HEIGHT * k)
    local _, _, flags = love.window.getMode()
    love.window.updateMode(w, h, flags)
    love.window.setPosition(math.floor((dw - w) / 2), math.floor((dh - h) / 2), flags.display)
  end
end

-- ---------------------------------------------------------
-- Inizio e fine del disegno "in coordinate virtuali".
-- ---------------------------------------------------------
function M.push()
  love.graphics.push()
  love.graphics.translate(M.ox, M.oy)
  love.graphics.scale(M.scale)
end

function M.pop()
  love.graphics.pop()
end

-- ---------------------------------------------------------
-- Da coordinate della finestra a coordinate della tela.
-- ---------------------------------------------------------
function M.toVirtual(x, y)
  return (x - M.ox) / M.scale, (y - M.oy) / M.scale
end

-- Posizione del mouse già sulla tela
function M.mouse()
  return M.toVirtual(love.mouse.getPosition())
end

return M
