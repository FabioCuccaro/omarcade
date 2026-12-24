-- =========================================================
-- games/swarm/sprites.lua – insetti, torri, core e terreno
-- Tutto disegnato con forme lisce, centrato in x, y. Ogni specie e
-- ogni torre ha una SAGOMA diversa, così in LIGHT e DARK (solo grigi e
-- arancione) si riconoscono senza colori; PAPER e TABLE aggiungono
-- prato, sabbia e qualche tinta (Theme.hue).
--
-- Il dettaglio nasce sempre dallo stesso trucco: ogni colore ha tre
-- toni { base, hi, lo } (luce in alto, ombra in basso) e ogni oggetto
-- si disegna a strati: ombra a terra, sagoma scura, base, luce.
-- =========================================================

local Theme = require("core.theme")
local Ui    = require("core.ui")

local M = {}

local g = love.graphics
local BLACK, WHITE = { 0, 0, 0, 1 }, { 1, 1, 1, 1 }

local function mix(a, b, k)
  return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k, 1 }
end

-- I tre toni di un colore
local function tones(c)
  return { base = c, hi = mix(c, WHITE, 0.38), lo = mix(c, BLACK, 0.38) }
end

-- I colori di adesso, ricalcolati solo quando cambia il tema
local cache, cacheName
function M.colors()
  if cacheName == Theme.name then return cache end
  local C, c = Ui.C, nil
  if Theme.classic then
    local dark = Theme.SETS.paper.stoneDark
    local function shell(name) return tones(mix(dark, Theme.hue(name), 0.6)) end
    local grass = Theme.dark and mix(C.sunken, C.line, 0.1) or mix(C.panel, Theme.hue("green"), 0.32)
    c = { ground = grass, groundEdge = mix(grass, BLACK, 0.25), plot = mix(grass, Theme.dark and WHITE or BLACK, 0.07),
          tuft = mix(grass, Theme.hue("green"), Theme.dark and 0.35 or 0.45), petal = mix(grass, WHITE, 0.75),
          road = C.boardLight, edge = C.square, rut = mix(C.boardLight, C.square, 0.28),
          arrow = mix(C.boardLight, C.square, 0.8),
          rock = tones(mix(C.absent, { 0.5, 0.5, 0.5, 1 }, 0.4)), bug = tones(dark), wing = C.stoneLight,
          eye = C.stoneLight, chill = mix(dark, { 0.35, 0.65, 0.95, 1 }, 0.8),
          ant = tones(mix(dark, Theme.hue("orange"), 0.16)), mite = shell("red"), beetle = shell("blue"),
          moth = shell("purple"), queen = tones(mix(dark, Theme.hue("orange"), 0.85)),
          dart = tones(Theme.hue("orange")), blast = tones(Theme.hue("red")),
          frost = tones(Theme.hue("blue")), lance = tones(Theme.hue("purple")) }
  else
    local ground = C.sunken
    local ink = tones(C.ink)
    c = { ground = ground, groundEdge = mix(ground, BLACK, Theme.dark and 0.5 or 0.12),
          plot = mix(ground, Theme.dark and WHITE or BLACK, 0.045),
          tuft = mix(ground, Theme.dark and WHITE or BLACK, 0.16),
          road = C.white, edge = Theme.dark and mix(C.line, WHITE, 0.08) or C.line,
          rut = mix(C.white, Theme.dark and WHITE or BLACK, 0.07), arrow = mix(C.white, C.mid, 0.55),
          rock = tones(Theme.dark and C.line or C.absent), bug = ink, wing = Theme.dark and C.dark or C.line,
          eye = C.white, chill = C.mid,
          ant = ink, mite = ink, beetle = tones(Theme.dark and C.mid or C.dark), moth = ink, queen = tones(C.accent),
          dart = ink, blast = ink, frost = ink, lance = ink }
  end
  c.steel = tones(mix(Ui.C.white, Ui.C.mid, 0.45))
  c.plate = mix(Ui.C.white, Ui.C.mid, 0.16)
  cache, cacheName = c, Theme.name
  return c
end

