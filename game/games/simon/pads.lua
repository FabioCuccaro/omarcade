-- =========================================================
-- games/simon/pads.lua – come sono fatti i quattro pad
-- Niente colori arcobaleno (vedi docs/stile.md): i pad si
-- distinguono per POSIZIONE, TONO e SEGNO.
--   1 su        arancione    punto pieno
--   2 destra    nero         anello
--   3 giù       grigio chiaro barra
--   4 sinistra  grigio       croce
-- Acceso, un pad diventa più chiaro (come se fosse retroilluminato),
-- scende di 2 px (premuto) e prende un alone arancione.
-- Usato da play.lua, dal menu e dall'icona del launcher.
-- =========================================================

local Ui = require("core.ui")
local Theme = require("core.theme")

local M = {}

local function hex(h)
  return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255,
           tonumber(h:sub(5, 6), 16) / 255, 1 }
end

-- base = spento, lit = acceso, sign = colore del segno
local LIGHT = {
  { base = hex("FF5D17"), lit = hex("FFB48A"), sign = Ui.C.white, name = "DOT"  },
  { base = hex("1C1C1C"), lit = hex("6A6A67"), sign = Ui.C.white, name = "RING" },
  { base = hex("E0E0DD"), lit = hex("FCFCFB"), sign = Ui.C.ink,   name = "BAR"  },
  { base = hex("8F8F8B"), lit = hex("C9C9C5"), sign = Ui.C.white, name = "X"    },
}
-- Tema scuro: il pad "nero" diventa quasi bianco e quello chiaro
-- diventa grigio scuro, così nessuno sparisce sul display nero.
-- (Ui.C.white qui è il grigio scuro, Ui.C.ink il quasi bianco.)
local DARK = {
  { base = hex("FF5D17"), lit = hex("FFB48A"), sign = Ui.C.white, name = "DOT"  },
  { base = hex("E6E6E2"), lit = hex("FFFFFF"), sign = Ui.C.white, name = "RING" },
  { base = hex("333331"), lit = hex("6A6A67"), sign = Ui.C.ink,   name = "BAR"  },
  { base = hex("8F8F8B"), lit = hex("C9C9C5"), sign = Ui.C.white, name = "X"    },
}
-- Temi classici: i quattro colori del gioco vero, che si accendono
local WHITE = hex("FFFFFF")
local CLASSIC = {
  { base = hex("2E8B57"), lit = hex("7FE3A6"), sign = WHITE, name = "DOT"  },
  { base = hex("C0392B"), lit = hex("FF9A8C"), sign = WHITE, name = "RING" },
  { base = hex("2F6DB5"), lit = hex("93C6FF"), sign = WHITE, name = "BAR"  },
  { base = hex("D9A21B"), lit = hex("FFE58A"), sign = hex("241E19"), name = "X" },
}
-- M.STYLE segue il tema scelto in GRAPHICS
M.STYLE = setmetatable({}, { __index = function(_, k)
  if Theme.classic then return CLASSIC[k] end
  return (Theme.dark and DARK or LIGHT)[k]
end })

-- Il tasto scritto sul pad e la freccia
M.KEYS   = { "1", "2", "3", "4" }
M.ARROWS = { "↑", "→", "↓", "←" }

local function mix(a, b, u)
  return { a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u, 1 }
end

-- ---------------------------------------------------------
-- Il segno di un pad, centrato in (cx, cy), grande circa r.
-- ---------------------------------------------------------
function M.sign(pad, cx, cy, r, color)
  love.graphics.setColor(color)
  if pad == 1 then
    love.graphics.circle("fill", cx, cy, r * 0.55, 32)
  elseif pad == 2 then
    love.graphics.setLineWidth(math.max(1.5, r * 0.22))
    love.graphics.circle("line", cx, cy, r * 0.6, 32)
  elseif pad == 3 then
    love.graphics.rectangle("fill", cx - r * 0.75, cy - r * 0.16, r * 1.5, r * 0.32, r * 0.08)
  else
    love.graphics.setLineWidth(math.max(1.5, r * 0.24))
    local d = r * 0.5
    love.graphics.line(cx - d, cy - d, cx + d, cy + d)
    love.graphics.line(cx + d, cy - d, cx - d, cy + d)
  end
  love.graphics.setLineWidth(1)
end

-- ---------------------------------------------------------
-- Un pad quadrato con angolo in (x, y) e lato size.
--   level = 0 spento .. 1 acceso
--   label = (opzionale) testo piccolo nell'angolo, es. "1 ↑"
--   font  = font del testo
-- ---------------------------------------------------------
function M.draw(pad, x, y, size, level, label, font)
  local st = M.STYLE[pad]
  local radius = math.max(2, size * 0.1)
  local press = 2 * level

  -- alone arancione attorno al pad acceso
  if level > 0.02 then
    love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.9 * level))
    love.graphics.setLineWidth(math.max(2, size * 0.04))
    local o = size * 0.07
    love.graphics.rectangle("line", x - o, y - o + press, size + 2 * o, size + 2 * o, radius + o)
    love.graphics.setLineWidth(1)
  end

  -- ombra (sparisce quando il pad è premuto) e corpo
  love.graphics.setColor(0, 0, 0, 0.14 * (1 - level))
  love.graphics.rectangle("fill", x, y + 3, size, size, radius)
  love.graphics.setColor(mix(st.base, st.lit, level))
  love.graphics.rectangle("fill", x, y + press, size, size, radius)
  if pad == 3 then
    -- il pad chiaro ha un filo attorno, se no sparisce nel display
    love.graphics.setColor(Ui.C.line)
    love.graphics.rectangle("line", x + 0.5, y + press + 0.5, size - 1, size - 1, radius)
  end

  M.sign(pad, x + size / 2, y + size / 2 + press, size * 0.22, st.sign)

  if label and font then
    Ui.text(label, x + size * 0.09, y + size * 0.06 + press, Ui.alpha(st.sign, 0.75), font)
  end
end

return M
