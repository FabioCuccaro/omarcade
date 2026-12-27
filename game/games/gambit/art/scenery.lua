-- =========================================================
-- games/gambit/art/scenery.lua – la giungla a strati
--
-- Ogni strato è una striscia che si ripete (come una carta da parati),
-- disegnata UNA volta in grigi con Kit.bake e poi colorata dall'ora del
-- giorno con Kit.tint. Più uno strato è vicino, più scorre veloce:
-- è la parallasse che dà la profondità.
--
-- Misure: la scena è pensata larga 540 e alta 400, con un esploratore
-- alto 100; M.draw la ingrandisce con "k" in qualunque rettangolo.
-- =========================================================

local Kit = require("games.gambit.art.kit")
local Style = require("games.gambit.art.style")
local g = love.graphics

local M = {}

local TAU = 2 * math.pi
local gen = love.math.newRandomGenerator(11)
local function rnd(a, b) return a + (b - a) * gen:random() end
local function L(l, a) g.setColor(l, l, l, a or 1) end

-- Rumore che si ripete ogni w: così la striscia non ha giunte
local function loop(x, w, freq, seed)
  local a, r = x / w * TAU, freq / TAU
  return love.math.noise(math.cos(a) * r + seed, math.sin(a) * r + seed * 1.7)
end

