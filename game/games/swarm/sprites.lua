-- =========================================================
-- games/swarm/sprites.lua – insetti, torri e core
-- Tutto disegnato con forme lisce, centrato in x, y. Ogni specie e
-- ogni torre ha una SAGOMA diversa, così in LIGHT e DARK (solo grigi e
-- arancione) si riconoscono senza colori; PAPER e TABLE aggiungono
-- prato, sabbia e qualche tinta (Theme.hue).
-- =========================================================

local Theme = require("core.theme")
local Ui    = require("core.ui")

local M = {}

local function mix(a, b, k)
  return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k, 1 }
end

-- I colori di adesso, ricalcolati solo quando cambia il tema
local cache, cacheName
function M.colors()
  if cacheName == Theme.name then return cache end
  local C, c = Ui.C, nil
  if Theme.classic then
    local function shell(name) return mix(Theme.SETS.paper.stoneDark, Theme.hue(name), 0.6) end
    c = { ground = Theme.dark and C.sunken or mix(C.panel, Theme.hue("green"), 0.3),
          plot = Theme.dark and mix(C.sunken, C.line, 0.45) or mix(C.panel, Theme.hue("green"), 0.5),
          road = C.boardLight, edge = C.square, arrow = C.square, rock = C.absent,
          bug = C.stoneDark, wing = C.stoneLight, chill = mix(C.stoneDark, { 0.35, 0.65, 0.95, 1 }, 0.75),
          ant = C.stoneDark, mite = shell("red"), beetle = shell("blue"), moth = shell("purple"), queen = shell("orange"),
          dart = Theme.hue("orange"), blast = Theme.hue("red"), chillTower = Theme.hue("blue"), lance = Theme.hue("purple") }
  else
    c = { ground = C.sunken, plot = Theme.dark and C.line or C.square, road = C.white, edge = C.line,
          arrow = C.line, rock = Theme.dark and C.line or C.absent,
          bug = C.ink, wing = C.mid, chill = C.mid,
          ant = C.ink, mite = C.ink, beetle = C.dark, moth = C.ink, queen = C.accent,
          dart = C.ink, blast = C.ink, chillTower = C.ink, lance = C.ink }
  end
  cache, cacheName = c, Theme.name
  return c
end

-- ---------------------------------------------------------
-- Insetti: size = lunghezza in pixel, angle = direzione,
-- walked = strada fatta (muove le zampe), cold = rallentato
-- ---------------------------------------------------------
local function legs(n, reach, spread, walked)
  love.graphics.setLineWidth(0.05)
  for i = 1, n do
    local at = (i - (n + 1) / 2) * spread
    local swing = math.sin(walked * 14 + i * 2.1) * 0.09
    love.graphics.line(at, 0, at + swing, reach)
    love.graphics.line(at, 0, at - swing, -reach)
  end
end

local SHAPES = {}

function SHAPES.ant(c, body, walked)
  love.graphics.setColor(body)
  legs(3, 0.36, 0.2, walked)
  love.graphics.ellipse("fill", -0.3, 0, 0.24, 0.18)
  love.graphics.ellipse("fill", 0.02, 0, 0.13, 0.11)
  love.graphics.circle("fill", 0.3, 0, 0.15)
end

function SHAPES.mite(c, body, walked)
  love.graphics.setColor(body)
  legs(4, 0.55, 0.22, walked)
  love.graphics.circle("fill", 0, 0, 0.36)
  love.graphics.setColor(c.road)
  love.graphics.circle("fill", 0.16, 0, 0.1)
end

function SHAPES.beetle(c, body, walked)
  love.graphics.setColor(c.bug)
  legs(3, 0.46, 0.26, walked)
  love.graphics.circle("fill", 0.36, 0, 0.17)
  love.graphics.ellipse("fill", -0.08, 0, 0.44, 0.37)
  -- il guscio, con la riga in mezzo
  love.graphics.setColor(body)
  love.graphics.ellipse("fill", -0.09, 0, 0.36, 0.29)
  love.graphics.setColor(c.bug)
  love.graphics.setLineWidth(0.06)
  love.graphics.line(-0.45, 0, 0.27, 0)
end

function SHAPES.moth(c, body, walked)
  local open = 0.75 + 0.25 * math.sin(walked * 22)
  for side = -1, 1, 2 do
    for pass = 1, 2 do
      love.graphics.setColor(pass == 1 and c.bug or c.wing)
      local k = pass == 1 and 0.05 or 0
      love.graphics.ellipse("fill", 0.08, side * 0.3 * open, 0.2 + k, 0.24 * open + k)
      love.graphics.ellipse("fill", -0.2, side * 0.22 * open, 0.16 + k, 0.17 * open + k)
    end
  end
  love.graphics.setColor(body)
  love.graphics.ellipse("fill", 0, 0, 0.36, 0.09)
end

