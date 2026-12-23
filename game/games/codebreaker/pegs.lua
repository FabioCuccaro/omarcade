-- =========================================================
-- games/codebreaker/pegs.lua – come si disegnano i sei simboli
-- Niente colori arcobaleno: i simboli si distinguono per il tono
-- (nero, grigio scuro, grigio, arancio, arancio chiaro, bianco) e
-- per il numero sopra, che è anche il tasto da premere (1-6).
-- I toni si leggono dal tema a ogni disegno: vanno bene anche al buio.
-- =========================================================

local Ui    = require("core.ui")
local Theme = require("core.theme")
local Fonts = require("core.fonts")

local M = {}

local TONES = { "ink", "dark", "mid", "accent", "trail", "white" }
-- Nei temi classici, i colori del Mastermind
local HUES  = { "red", "blue", "green", "yellow", "purple", "orange" }

-- Il colore del numero: chiaro sui toni scuri, scuro su quelli chiari
local function textOn(c)
  local lum = 0.3 * c[1] + 0.59 * c[2] + 0.11 * c[3]
  local light = lum > 0.55
  if Theme.dark then light = not light end   -- al buio ink è chiaro e panel scuro
  return light and Ui.C.ink or Ui.C.panel
end

-- Un piolo pieno (cx, cy = centro, d = diametro); a = alpha
function M.draw(symbol, cx, cy, d, a)
  a = a or 1
  local c = Theme.classic and Theme.hue(HUES[symbol]) or Ui.C[TONES[symbol]]
  love.graphics.setColor(c[1], c[2], c[3], a)
  love.graphics.circle("fill", cx, cy, d / 2, 32)
  love.graphics.setColor(Ui.alpha(Ui.C.ink, 0.55 * a))
  love.graphics.setLineWidth(1)
  love.graphics.circle("line", cx, cy, d / 2, 32)
  if d >= 14 then
    local t = Theme.classic and Theme.onHue(c) or textOn(c)
    Ui.text(tostring(symbol), cx - d / 2, cy - 7, { t[1], t[2], t[3], a }, Fonts.tiny, "center", d)
  end
end

-- Un posto vuoto: un cerchio incavato
function M.hole(cx, cy, d)
  love.graphics.setColor(Ui.C.sunken)
  love.graphics.circle("fill", cx, cy, d / 2, 32)
  love.graphics.setColor(Ui.C.line)
  love.graphics.setLineWidth(1)
  love.graphics.circle("line", cx, cy, d / 2, 32)
end

-- Un segnalino della risposta: "exact" pieno arancio, "near" anello
-- scuro, nil = spento
function M.mark(kind, cx, cy, r)
  if kind == "exact" then
    love.graphics.setColor(Ui.C.accent)
    love.graphics.circle("fill", cx, cy, r, 20)
  elseif kind == "near" then
    love.graphics.setColor(Ui.C.ink)
    love.graphics.setLineWidth(1.5)
    love.graphics.circle("line", cx, cy, r - 0.5, 20)
    love.graphics.setLineWidth(1)
  else
    love.graphics.setColor(Ui.C.line)
    love.graphics.circle("fill", cx, cy, r * 0.45, 12)
  end
end

return M