local function shadow(x, y, rx, ry, a)
  g.setColor(0, 0, 0, a or (Theme.dark and 0.45 or 0.16))
  g.ellipse("fill", x, y, rx, ry)
end

-- =========================================================
-- Insetti: size = lunghezza in pixel, angle = direzione,
-- walked = strada fatta (muove le zampe), cold = rallentato.
-- Le forme sono in "unità insetto": lungo 1, muso verso destra.
-- =========================================================

-- Zampe con il ginocchio: anca, ginocchio in fuori, piede che oscilla
local function legs(color, n, reach, spread, walked, width)
  g.setColor(color)
  g.setLineWidth(width or 0.05)
  for i = 1, n do
    local at = (i - (n + 1) / 2) * spread
    local lean = at * 0.7
    for side = -1, 1, 2 do
      local swing = math.sin(walked * 14 + i * 2.1 + side) * 0.09
      g.line(at, 0, at + lean * 0.6 + swing * 0.5, side * reach * 0.62, at + lean + swing, side * reach)
    end
  end
end

local function antennae(color, x, len, walked)
  g.setColor(color)
  g.setLineWidth(0.04)
  local wave = math.sin(walked * 9) * 0.04
  for side = -1, 1, 2 do
    g.line(x, side * 0.05, x + len * 0.55, side * (0.13 + wave), x + len, side * (0.1 + wave))
  end
end

local function eyes(c, x, y, r)
  for side = -1, 1, 2 do
    g.setColor(c.eye)
    g.circle("fill", x, side * y, r, 10)
  end
end

local SHAPES = {}

function SHAPES.ant(c, t, walked)
  legs(t.lo, 3, 0.36, 0.17, walked)
  antennae(t.lo, 0.38, 0.2, walked)
  g.setColor(t.base)
  g.ellipse("fill", -0.3, 0, 0.23, 0.18)
  g.ellipse("fill", 0.03, 0, 0.15, 0.115)
  g.circle("fill", 0.31, 0, 0.15)
  -- anelli dell'addome e luce sui tre pezzi
  g.setColor(t.hi)
  g.setLineWidth(0.03)
  g.line(-0.3, -0.16, -0.33, 0, -0.3, 0.16)
  g.line(-0.41, -0.13, -0.43, 0, -0.41, 0.13)
  g.ellipse("fill", -0.21, -0.07, 0.07, 0.035)
  g.ellipse("fill", 0.05, -0.05, 0.06, 0.025)
  eyes(c, 0.36, 0.085, 0.035)
end

function SHAPES.mite(c, t, walked)
  legs(t.lo, 4, 0.56, 0.2, walked * 1.3)
  g.setColor(t.lo)
  g.circle("fill", 0, 0, 0.37)
  g.setColor(t.base)
  g.circle("fill", 0.01, 0, 0.33)
  g.circle("fill", 0.33, 0, 0.13)
  g.setColor(t.hi)
  g.ellipse("fill", -0.03, -0.16, 0.16, 0.06)
  for i = -1, 1 do g.circle("fill", -0.17, i * 0.13, 0.035, 8) end
  eyes(c, 0.37, 0.07, 0.05)
end

function SHAPES.beetle(c, t, walked)
  legs(c.bug.base, 3, 0.47, 0.24, walked, 0.06)
  antennae(c.bug.base, 0.45, 0.14, walked)
  g.setColor(c.bug.base)
  g.circle("fill", 0.38, 0, 0.16)
  g.ellipse("fill", -0.08, 0, 0.45, 0.37)
  g.setColor(c.bug.hi)                         -- mandibole
  g.setLineWidth(0.045)
  g.line(0.5, -0.09, 0.57, -0.03)
  g.line(0.5, 0.09, 0.57, 0.03)
  -- le due elitre, ognuna con la sua luce e i suoi punti
  g.setColor(t.lo)
  g.ellipse("fill", -0.09, 0, 0.39, 0.32)
  g.setColor(t.base)
  g.ellipse("fill", -0.09, -0.02, 0.36, 0.28)
  g.setColor(t.hi)
  g.ellipse("fill", -0.06, -0.16, 0.2, 0.055)
  g.setColor(c.bug.base)
  g.setLineWidth(0.04)
  g.line(-0.47, 0, 0.17, 0)
  g.line(0.17, -0.24, 0.13, 0, 0.17, 0.24)
  for side = -1, 1, 2 do
    g.circle("fill", -0.05, side * 0.13, 0.045, 10)
    g.circle("fill", -0.25, side * 0.11, 0.04, 10)
  end
  eyes(c, 0.44, 0.09, 0.03)