function SHAPES.queen(c, body, walked)
  love.graphics.setColor(c.bug)
  legs(3, 0.38, 0.17, walked)
  love.graphics.ellipse("fill", -0.24, 0, 0.3, 0.24)
  love.graphics.setColor(body)
  for i = 0, 2 do
    local h = ({ 0.13, 0.18, 0.13 })[i + 1]
    love.graphics.rectangle("fill", -0.41 + i * 0.14, -h, 0.07, 2 * h, 0.03)
  end
  love.graphics.setColor(c.bug)
  love.graphics.ellipse("fill", 0.12, 0, 0.14, 0.13)
  love.graphics.circle("fill", 0.33, 0, 0.13)
  -- la corona
  love.graphics.setColor(body)
  for i = -1, 1 do love.graphics.circle("fill", 0.4 - math.abs(i) * 0.05, i * 0.1, 0.045) end
end

function M.bug(kind, x, y, size, angle, walked, cold)
  local c = M.colors()
  love.graphics.push()
  love.graphics.translate(x, y)
  love.graphics.rotate(angle or 0)
  love.graphics.scale(size)
  SHAPES[kind](c, c[kind], walked or 0)
  love.graphics.pop()
  love.graphics.setLineWidth(1)
  if cold then
    -- tre fiocchi intorno a chi è rallentato
    love.graphics.setColor(c.chill)
    for i = 1, 3 do
      local a = i * 2.1 + Ui.time * 1.5
      love.graphics.circle("fill", x + math.cos(a) * size * 0.62, y + math.sin(a) * size * 0.62, 1.6)
    end
  end
end

-- ---------------------------------------------------------
-- Torri: base in rilievo + il pezzo che punta. kick = 1..0 rinculo
-- ---------------------------------------------------------
local HEADS = {}

function HEADS.dart(s, k)
  love.graphics.polygon("fill", s * (0.36 - k * 0.1), 0, -s * 0.22, -s * 0.22, -s * 0.1, 0, -s * 0.22, s * 0.22)
end

function HEADS.blast(s, k)
  love.graphics.circle("fill", -s * 0.04, 0, s * 0.22)
  love.graphics.rectangle("fill", -k * s * 0.1, -s * 0.12, s * 0.32, s * 0.24, 1)
end

function HEADS.chill(s, k)
  love.graphics.setLineWidth(s * 0.075)
  for i = 0, 2 do
    local a = i * math.pi / 3
    local r = s * (0.3 + 0.06 * k)
    love.graphics.line(math.cos(a) * r, math.sin(a) * r, -math.cos(a) * r, -math.sin(a) * r)
  end
  love.graphics.circle("fill", 0, 0, s * 0.1)
end

function HEADS.lance(s, k)
  love.graphics.rectangle("fill", -s * (0.3 + 0.1 * k), -s * 0.045, s * 0.72, s * 0.09)
  love.graphics.polygon("fill", -s * 0.26, 0, -s * 0.08, -s * 0.17, s * 0.1, 0, -s * 0.08, s * 0.17)
end

-- s = lato della casella; alpha per l'anteprima; color al posto del suo
function M.tower(id, x, y, s, level, angle, kick, alpha)
  local c = M.colors()
  alpha = alpha or 1
  local h = s * 0.42
  love.graphics.setColor(Ui.alpha(c.edge, alpha))
  love.graphics.rectangle("fill", x - h, y - h + 1.5, 2 * h, 2 * h, s * 0.14)
  love.graphics.setColor(Ui.alpha(Ui.C.white, alpha))
  love.graphics.rectangle("fill", x - h, y - h, 2 * h, 2 * h, s * 0.14)
  love.graphics.setColor(Ui.alpha(Ui.C.mid, alpha))
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", x - h, y - h, 2 * h, 2 * h, s * 0.14)

  love.graphics.setColor(Ui.alpha(id == "chill" and c.chillTower or c[id], alpha))
  love.graphics.push()
  love.graphics.translate(x, y - (level and s * 0.05 or 0))
  love.graphics.rotate(id == "chill" and 0 or angle or -math.pi / 2)
  HEADS[id](s, kick or 0)
  love.graphics.pop()
  love.graphics.setLineWidth(1)

  if level then
    love.graphics.setColor(Ui.alpha(Ui.C.accent, alpha))
    for i = 1, level do
      love.graphics.circle("fill", x + (i - (level + 1) / 2) * s * 0.16, y + s * 0.32, s * 0.055)
    end
  end
end

-- Il core: un nucleo che pulsa; health = 0..1, hurt = 0..1 appena morso
function M.core(x, y, s, health, hurt)
  local c = M.colors()
  love.graphics.setColor(c.bug)
  love.graphics.circle("fill", x, y, s * 0.46)
  love.graphics.setColor(c.road)
  love.graphics.circle("fill", x, y, s * 0.37)
  love.graphics.setColor(Ui.C.mark)
  local beat = 1 + 0.06 * math.sin(Ui.time * 4) + 0.2 * (hurt or 0)
  love.graphics.circle("fill", x, y, s * (0.1 + 0.17 * health) * beat)
end

function M.rock(x, y, s)
  love.graphics.setColor(M.colors().rock)
  love.graphics.ellipse("fill", x - s * 0.1, y + s * 0.04, s * 0.24, s * 0.2)
  love.graphics.ellipse("fill", x + s * 0.18, y + s * 0.12, s * 0.15, s * 0.12)
end

return M
