-- I disegni e i comandi di BURROW
local Ui     = require("core.ui")
local Arcade = require("core.arcade")
local Logic  = require("games.burrow.logic")
local S = Logic.S
local G = love.graphics
local C = S.CELL

local function set(c, a) G.setColor(c[1], c[2], c[3], a or 1) end

local V = { W = S.W, H = S.H }

V.keys = { left = { "left", "a" }, right = { "right", "d" }, up = { "up", "w" }, down = { "down", "s" },
           pump = { "space", "return" } }
V.buttons = Arcade.dpad()
V.buttons[5] = { id = "pump", label = "PUMP", side = "right", x = 26, y = 216, w = 100, h = 100 }
V.help = "ARROWS DIG\nHOLD SPACE TO PUMP"
V.legend = { { "←↑↓→", "DIG" }, { "SPACE", "PUMP" } }
V.taps = { { "HOLD", "PUMP" } }

function V.digger(x, y, face, t)
  G.push()
  G.translate(x, y)
  if face[1] < 0 then G.scale(-1, 1)
  elseif face[2] ~= 0 then G.rotate(face[2] * math.pi / 2) end
  set(Ui.C.ink)
  local s = math.sin(t * 14) * 2
  G.rectangle("fill", -7 + s, 7, 5, 5); G.rectangle("fill", 1 - s, 7, 5, 5)
  set(Ui.C.white); G.rectangle("fill", -9, -4, 16, 13, 6)
  set(Ui.C.ink); G.rectangle("line", -9, -4, 16, 13, 6)
  set(Ui.C.accent); G.arc("fill", -1, -3, 9, math.pi, 2 * math.pi, 16)
  set(Ui.C.ink); G.circle("fill", 2, 1, 2, 8)
  G.rectangle("fill", 6, 2, 7, 3)
  G.pop()
end

-- air: 0..3, il mostro si gonfia
function V.monster(x, y, air, ghost, t)
  if ghost then
    set(Ui.C.white); G.circle("fill", x - 5, y, 4, 12); G.circle("fill", x + 5, y, 4, 12)
    set(Ui.C.stoneDark); G.circle("fill", x - 4, y, 2, 8); G.circle("fill", x + 6, y, 2, 8)
    return
  end
  local r = 10 + air * 3
  set(air > 0 and Ui.C.trail or Ui.C.accent); G.circle("fill", x, y, r, 24)
  set(Ui.C.stoneDark); G.setLineWidth(1.3); G.circle("line", x, y, r, 24)
  set(Ui.C.white); G.circle("fill", x - r * 0.35, y - r * 0.2, r * 0.3, 10); G.circle("fill", x + r * 0.35, y - r * 0.2, r * 0.3, 10)
  set(Ui.C.stoneDark); G.circle("fill", x - r * 0.35, y - r * 0.15, r * 0.14, 8); G.circle("fill", x + r * 0.35, y - r * 0.15, r * 0.14, 8)
  local w = math.sin(t * 10) * 2
  G.line(x - r * 0.4, y + r * 0.45, x - r * 0.15, y + r * 0.3 + w / 2, x + r * 0.15, y + r * 0.45, x + r * 0.4, y + r * 0.3)
  G.setLineWidth(1)
end

function V.rock(x, y)
  set(Ui.C.mid); G.polygon("fill", x - 12, y + 12, x - 13, y - 3, x - 5, y - 12, x + 7, y - 11, x + 13, y, x + 11, y + 12)
  set(Ui.C.white, 0.35); G.polygon("fill", x - 9, y - 2, x - 4, y - 9, x + 3, y - 9, x - 3, y - 4)
  set(Ui.C.ink); G.setLineWidth(1.3)
  G.polygon("line", x - 12, y + 12, x - 13, y - 3, x - 5, y - 12, x + 7, y - 11, x + 13, y, x + 11, y + 12)
  G.setLineWidth(1)
end

-- la terra: quattro fasce, sempre più scure verso il fondo
local function soil(y)
  local band = math.floor((y - 1) / 3)
  set(Ui.C.square); G.rectangle("fill", 0, y * C, S.W, C)
  set(Ui.C.dark, 0.16 * band); G.rectangle("fill", 0, y * C, S.W, C)
end

function V.draw(g, time)
  for y = 1, S.ROWS - 1 do soil(y) end
  set(Ui.C.mid, 0.7)
  for i = 0, 240 do G.rectangle("fill", (i * i * 37 + i * 101) % S.W, C + (i * i * 13 + i * 71) % (S.H - C), 2, 2) end
  set(Ui.C.accent); G.rectangle("fill", 0, C - 3, S.W, 3)
  set(Ui.C.panel)
  for y = 1, S.ROWS - 1 do
    for x = 0, S.COLS - 1 do
      if g.open[y * 100 + x] then
        G.rectangle("fill", x * C + 1, y * C + 1, C - 2, C - 2, 7)
        -- le gallerie vicine si uniscono
        if g.open[y * 100 + x + 1] then G.rectangle("fill", x * C + C - 8, y * C + 1, 16, C - 2) end
        if g.open[(y + 1) * 100 + x] then G.rectangle("fill", x * C + 1, y * C + C - 8, C - 2, 16) end
        if y == 1 then G.rectangle("fill", x * C + 1, y * C - 3, C - 2, 10) end
      end
    end
  end
  for _, r in ipairs(g.rocks) do
    local shake = r.state == "wobble" and math.sin(time * 50) * 2 or 0
    V.rock((r.x + 0.5) * C + shake, (r.y + 0.5) * C)
  end
  local px, py = Logic.pos(g.p)
  local x, y = (px + 0.5) * C, (py + 0.5) * C
  if g.hose and not g.deadT then
    local fx, fy = g.p.face[1], g.p.face[2]
    local ex, ey = x + fx * g.hose.len * C, y + fy * g.hose.len * C
    set(Ui.C.ink); G.setLineWidth(2); G.line(x + fx * 10, y + fy * 10, ex, ey); G.setLineWidth(1)
    G.circle("fill", ex, ey, 3, 8)
  end
  for i, e in ipairs(g.enemies) do
    local ex, ey = Logic.pos(e)
    V.monster((ex + 0.5) * C, (ey + 0.5) * C, e.air, e.ghost > 0, time + i)
  end
  if not g.deadT and (g.safe <= 0 or math.floor(time * 12) % 2 == 0) then
    V.digger(x, y, g.p.face, g.p.t < 1 and time or 0)
  end
end

function V.info(g)
  return { { "ROUND", string.format("%02d", g.stage) }, { "LIVES", tostring(g.lives), g.lives <= 1 },
           { "MONSTERS", tostring(#g.enemies) } }
end

return V