end

function SHAPES.moth(c, t, walked)
  local open = 0.72 + 0.28 * math.sin(walked * 22)
  for side = -1, 1, 2 do
    for pass = 1, 2 do
      local k = pass == 1 and 0.035 or 0
      g.setColor(pass == 1 and t.lo or c.wing)
      g.ellipse("fill", -0.2, side * 0.21 * open, 0.17 + k, 0.17 * open + k)
      g.ellipse("fill", 0.09, side * 0.3 * open, 0.2 + k, 0.25 * open + k)
    end
    -- nervature e macchie delle ali
    g.setColor(Ui.alpha(t.base, 0.55))
    g.setLineWidth(0.025)
    g.line(0.05, side * 0.06, 0.2, side * 0.46 * open)
    g.line(0.02, side * 0.06, 0.03, side * 0.48 * open)
    g.setColor(t.base)
    g.ellipse("fill", 0.11, side * 0.34 * open, 0.065, 0.075 * open)
    g.ellipse("fill", -0.22, side * 0.23 * open, 0.045, 0.05 * open)
  end
  antennae(t.lo, 0.3, 0.2, walked)
  g.setColor(t.lo)
  g.ellipse("fill", -0.04, 0, 0.35, 0.095)
  g.setColor(t.base)
  g.circle("fill", 0.26, 0, 0.09)
  g.setColor(t.hi)
  for i = 0, 3 do g.rectangle("fill", -0.3 + i * 0.12, -0.06, 0.035, 0.12, 0.015) end
  eyes(c, 0.3, 0.055, 0.03)
end

function SHAPES.queen(c, t, walked)
  legs(c.bug.base, 3, 0.4, 0.15, walked, 0.04)
  antennae(c.bug.base, 0.42, 0.16, walked)
  -- ali corte, ripiegate
  for side = -1, 1, 2 do
    g.setColor(Ui.alpha(c.wing, 0.7))
    g.ellipse("fill", -0.1, side * 0.2, 0.24, 0.07)
  end
  g.setColor(c.bug.base)
  g.ellipse("fill", -0.24, 0, 0.31, 0.24)
  local swell = 1 + 0.05 * math.sin(walked * 8)     -- l'addome respira
  for i = 0, 3 do
    local h = ({ 0.1, 0.17, 0.18, 0.13 })[i + 1] * swell
    g.setColor(t.base)
    g.rectangle("fill", -0.46 + i * 0.115, -h, 0.065, 2 * h, 0.03)
    g.setColor(t.hi)
    g.rectangle("fill", -0.46 + i * 0.115, -h * 0.75, 0.065, h * 0.45, 0.02)
  end
  g.setColor(c.bug.base)
  g.ellipse("fill", 0.12, 0, 0.15, 0.14)
  g.circle("fill", 0.33, 0, 0.135)
  g.setColor(c.bug.hi)
  g.ellipse("fill", 0.12, -0.06, 0.08, 0.03)
  -- la corona, con le punte
  g.setColor(t.base)
  g.polygon("fill", 0.25, -0.12, 0.36, -0.15, 0.32, -0.06, 0.42, 0, 0.32, 0.06, 0.36, 0.15, 0.25, 0.12)
  g.setColor(t.hi)
  g.circle("fill", 0.3, 0, 0.035, 10)
  eyes(c, 0.4, 0.085, 0.028)
end

local function paint(kind, x, y, size, angle, walked)
  local c = M.colors()
  g.push()
  g.translate(x, y)
  g.rotate(angle or 0)
  g.scale(size)
  SHAPES[kind](c, c[kind], walked or 0)
  g.pop()
  g.setLineWidth(1)
