-- =========================================================
-- core/boardview.lua – come si DISEGNA e si TOCCA una scacchiera
--
-- Va in coppia con core/board.lua (i dati). Qui ci sono solo
-- misure e disegno, uguali per Checkers oggi e Reversi domani:
--   - dove sta la casella i (angolo, centro) e quale casella c'è
--     sotto un punto (per mouse e dita)
--   - le caselle (a scacchi oppure tutte uguali), le coordinate a..h / 1..8
--   - i segni della piattaforma: angoli del cursore, puntini delle
--     mosse possibili, casella colorata dell'ultima mossa
-- I pezzi li disegna il gioco (ognuno ha i suoi).
--
-- Si disegna in coordinate del display (come tutti i giochi): di
-- solito dentro Arrange.push(lay, "board"), che pensa allo zoom.
-- =========================================================

local Ui    = require("core.ui")
local Theme = require("core.theme")
local Fonts = require("core.fonts")

local M = {}
M.__index = M

-- Toni della scacchiera (sempre nella palette: grigi e arancio chiaro)
M.DARK_SQ  = Ui.C.square   -- casella scura, un grigio tra line e ghost
M.DARK_DOT = Ui.C.squareDot   -- i punti "led" sopra le caselle scure
M.TRAIL    = Ui.C.trail   -- #FFCCAD arancio chiaro: l'ultima mossa

-- ---------------------------------------------------------
-- Una vista: cols x rows caselle di lato cell, angolo in (x, y)
-- ---------------------------------------------------------
function M.new(cols, rows, cell, x, y)
  return setmetatable({ cols = cols, rows = rows, cell = cell, x = x, y = y,
                        w = cols * cell, h = rows * cell }, M)
end

-- Angolo in alto a sinistra della casella i
function M:corner(i)
  local c, r = (i - 1) % self.cols, math.floor((i - 1) / self.cols)
  return self.x + c * self.cell, self.y + r * self.cell
end

function M:center(i)
  local x, y = self:corner(i)
  return x + self.cell / 2, y + self.cell / 2
end

-- La casella sotto il punto (x, y), oppure nil
function M:cellAt(x, y)
  local c = math.floor((x - self.x) / self.cell)
  local r = math.floor((y - self.y) / self.cell)
  if c < 0 or c >= self.cols or r < 0 or r >= self.rows then return nil end
  return r * self.cols + c + 1
end

-- ---------------------------------------------------------
-- Le caselle. checkered = true: a scacchi (dama, scacchi), con le
-- scure come un piccolo display a punti; false: tutte uguali (Reversi).
-- isDark(i) dice quali sono scure (core/board.lua ha Board.isDark).
-- ---------------------------------------------------------
function M:drawSquares(checkered, isDark)
  local cell = self.cell
  love.graphics.setColor(Ui.C.boardLight)
  love.graphics.rectangle("fill", self.x, self.y, self.w, self.h)
  for i = 1, self.cols * self.rows do
    if not checkered or isDark(i) then
      local x, y = self:corner(i)
      love.graphics.setColor(M.DARK_SQ)
      love.graphics.rectangle("fill", x, y, cell, cell)
      love.graphics.setColor(M.DARK_DOT)
      local step = cell / 5
      for dx = 1, Theme.classic and 0 or 4 do
        for dy = 1, 4 do
          love.graphics.rectangle("fill", x + dx * step - 1, y + dy * step - 1, 2, 2)
        end
      end
    end
  end
  -- Cornice sottile
  love.graphics.setColor(Ui.C.mid)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", self.x - 0.5, self.y - 0.5, self.w + 1, self.h + 1)
end

-- Lettere sotto e numeri a sinistra (a1 in basso a sinistra).
-- flipped = true: scacchiera girata (il Nero in basso, h8 in basso a sinistra)
function M:drawLabels(flipped)
  local cell = self.cell
  for c = 1, self.cols do
    local f = flipped and (self.cols - c + 1) or c
    Ui.text(string.char(96 + f), self.x + (c - 1) * cell, self.y + self.h + 3,
      Ui.C.mid, Fonts.tiny, "center", cell)
  end
  for r = 1, self.rows do
    local n = flipped and r or (self.rows - r + 1)
    Ui.text(tostring(n), self.x - 22, self.y + (r - 1) * cell + cell / 2 - 7,
      Ui.C.mid, Fonts.tiny, "center", 16)
  end
end

-- Casella piena di un tono (es. M.TRAIL per l'ultima mossa)
function M:fill(i, color, alpha)
  local x, y = self:corner(i)
  love.graphics.setColor(color[1], color[2], color[3], alpha or 1)
  love.graphics.rectangle("fill", x, y, self.cell, self.cell)
end

-- Riquadro sottile dentro la casella
function M:outline(i, color, width, inset)
  local x, y = self:corner(i)
  inset = inset or 2
  love.graphics.setColor(color)
  love.graphics.setLineWidth(width or 2)
  love.graphics.rectangle("line", x + inset, y + inset, self.cell - 2 * inset, self.cell - 2 * inset, 2)
  love.graphics.setLineWidth(1)
end

-- Puntino al centro: "qui puoi andare"
function M:dot(i, color, r)
  local cx, cy = self:center(i)
  love.graphics.setColor(color or Ui.C.mark)
  love.graphics.circle("fill", cx, cy, r or self.cell * 0.12, 20)
end

-- Gli angoli del cursore (come nel Tris), che "respirano" un poco
function M:cursor(i, color)
  local cx, cy = self:center(i)
  local half = self.cell / 2 - 3 + math.sin(Ui.time * 6) * 1
  local len = self.cell * 0.22
  love.graphics.setColor(color or Ui.C.mark)
  love.graphics.setLineWidth(2.5)
  for _, s in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
    local x, y = cx + s[1] * half, cy + s[2] * half
    love.graphics.line(x, y - s[2] * len, x, y, x - s[1] * len, y)
  end
  love.graphics.setLineWidth(1)
end

return M
