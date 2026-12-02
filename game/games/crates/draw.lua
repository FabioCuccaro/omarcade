-- =========================================================
-- games/crates/draw.lua – come si disegnano i pezzi di CRATES
-- (usato dalla partita, dal menu e dall'icona del launcher)
-- Solo palette TE: grigi per muri e pavimento, arancio per i
-- bersagli e per le casse già al loro posto.
-- =========================================================

local Ui = require("core.ui")
local M = {}

function M.floor(x, y, c)
  love.graphics.setColor(Ui.C.sunken)
  love.graphics.rectangle("fill", x + 1, y + 1, c - 2, c - 2, 2)
end

function M.wall(x, y, c)
  love.graphics.setColor(Ui.C.square)
  love.graphics.rectangle("fill", x + 0.5, y + 0.5, c - 1, c - 1, 3)
  -- due file di punti, come una griglia di altoparlante
  love.graphics.setColor(Ui.C.squareDot)
  local d = c / 4
  for i = 1, 3 do
    for j = 1, 3 do love.graphics.circle("fill", x + i * d, y + j * d, math.max(1, c / 22), 8) end
  end
end

function M.goal(cx, cy, c)
  love.graphics.setColor(Ui.C.accent)
  love.graphics.setLineWidth(math.max(1.5, c / 18))
  love.graphics.circle("line", cx, cy, c * 0.2, 24)
  love.graphics.circle("fill", cx, cy, c * 0.06, 12)
  love.graphics.setLineWidth(1)
end

-- La cassa: un tasto quadrato con la "X" incisa; al suo posto
-- diventa arancio pieno
function M.crate(x, y, c, placed)
  local p = c * 0.1
  local s = c - 2 * p
  love.graphics.setColor(placed and Ui.C.accent or Ui.C.white)
  love.graphics.rectangle("fill", x + p, y + p, s, s, 3)
  love.graphics.setColor(placed and Ui.C.accent or Ui.C.ink)
  love.graphics.setLineWidth(math.max(1, c / 20))
  love.graphics.rectangle("line", x + p, y + p, s, s, 3)
  love.graphics.setColor(placed and Ui.C.white or Ui.C.mid)
  local q = c * 0.28
  love.graphics.line(x + q, y + q, x + c - q, y + c - q)
  love.graphics.line(x + c - q, y + q, x + q, y + c - q)
  love.graphics.setLineWidth(1)
end

local FACE = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }

-- Il giocatore: un pomello nero con il punto arancio che guarda
-- dove sta andando
function M.player(cx, cy, c, dir)
  love.graphics.setColor(Ui.C.ink)
  love.graphics.circle("fill", cx, cy, c * 0.34, 32)
  local f = FACE[dir or "down"]
  love.graphics.setColor(Ui.C.accent)
  love.graphics.circle("fill", cx + f[1] * c * 0.17, cy + f[2] * c * 0.17, c * 0.09, 16)
end

return M
