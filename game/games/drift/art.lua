-- =========================================================
-- games/drift/art.lua – i disegni di Drift (niente immagini: tutto è
-- calcolato qui): rocce in rilievo, navetta, cristalli, ladro, schegge,
-- bagliori. Lo sfondo (stelle e pianeti) sta in space.lua.
--
-- I colori vengono dal tema, così vanno bene in tutti e quattro:
-- nei temi classici le rocce sono di pietra calda (come il legno
-- delle scacchiere), in LIGHT e DARK sono grigie.
--
-- L'idea che dà il rilievo: ogni roccia è un piccolo solido fatto di
-- triangoli, con un'altezza per ogni punto. Di ogni triangolo si calcola
-- una volta la "normale" (dove guarda la faccia); a ogni fotogramma la si
-- gira con la roccia e la si confronta con la luce, che invece sta ferma.
-- =========================================================

local Theme = require("core.theme")
local Ui    = require("core.ui")

local M = {}

local C = Ui.C
local TAU = 2 * math.pi
local cos, sin, sqrt, max, min = math.cos, math.sin, math.sqrt, math.max, math.min
local G = love.graphics

-- La luce: da in alto a sinistra, un po' verso chi guarda (lunghezza 1)
local LX, LY, LZ = -0.50, -0.62, 0.605

local function mix(a, b, k)
  return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
end
local function set(c, alpha) G.setColor(c[1], c[2], c[3], alpha or 1) end

-- Il fondo del campo: il "vetro" del display; nei temi scuri è incavato
function M.space() return Theme.dark and C.sunken or C.white end

-- Le rocce: faccia in ombra, faccia in luce, bordo (colori del tema)
local function rockColors()
  if Theme.classic then return C.square, C.boardLight, C.stoneRing end
  if Theme.dark then return C.body, C.dark, C.mid end
  return C.mid, C.white, C.dark
end

-- I cristalli e il minerale: l'accento del tema
local function gemColor() return Theme.classic and Theme.hue("teal") or C.accent end
M.gemColor = gemColor
M.rockTint = function() return (rockColors()) end

