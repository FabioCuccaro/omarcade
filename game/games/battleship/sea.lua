-- =========================================================
-- games/battleship/sea.lua – come si disegna un mare
-- Griglia, navi, colpi. Usato in grande (dove spari, o dove metti le
-- navi) e in piccolo (la tua flotta).
--   LIGHT e DARK: acqua incavata, navi nere, colpi a segno arancioni
--   PAPER e TABLE: acqua azzurra, navi grigie, colpi rossi e bianchi
-- =========================================================

local Ui    = require("core.ui")
local Fonts = require("core.fonts")
local Theme = require("core.theme")
local Logic = require("games.battleship.logic")

local M = {}

local N = Logic.N

-- I colori dei temi classici (uguali su avorio e su panno: il mare è
-- un "oggetto", come la scacchiera di legno)
local WATER, WAVE = { 0.29, 0.49, 0.66, 1 }, { 0.38, 0.58, 0.74, 1 }
local HULL, SPLASH = { 0.22, 0.25, 0.29, 1 }, { 1, 1, 1, 1 }
local FIRE, SUNK = { 0.84, 0.16, 0.13, 1 }, { 0.45, 0.10, 0.09, 1 }

function M.colors()
  if Theme.classic then
    return { water = WATER, grid = WAVE, hull = HULL, deck = WAVE, miss = SPLASH, hit = FIRE, sunk = SUNK,
             onHit = SPLASH, cursor = Ui.C.stoneLight }
  end
  return { water = Ui.C.sunken, grid = Ui.C.line, hull = Ui.C.ink, deck = Ui.C.mid, miss = Ui.C.mid, hit = Ui.C.accent,
           sunk = Ui.C.accent, onHit = Ui.C.white, cursor = Ui.C.ink }
end

-- Una nave: scafo arrotondato con un puntino per casella
function M.ship(x, y, size, down, cell, alpha)
  local c = M.colors()
  local m = cell * 0.13
  local len = cell * size - 2 * m
  love.graphics.setColor(Ui.alpha(c.hull, alpha or 1))
  love.graphics.rectangle("fill", x + m, y + m, down and cell - 2 * m or len, down and len or cell - 2 * m, cell * 0.34)
  love.graphics.setColor(Ui.alpha(c.deck, alpha or 1))
  for k = 0, size - 1 do
    love.graphics.circle("fill", x + cell * (down and 0.5 or k + 0.5), y + cell * (down and k + 0.5 or 0.5), cell * 0.09, 12)
  end
end

-- Un colpo a segno: tondo pieno con una croce; se la nave è affondata
-- tutta la casella è piena, così si vede la sagoma intera
local function hit(x, y, cell, sunk)
  local c = M.colors()
  local cx, cy = x + cell / 2, y + cell / 2
  love.graphics.setColor(sunk and c.sunk or c.hit)
  if sunk then love.graphics.rectangle("fill", x + 1, y + 1, cell - 2, cell - 2, 2)
  else love.graphics.circle("fill", cx, cy, cell * 0.34, 24) end
  love.graphics.setColor(c.onHit)
  love.graphics.setLineWidth(math.max(1, cell * 0.07))
  local r = cell * (sunk and 0.2 or 0.15)
  love.graphics.line(cx - r, cy - r, cx + r, cy + r)
  love.graphics.line(cx - r, cy + r, cx + r, cy - r)
  love.graphics.setLineWidth(1)
end

-- ---------------------------------------------------------
-- Il mare intero, con l'angolo in alto a sinistra in (x, y).
-- o = { ships = "all" | "none" | "left" (solo quelle non trovate, a
--       partita finita), hide = nave da non disegnare, labels = true,
--       splash = { [casella] = 1..0 } }
-- ---------------------------------------------------------
function M.draw(sea, x, y, cell, o)
  local c = M.colors()
  local w = N * cell
  love.graphics.setColor(c.water)
  love.graphics.rectangle("fill", x, y, w, w, 4)
  love.graphics.setColor(c.grid)
  love.graphics.setLineWidth(1)
  for i = 1, N - 1 do
    love.graphics.line(x + i * cell, y, x + i * cell, y + w)
    love.graphics.line(x, y + i * cell, x + w, y + i * cell)
  end
  love.graphics.rectangle("line", x, y, w, w, 4)
  if o.labels then
    for i = 0, N - 1 do
      Ui.text(tostring(i + 1), x + i * cell, y - 17, Ui.C.mid, Fonts.tiny, "center", cell)
      Ui.text(string.char(65 + i), x - 20, y + i * cell + cell / 2 - 8, Ui.C.mid, Fonts.tiny, "center", 18)
    end
  end

  if o.ships ~= "none" then
    for i, s in pairs(sea.ships) do
      if i ~= o.hide then
        M.ship(x + s.x * cell, y + s.y * cell, Logic.FLEET[i].size, s.down, cell, o.ships == "left" and 0.55 or 1)
      end
    end
  end
  for k, m in pairs(sea.shots) do
    local cx, cy = Logic.xy(k)
    cx, cy = x + cx * cell, y + cy * cell
    if m == "hit" then
      hit(cx, cy, cell, Logic.sunk(sea, sea.at[k]))
    else
      love.graphics.setColor(c.miss)
      love.graphics.circle("fill", cx + cell / 2, cy + cell / 2, cell * 0.13, 16)
    end
    -- lo spruzzo: un cerchio che si allarga e svanisce
    local t = o.splash and o.splash[k]
    if t then
      love.graphics.setColor(Ui.alpha(m == "hit" and c.hit or c.miss, t))
      love.graphics.setLineWidth(2)
      love.graphics.circle("line", cx + cell / 2, cy + cell / 2, cell * (0.3 + 0.7 * (1 - t)), 28)
      love.graphics.setLineWidth(1)
    end
  end
end

-- Il mirino: cornice sulla casella e tacche su riga e colonna
function M.aim(x, y, cell, k, color)
  local cx, cy = Logic.xy(k)
  love.graphics.setColor(color or M.colors().cursor)
  love.graphics.setLineWidth(2)
  love.graphics.rectangle("line", x + cx * cell, y + cy * cell, cell, cell, 3)
  love.graphics.setLineWidth(1)
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", x + cx * cell + 3, y - 4, cell - 6, 3)
  love.graphics.rectangle("fill", x - 4, y + cy * cell + 3, 3, cell - 6)
end

return M
