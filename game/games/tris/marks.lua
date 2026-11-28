-- =========================================================
-- games/tris/marks.lua – come si disegnano X e O
-- Usato dalla partita, dal menu e dall'icona del launcher.
--
-- progress va da 0 a 1: il segno si "traccia" a poco a poco,
-- come una penna. Con progress = 1 è completo.
-- =========================================================

local M = {}

-- ---------------------------------------------------------
-- X: due tratti. Il primo occupa la prima metà del tempo,
-- il secondo la seconda metà.
-- ---------------------------------------------------------
function M.x(cx, cy, r, width, color, progress)
  progress = progress or 1
  love.graphics.setColor(color)
  love.graphics.setLineWidth(width)
  love.graphics.setLineStyle("smooth")

  local a = math.min(1, progress * 2)        -- primo tratto: \
  local b = math.max(0, progress * 2 - 1)    -- secondo tratto: /
  if a > 0 then
    love.graphics.line(cx - r, cy - r, cx - r + 2 * r * a, cy - r + 2 * r * a)
  end
  if b > 0 then
    love.graphics.line(cx + r, cy - r, cx + r - 2 * r * b, cy - r + 2 * r * b)
  end
  love.graphics.setLineWidth(1)
end

-- ---------------------------------------------------------
-- O: un arco che parte da in alto e gira in senso orario.
-- ---------------------------------------------------------
function M.o(cx, cy, r, width, color, progress)
  progress = progress or 1
  if progress <= 0 then return end
  love.graphics.setColor(color)
  love.graphics.setLineWidth(width)
  local start = -math.pi / 2
  love.graphics.arc("line", "open", cx, cy, r, start, start + progress * 2 * math.pi, 48)
  love.graphics.setLineWidth(1)
end

-- Comodo: disegna il segno giusto dato "X" o "O"
function M.draw(mark, cx, cy, r, width, color, progress)
  if mark == "X" then
    M.x(cx, cy, r, width, color, progress)
  else
    M.o(cx, cy, r, width, color, progress)
  end
end

return M
