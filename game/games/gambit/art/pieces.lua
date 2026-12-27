-- =========================================================
-- games/gambit/art/pieces.lua – i pezzi degli scacchi
--
-- Pedone, torre, alfiere, regina e re sono "torniti": si dà solo il
-- profilo (altezza, raggio) e la luce si calcola come su un vero pezzo
-- di legno girato al tornio. Il cavallo è una sagoma scolpita a mano.
-- Ogni pezzo sta in un quadrato 100x100, con la base in basso.
-- Avorio = tuo, ossidiana = nemico.
-- =========================================================

local Kit = require("games.gambit.art.kit")
local g = love.graphics

local M = {}

local SIDES = {
  mine = { Kit.hex "5E4028", Kit.hex "C9A877", Kit.hex "FFF3D8", Kit.hex "FFFFFF", edge = Kit.hex "2A1B12" },
  foe  = { Kit.hex "05080E", Kit.hex "1B2A35", Kit.hex "47606C", Kit.hex "C8E4E4", edge = Kit.hex "05080D" },
}

-- Quanta luce (0..1) -> colore, passando per quattro toni
local function ramp(side, l)
  local s = SIDES[side]
  l = Kit.clamp(l, 0, 1) * 3
  local i = math.min(2, math.floor(l))
  return Kit.mix(s[i + 1], s[i + 2], l - i)
end