end

function M.bug(kind, x, y, size, angle, walked, cold)
  if kind == "moth" then
    shadow(x + size * 0.12, y + size * 0.34, size * 0.32, size * 0.18)
  else
    shadow(x + size * 0.03, y + size * 0.1, size * 0.42, size * 0.3)
  end
  paint(kind, x, y, size, angle, walked)
  if cold then
    -- cristalli di ghiaccio che girano intorno a chi è rallentato
    g.setColor(M.colors().chill)
    g.setLineWidth(0.8)
    for i = 1, 3 do
      local a = i * 2.1 + Ui.time * 1.5
      local cx, cy = x + math.cos(a) * size * 0.6, y + math.sin(a) * size * 0.6
      for k = 0, 2 do
        local b = a + k * math.pi / 3
        g.line(cx - math.cos(b) * 2.3, cy - math.sin(b) * 2.3, cx + math.cos(b) * 2.3, cy + math.sin(b) * 2.3)
      end
    end
    g.setLineWidth(1)
  end
end

-- Sconfitto: si schiaccia e sfuma, con le schegge del guscio (k = 0..1)
function M.squash(kind, x, y, size, angle, k)
  local t = M.colors()[kind]
  local fade = 1 - k
  g.setColor(Ui.alpha(t.lo, 0.35 * fade))
  g.ellipse("fill", x, y, size * (0.35 + 0.2 * k), size * (0.28 + 0.15 * k))
  for i = 1, 7 do
    local a = (angle or 0) + i * 0.9
    local d = size * (0.15 + (0.55 + (i % 3) * 0.2) * (1 - fade * fade))
    g.setColor(Ui.alpha(i % 2 == 0 and t.hi or t.base, fade))
    g.push()
    g.translate(x + math.cos(a) * d, y + math.sin(a) * d)
    g.rotate(a + k * 4)
    local s = size * 0.09 * (0.5 + 0.5 * fade)
    g.polygon("fill", -s, -s * 0.6, s, 0, -s, s * 0.6)
    g.pop()
  end
end

-- =========================================================
-- Torri. Ogni testa riceve s (lato della casella), il livello, il
-- rinculo k = 1..0 e i suoi toni t; punta verso destra. Il livello si
-- VEDE: DART ha una, due, tre canne; BLAST una bocca più grossa;
-- CHILL più rami; LANCE più bobine.
-- =========================================================
local HEADS = {}

local function barrel(t, x, y, w, h)
  g.setColor(t.lo)
  g.rectangle("fill", x, y - h / 2, w, h, h * 0.25)
  g.setColor(t.base)
  g.rectangle("fill", x, y - h / 2, w, h * 0.72, h * 0.25)
  g.setColor(t.hi)
  g.rectangle("fill", x + w * 0.08, y - h * 0.38, w * 0.8, h * 0.18)
end

local function dome(t, x, y, r)
  g.setColor(t.lo)
  g.circle("fill", x, y, r)
  g.setColor(t.base)
  g.circle("fill", x - r * 0.06, y - r * 0.08, r * 0.86)
  g.setColor(t.hi)
  g.ellipse("fill", x - r * 0.18, y - r * 0.38, r * 0.4, r * 0.2)
end

function HEADS.dart(s, level, k, t, c)
  for i = 1, level do
    local y = (i - (level + 1) / 2) * s * 0.15
    local out = level == 3 and i == 2 and s * 0.05 or 0
    barrel(t, -k * s * 0.08, y, s * 0.33 + out, s * 0.1)
    g.setColor(Ui.C.accent)                      -- la punta
    local tip = s * 0.33 + out - k * s * 0.08
    g.polygon("fill", tip, y - s * 0.05, tip + s * 0.09, y, tip, y + s * 0.05)
  end
  dome(t, -s * 0.06, 0, s * (0.16 + 0.015 * level))
end