-- ---------------------------------------------------------
-- Pezzi di giungla (in grigi: 0 = ombra, 1 = luce; il sole è in alto a destra)
-- ---------------------------------------------------------
-- Una chioma: tante foglie, prima quelle in ombra e sopra quelle in luce
local function clump(cx, cy, rx, ry, n, len, lo, hi)
  -- il volume: ellissi sempre più chiare verso il sole
  for i = 0, 3 do
    L(lo + (hi - lo) * i * 0.13)
    local k = 0.84 - i * 0.17
    g.ellipse("fill", cx + rx * 0.09 * i, cy + ry * (0.06 - 0.13 * i), rx * k, ry * k)
  end
  local list = {}
  for _ = 1, n do
    local a, r = rnd(0, TAU), math.sqrt(rnd(0, 1))
    local x, y = math.cos(a) * r, math.sin(a) * r
    local light = Kit.clamp(0.46 + 0.42 * (x * 0.55 - y * 0.85) + rnd(-0.12, 0.12), 0, 1)
    list[#list + 1] = { x = cx + x * rx, y = cy + y * ry, a = math.atan2(y * ry + 0.35 * ry, x * rx) + rnd(-0.6, 0.6), l = light }
  end
  table.sort(list, function(p, q) return p.l < q.l end)
  for _, f in ipairs(list) do
    L(lo + (hi - lo) * f.l)
    local s = rnd(0.75, 1.2)
    Kit.leaf(f.x, f.y, len * s, len * 0.42 * s, f.a)
  end
end

local function trunk(x, y, h, r, bend, lo, hi)
  local pts = {}
  for i = 0, 5 do
    local u = i / 5
    pts[#pts + 1] = { x + bend * u * u, y - h * u, r * (1 - 0.45 * u) + (u == 0 and r * 0.35 or 0) }
  end
  L(lo)
  Kit.spline(pts, 5)
  -- il lato verso il sole
  for _, p in ipairs(pts) do p[1], p[3] = p[1] + p[3] * 0.38, p[3] * 0.45 end
  L(lo + (hi - lo) * 0.45)
  Kit.spline(pts, 5)
  for _, p in ipairs(pts) do p[1], p[3] = p[1] + p[3] * 0.55, p[3] * 0.3 end
  L(lo + (hi - lo) * 0.75)
  Kit.spline(pts, 5)
  return x + bend, y - h
end

-- Palma: tronco curvo e fronde a pettine
local function palm(x, y, h, bend, lo, hi)
  local tx, ty = trunk(x, y, h, h * 0.032, bend, lo, hi)
  L(lo * 0.6)
  for k = 1, 9 do
    local u = k / 10
    g.setLineWidth(h * 0.006)
    g.line(x + bend * u * u - h * 0.02, y - h * u, x + bend * u * u + h * 0.02, y - h * u + h * 0.006)
  end
  local fronds = {}
  for k = 0, 10 do
    local a = -math.pi * (0.02 + 0.96 * k / 10) + rnd(-0.1, 0.1)
    fronds[#fronds + 1] = { a = a, l = Kit.clamp(0.35 + 0.5 * math.cos(a) * 0.6 - 0.35 * math.sin(a) + rnd(-0.12, 0.1), 0.05, 1) }
  end
  table.sort(fronds, function(p, q) return p.l < q.l end)
  for _, f in ipairs(fronds) do
    local len, px, py = h * rnd(0.36, 0.48), tx, ty
    local steps = 15
    for i = 1, steps do
      local u = i / steps
      local nx = tx + math.cos(f.a) * len * u
      local ny = ty + math.sin(f.a) * len * u * 0.72 + len * 0.62 * u * u
      local dir = math.atan2(ny - py, nx - px)
      local ll = len * 0.30 * math.sin(math.pi * (0.12 + 0.82 * u))
      L(lo + (hi - lo) * f.l)
      Kit.leaf(nx, ny, ll, ll * 0.2, dir + 0.95)
      L(lo + (hi - lo) * Kit.clamp(f.l + 0.18, 0, 1))
      Kit.leaf(nx, ny, ll, ll * 0.2, dir - 0.8)
      g.setLineWidth(h * 0.008 * (1.2 - u))
      g.line(px, py, nx, ny)
      px, py = nx, ny
    end
  end
end

-- Un cespuglio di foglie larghe (banani, felci) che escono da terra
local function fern(x, y, size, n, lo, hi, comb)
  for k = 1, n do
    local u = (k - 0.5) / n
    u = (k % 2 == 0) and 0.5 + u / 2 or 0.5 - u / 2
    local a = -math.pi * (0.08 + 0.84 * u) + rnd(-0.08, 0.08)
    local len = size * rnd(0.75, 1.05)
    local l = Kit.clamp(0.42 + 0.35 * math.cos(a) + rnd(-0.12, 0.16), 0.02, 1)
    if comb then
      local px, py = x, y
      for i = 1, 11 do
        local t = i / 11
        local nx, ny = x + math.cos(a) * len * t, y + math.sin(a) * len * t + len * 0.42 * t * t
        local dir, ll = math.atan2(ny - py, nx - px), len * 0.27 * (1.05 - t)
        L(lo + (hi - lo) * l)
        Kit.leaf(nx, ny, ll, ll * 0.34, dir + 1.0)
        L(lo + (hi - lo) * Kit.clamp(l + 0.15, 0, 1))
        Kit.leaf(nx, ny, ll, ll * 0.34, dir - 1.0)
        px, py = nx, ny
      end
    else
      -- foglia larga: metà in ombra, metà in luce, con la nervatura
      L(lo + (hi - lo) * l)
      Kit.leaf(x, y, len, len * 0.3, a)
      L(lo + (hi - lo) * Kit.clamp(l + 0.2, 0, 1))
      Kit.leaf(x, y, len * 0.97, len * 0.12, a - 0.075)
      L(lo + (hi - lo) * l * 0.4)
      g.setLineWidth(size * 0.012)
      g.line(x, y, x + math.cos(a) * len * 0.9, y + math.sin(a) * len * 0.9)
    end
  end
end

local function vine(x1, y1, x2, y2, sag, r, l, leaves)
  local pts = {}
  for i = 0, 6 do
    local u = i / 6
    pts[#pts + 1] = { x1 + (x2 - x1) * u, y1 + (y2 - y1) * u + sag * 4 * u * (1 - u), r }
  end
  L(l)
  Kit.spline(pts, 4)
  for _ = 1, leaves do
    local px, py = Kit.along(pts, rnd(0.05, 0.95))
    L(l + rnd(0, 0.25))
    Kit.leaf(px, py, r * rnd(5, 8), r * 2.6, rnd(0.9, 2.2))
  end
end

-- Una piramide a gradoni, con la scala e il tempietto in cima
local function pyramid(cx, y, w, h, lo, hi)
  local steps = 6
  for i = 0, steps - 1 do
    local sw, sh = w * (1 - i * 0.145), h * 0.8 / steps
    local top = y - (i + 1) * sh
    L(lo + (hi - lo) * 0.25)
    g.rectangle("fill", cx - sw / 2, top, sw, sh + 1)
    L(lo + (hi - lo) * 0.62)
    g.rectangle("fill", cx, top, sw / 2, sh + 1)
    L(hi)
    g.rectangle("fill", cx - sw / 2, top, sw, sh * 0.14)
  end
  L(lo + (hi - lo) * 0.85)
  g.polygon("fill", cx - w * 0.075, y, cx + w * 0.075, y, cx + w * 0.045, y - h * 0.8, cx - w * 0.045, y - h * 0.8)
  L(lo + (hi - lo) * 0.3)
  g.rectangle("fill", cx - w * 0.1, y - h * 0.95, w * 0.2, h * 0.16)
  L(lo + (hi - lo) * 0.75)
  g.rectangle("fill", cx, y - h * 0.95, w * 0.1, h * 0.16)
  L(hi)
  g.rectangle("fill", cx - w * 0.12, y - h, w * 0.24, h * 0.06)
  L(lo * 0.4)
  g.rectangle("fill", cx - w * 0.025, y - h * 0.9, w * 0.05, h * 0.11)
end

-- ---------------------------------------------------------
-- Le strisce. Ogni voce: larghezza, altezza, pixel per unità, disegno.
-- Il disegno ripete i pezzi vicini al bordo anche dall'altra parte.
-- ---------------------------------------------------------
local function wrapped(w, reach, items)
  for _, it in ipairs(items) do
    for _, dx in ipairs({ -w, 0, w }) do
      local x = it.x + dx
      if x > -reach and x < w + reach then
        gen:setSeed(it.seed)       -- la copia dev'essere identica
        g.push()
        g.translate(dx, 0)
        it.draw(it.x)
        g.pop()
      end
    end
  end
end

local function scatter(w, n, jitter, seed, make)
  gen:setSeed(seed)
  local items = {}
  for i = 1, n do
    local x = (i - 0.5 + rnd(-jitter, jitter)) * w / n
    items[i] = { x = x, seed = seed * 100 + i, draw = make(i) }
  end
  return items
end

local STRIPS = {}

STRIPS.far = { w = 1200, h = 300, res = 1, draw = function(w, h)
  for pass = 1, 2 do
    local base, amp, seed = pass == 1 and 120 or 60, pass == 1 and 150 or 95, pass * 13.1
    if pass == 2 then
      wrapped(w, 200, { { x = 330, seed = 5, draw = function(x) pyramid(x, h - 20, 270, 190, 0.15, 0.85) end },
                        { x = 905, seed = 6, draw = function(x) pyramid(x, h - 20, 180, 120, 0.2, 0.8) end } })
    end
    -- creste a facce: chi guarda il sole (a destra) è chiaro
    local step = 20
    local function ridge(x)
      return h - base - amp * (loop(x % w, w, 7, seed) * 0.72 + loop(x % w, w, 24, seed + 5) * 0.28)
    end
    for x = 0, w - 1, step do
      local y1, y2 = ridge(x), ridge(x + step)
      local l = (pass == 1 and 0.62 or 0.36) + Kit.clamp((y2 - y1) * 0.02, -0.28, 0.34)
      L(l)
      g.polygon("fill", x, y1, x + step + 0.5, y2, x + step + 0.5, h, x, h)
      L(Kit.clamp(l - 0.16, 0, 1))
      local dip = 26 + 40 * loop(x, w, 60, seed + 9)
      g.polygon("fill", x, y1 + dip, x + step + 0.5, y2 + dip * 0.6, x + step + 0.5, h, x, h)
    end
  end
end }

-- La foresta lontana: solo chiome, fitte come cavolfiori
STRIPS.wood = { w = 1300, h = 300, res = 1, draw = function(w, h)
  for row = 1, 3 do
    wrapped(w, 90, scatter(w, 14, 0.4, 20 + row, function(i)
      return function(x)
        local s = rnd(0.75, 1.25)
        local y = h - 175 + row * 48 - rnd(0, 35)
        if row == 1 and i % 5 == 0 then
          palm(x, h - 60, 190, rnd(-20, 25), 0.1, 0.9)
        else
          L(0.05)
          g.rectangle("fill", x - 42, y + 8, 84, h - y)
          clump(x, y, 62 * s, 44 * s, 230, 12, 0.02, 0.95)
        end
      end
    end))
  end
end }

STRIPS.mid = { w = 1500, h = 470, res = 1.4, draw = function(w, h)
  wrapped(w, 260, scatter(w, 11, 0.3, 31, function(i)
    return function(x)
      if i % 3 == 0 then
        palm(x, h, rnd(290, 370), rnd(-60, 60), 0.05, 0.95)
      else
        local tx, ty = trunk(x, h, rnd(210, 300), rnd(9, 13), rnd(-24, 24), 0.05, 0.75)
        for _ = 1, 3 do Kit.capsule(tx, ty + 50, 4, tx + rnd(-60, 60), ty - 6, 2) end
        clump(tx - rnd(30, 50), ty + rnd(4, 18), 62, 40, 130, 15, 0.02, 0.8)
        clump(tx + rnd(30, 55), ty + rnd(-4, 14), 66, 42, 140, 15, 0.02, 0.92)
        clump(tx + rnd(-8, 12), ty - rnd(26, 42), 78, 46, 190, 15, 0.05, 1)
      end
    end
  end))
  wrapped(w, 120, scatter(w, 17, 0.4, 33, function()
    return function(x) clump(x, h - rnd(4, 24), rnd(50, 76), rnd(30, 44), 110, 16, 0, 0.72) end
  end))
end }

-- Gli alberi grandi: tronchi con le radici, liane, felci ai piedi
STRIPS.near = { w = 1900, h = 700, res = 1.6, draw = function(w, h)
  local trees = scatter(w, 5, 0.22, 47, function()
    return function(x)
      local r = rnd(17, 25)
      for k = -2, 2 do
        if k ~= 0 then
          L(0.02 + (k > 0 and 0.16 or 0))
          Kit.spline({ { x + k * 4, h - 95, r * 0.5 }, { x + k * r * 0.75, h - 38, r * 0.36 }, { x + k * r * 1.7, h + 4, r * 0.2 } }, 6)
        end
      end
      local tx, ty = trunk(x, h, h * 0.93, r, rnd(-30, 30), 0.02, 0.62)
      -- corteccia
      for _ = 1, 46 do
        local u = rnd(0.03, 0.9)
        L(rnd(0, 0.2), 0.55)
        g.setLineWidth(rnd(0.8, 2))
        local bx = x + (tx - x) * u * u + rnd(-r, r) * 0.62 * (1 - 0.4 * u)
        g.line(bx, h - h * 0.93 * u, bx + rnd(-2, 2), h - h * 0.93 * u - rnd(12, 40))
      end
      vine(x + r, h * 0.2, x + r + rnd(8, 26), h * rnd(0.55, 0.72), 0, 1.6, 0.2, 14)
      clump(tx - 120, ty + 70, 130, 58, 210, 24, 0, 0.62)
      clump(tx + 110, ty + 50, 140, 62, 240, 24, 0, 0.8)
      clump(tx, ty + 6, 170, 66, 280, 24, 0, 0.9)
    end
  end)
  wrapped(w, 330, trees)
  for i = 1, #trees do
    local a, b = trees[i].x, trees[i % #trees + 1].x
    if b < a then b = b + w end
    for _, dx in ipairs({ 0, -w }) do
      gen:setSeed(60 + i)
      if i % 2 == 1 then vine(a + dx, h * 0.24, b + dx, h * 0.2, 90, 2.4, 0.12, 22) end
    end
  end
  wrapped(w, 130, scatter(w, 17, 0.42, 49, function(i)
    return function(x) fern(x, h + 6, rnd(46, 88), 9, 0, 0.85, i % 3 ~= 0) end
  end))
end }

-- La strada del tempio: lastre consumate, erba ai bordi, terra sotto.
-- L'alto della striscia è 26 unità sopra i piedi dell'esploratore.
M.GROUND_TOP = 26
STRIPS.ground = { w = 1320, h = 190, res = 2, draw = function(w, h)
  local y = M.GROUND_TOP
  for i = 0, h - y do
    L(Kit.clamp(0.30 - i * 0.0026, 0, 1))
    g.rectangle("fill", 0, y - 5 + i, w, 1.5)
  end
  -- due file di lastre in prospettiva: quella davanti è più grande
  gen:setSeed(71)
  for row = 1, 2 do
    local top, bottom = row == 1 and y - 5 or y + 7, row == 1 and y + 6 or y + 25
    local x = 0
    while x < w - 1 do
      local lw = math.min(w - x, rnd(34, 62) * (row == 1 and 0.8 or 1.15))
      if w - x - lw < 26 then lw = w - x end
      local l, d = rnd(0.62, 0.86), rnd(-1, 1.4)
      local a, b, c = x + 1.4, x + lw - 1.4, 3
      L(0.08)
      g.polygon("fill", a - 1, top + d + 2, b + 1, top + d + 2, b + 1, bottom + d + 4, a - 1, bottom + d + 4)
      L(l * 0.62)
      g.polygon("fill", a, top + d + c, a + c, top + d, b - c, top + d, b, top + d + c, b, bottom + d + 1, b - c, bottom + d + 3, a + c, bottom + d + 3, a, bottom + d + 1)
      L(l)
      g.polygon("fill", a, top + d + c, a + c, top + d, b - c, top + d, b, top + d + c, b, bottom + d - 4, b - c, bottom + d - 1.5, a + c, bottom + d - 1.5, a, bottom + d - 4)
      L(math.min(1, l + 0.16))
      g.rectangle("fill", a + c, top + d, lw - 2 * c - 3, 1.2)
      if gen:random() < 0.45 then       -- una crepa
        L(l * 0.45)
        g.setLineWidth(0.9)
        local cx = rnd(a + 8, b - 8)
        g.line(cx, top + d + 1, cx + rnd(-4, 4), (top + bottom) / 2, cx + rnd(-7, 7), bottom + d - 2)
      end
      for _ = 1, 5 do
        L(l * rnd(0.72, 0.95))
        g.ellipse("fill", rnd(a + 4, b - 4), rnd(top + 3, bottom - 3), rnd(0.6, 1.8), rnd(0.4, 0.8))
      end
      x = x + lw
    end
  end
  -- sassi e radici nella terra
  for _ = 1, 90 do
    local x, py, r = rnd(8, w - 8), rnd(y + 42, h), rnd(1.5, 6)
    L(rnd(0.1, 0.26))
    g.ellipse("fill", x, py, r, r * 0.62)
    L(rnd(0.26, 0.4))
    g.ellipse("fill", x + r * 0.2, py - r * 0.18, r * 0.6, r * 0.3)
  end
  -- erba: dietro la strada e, più scura, davanti
  local function tufts(n, seed, base, size, lo, hi)
    wrapped(w, 30, scatter(w, n, 0.5, seed, function()
      return function(x)
        local s = rnd(0.6, 1.15) * size
        for k = -3, 3 do
          L(rnd(lo, hi))
          Kit.leaf(x + k * 1.6, base, s * rnd(0.7, 1.1), s * 0.2, -math.pi / 2 + k * 0.24 + rnd(-0.12, 0.12))
        end
      end
    end))
  end
  tufts(46, 81, y - 3, 13, 0.1, 0.5)
  tufts(74, 83, y + 36, 15, 0.02, 0.32)
end }

-- Davanti a tutto: felci scure in basso, e in alto i rami della volta
STRIPS.front = { w = 1700, h = 150, res = 1, draw = function(w, h)
  wrapped(w, 170, scatter(w, 7, 0.45, 91, function(i)
    return function(x) fern(x, h + 34, rnd(80, 130), 8, 0, 0.8, i % 2 == 0) end
  end))
end }

STRIPS.roof = { w = 1500, h = 170, res = 1.2, draw = function(w, h)
  L(0)
  for x = 0, w, 3 do g.rectangle("fill", x, 0, 3.5, 10 + 22 * loop(x, w, 9, 3)) end
  wrapped(w, 170, scatter(w, 15, 0.45, 95, function(i)
    return function(x)
      clump(x, rnd(-6, 12), rnd(60, 96), rnd(24, 44), 90, 24, 0, 0.7)
      if i % 3 == 0 then vine(x, 10, x + rnd(-14, 14), rnd(90, 150), 0, 1.5, 0.1, 9) end
    end
  end))
end }

local ORDER = { "ground", "near", "mid", "wood", "far", "front", "roof" }
local strips = {}

-- Una striscia per chiamata, così il menu può restare vivo mentre si
-- disegnano. Restituisce quanto manca: 0 = pronto.
function M.prepare()
  for i, name in ipairs(ORDER) do
    if not strips[name] then
      local s = STRIPS[name]
      strips[name] = Kit.bake(s.w, s.h, s.res, function() s.draw(s.w, s.h) end, true)
      strips[name].quad = g.newQuad(0, 0, 1, 1, strips[name].img:getDimensions())
      return #ORDER - i
    end
  end
  return 0
end

-- ---------------------------------------------------------
-- Il cielo: tre colori, sole con alone, grana fine contro le "bande"
-- ---------------------------------------------------------
local SKY = [[
  extern vec3 top; extern vec3 middle; extern vec3 low; extern vec3 sun;
  extern vec4 disc;      // x, y, raggio (frazioni del rettangolo), rapporto w/h
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec3 c = tc.y < 0.5 ? mix(top, middle, smoothstep(0.0, 0.5, tc.y)) : mix(middle, low, smoothstep(0.5, 0.86, tc.y));
    vec2 d = (tc - disc.xy) * vec2(disc.w, 1.0);
    float r = length(d);
    c = mix(c, sun, 0.55 * exp(-r * 4.2));
    c = mix(c, sun, 0.35 * smoothstep(disc.z * 1.9, disc.z, r));
    c = mix(c, sun, smoothstep(disc.z + 0.004, disc.z - 0.002, r));
    float n = fract(sin(dot(floor(sc), vec2(12.9898, 78.233))) * 43758.5453);
    return vec4(c + (n - 0.5) / 128.0, 1.0);
  }
]]
local sky, pixel

local function drawSky(h, w, ht)
  if not sky then
    sky = g.newShader(SKY)
    local d = love.image.newImageData(1, 1)
    d:setPixel(0, 0, 1, 1, 1, 1)
    pixel = g.newImage(d)
  end
  for _, k in ipairs({ "top", "middle", "low", "sun" }) do sky:send(k, { h[k][1], h[k][2], h[k][3] }) end
  sky:send("disc", { h.sunAt[1], h.sunAt[2], h.sunR, w / ht })
  g.setShader(sky)
  g.setColor(1, 1, 1)
  g.draw(pixel, 0, 0, 0, w, ht)
  g.setShader()
end

local stars = {}
for i = 1, 70 do stars[i] = { gen:random(), gen:random() * 0.6, 0.5 + gen:random(), gen:random() * TAU } end

-- Una striscia, da sinistra a destra: x0 = quanto è già scorsa
local function strip(name, colors, h, x0, y, w, k, range)
  local s = strips[name]
  local iw, ih = s.img:getDimensions()
  s.quad:setViewport(x0 % s.w * s.res, 0, w / k * s.res, ih, iw, ih)
  Kit.tint(colors[1], colors[2], h.fog, range)
  g.setColor(1, 1, 1)
  g.draw(s.img, s.quad, 0, y, 0, k / s.res, k * s.h / ih)
  Kit.untint()
end

-- ---------------------------------------------------------
-- Dietro gli attori. Origine già nell'angolo della scena; w, ht le sue
-- misure, ground la y dei piedi, k la scala, scroll la strada fatta.
-- ---------------------------------------------------------
function M.back(h, w, ht, ground, k, scroll, time)
  drawSky(h, w, ht)
  if h.stars > 0.02 then
    for _, s in ipairs(stars) do
      g.setColor(1, 1, 1, h.stars * (0.35 + 0.35 * math.sin(time * 1.4 + s[4])))
      g.circle("fill", s[1] * w, s[2] * ground, s[3] * k)
    end
  end
  strip("far", h.far, h, scroll * 0.03, ground - 255 * k, w, k, { 0.35, 0.95, 0.85 })
  strip("wood", h.wood, h, scroll * 0.09, ground - 248 * k, w, k, { 0.25, 0.95, 0.75 })
  strip("mid", h.mid, h, scroll * 0.24, ground - 440 * k, w, k, { 0.55, 1.0, 0.62 })

  -- raggi di sole tra gli alberi
  local sx, sy = h.sunAt[1] * w, h.sunAt[2] * ht
  g.setBlendMode("add")
  for i = 1, 5 do
    local a = 1.95 + i * 0.19 + 0.02 * math.sin(time * 0.3 + i * 2)
    local len, wide = ht * 1.5, 0.028 + 0.016 * (i % 3)
    local glow = (0.05 + 0.035 * math.sin(time * 0.5 + i * 1.7)) * (1 - h.rain * 0.8) * (1 - h.stars * 0.4)
    Kit.set(h.ray, math.max(0, glow))
    g.polygon("fill", sx, sy, sx + math.cos(a - wide) * len, sy + math.sin(a - wide) * len,
      sx + math.cos(a + wide) * len, sy + math.sin(a + wide) * len)
  end
  g.setBlendMode("alpha")

  strip("near", h.near, h, scroll * 0.55, ground - 684 * k, w, k, { 0.72, 1.02, 0.38 })
  local f = h.fog
  Kit.gradient(0, ground - 90 * k, w, 100 * k, { f[1], f[2], f[3], 0 }, { f[1], f[2], f[3], 0.3 })
  strip("ground", h.ground, h, scroll, ground - M.GROUND_TOP * k, w, k)
end

-- Davanti agli attori
function M.front(h, w, ht, ground, k, scroll, time)
  if h.rain > 0.02 then
    g.setLineWidth(1.1 * k)
    for i = 1, 60 do
      local sp = 620 + (i * 37 % 200)
      local y = (i * 71.3 + time * sp) % (ht + 60) - 40
      local x = (i * 97.7 - time * sp * 0.22 - scroll * 0.6) % (w + 40) - 10
      local a = (0.10 + 0.16 * (i % 5) / 5) * h.rain
      g.setColor(0.85, 0.95, 0.95, a)
      g.line(x, y, x - 5 * k, y + 22 * k)
    end
    for i = 1, 9 do                        -- schizzi sulle lastre
      local t = (time * 2.2 + i * 0.37) % 1
      local x = (math.floor(time * 2.2 + i * 0.37) * 173 + i * 97 - scroll) % w
      g.setColor(0.9, 1, 1, 0.4 * (1 - t) * h.rain)
      g.setLineWidth(k)
      g.ellipse("line", x, ground + (2 + i * 2) * k, (2 + 9 * t) * k, (0.8 + 3 * t) * k)
    end
  end
  strip("front", h.front, h, scroll * 1.45 + 300, ht - 92 * k, w, k)
  strip("roof", h.front, h, scroll * 1.2, -14 * k, w, k)
  -- un'ombra in alto e ai lati: fa risaltare le scritte e chiude il quadro
  local s = Style.shade
  Kit.gradient(0, 0, w, 90 * k, { s[1], s[2], s[3], Style.pale and 0.92 or 0.45 }, { s[1], s[2], s[3], 0 })
end

return M