-- ---------------------------------------------------------
-- Un bagliore morbido: un disco che sfuma verso il bordo
-- ---------------------------------------------------------
local glowMesh
function M.glow(x, y, r, color, alpha)
  if not glowMesh then
    local v = { { 0, 0, 0, 0, 1, 1, 1, 1 } }
    for k = 0, 32 do
      local a = TAU * k / 32
      v[#v + 1] = { cos(a), sin(a), 0, 0, 1, 1, 1, 0 }
    end
    glowMesh = G.newMesh(v, "fan", "static")
  end
  set(color, alpha)
  G.draw(glowMesh, x, y, 0, r, r)
end

-- ---------------------------------------------------------
-- Il solido di una roccia, calcolato la prima volta che si vede.
-- Tre anelli di punti (bordo, spalla, cima) più il centro; i valori "a
-- caso" vengono dalla sua forma, quindi la stessa roccia è sempre uguale.
-- ---------------------------------------------------------
local solids = setmetatable({}, { __mode = "k" })   -- si svuota da sola

local function buildSolid(rock)
  local shape = rock.shape
  local n = #shape
  local seed = 0
  for k = 1, n do seed = seed + shape[k] * (k * 37.7) end
  local function rnd()
    seed = (seed * 91.17 + 13.7) % 1009.3
    return (seed * 7.31) % 1
  end
  -- i punti: x, y (1 = raggio) e z (altezza)
  local rings = { {}, {}, {} }
  for k = 1, n do
    local a = TAU * k / n
    rings[1][k] = { cos(a) * shape[k], sin(a) * shape[k], 0 }
    local r2 = shape[k] * (0.72 + 0.10 * rnd())
    local a2 = a + (rnd() - 0.5) * 0.25
    rings[2][k] = { cos(a2) * r2, sin(a2) * r2, 0.42 + 0.14 * rnd() }
    local r3 = 0.36 + 0.14 * rnd()
    local a3 = a + TAU / n / 2
    rings[3][k] = { cos(a3) * r3, sin(a3) * r3, 0.66 + 0.16 * rnd() }
  end
  local top = { (rnd() - 0.5) * 0.12, (rnd() - 0.5) * 0.12, 0.80 }

  local faces = {}
  local function face(p, q, s)
    local ux, uy, uz = q[1] - p[1], q[2] - p[2], q[3] - p[3]
    local vx, vy, vz = s[1] - p[1], s[2] - p[2], s[3] - p[3]
    local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
    if nz < 0 then nx, ny, nz = -nx, -ny, -nz end
    local l = max(1e-6, sqrt(nx * nx + ny * ny + nz * nz))
    -- grain: ogni faccia un filo più chiara o più scura, come la pietra
    faces[#faces + 1] = { p, q, s, nx / l, ny / l, nz / l, (rnd() - 0.5) * 0.10 }
  end
  for k = 1, n do
    local j = k % n + 1
    face(rings[1][k], rings[1][j], rings[2][k])
    face(rings[1][j], rings[2][j], rings[2][k])
    if rock.size and rock.size == 1 then
      face(rings[2][k], rings[2][j], top)      -- le piccole hanno meno facce
    else
      face(rings[2][k], rings[2][j], rings[3][k])
      face(rings[2][j], rings[3][j], rings[3][k])
      face(rings[3][k], rings[3][j], top)
    end
  end

  -- crateri: { x, y, raggio }
  local craters = {}
  local count = rock.size == 1 and 0 or (rock.size == 2 and 2 or 5)
  for k = 1, count do
    local a, d = rnd() * TAU, 0.30 + 0.40 * rnd()
    craters[k] = { cos(a) * d, sin(a) * d, (0.07 + 0.09 * rnd()) }
  end
  return { faces = faces, craters = craters }
end

local pts = {}
function M.rock(rock, x, y, scale)
  local shade, light, edge = rockColors()
  local solid = solids[rock]
  if not solid then solid = buildSolid(rock); solids[rock] = solid end
  local n, r = #rock.shape, rock.r * (scale or 1)
  local ca, sa = cos(rock.a), sin(rock.a)
  local function at(p) return x + (p[1] * ca - p[2] * sa) * r, y + (p[1] * sa + p[2] * ca) * r end

  -- il bordo gira in senso orario: serve per l'ombra e il contorno
  for k = #pts, 1, -1 do pts[k] = nil end
  for k = 1, n do
    local a = rock.a + TAU * k / n
    pts[2 * k - 1], pts[2 * k] = x + cos(a) * r * rock.shape[k], y + sin(a) * r * rock.shape[k]
  end

  -- fondo pieno: niente fessure tra un triangolo e l'altro
  G.setColor(mix(shade, light, 0.4))
  for k = 1, n do
    local j = k % n + 1
    G.polygon("fill", x, y, pts[2 * k - 1], pts[2 * k], pts[2 * j - 1], pts[2 * j])
  end
  for _, f in ipairs(solid.faces) do
    local nx, ny = f[4] * ca - f[5] * sa, f[4] * sa + f[5] * ca
    local lit = nx * LX + ny * LY + f[6] * LZ
    G.setColor(mix(shade, light, max(0, min(1, 0.08 + 0.92 * lit + f[7]))))
    local ax, ay = at(f[1])
    local bx, by = at(f[2])
    local cx, cy = at(f[3])
    G.polygon("fill", ax, ay, bx, by, cx, cy)
  end

  -- crateri: la parete verso la luce è in ombra, quella opposta la prende
  for _, c in ipairs(solid.craters) do
    local cx, cy = at(c)
    local cr = c[3] * r
    G.setColor(mix(shade, light, 0.95))
    G.circle("fill", cx - LX * cr * 0.22, cy - LY * cr * 0.22, cr * 1.05, 16)
    G.setColor(mix(shade, edge, 0.35))
    G.circle("fill", cx, cy, cr, 16)
    G.setColor(mix(shade, light, 0.30))
    G.circle("fill", cx - LX * cr * 0.35, cy - LY * cr * 0.35, cr * 0.68, 14)
  end

  set(edge)
  G.setLineWidth(1.1)
  G.setLineJoin("bevel")
  G.polygon("line", pts)

  -- il minerale che affiora: un mazzetto di cristalli per ogni pezzo
  for k = 1, rock.ore do
    local a = rock.a + (k - 1) * TAU / max(1, rock.ore) + 0.6
    local d = rock.ore > 1 and r * 0.42 or 0
    local ox, oy = x + cos(a) * d, y + sin(a) * d
    local s = max(3.6, r * 0.21)
    M.glow(ox, oy, s * 2.6, gemColor(), 0.40)
    set(edge, 0.55)
    G.circle("fill", ox, oy, s * 0.95, 12)
    if rock.size ~= 1 then
      M.crystal(ox + cos(a + 1.9) * s * 0.6, oy + sin(a + 1.9) * s * 0.6, s * 0.72, a + 2.6)
      M.crystal(ox + cos(a - 1.9) * s * 0.6, oy + sin(a - 1.9) * s * 0.6, s * 0.72, a + 0.4)
    end
    M.crystal(ox, oy, s, a + 1.5)
  end
end

-- Una scheggia: un triangolino di roccia che vola via girando
function M.shard(x, y, r, a, alpha)
  local shade, light, edge = rockColors()
  local lit = 0.5 + 0.5 * cos(a - math.atan2(LY, LX))
  local cr, cg, cb = mix(shade, light, lit)
  local x1, y1 = x + cos(a) * r, y + sin(a) * r
  local x2, y2 = x + cos(a + 2.2) * r * 0.8, y + sin(a + 2.2) * r * 0.8
  local x3, y3 = x + cos(a + 4.0) * r * 0.7, y + sin(a + 4.0) * r * 0.7
  G.setColor(cr, cg, cb, alpha)
  G.polygon("fill", x1, y1, x2, y2, x3, y3)
  set(edge, alpha)
  G.setLineWidth(0.7)
  G.polygon("line", x1, y1, x2, y2, x3, y3)
end

-- ---------------------------------------------------------
-- Un cristallo tagliato: corona e punta, sei facce di toni diversi
-- ---------------------------------------------------------
function M.crystal(x, y, r, a, alpha)
  local c = gemColor()
  alpha = alpha or 1
  local w, t = r * 0.66, r * 0.38        -- mezza larghezza, altezza delle spalle
  -- k > 0 schiarisce verso il bianco, k < 0 scurisce
  local function tone(k)
    if k >= 0 then G.setColor(c[1] + (1 - c[1]) * k, c[2] + (1 - c[2]) * k, c[3] + (1 - c[3]) * k, alpha)
    else G.setColor(c[1] * (1 + k), c[2] * (1 + k), c[3] * (1 + k), alpha) end
  end
  G.push()
  G.translate(x, y)
  G.rotate(a or 0)
  tone(0.70); G.polygon("fill", 0, -r, -w, -t, -w * 0.3, -t * 0.6)
  tone(0.40); G.polygon("fill", 0, -r, -w * 0.3, -t * 0.6, w * 0.4, -t * 0.6)
  tone(0.05); G.polygon("fill", 0, -r, w * 0.4, -t * 0.6, w, -t)
  tone(0.45); G.polygon("fill", -w, -t, -w * 0.3, -t * 0.6, 0, r)
  tone(0.12); G.polygon("fill", -w * 0.3, -t * 0.6, w * 0.4, -t * 0.6, 0, r)
  tone(-0.28); G.polygon("fill", w * 0.4, -t * 0.6, w, -t, 0, r)
  G.setColor(c[1] * 0.35, c[2] * 0.35, c[3] * 0.35, 0.9 * alpha)
  G.setLineWidth(max(0.5, r * 0.09))
  G.polygon("line", 0, -r, w, -t, 0, r, -w, -t)
  G.pop()
end

-- Un luccichio a quattro punte
function M.sparkle(x, y, r, color, alpha)
  set(color, alpha)
  local k = r * 0.16
  G.polygon("fill", x, y - r, x + k, y, x, y + r, x - k, y)
  G.polygon("fill", x - r, y, x, y - k, x + r, y, x, y + k)
end

-- ---------------------------------------------------------
-- La navetta: scafo in due metà (una in luce, una in ombra secondo come
-- è girata), alette, due motori con ugello, cabina di vetro.
-- flame = 0..1 quanto è lunga la fiamma; size 1 = quella del gioco
-- ---------------------------------------------------------
function M.ship(x, y, a, flame, size, alpha)
  alpha = alpha or 1
  local ink, acc, dark = C.ink, C.accent, C.dark
  -- la metà rivolta alla luce: chiarore maggiore nei temi chiari, e in
  -- quelli scuri è la metà in ombra a scendere
  local side = -LX * sin(a) + LY * cos(a)        -- luce sul fianco "sinistro" (y negativa)
  local function hull(lit)
    local k = 0.5 + 0.5 * lit
    if Theme.dark then return mix(dark, ink, k) end
    return mix(ink, dark, k * 0.9)
  end
  G.push()
  G.translate(x, y)
  G.rotate(a)
  G.scale(size or 1)

  if flame and flame > 0 then
    M.glow(-11, 0, 13, acc, 0.45 * flame * alpha)
    for s = -1, 1, 2 do
      set(acc, 0.35 * alpha)
      G.polygon("fill", -8.5, s * 5.2 - 2.6, -8.5, s * 5.2 + 2.6, -10 - 13 * flame, s * 5.2)
      set(acc, alpha)
      G.polygon("fill", -8.5, s * 5.2 - 1.9, -8.5, s * 5.2 + 1.9, -9.5 - 8 * flame, s * 5.2)
      G.setColor(1, 0.95, 0.8, alpha)
      G.polygon("fill", -8.5, s * 5.2 - 0.9, -8.5, s * 5.2 + 0.9, -9 - 4 * flame, s * 5.2)
    end
  end

  for s = -1, 1, 2 do
    local r, g, b = hull(-s * side)
    -- aletta
    G.setColor(r * 0.8, g * 0.8, b * 0.8, alpha)
    G.polygon("fill", 1, s * 4, -6, s * 9.2, -8, s * 9.2, -6, s * 4)
    -- motore e ugello
    set(dark, alpha)
    G.rectangle("fill", -7.5, s * 5.2 - 2.4, 8.5, 4.8, 1.8)
    set(C.mid, alpha)
    G.rectangle("fill", -6, s * 5.2 - 1.5, 5, 1.1)
    G.rectangle("fill", -8.8, s * 5.2 - 1.9, 1.6, 3.8, 0.5)
    -- metà scafo
    G.setColor(r, g, b, alpha)
    G.polygon("fill", 12, 0, 9, s * 2.4, 4, s * 4.5, -2, s * 4.9, -6.5, s * 3, -6.5, 0)
    -- luce di posizione sulla punta dell'aletta
    set(acc, alpha)
    G.circle("fill", -7, s * 9, 0.9, 8)
  end
  -- giunture dei pannelli
  G.setLineWidth(0.5)
  set(M.space(), 0.45 * alpha)
  G.line(-6, 0, -1, 0)
  G.line(-2.6, -4.6, -2.6, 4.6)
  G.line(7.6, -2.8, 7.6, 2.8)
  -- cabina
  set(M.space(), 0.8 * alpha)
  G.ellipse("fill", 3, 0, 3.5, 2.7, 20)
  set(acc, alpha)
  G.ellipse("fill", 3, 0, 2.9, 2.1, 20)
  G.setColor(1, 1, 1, 0.75 * alpha)
  G.ellipse("fill", 3.7, side >= 0 and -0.8 or 0.8, 1.1, 0.55, 10)
  G.pop()
end

-- ---------------------------------------------------------
-- Il ladro: un granchio di metallo. Guscio a spicchi, un occhio che ti
-- guarda (lookX, lookY = dove sei), zampette e chele che si aprono
-- ---------------------------------------------------------
function M.raider(q, x, y, lookX, lookY)
  local a = math.atan2(q.vy, q.vx)
  local t = Ui.time
  local shell = Theme.classic and Theme.hue("purple") or C.ink
  local grip = 0.15 + 0.22 * sin(t * 7)
  local ground = M.space()
  G.push()
  G.translate(x, y)
  G.rotate(a)
  M.glow(-11, 0, 8, C.accent, 0.5 + 0.2 * sin(t * 20))
  for s = -1, 1, 2 do
    G.push()
    G.scale(1, s)                -- il lato sinistro è allo specchio
    G.setLineJoin("bevel")
    -- zampette
    set(C.dark)
    G.setLineWidth(1.3)
    for k = 0, 2 do
      local w = sin(t * 9 + k * 2) * 1.2
      G.line(-1 - k * 2.6, 7, -2 - k * 3 + w, 10.5, -4 - k * 3 + w, 12.5)
    end
    -- braccio, snodo e chela a due dita
    set(shell)
    G.setLineWidth(2.6)
    G.line(4, 6, 8.5, 9)
    set(C.dark)
    G.circle("fill", 8.5, 9, 1.9, 12)
    G.translate(8.5, 9)
    set(shell)
    G.push()
    G.rotate(grip)
    G.polygon("fill", 0, -0.5, 4.5, 2.6, 9, 0.6, 5, 0.4)
    G.pop()
    G.push()
    G.rotate(-0.55 - grip)
    G.polygon("fill", 0, 0.8, 4.5, -2.2, 8.5, -0.2, 5, 0.4)
    G.pop()
    G.pop()
  end
  -- guscio: disco, ombra, luce, spicchi
  set(shell)
  G.circle("fill", -1, 0, 9, 28)
  G.pop()

  local cx, cy = x - cos(a), y - sin(a)
  G.setColor(mix(shell, C.mid, 0.45))
  G.circle("fill", cx + LX * 1.8, cy + LY * 1.8, 6.6, 24)
  set(shell)
  G.circle("fill", cx + LX * 0.6, cy + LY * 0.6, 6.4, 24)
  G.setLineWidth(0.7)
  set(ground, 0.5)
  for k = 0, 5 do
    local b = a + TAU * (k + 0.5) / 6
    G.line(cx + cos(b) * 5.6, cy + sin(b) * 5.6, cx + cos(b) * 8.6, cy + sin(b) * 8.6)
  end
  -- l'occhio
  set(ground)
  G.circle("fill", cx, cy, 4.7, 20)
  local lx, ly = (lookX or x + cos(a)) - x, (lookY or y + sin(a)) - y
  local l = max(1, sqrt(lx * lx + ly * ly))
  local ex, ey = cx + lx / l * 1.9, cy + ly / l * 1.9
  set(C.accent)
  G.circle("fill", ex, ey, 2.5, 16)
  set(C.stoneDark)
  G.circle("fill", ex + lx / l * 0.5, ey + ly / l * 0.5, 1.1, 10)
  G.setColor(1, 1, 1, 0.9)
  G.circle("fill", ex - 0.8, ey - 0.9, 0.6, 8)

  -- il bottino, che gli gira attorno
  for k = 1, q.loot or 0 do
    local b = t * 2 + TAU * k / q.loot
    local gx, gy = x + cos(b) * 18, y + sin(b) * 18
    M.glow(gx, gy, 8, gemColor(), 0.4)
    M.crystal(gx, gy, 4.5, b)
  end
end

return M