function HEADS.blast(s, level, k, t, c)
  local w = s * (0.2 + 0.035 * level)
  barrel(t, -s * 0.05 - k * s * 0.1, 0, s * 0.36, w)
  barrel(c.steel, s * 0.24 - k * s * 0.1, 0, s * 0.09, w * 1.22)
  g.setColor(c.bug.base)                         -- la bocca
  g.ellipse("fill", s * 0.33 - k * s * 0.1, 0, s * 0.025, w * 0.38)
  dome(t, -s * 0.09, 0, s * (0.18 + 0.015 * level))
  for i = 1, level - 1 do                        -- cerchi di rinforzo
    g.setColor(c.steel.base)
    g.rectangle("fill", s * (0.02 + i * 0.075) - k * s * 0.1, -w / 2, s * 0.025, w)
  end
end

function HEADS.chill(s, level, k, t, c)
  g.rotate(Ui.time * 0.25)
  local r = s * (0.27 + 0.02 * level + 0.05 * k)
  g.setLineWidth(s * 0.055)
  for i = 0, 5 do
    local a = i * math.pi / 3
    local dx, dy = math.cos(a), math.sin(a)
    g.setColor(i % 2 == 0 and t.base or t.lo)
    g.line(0, 0, dx * r, dy * r)
    for b = 1, level do                          -- i rametti: uno per livello
      local at, len = r * (1 - b * 0.24), s * (0.1 - b * 0.012)
      for side = -1, 1, 2 do
        local b2 = a + side * 0.9
        g.line(dx * at, dy * at, dx * at + math.cos(b2) * len, dy * at + math.sin(b2) * len)
      end
    end
  end
  g.rotate(-Ui.time * 0.25)
  dome(t, 0, 0, s * 0.105)
end

function HEADS.lance(s, level, k, t, c)
  local back = k * s * 0.1
  barrel(c.steel, -s * 0.3 - back, 0, s * 0.68, s * 0.07)
  for i = 1, level + 1 do                        -- bobine sulla canna
    barrel(t, s * (0.02 + (i - 1) * 0.085) - back, 0, s * 0.045, s * (0.21 - i * 0.02))
  end
  g.setColor(Ui.C.accent)                        -- si carica in punta
  g.circle("fill", s * 0.4 - back, 0, s * (0.045 + 0.05 * k), 12)
  g.setColor(t.lo)
  g.polygon("fill", -s * 0.32, 0, -s * 0.12, -s * 0.19, s * 0.06, 0, -s * 0.12, s * 0.19)
  g.setColor(t.base)
  g.polygon("fill", -s * 0.28, 0, -s * 0.12, -s * 0.15, s * 0.02, 0, -s * 0.12, s * 0.12)
  g.setColor(t.hi)
  g.polygon("fill", -s * 0.25, -s * 0.02, -s * 0.12, -s * 0.14, -s * 0.09, -s * 0.09)
end

local function base(x, y, s, alpha)
  local c = M.colors()
  local h, r = s * 0.43, s * 0.13
  g.setColor(0, 0, 0, (Theme.dark and 0.5 or 0.18) * alpha)
  g.rectangle("fill", x - h + 1, y - h + 3, 2 * h, 2 * h, r)
  g.setColor(Ui.alpha(c.steel.lo, alpha))        -- spessore
  g.rectangle("fill", x - h, y - h + 1.5, 2 * h, 2 * h, r)
  g.setColor(Ui.alpha(Ui.C.white, alpha))        -- piano
  g.rectangle("fill", x - h, y - h, 2 * h, 2 * h, r)
  g.setColor(Ui.alpha(c.steel.base, alpha))
  g.setLineWidth(1)
  g.rectangle("line", x - h, y - h, 2 * h, 2 * h, r)
  -- quattro viti e la ghiera su cui gira la testa
  for i = -1, 1, 2 do
    for j = -1, 1, 2 do g.circle("fill", x + i * s * 0.34, y + j * s * 0.34, s * 0.03, 8) end
  end
  g.setColor(Ui.alpha(c.plate, alpha))
  g.circle("fill", x, y - s * 0.02, s * 0.33)
  g.setColor(Ui.alpha(c.steel.base, 0.7 * alpha))
  g.circle("line", x, y - s * 0.02, s * 0.33)
end

