-- I disegni e i comandi di PINBALL
local Ui    = require("core.ui")
local Fonts = require("core.fonts")
local Platform = require("core.platform")
local Logic = require("games.pinball.logic")
local S = Logic.S
local G = love.graphics

local function set(c, a) G.setColor(c[1], c[2], c[3], a or 1) end

local V = { W = S.W, H = S.H, portrait = true }

V.keys = { left = { "left", "a", "z" }, right = { "right", "d", "m" }, launch = { "space", "down", "return" } }
V.buttons = {
  { id = "left",   label = "FLIP", side = "left",  x = 14, y = 190, w = 124, h = 140 },
  { id = "right",  label = "FLIP", side = "right", x = 14, y = 226, w = 124, h = 104 },
  { id = "launch", label = "LAUNCH", side = "right", x = 14, y = 162, w = 124, h = 54 },
}
V.help = "← / → FLIPPERS\nSPACE LAUNCH"
V.legend = { { "←/→", "FLIP" }, { "SPACE", "LAUNCH" } }
V.taps = { { "TAP", "LEFT / RIGHT" } }

function V.pointer(_, x, _, phase, input, touch)
  if phase == "up" or phase == "hover" then return end
  if touch then input[x < S.W / 2 and "left" or "right"] = true end
  if phase == "down" then input.tap = true end
end

local function seg(s, w, color)
  set(color); G.setLineWidth(w)
  G.line(s[1], s[2], s[3], s[4])
  G.circle("fill", s[1], s[2], w / 2, 8); G.circle("fill", s[3], s[4], w / 2, 8)
  G.setLineWidth(1)
end

function V.bumper(x, y, r, on)
  set(on and Ui.C.accent or Ui.C.dark); G.circle("fill", x, y, r, 32)
  set(Ui.C.white); G.circle("fill", x, y, r - 4, 32)
  set(on and Ui.C.ink or Ui.C.accent); G.circle("fill", x, y, r - 8, 24)
end

function V.flipperShape(x1, y1, x2, y2)
  local dx, dy = x2 - x1, y2 - y1
  local d = math.sqrt(dx * dx + dy * dy)
  local nx, ny = -dy / d, dx / d
  set(Ui.C.accent)
  G.polygon("fill", x1 + nx * 6, y1 + ny * 6, x2 + nx * 3, y2 + ny * 3, x2 - nx * 3, y2 - ny * 3, x1 - nx * 6, y1 - ny * 6)
  G.circle("fill", x1, y1, 6, 16); G.circle("fill", x2, y2, 3, 12)
  set(Ui.C.ink); G.circle("fill", x1, y1, 2, 8)
end

function V.ball(x, y)
  set(Ui.C.dark); G.circle("fill", x, y, S.R, 20)
  set(Ui.C.white, 0.85); G.circle("fill", x - 1.5, y - 1.7, 1.8, 10)
  set(Ui.C.ink); G.circle("line", x, y, S.R, 20)
end

function V.draw(g, time)
  -- disegni sul piano: cerchi sottili e il moltiplicatore
  set(Ui.C.line)
  G.circle("line", 109, 112, 66, 48)
  G.circle("line", 109, 226, 22, 32)
  Ui.text("x" .. g.stage, 59, 217, g.stage > 1 and Ui.C.accent or Ui.C.mid, Fonts.small, "center", 100)
  for _, w in ipairs(Logic.WALLS) do seg(w, 3, Ui.C.ink) end
  if g.inPlay then seg(Logic.GATE, 2, Ui.C.mid) end
  for n, s in ipairs(Logic.SLINGS) do
    local side = n == 1 and -1 or 1
    set(g.glow["s" .. n] and Ui.C.accent or Ui.C.square)
    G.polygon("fill", s[1], s[2], s[3], s[4], s[1] + side * 2, s[4] - 8)
    seg(s, 3, g.glow["s" .. n] and Ui.C.accent or Ui.C.dark)
  end
  for i, t in ipairs(Logic.TARGETS) do seg(t, 5, g.lit[i] and Ui.C.accent or Ui.C.mid) end
  for i, c in ipairs(S.BUMPERS) do V.bumper(c[1], c[2], S.BUMPER_R, g.glow["b" .. i]) end
  for n = 1, 2 do V.flipperShape(Logic.flipper(g, n)) end
  -- la molla
  set(Ui.C.mid)
  local top = 320
  for i = 0, 3 do G.line(217, top + 2 + i * 5, 229, top + 5 + i * 5) end
  G.rectangle("fill", 216, top, 14, 3)
  V.ball(g.ball.x, g.ball.y)
  if g.wait and not g.over and math.floor(time * 2.5) % 2 == 0 then
    Ui.text(Platform.touch and "TAP TO LAUNCH" or "SPACE TO LAUNCH", 39, 172, Ui.C.accent, Fonts.tiny, "center", 140)
  end
  if g.save > 0 and not g.wait then
    Ui.text("SAVE", 59, 318, Ui.C.mid, Fonts.tiny, "center", 100)
  end
end

function V.info(g)
  return { { "BALL", math.min(g.balls, g.used + 1) .. "-" .. g.balls }, { "BONUS", "x" .. g.stage, g.stage > 1 } }
end

return V
