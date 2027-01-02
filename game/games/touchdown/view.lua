-- I disegni e i comandi di TOUCHDOWN
local Ui    = require("core.ui")
local Fonts = require("core.fonts")
local Logic = require("games.touchdown.logic")
local S = Logic.S
local G = love.graphics

local function set(c, a) G.setColor(c[1], c[2], c[3], a or 1) end

local V = { W = S.W, H = S.H }

V.keys = { left = { "left", "a" }, right = { "right", "d" }, thrust = { "up", "w", "space" } }
V.buttons = {
  { id = "left",   label = "◀ TURN",  side = "left",  x = 2,  y = 196, w = 72, h = 132 },
  { id = "right",  label = "TURN ▶",  side = "left",  x = 78, y = 196, w = 72, h = 132 },
  { id = "thrust", label = "▲ THRUST", side = "right", x = 14, y = 210, w = 124, h = 118 },
}
V.help = "←/→ TURN\n↑ OR SPACE THRUST\nLAND SOFT AND LEVEL"
V.legend = { { "←/→", "TURN" }, { "↑", "THRUST" } }
V.taps = { { "HOLD", "KEYS" } }

function V.ship(x, y, a, burn, time)
  G.push()
  G.translate(x, y)
  G.rotate(a)
  if burn then
    set(Ui.C.accent)
    local l = 9 + 5 * math.abs(math.sin(time * 40))
    G.polygon("fill", -4, 5, 4, 5, 0, 5 + l)
  end
  set(Ui.C.ink); G.setLineWidth(1.6)
  G.line(-5, 3, -9, 9); G.line(5, 3, 9, 9); G.line(-11, 9, -7, 9); G.line(7, 9, 11, 9)
  G.rectangle("fill", -6, 0, 12, 5, 1)
  set(Ui.C.white); G.circle("fill", 0, -3, 6, 20)
  set(Ui.C.ink); G.circle("line", 0, -3, 6, 20)
  set(Ui.C.accent); G.circle("fill", 0, -3, 2.5, 12)
  G.setLineWidth(1)
  G.pop()
end

function V.draw(g, time)
  set(Ui.C.line)
  for i = 0, 60 do G.rectangle("fill", (i * 151) % S.W, (i * 59) % 190, 1.5, 1.5) end
  set(Ui.C.square)
  local p = g.pts
  for i = 1, #p - 1 do
    local a, b = p[i], p[i + 1]
    G.polygon("fill", a.x, a.y, b.x, b.y, b.x, S.H, a.x, S.H)
  end
  set(Ui.C.ink); G.setLineWidth(1.6)
  for i = 1, #p - 1 do G.line(p[i].x, p[i].y, p[i + 1].x, p[i + 1].y) end
  for _, pad in ipairs(g.pads) do
    set(Ui.C.accent); G.rectangle("fill", pad.x, pad.y - 2, pad.w, 5)
    if math.floor(time * 3) % 2 == 0 then
      G.circle("fill", pad.x + 2, pad.y - 6, 2); G.circle("fill", pad.x + pad.w - 2, pad.y - 6, 2)
    end
    Ui.text("x" .. pad.mult, pad.x - 10, pad.y + 6, Ui.C.ink, Fonts.tiny, "center", pad.w + 20)
  end
  local s = g.ship
  if g.state ~= "crash" then V.ship(s.x, s.y, s.a, g.burn, time) end
  if g.state ~= "fly" then return end
  -- strumenti: le velocità diventano arancioni quando sono troppe
  local function gauge(y, label, value, bad)
    Ui.text(label, 8, y, Ui.C.mid, Fonts.tiny)
    Ui.text(string.format("%+04d", value), 60, y, bad and Ui.C.accent or Ui.C.ink, Fonts.tiny)
  end
  gauge(6, "H SPEED", math.floor(s.vx), math.abs(s.vx) > g.L.vx)
  gauge(22, "V SPEED", math.floor(s.vy), s.vy > g.L.vy)
  gauge(38, "TILT", math.floor(math.deg(s.a)), math.abs(s.a) > g.L.angle)
  set(Ui.C.line); G.rectangle("line", S.W - 112, 9, 104, 9)
  set(g.fuel < g.L.fuel * 0.25 and Ui.C.accent or Ui.C.ink)
  G.rectangle("fill", S.W - 110, 11, 100 * g.fuel / g.L.fuel, 5)
  Ui.text("FUEL", S.W - 156, 6, Ui.C.mid, Fonts.tiny)
end

function V.info(g)
  return { { "LANDING", string.format("%02d", g.stage) }, { "SHIPS", tostring(g.ships), g.ships <= 1 },
           { "FUEL", string.format("%04d", math.floor(g.fuel)), g.fuel < g.L.fuel * 0.25 } }
end

return V