-- s = lato della casella; level = nil nelle schede (niente spie);
-- alpha per l'anteprima e per le torri troppo care
function M.tower(id, x, y, s, level, angle, kick, alpha)
  local c = M.colors()
  alpha = alpha or 1
  base(x, y, s, alpha)
  local t = id == "chill" and c.frost or c[id]
  if alpha < 1 then
    -- toni sbiaditi verso la base: più puliti della trasparenza, dove i pezzi si sovrappongono
    local w = Ui.C.white
    t = { base = mix(w, t.base, alpha), hi = mix(w, t.hi, alpha), lo = mix(w, t.lo, alpha) }
  end
  g.push()
  g.translate(x, y - s * 0.02)
  g.rotate(id == "chill" and 0 or angle or -math.pi / 2)
  HEADS[id](s, level or 1, kick or 0, t, c)
  g.pop()
  g.setLineWidth(1)
  if level then                                  -- spie del livello
    for i = 1, 3 do
      local lx = x + (i - 2) * s * 0.13
      g.setColor(Ui.alpha(c.steel.lo, alpha))
      g.circle("fill", lx, y + s * 0.37, s * 0.05, 12)
      g.setColor(Ui.alpha(i <= level and Ui.C.accent or c.plate, alpha))
      g.circle("fill", lx, y + s * 0.37, s * 0.036, 12)
    end
  end
end

-- =========================================================
-- Il core: un nucleo che pulsa dentro un anello di tacche, una per
-- vita. lives, total; hurt = 0..1 appena morso
-- =========================================================
function M.core(x, y, s, lives, total, hurt)
  local c = M.colors()
  local r = s * 0.5
  local pulse = 0.5 + 0.5 * math.sin(Ui.time * 3)
  g.setColor(Ui.alpha(Ui.C.mark, 0.1 + 0.06 * pulse + 0.25 * hurt))
  g.circle("fill", x, y, r * (1.35 + 0.1 * pulse + 0.3 * hurt))
  shadow(x + 1, y + 3, r, r)
  g.setColor(c.bug.base)
  g.circle("fill", x, y, r)
  g.setColor(c.bug.hi)
  g.setLineWidth(1)
  g.arc("line", "open", x, y, r * 0.95, -2.6, -0.6)
  -- le vite rimaste, come le tacche di una manopola
  for i = 1, total do
    local a = -math.pi / 2 + (i - 0.5) / total * 2 * math.pi
    g.setColor(i <= lives and Ui.C.mark or Ui.alpha(c.steel.base, 0.45))
    g.circle("fill", x + math.cos(a) * r * 0.79, y + math.sin(a) * r * 0.79, r * 0.085, 8)
  end
  g.setColor(c.steel.lo)
  g.circle("fill", x, y, r * 0.6)
  g.setColor(c.road)
  g.circle("fill", x, y, r * 0.54)
  local k = lives / total
  local beat = r * (0.2 + 0.24 * k) * (1 + 0.06 * math.sin(Ui.time * 4) + 0.2 * hurt)
  g.setColor(Ui.C.mark)
  g.circle("fill", x, y, beat)
  g.setColor(1, 1, 1, 0.45)
  g.ellipse("fill", x - beat * 0.25, y - beat * 0.4, beat * 0.35, beat * 0.2)
end

-- =========================================================
-- Terreno
-- =========================================================
function M.rock(x, y, s, turn)
  local t = M.colors().rock
  shadow(x + s * 0.03, y + s * 0.17, s * 0.38, s * 0.16)
  g.push()
  g.translate(x, y)
  g.scale(turn % 2 == 0 and s or -s, s)
  g.setColor(t.lo)
  g.polygon("fill", -0.36, 0.14, -0.33, -0.08, -0.17, -0.26, 0.05, -0.24, 0.18, -0.06, 0.2, 0.2, -0.22, 0.24)
  g.setColor(t.base)
  g.polygon("fill", -0.33, -0.08, -0.17, -0.26, 0.05, -0.24, 0.1, -0.06, -0.06, 0.1, -0.3, 0.08)
  g.setColor(t.hi)
  g.polygon("fill", -0.28, -0.09, -0.16, -0.22, 0.03, -0.21, -0.07, -0.1)
  g.setColor(t.lo)
  g.polygon("fill", 0.08, 0.22, 0.1, 0.06, 0.22, -0.02, 0.36, 0.06, 0.37, 0.22)
  g.setColor(t.base)
  g.polygon("fill", 0.1, 0.06, 0.22, -0.02, 0.36, 0.06, 0.28, 0.14, 0.14, 0.14)
  g.pop()
