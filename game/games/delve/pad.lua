-- =========================================================
-- games/delve/pad.lua – la croce direzionale per il telefono
-- In un gioco a turni un passo sbagliato si paga: lo swipe è comodo per
-- camminare, ma in combattimento serve un comando che non si possa
-- fraintendere. Quattro frecce grandi, al centro un tasto (aspetta).
--
--   Pad.set(cx, cy, r)          dove sta (coordinate di chi disegna)
--   Pad.at(x, y)                1..4 (su, destra, giù, sinistra), "mid" o nil
--   Pad.draw(premuto, scritta)  premuto = quello che ha risposto Pad.at
-- Il tocco vale su tutto lo spicchio, non solo sulla freccia disegnata.
-- =========================================================
local Ui    = require("core.ui")
local Fonts = require("core.fonts")

local M = { cx = 0, cy = 0, r = 60 }
local DIRS = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
local MID = 0.33          -- raggio del tasto centrale, in parti di r

function M.set(cx, cy, r) M.cx, M.cy, M.r = cx, cy, r end

-- slack: quanto si può uscire dal bordo (il dito che scivola)
function M.at(x, y, slack)
  local dx, dy = x - M.cx, y - M.cy
  local far = math.max(math.abs(dx), math.abs(dy))
  if far > M.r + (slack or 6) then return nil end
  if far < M.r * MID then return "mid" end
  if math.abs(dx) > math.abs(dy) then return dx > 0 and 2 or 4 end
  return dy > 0 and 3 or 1
end

function M.draw(pressed, label)
  local g, r = love.graphics, M.r
  local arm, inner = r * 0.62, r * (MID + 0.03)
  for k, d in ipairs(DIRS) do
    local on = pressed == k
    -- un tasto per freccia, dal centro verso il bordo
    local len = r - inner
    local x = M.cx + (d[1] == 0 and -arm / 2 or (d[1] > 0 and inner or -r))
    local y = M.cy + (d[2] == 0 and -arm / 2 or (d[2] > 0 and inner or -r))
    local w, h = d[1] == 0 and arm or len, d[2] == 0 and arm or len
    g.setColor(0, 0, 0, 0.10)
    g.rectangle("fill", x, y + 2, w, h, 8)
    g.setColor(on and Ui.C.accent or Ui.C.white)
    g.rectangle("fill", x, y + (on and 1 or 0), w, h, 8)
    g.setColor(on and Ui.C.accent or Ui.C.line)
    g.rectangle("line", x + 0.5, y + 0.5 + (on and 1 or 0), w - 1, h - 1, 8)
    local cx, cy, s = x + w / 2, y + h / 2, r * 0.13
    g.setColor(on and Ui.C.white or Ui.C.ink)
    -- punta nella direzione d, base dall'altra parte
    g.polygon("fill", cx + d[1] * s, cy + d[2] * s,
      cx - d[1] * s * 0.7 - d[2] * s * 1.2, cy - d[2] * s * 0.7 + d[1] * s * 1.2,
      cx - d[1] * s * 0.7 + d[2] * s * 1.2, cy - d[2] * s * 0.7 - d[1] * s * 1.2)
  end
  local on, m = pressed == "mid", r * MID * 0.92
  g.setColor(on and Ui.C.accent or Ui.C.sunken)
  g.circle("fill", M.cx, M.cy, m, 32)
  g.setColor(Ui.C.line)
  g.circle("line", M.cx, M.cy, m, 32)
  Ui.text(label, M.cx - r, M.cy - 7, on and Ui.C.white or Ui.C.ink, Fonts.tiny, "center", 2 * r)
end

return M
