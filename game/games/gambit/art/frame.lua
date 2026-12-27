-- =========================================================
-- games/gambit/art/frame.lua – dove va cosa
--
-- Telefono dritto (o finestra alta): corsa sopra, scacchiera sotto.
-- Finestra larga: corsa a sinistra, scacchiera a destra, così la
-- scacchiera resta grande. Si usa tutta la finestra, anche sotto il
-- notch: solo scritte e pulsanti stanno nella zona sicura.
-- =========================================================

local Kit = require("games.gambit.art.kit")

local M = {}

function M.get()
  local v = Kit.view()
  local f = { view = v, upright = v.h > v.w * 1.02 }
  if f.upright then
    local below = v.y + v.h - (v.sy + v.sh)                -- margine sicuro in basso
    local side = math.min(v.sw - 34, v.h * 0.6 - 92)
    local ph = 18 + 26 + 44 + side + 24 + below
    f.scene = { x = v.x, y = v.y, w = v.w, h = v.h - ph }
    f.panel = { x = v.x, y = v.y + v.h - ph, w = v.w, h = ph }
    f.cx = v.sx + v.sw / 2
    f.bar = { x = f.cx - side / 2, y = f.panel.y + 34, w = side }
    f.msgY = f.panel.y + 63
    f.board = { x = f.cx - side / 2, y = f.panel.y + 88, side = side }
  else
    local right = v.x + v.w - (v.sx + v.sw)
    local side = math.min(v.sh - 104, v.sw * 0.5)
    local pw = 18 + 26 + side + 24 + right
    f.scene = { x = v.x, y = v.y, w = v.w - pw, h = v.h }
    f.panel = { x = v.x + v.w - pw, y = v.y, w = pw, h = v.h }
    f.cx = f.panel.x + 18 + 26 + side / 2
    local top = v.sy + (v.sh - side - 84) / 2
    f.bar = { x = f.cx - side / 2, y = top + 14, w = side }
    f.msgY = top + 43
    f.board = { x = f.cx - side / 2, y = top + 70, side = side }
  end
  -- la parte sicura della scena, per i numeri
  f.hud = { x = v.sx + 16, y = v.sy + 14, r = math.min(f.scene.x + f.scene.w, v.sx + v.sw) - 16 }
  return f
end

return M
