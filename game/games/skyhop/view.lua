-- I disegni e i comandi di SKYHOP
local Ui    = require("core.ui")
local Logic = require("games.skyhop.logic")
local S = Logic.S
local G = love.graphics

local function set(c, a) G.setColor(c[1], c[2], c[3], a or 1) end

local V = { W = S.W, H = S.H, portrait = true }

V.keys = { left = { "left", "a" }, right = { "right", "d" } }
V.buttons = {
  { id = "left",  label = "◀", side = "left",  x = 14, y = 200, w = 124, h = 128 },
  { id = "right", label = "▶", side = "right", x = 14, y = 200, w = 124, h = 128 },
}
V.help = "←/→ STEER\nJUMPS ARE AUTOMATIC"
V.legend = { { "←/→", "STEER" } }
V.taps = { { "HOLD", "LEFT / RIGHT" } }

-- sul campo: tenere giù la metà sinistra o destra
function V.pointer(_, x, _, phase, input, touch)
  if phase == "up" or phase == "hover" then return end
  input[x < S.W / 2 and "left" or "right"] = true
end

-- il saltatore: una manopola con occhi e due piedi
function V.hopper(x, y, face, vy)
  local stretch = math.max(-0.18, math.min(0.18, -vy / 2000))
  G.push()
  G.translate(x, y)
  G.scale(1 - stretch, 1 + stretch)
  set(Ui.C.ink)
  local leg = vy < 0 and 3 or 0
  G.rectangle("fill", -8, 7 + leg, 5, 3); G.rectangle("fill", 3, 7 + leg, 5, 3)
  set(Ui.C.accent); G.circle("fill", 0, 0, S.R, 24)
  set(Ui.C.white)
  G.circle("fill", face * 3 - 3, -2, 2.8, 12); G.circle("fill", face * 3 + 3, -2, 2.8, 12)
  set(Ui.C.stoneDark)
  G.circle("fill", face * 4 - 3, -2, 1.4, 8); G.circle("fill", face * 4 + 3, -2, 1.4, 8)
  set(Ui.C.ink); G.rectangle("fill", -0.8, -S.R - 5, 1.6, 5); G.circle("fill", 0, -S.R - 5, 2, 8)
  G.pop()
end

function V.platform(p)
  if p.kind == "crack" then
    set(Ui.C.mid)
    local d = p.broken and 5 or 0
    G.rectangle("fill", p.x, p.y + d, p.w / 2 - 2, 6, 2)
    G.rectangle("fill", p.x + p.w / 2 + 2, p.y + d * 1.6, p.w / 2 - 2, 6, 2)
    return
  end
  set(p.kind == "move" and Ui.C.dark or Ui.C.ink)
  G.rectangle("fill", p.x, p.y, p.w, 7, 3)
  if p.kind == "move" then
    set(Ui.C.accent)
    G.polygon("fill", p.x + 5, p.y + 3.5, p.x + 10, p.y + 1, p.x + 10, p.y + 6)
    G.polygon("fill", p.x + p.w - 5, p.y + 3.5, p.x + p.w - 10, p.y + 1, p.x + p.w - 10, p.y + 6)
  elseif p.kind == "spring" then
    set(Ui.C.accent)
    local h = p.used and 11 or 7
    G.setLineWidth(1.5)
    local cx = p.x + p.w / 2
    for i = 0, 2 do G.line(cx - 6, p.y - i * h / 3, cx + 6, p.y - (i + 1) * h / 3) end
    G.rectangle("fill", cx - 8, p.y - h - 3, 16, 3)
    G.setLineWidth(1)
  end
end

function V.draw(g, time)
  -- quadretti di sfondo che scorrono con la salita: danno la velocità
  set(Ui.C.line, 0.7)
  local off = g.climbed * 0.4 % 32
  for x = 16, S.W, 32 do
    for y = off - 32, S.H, 32 do G.rectangle("fill", x - 1, y - 1, 2, 2) end
  end
  for _, p in ipairs(g.plats) do V.platform(p) end
  for _, d in ipairs(g.drones) do
    set(Ui.C.ink)
    G.rectangle("fill", d.x - 12, d.y - 5, 24, 10, 5)
    G.setLineWidth(1.5)
    local s = math.abs(math.sin(time * 30)) * 7
    G.line(d.x - 10 - s, d.y - 9, d.x - 10 + s, d.y - 9); G.line(d.x + 10 - s, d.y - 9, d.x + 10 + s, d.y - 9)
    G.setLineWidth(1)
    set(Ui.C.accent); G.circle("fill", d.x, d.y, 3, 10)
  end
  if not g.over then
    V.hopper(g.x, g.y, g.face, g.vy)
    -- il bordo è "ciclico": si vede la metà che rientra dall'altra parte
    if g.x < S.R then V.hopper(g.x + S.W, g.y, g.face, g.vy) end
    if g.x > S.W - S.R then V.hopper(g.x - S.W, g.y, g.face, g.vy) end
  end
end

function V.info(g)
  return { { "ZONE", string.format("%02d", g.stage) }, { "HEIGHT", string.format("%05d", math.floor(g.climbed / 10)) } }
end

return V
