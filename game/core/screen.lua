-- =========================================================
-- core/screen.lua
-- Scopo: far stare la tela (960x540) in qualsiasi finestra
-- e far RIEMPIRE la finestra allo "strumento".
--
-- Idea in due passi:
--   1) scala = min(larghezza / 960, altezza / 540).
--      La tela 960x540 entra tutta e non si deforma: dentro ci
--      sono i giochi, che continuano a disegnare come prima.
--   2) Lo spazio che avanza (sopra/sotto o ai lati) NON resta
--      vuoto: mx e my dicono quanto ne avanza, in pixel della
--      tela, e core/ui.lua ci allarga il display e sposta barra
--      e manopole verso i bordi della finestra.
--   Con una finestra 16:9 mx = my = 0: tutto come prima.
--
-- Serve anche al contrario: il mouse dà coordinate della finestra,
-- toVirtual() le riporta sulla tela (utile per cliccare nel Tris).
--
-- In più ricorda lo schermo intero: se esci a schermo intero,
-- la volta dopo il gioco riparte a schermo intero.
-- =========================================================

local L     = require("core.layout")
local Fonts = require("core.fonts")

local M = { scale = 1, ox = 0, oy = 0, mx = 0, my = 0 }

-- File (nella cartella dei salvataggi) con la scelta dello schermo
local FILE = "arcade-window.txt"

-- ---------------------------------------------------------
-- Ricalcola scala e margini. Da chiamare all'avvio e in love.resize.
-- ---------------------------------------------------------
function M.update()
  local w, h = love.graphics.getDimensions()
  M.scale = math.min(w / L.WIDTH, h / L.HEIGHT)
  -- ox, oy: dove inizia la tela 960x540, in pixel della finestra
  M.ox = math.floor((w - L.WIDTH * M.scale) / 2)
  M.oy = math.floor((h - L.HEIGHT * M.scale) / 2)
  -- mx, my: spazio in più a ogni lato, in pixel della TELA
  M.mx = M.ox / M.scale
  M.my = M.oy / M.scale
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
-- Schermo intero, ricordato tra un avvio e l'altro.
-- La prima volta (file assente) si parte in finestra.
-- force: "full" o "window" (da --fullscreen / --windowed) vince sul file.
-- ---------------------------------------------------------
function M.restoreWindow(force)
  local full = force == "full"
  if not force and love.filesystem.getInfo(FILE) then
    full = love.filesystem.read(FILE):match("fullscreen%s+1") ~= nil
  end
  if full then
    love.window.setFullscreen(true, "desktop")
  else
    M.fitToDesktop()
  end
end

function M.toggleFullscreen()
  local full = not love.window.getFullscreen()
  love.window.setFullscreen(full, "desktop")
  love.filesystem.write(FILE, "fullscreen " .. (full and 1 or 0) .. "\n")
end

-- ---------------------------------------------------------
-- Il display allargato: x, y, larghezza, altezza in pixel della tela.
-- È il rettangolo L.FIELD_* più lo spazio che avanza nella finestra.
-- ---------------------------------------------------------
function M.field()
  return L.FIELD_X - M.mx, L.FIELD_Y - M.my, L.FIELD_W + 2 * M.mx, L.FIELD_H + 2 * M.my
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
-- (fuori dalla tela 960x540 i valori possono essere < 0 o > 960)
-- ---------------------------------------------------------
function M.toVirtual(x, y)
  return (x - M.ox) / M.scale, (y - M.oy) / M.scale
end

-- Posizione del mouse già sulla tela
function M.mouse()
  return M.toVirtual(love.mouse.getPosition())
end

return M
