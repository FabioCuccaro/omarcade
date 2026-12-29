-- =========================================================
-- core/screen.lua
-- Scopo: far stare la tela (960x540, o 540x960 in verticale)
-- in qualsiasi finestra e far RIEMPIRE la finestra allo "strumento".
--
-- Verticale: se la finestra è più alta che larga (telefono dritto)
-- E la schermata attuale lo sa fare (campo portrait = true nello
-- stato), la tela diventa 540x960 (vedi core/layout.lua). Le altre
-- schermate restano orizzontali, rimpicciolite nella finestra alta.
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

local Save = require("core.save")
local L        = require("core.layout")
local Fonts    = require("core.fonts")
local Platform = require("core.platform")
local StateManager = require("core.state_manager")
local Display  = require("core.display")

-- portrait: la tela è verticale adesso; tall: la finestra è alta
local M = { scale = 1, ox = 0, oy = 0, mx = 0, my = 0, portrait = false, tall = false }

-- Solo per gli screenshot: finge un "notch" (margini in pixel della
-- finestra: sinistra, sopra, destra, sotto). Vedi --safe in main.lua.
M.fakeInsets = nil

-- ---------------------------------------------------------
-- La parte della finestra dove si può disegnare senza finire sotto
-- il notch, i bordi curvi o la barra dei gesti del telefono.
-- Su PC è tutta la finestra. Il grigio dello sfondo va comunque fino
-- ai bordi veri (love.draw pulisce tutto lo schermo).
-- ---------------------------------------------------------
function M.safeArea()
  local w, h = love.graphics.getDimensions()
  local f = M.fakeInsets
  if f then return f[1], f[2], w - f[1] - f[3], h - f[2] - f[4] end
  if Platform.mobile and love.window.getSafeArea then
    local x, y, sw, sh = love.window.getSafeArea()
    if sw and sw > 0 and sh and sh > 0 then return x, y, sw, sh end
  end
  return 0, 0, w, h
end

-- File (nella cartella dei salvataggi) con la scelta dello schermo
local FILE = "arcade-window.txt"

-- ---------------------------------------------------------
-- Ricalcola scala e margini. Da chiamare all'avvio e in love.resize.
-- ---------------------------------------------------------
function M.update()
  local sx, sy, w, h = M.safeArea()
  -- Forma della tela: verticale solo se la finestra è alta e la
  -- schermata attuale ha un disegno verticale (state.portrait)
  local state = StateManager.current()
  M.tall = h > w
  -- GRAPHICS > ORIENTATION = LANDSCAPE: mai la tela verticale
  local upright = M.tall and state and state.portrait and Display.values.orientation ~= "landscape"
  -- In orizzontale su PC il fondo è compatto (più spazio al display)
  -- Sul telefono gli stati con table = true usano tutto lo schermo; le
  -- schermate aperte sopra (RULES, OPTIONS) tornano alla forma normale
  local full = state and state.table and not StateManager.overlay
  if upright then
    L.use(Platform.mobile and "tallphone" or "portrait")
  else
    L.use(Platform.mobile and (full and "table" or "phone") or "desktop")
  end
  M.portrait = L.PORTRAIT
  M.scale = math.min(w / L.WIDTH, h / L.HEIGHT)
  -- ox, oy: dove inizia la tela 960x540, in pixel della finestra
  -- (centrata nella zona sicura, non per forza in tutta la finestra)
  M.ox = sx + math.floor((w - L.WIDTH * M.scale) / 2)
  M.oy = sy + math.floor((h - L.HEIGHT * M.scale) / 2)
  -- mx, my: spazio in più a ogni lato, in pixel della TELA
  M.mx = (M.ox - sx) / M.scale
  M.my = (M.oy - sy) / M.scale
  -- I font si ricreano alla nuova dimensione, così restano nitidi
  Fonts.load(M.scale)
end

-- ---------------------------------------------------------
-- All'avvio: finestra grande circa l'80% dello schermo, in 16:9.
-- Così su un monitor grande il gioco non è un francobollo.
-- ---------------------------------------------------------
function M.fitToDesktop()
  local dw, dh = love.window.getDesktopDimensions()
  local k = math.min(dw * 0.8 / 960, dh * 0.8 / 540)
  if k > 1 then
    local w, h = math.floor(960 * k), math.floor(540 * k)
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
  -- Sul telefono la finestra è sempre a tutto schermo (conf.lua)
  if Platform.mobile then return end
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
  if Platform.mobile then return end
  local full = not love.window.getFullscreen()
  love.window.setFullscreen(full, "desktop")
  Save.write(FILE, "fullscreen " .. (full and 1 or 0) .. "\n")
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
-- (fuori dalla tela i valori possono essere < 0 o > 960)
-- ---------------------------------------------------------
function M.toVirtual(x, y)
  return (x - M.ox) / M.scale, (y - M.oy) / M.scale
end

-- Solo per i test (--tap / --hold in main.lua): un dito finto, già
-- in coordinate della tela. lastFinger resta dove il dito si è alzato.
M.fakeFinger, M.lastFinger = nil, nil

-- Posizione del mouse (o del dito) già sulla tela
function M.mouse()
  local f = M.fakeFinger or M.lastFinger
  if f then return f.x, f.y end
  return M.toVirtual(love.mouse.getPosition())
end

-- Il tasto sinistro (o un dito) è giù? Sul telefono un tocco
-- tiene "premuto" il tasto 1 del mouse finché il dito non si alza.
function M.down()
  if M.fakeFinger then return true end
  return love.mouse.isDown(1)
end

-- Le dita sullo schermo, sulla tela: lista di { id, x, y }.
-- Serve ai giochi che usano più dita insieme (Pong in due).
function M.touches()
  local list = {}
  if M.fakeFinger then
    list[1] = { id = "fake", x = M.fakeFinger.x, y = M.fakeFinger.y }
    return list
  end
  if not love.touch then return list end
  for _, id in ipairs(love.touch.getTouches()) do
    local x, y = love.touch.getPosition(id)
    x, y = M.toVirtual(x, y)
    list[#list + 1] = { id = id, x = x, y = y }
  end
  return list
end

return M