local BASE = { { 0, 31 }, { 6, 32 }, { 8, 30 }, { 8, 26 }, { 13, 27 }, { 17, 23 }, { 18, 19 } }
local function profile(rest)
  local p = {}
  for _, v in ipairs(BASE) do p[#p + 1] = v end
  for _, v in ipairs(rest) do p[#p + 1] = v end
  return p
end
local function ball(p, y, r)
  for i = 0, 10 do
    local a = -math.pi / 2 + math.pi * (0.12 + 0.88 * i / 10)
    p[#p + 1] = { y + math.sin(a) * r, math.cos(a) * r }
  end
  return p
end

local LATHE = {
  p = ball(profile({ { 24, 14 }, { 34, 10 }, { 42, 9 }, { 43, 16 }, { 46, 17 }, { 49, 15 }, { 50, 9 } }), 60, 14.5),
  r = profile({ { 24, 18 }, { 40, 16 }, { 52, 17 }, { 54, 23 }, { 59, 24 }, { 60, 22 }, { 66, 23 } }),
  b = ball(profile({ { 26, 13 }, { 40, 9.5 }, { 48, 9 }, { 49, 17 }, { 52, 18 }, { 55, 15 }, { 56, 11 }, { 60, 15.5 }, { 66, 17 },
        { 72, 15 }, { 78, 10 }, { 83, 4 } }), 86, 4.6),
  q = ball(profile({ { 28, 13 }, { 44, 9.5 }, { 54, 9.5 }, { 55, 18 }, { 58, 19 }, { 61, 16 }, { 62, 12 }, { 70, 15 }, { 80, 21 }, { 81, 17 }, { 85, 9 } }), 90, 4.8),
  k = profile({ { 28, 14 }, { 44, 10.5 }, { 54, 10.5 }, { 55, 19 }, { 58, 20 }, { 61, 17 }, { 62, 12.5 }, { 70, 15 }, { 79, 20 }, { 81, 18 }, { 85, 8 }, { 87, 5 } }),
}

-- Una fetta del pezzo tra due altezze; da..a = che parte del giro (-1..1)
local COLS = 14
local function slice(side, y1, r1, y2, r2, from, to)
  from, to = from or -1, to or 1
  local dy, dr = y2 - y1, r2 - r1
  local len = math.max(0.001, math.sqrt(dy * dy + dr * dr))
  local ny, nr = -dr / len, dy / len
  local v = {}
  for i = 0, COLS do
    local x = from + (to - from) * i / COLS
    local z = math.sqrt(math.max(0, 1 - x * x))
    local nx, nz = x * nr, z * nr
    local l = 0.16 + 0.62 * math.max(0, nx * 0.48 + ny * 0.62 + nz * 0.62)
    local spec = math.max(0, nx * 0.42 + ny * 0.38 + nz * 0.82) ^ 26 * 0.5
    local rim = x < -0.78 and (-0.78 - x) * 1.1 * nr or 0
    local c = ramp(side, l + spec + rim)
    v[#v + 1] = { x * r1, -y1, 0, 0, c[1], c[2], c[3], 1 }
    v[#v + 1] = { x * r2, -y2, 0, 0, c[1], c[2], c[3], 1 }
  end
  g.setColor(1, 1, 1)
  local mesh = g.newMesh(v, "strip", "stream")
  g.draw(mesh)
  mesh:release()
end

local function lathe(side, p)
  for i = 1, #p - 1 do
    local a, b = p[i], p[i + 1]
    slice(side, a[1], a[2], b[1], b[2])
  end
end

-- Solo la sagoma, per il contorno
local function outline(p)
  for i = 1, #p - 1 do
    local a, b = p[i], p[i + 1]
    if b[1] > a[1] then g.polygon("fill", -a[2], -a[1], a[2], -a[1], b[2], -b[1], -b[2], -b[1]) end
  end
end

-- Il cavallo: testa e collo, guarda a sinistra
local HORSE = { 19, -18, 20, -30, 19, -44, 15, -58, 8, -69, 3, -74, 1, -84, -5, -76, -11, -72, -17, -63, -23, -52, -29, -43, -30, -37,
  -26, -32, -20, -32, -15, -36, -9, -39, -3, -40, -6, -34, -13, -27, -18, -18 }
local HORSE_LIT = { 12, -20, 14, -32, 12, -46, 8, -57, 1, -67, -6, -70, -13, -62, -19, -51, -25, -42, -26, -38, -22, -36, -16, -41, -8, -45, 2, -46, 2, -36, -4, -28, -9, -20 }

local function dilated(draw, r)
  for i = 0, 23 do
    local a = i / 24 * 2 * math.pi
    g.push()
    g.translate(math.cos(a) * r, math.sin(a) * r)
    draw()
    g.pop()
  end
end

local function crownBalls(r)
  return { { -21, 84, r }, { -11, 87, r }, { 11, 87, r }, { 21, 84, r } }
end

local function build(side, kind)
  local edge = SIDES[side].edge
  local extra = 2.2
  -- contorno
  Kit.set(edge)
  if kind == "n" then
    dilated(function() outline(BASE) Kit.shape(HORSE) end, extra)
    lathe(side, BASE)
    Kit.set(ramp(side, 0.36))
    Kit.shape(HORSE)
    Kit.set(ramp(side, 0.62))
    Kit.shape(HORSE_LIT)
    Kit.set(ramp(side, 0.82))
    Kit.spline({ { -9, -66, 1.6 }, { -17, -54, 1.8 }, { -24, -43, 1.5 } }, 5)
    -- criniera
    for i = 0, 5 do
      local u = i / 5
      local x, y = 5 + 11 * u - 3 * u * u, -70 + 44 * u
      Kit.set(ramp(side, 0.12))
      Kit.leaf(x - 1, y - 2, 13, 7, 2.2 + 0.25 * u)
      Kit.set(ramp(side, 0.5 + 0.1 * (i % 2)))
      Kit.leaf(x + 1, y - 3, 12, 5, 2.15 + 0.25 * u)
    end
    -- occhio, narice, bocca
    Kit.set(ramp(side, side == "mine" and 0 or 1))
    g.circle("fill", -9, -57, 2.3)
    Kit.set(ramp(side, 0.05))
    g.circle("fill", -25.5, -40.5, 1.5)
    g.setLineWidth(1.5)
    g.line(-28, -35.5, -21, -36.5, -17, -39)
    g.setLineWidth(1.6)
    Kit.spline({ { -3, -40, 0.8 }, { 1, -45, 0.9 }, { 2, -52, 0.6 } }, 4)
    return
  end

  local p = LATHE[kind]
  dilated(function() outline(p) end, extra)
  if kind == "r" then
    for _, m in ipairs({ { -23, -11 }, { -5.5, 5.5 }, { 11, 23 } }) do
      g.rectangle("fill", m[1] - extra, -78 - extra, m[2] - m[1] + 2 * extra, 16)
    end
  elseif kind == "q" then
    for _, b in ipairs(crownBalls(3.6)) do g.circle("fill", b[1], -b[2], b[3] + extra) end
  elseif kind == "k" then
    g.rectangle("fill", -3 - extra, -101 - extra, 6 + 2 * extra, 18, 1)
    g.rectangle("fill", -8.5 - extra, -97 - extra, 17 + 2 * extra, 6 + 2 * extra, 1)
  end

  lathe(side, p)
  if kind == "r" then
    for _, m in ipairs({ { -1, -0.48 }, { -0.24, 0.24 }, { 0.48, 1 } }) do slice(side, 65.5, 23, 78, 23.4, m[1], m[2]) end
    Kit.set(ramp(side, 0.03))
    g.rectangle("fill", -2.4, -46, 4.8, 12, 2.4)
  elseif kind == "b" then
    Kit.set(ramp(side, 0.02))
    g.setLineWidth(2.6)
    g.line(3, -77, 10, -65)
  elseif kind == "q" then
    for _, b in ipairs(crownBalls(3.6)) do
      Kit.set(ramp(side, 0.5))
      g.circle("fill", b[1], -b[2], b[3])
      Kit.set(ramp(side, 0.95))
      g.circle("fill", b[1] + 1, -b[2] - 1.1, 1.3)
    end
  elseif kind == "k" then
    Kit.set(ramp(side, 0.55))
    g.rectangle("fill", -3, -101, 6, 17, 1)
    g.rectangle("fill", -8.5, -97, 17, 6, 1)
    Kit.set(ramp(side, 0.95))
    g.rectangle("fill", 0.6, -100.4, 1.8, 15)
    g.rectangle("fill", -8, -96.6, 16, 1.6)
  end
end

local baked = {}
local KINDS = { "p", "r", "n", "b", "q", "k" }

-- Un pezzo per chiamata; restituisce quanti ne mancano
function M.prepare()
  local left = 0
  for _, kind in ipairs(KINDS) do
    if not baked[kind] then
      if left == 0 then
        for _, side in ipairs({ "mine", "foe" }) do
          local img = Kit.bake(76, 112, 2.6, function()
            g.translate(38, 107)
            build(side, kind)
          end)
          baked[side == "mine" and kind:upper() or kind] = img
        end
      end
      left = left + 1
    end
  end
  return math.max(0, left - 1)
end

-- Cambio di tema: via i pezzi con i vecchi colori
function M.reset()
  for kind, b in pairs(baked) do b.img:release() baked[kind] = nil end
end

-- Il pezzo p ("Q", "n"...) con il centro della base in (x, y); s = lato
-- della casella
function M.draw(p, x, y, s, alpha)
  local b = baked[p]
  local k = s / 112
  g.setColor(0, 0, 0, 0.32 * (alpha or 1))
  g.ellipse("fill", x + s * 0.03, y - s * 0.02, s * 0.31, s * 0.085)
  alpha = alpha or 1
  g.setColor(alpha, alpha, alpha, alpha)
  Kit.stamp(b, x, y, 0, k, k, 38, 107)
end

return M
