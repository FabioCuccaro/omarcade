-- I disegni e i comandi di SKYGUARD
local Ui    = require("core.ui")
local Fonts = require("core.fonts")
local Logic = require("games.skyguard.logic")
local S = Logic.S
local G = love.graphics

local function set(c, a) G.setColor(c[1], c[2], c[3], a or 1) end

local V = { W = S.W, H = S.H }

V.keys = { left = { "left", "a" }, right = { "right", "d" }, up = { "up", "w" }, down = { "down", "s" },
           fire = { "space", "return" } }
V.help = "AIM: MOUSE OR ARROWS\nCLICK / SPACE FIRE"
V.touchHelp = "TAP THE SKY\nTO FIRE THERE"
V.legend = { { "←↑↓→", "AIM" }, { "SPACE", "FIRE" } }
V.taps = { { "TAP", "FIRE" } }

function V.pointer(_, x, y, phase, input, touch)
  input.aim = { x = x, y = y }
  if phase == "down" then
    input.shots = input.shots or {}
    input.shots[#input.shots + 1] = { x = x, y = y }
  end
end

local SKYLINE = { { -17, 9, 7 }, { -9, 16, 8 }, { 0, 12, 8 }, { 9, 7, 8 } }

function V.city(x, y, alive)
  if alive then
    for _, b in ipairs(SKYLINE) do
      set(Ui.C.ink); G.rectangle("fill", x + b[1], y - b[2], b[3], b[2])
      set(Ui.C.accent)
      for wy = y - b[2] + 3, y - 3, 5 do G.rectangle("fill", x + b[1] + 2, wy, 2, 2) end
    end
  else
    set(Ui.C.mid); G.polygon("fill", x - 16, y, x - 8, y - 4, x - 2, y - 2, x + 6, y - 5, x + 16, y)
  end
end

function V.draw(g, time)
  set(Ui.C.line)
  for i = 0, 70 do G.rectangle("fill", (i * 137) % S.W, (i * 71) % (S.GROUND - 40), 1.5, 1.5) end

  G.setLineWidth(1.2)
  for _, e in ipairs(g.enemies) do
    set(Ui.C.accent, 0.55); G.line(e.x0, e.y0, e.x, e.y)
    set(Ui.C.accent); G.circle("fill", e.x, e.y, e.split and 3.4 or 2.4, 10)
  end
  for _, r in ipairs(g.rockets) do
    set(Ui.C.mid, 0.8); G.line(r.x0, S.GROUND - 10, r.x, r.y)
    set(Ui.C.ink); G.circle("fill", r.x, r.y, 2.2, 8)
    local k = 4
    G.line(r.tx - k, r.ty - k, r.tx + k, r.ty + k)
    G.line(r.tx - k, r.ty + k, r.tx + k, r.ty - k)
  end
  local flick = math.floor(time * 18) % 2 == 0
  for _, b in ipairs(g.blasts) do
    set(Ui.C.accent, 0.85); G.circle("fill", b.x, b.y, b.r, 32)
    set(flick and Ui.C.white or Ui.C.ink); G.circle("fill", b.x, b.y, b.r * 0.55, 24)
    set(Ui.C.accent); G.circle("fill", b.x, b.y, b.r * 0.25, 16)
  end

  set(Ui.C.dark); G.rectangle("fill", 0, S.GROUND, S.W, S.H - S.GROUND)
  set(Ui.C.ink); G.rectangle("fill", 0, S.GROUND, S.W, 2)
  for _, c in ipairs(g.cities) do V.city(c.x, S.GROUND, c.alive) end
  for _, b in ipairs(g.bases) do
    set(Ui.C.dark); G.polygon("fill", b.x - 24, S.GROUND, b.x - 11, S.GROUND - 10, b.x + 11, S.GROUND - 10, b.x + 24, S.GROUND)
    if b.alive then
      for i = 0, b.ammo - 1 do
        set(i < 3 and b.ammo <= 3 and Ui.C.accent or Ui.C.white)
        G.rectangle("fill", b.x - 14 + (i % 6) * 5, S.GROUND + 5 + math.floor(i / 6) * 8, 3, 6)
      end
      if b.ammo == 0 then Ui.text("OUT", b.x - 30, S.GROUND + 6, Ui.C.accent, Fonts.tiny, "center", 60) end
    end
  end

  set(Ui.C.ink); G.setLineWidth(1.5)
  G.circle("line", g.cx, g.cy, 6, 16)
  G.line(g.cx - 11, g.cy, g.cx - 3, g.cy); G.line(g.cx + 3, g.cy, g.cx + 11, g.cy)
  G.line(g.cx, g.cy - 11, g.cx, g.cy - 3); G.line(g.cx, g.cy + 3, g.cx, g.cy + 11)
  G.setLineWidth(1)
end

function V.info(g)
  local cities, ammo = 0, 0
  for _, c in ipairs(g.cities) do if c.alive then cities = cities + 1 end end
  for _, b in ipairs(g.bases) do ammo = ammo + b.ammo end
  return { { "WAVE", string.format("%02d", g.stage) }, { "CITIES", tostring(cities), cities <= 2 },
           { "ROCKETS", string.format("%02d", ammo), ammo <= 5 } }
end

return V
