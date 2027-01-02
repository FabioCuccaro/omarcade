-- I disegni e i comandi di TRAILS
local Ui     = require("core.ui")
local Arcade = require("core.arcade")
local Logic  = require("games.trails.logic")
local S = Logic.S
local G = love.graphics
local C = S.CELL

local function set(c, a) G.setColor(c[1], c[2], c[3], a or 1) end

local V = { W = S.W, H = S.H }

V.keys = { left = { "left", "a" }, right = { "right", "d" }, up = { "up", "w" }, down = { "down", "s" } }
V.buttons = Arcade.dpad()
V.help = "ARROWS TURN\nDON'T HIT ANYTHING"
V.legend = { { "←↑↓→", "TURN" } }
V.taps = { { "SWIPE", "TURN" } }

-- swipe sul campo, anche più svolte senza alzare il dito
local from
function V.pointer(_, x, y, phase, input, touch)
  if not touch then return end
  if phase == "down" then from = { x = x, y = y }
  elseif phase == "move" and from then
    local dx, dy = x - from.x, y - from.y
    if math.max(math.abs(dx), math.abs(dy)) > 16 then
      if math.abs(dx) > math.abs(dy) then input.steer = dx > 0 and "right" or "left"
      else input.steer = dy > 0 and "down" or "up" end
      from = { x = x, y = y }
    end
  end
end

local TONES = { "accent", "ink", "mid", "dark" }

function V.trail(path, color, alive, time)
  local pts = {}
  for _, p in ipairs(path) do pts[#pts + 1] = (p[1] + 0.5) * C; pts[#pts + 1] = (p[2] + 0.5) * C end
  local a = alive and 1 or 0.35
  G.setLineJoin("miter")
  if #pts >= 4 then
    set(color, 0.22 * a); G.setLineWidth(10); G.line(pts)
    set(color, a); G.setLineWidth(4.5); G.line(pts)
  end
  G.setLineWidth(1)
  local x, y = pts[#pts - 1], pts[#pts]
  if alive then
    set(color); G.rectangle("fill", x - 5, y - 5, 10, 10, 3)
    set(Ui.C.white); G.rectangle("fill", x - 2, y - 2, 4, 4, 1)
    set(color, 0.5 + 0.3 * math.sin(time * 10)); G.rectangle("line", x - 7, y - 7, 14, 14, 4)
  end
end

function V.draw(g, time)
  set(Ui.C.line, 0.5)
  for x = 4, S.COLS - 1, 4 do G.rectangle("fill", x * C, 0, 1, S.H) end
  for y = 4, S.ROWS - 1, 4 do G.rectangle("fill", 0, y * C, S.W, 1) end
  for i, b in ipairs(g.bikes) do V.trail(b.path, Ui.C[TONES[i]], b.alive, time) end
  if g.ready > 0 and not g.over then
    local b = g.bikes[1]
    Ui.text("YOU", (b.x + 0.5) * C - 30, (b.y + 0.5) * C - 24, Ui.C.accent, nil, "center", 60)
  end
end

function V.info(g)
  local alive = 0
  for i = 2, #g.bikes do if g.bikes[i].alive then alive = alive + 1 end end
  return { { "ROUND", string.format("%02d", g.stage) }, { "BIKES", tostring(g.lives), g.lives <= 1 },
           { "RIVALS", tostring(alive) } }
end

return V