end

-- Decorazioni di una casella libera, sempre uguali per la stessa casella
-- (n = numero della casella): ciuffi d'erba e fiori nei temi classici,
-- croci e tacche da pannello elettronico negli altri due
function M.decor(x, y, s, n)
  local c = M.colors()
  local pick = (n * 7919 + n * n * 31) % 11
  local ox, oy = ((n * 37) % 13 / 13 - 0.5) * s * 0.4, ((n * 53) % 17 / 17 - 0.5) * s * 0.4
  g.setColor(c.tuft)
  g.setLineWidth(1)
  if Theme.classic then
    if pick < 5 then
      for i = -1, 1 do g.line(x + ox + i * 1.6, y + oy + 3, x + ox + i * 3, y + oy - 2 - (i == 0 and 2 or 0)) end
    elseif pick == 5 then
      g.line(x + ox, y + oy + 4, x + ox, y + oy)
      g.setColor(c.petal)
      for i = 0, 4 do
        local a = i * 1.257
        g.circle("fill", x + ox + math.cos(a) * 1.7, y + oy + math.sin(a) * 1.7, 1.2, 8)
      end
      g.setColor(Theme.hue("yellow"))
      g.circle("fill", x + ox, y + oy, 1.1, 8)
    end
  elseif pick < 3 then
    g.line(x + ox - 2.5, y + oy, x + ox + 2.5, y + oy)
    g.line(x + ox, y + oy - 2.5, x + ox, y + oy + 2.5)
  elseif pick == 3 then
    for i = 0, 2 do g.line(x + ox + i * 2.5, y + oy - 2, x + ox + i * 2.5, y + oy + 2) end
  elseif pick == 4 then
    g.circle("line", x + ox, y + oy, 2, 12)
  end
end

-- La tana da cui escono: un buco scuro sul bordo del campo
function M.burrow(x, y, s)
  local c = M.colors()
  g.setColor(c.edge)
  g.ellipse("fill", x, y, s * 0.36, s * 0.47)
  g.setColor(c.rock.lo)
  g.ellipse("fill", x, y, s * 0.29, s * 0.4)
  g.setColor(Theme.dark and not Theme.classic and { 0.03, 0.03, 0.03, 1 } or Theme.SETS.paper.stoneDark)
  g.ellipse("fill", x - s * 0.04, y, s * 0.24, s * 0.34)
end

-- Colpi in volo: angle = direzione. La bomba ha la sua ombra (height)
function M.bolt(x, y, angle)
  local dx, dy = math.cos(angle), math.sin(angle)
  g.setColor(Ui.alpha(Ui.C.mark, 0.35))
  g.setLineWidth(1.5)
  g.line(x - dx * 11, y - dy * 11, x - dx * 3, y - dy * 3)
  g.setColor(Ui.C.mark)
  g.polygon("fill", x + dx * 4, y + dy * 4, x - dx * 4 - dy * 2.2, y - dy * 4 + dx * 2.2,
    x - dx * 2, y - dy * 2, x - dx * 4 + dy * 2.2, y - dy * 4 - dx * 2.2)
  g.setLineWidth(1)
end

function M.bomb(x, y, height)
  local t = M.colors().bug
  shadow(x, y, 3.5, 2.5)
  g.setColor(t.base)
  g.circle("fill", x, y - height, 4)
  g.setColor(t.hi)
  g.circle("fill", x - 1.3, y - height - 1.4, 1.2, 8)
  g.setColor(Ui.C.mark)
  g.circle("fill", x + 2.4, y - height - 3.4, 1.5 + 0.5 * math.sin(Ui.time * 40), 8)
end

return M
