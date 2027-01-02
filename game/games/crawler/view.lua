-- I disegni e i comandi di CRAWLER
local Ui    = require("core.ui")
local Logic = require("games.crawler.logic")
local S = Logic.S
local G = love.graphics
local C = S.CELL

local function set(c, a) G.setColor(c[1], c[2], c[3], a or 1) end

local V = { W = S.W, H = S.H, portrait = true }

V.keys = { left = { "left", "a" }, right = { "right", "d" }, up = { "up", "w" }, down = { "down", "s" },
           fire = { "space" } }
V.help = "ARROWS MOVE\nSPACE FIRE (HOLD)"
V.touchHelp = "DRAG ANYWHERE\nTO MOVE · IT FIRES\nWHILE YOU TOUCH"
V.legend = { { "←↑↓→", "MOVE" }, { "SPACE", "FIRE" } }
V.taps = { { "DRAG", "MOVE + FIRE" } }

-- col dito si trascina: il tiratore fa lo stesso spostamento (e spara)
local from
function V.pointer(_, x, y, phase, input, touch)
  if not touch then
    if phase == "move" or phase == "down" then input.fire = true end
    return
  end
  if phase == "down" then from = { x = x, y = y }
  elseif phase == "move" and from then
    local d = input.drag or { x = 0, y = 0 }
    input.drag = { x = d.x + (x - from.x) * 1.4, y = d.y + (y - from.y) * 1.4 }
    from = { x = x, y = y }
  end
  if phase ~= "up" then input.fire = true end
end

function V.shroom(x, y, hp)
  set(Ui.C.mid); G.rectangle("fill", x + 4, y + 6, 4, 5)
  set(Ui.C.dark); G.arc("fill", x + 6, y + 7, 5.5, math.pi, 2 * math.pi, 12)
  -- colpito: il cappello perde pezzi
  set(Ui.C.panel)
  if hp < 4 then G.rectangle("fill", x + 1, y + 1, 3, 3) end
  if hp < 3 then G.rectangle("fill", x + 8, y + 2, 3, 3) end
  if hp < 2 then G.rectangle("fill", x + 4, y + 4, 4, 3) end
end

function V.segment(x, y, head, dx, t)
  set(Ui.C.ink); G.setLineWidth(1.2)
  local w = math.sin(t) * 2
  G.line(x - 3, y + 4, x - 3 - w, y + 7); G.line(x + 3, y + 4, x + 3 + w, y + 7)
  set(head and Ui.C.ink or Ui.C.accent); G.circle("fill", x, y, 5.6, 16)
  if head then
    set(Ui.C.accent); G.circle("fill", x + dx * 2, y - 2, 1.7, 8); G.circle("fill", x + dx * 2, y + 2, 1.7, 8)
    set(Ui.C.ink); G.line(x + dx * 4, y - 3, x + dx * 8, y - 6); G.line(x + dx * 4, y + 3, x + dx * 8, y + 6)
  else
    set(Ui.C.white, 0.5); G.circle("fill", x - 1.5, y - 2, 1.5, 8)
  end
  G.setLineWidth(1)
end

function V.gun(x, y)
  set(Ui.C.ink); G.rectangle("fill", x - 6, y - 1, 12, 7, 2); G.rectangle("fill", x - 2, y - 8, 4, 8, 1)
  set(Ui.C.accent); G.rectangle("fill", x - 1, y - 8, 2, 3); G.circle("fill", x, y + 2.5, 2, 8)
end

function V.draw(g, time)
  set(Ui.C.line, 0.6)
  G.rectangle("fill", 0, S.ZONE * C, S.W, 1)
  for k, hp in pairs(g.shrooms) do V.shroom((k % 100) * C, math.floor(k / 100) * C, hp) end
  local t = math.min(1, g.tick)
  for _, ch in ipairs(g.chains) do
    for i = #ch.cells, 1, -1 do
      local c = ch.cells[i]
      local x, y = (c.px + (c.x - c.px) * t + 0.5) * C, (c.py + (c.y - c.py) * t + 0.5) * C
      V.segment(x, y, i == 1, ch.dx, time * 20 + i * 2)
    end
  end
  local s = g.spider
  if s then
    set(Ui.C.ink); G.setLineWidth(1.3)
    for i = -1, 1, 2 do
      local w = math.sin(time * 24) * 2 * i
      G.line(s.x, s.y, s.x + i * 8, s.y - 6 + w, s.x + i * 11, s.y + 3)
      G.line(s.x, s.y, s.x + i * 6, s.y + 2 - w, s.x + i * 8, s.y + 8)
    end
    G.circle("fill", s.x, s.y, 5, 14)
    set(Ui.C.accent); G.circle("fill", s.x - 2, s.y - 1, 1.5, 6); G.circle("fill", s.x + 2, s.y - 1, 1.5, 6)
    G.setLineWidth(1)
  end
  if g.bullet then set(Ui.C.accent); G.rectangle("fill", g.bullet.x - 1.2, g.bullet.y - 6, 2.4, 9) end
  if not g.over and (g.safe <= 0 or math.floor(time * 12) % 2 == 0) then V.gun(g.px, g.py) end
end

function V.info(g)
  return { { "WAVE", string.format("%02d", g.stage) }, { "LIVES", tostring(g.lives), g.lives <= 1 } }
end

return V
