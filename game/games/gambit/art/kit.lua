-- =========================================================
-- games/gambit/art/kit.lua – gli attrezzi del disegno di Gambit Run
--
-- Gambit Run ha uno stile suo (niente core/ui.lua): illustrazione a
-- strati, colori che cambiano con l'ora del giorno, pannello di pietra.
-- Qui ci sono i mattoni usati da tutti gli altri file di art/:
--   * i font (due, in games/gambit/fonts) e il testo
--   * forme organiche: foglie, "capsule" con due raggi, curve
--   * bake(): disegna una volta sola su una tela e ne fa un'immagine
--   * tint(): colora un'immagine in grigio con DUE colori (ombra e
--     luce) più la foschia. Così un albero disegnato una volta sola va
--     bene all'alba, di notte e con la pioggia.
-- =========================================================

local Screen = require("core.screen")
local Style = require("games.gambit.art.style")
local g = love.graphics

local M = {}

-- ---------------------------------------------------------
-- Colori
-- ---------------------------------------------------------
-- hex: un colore del gioco, che segue il tema (vedi style.lua). Non va
-- modificato: è la stessa tabella per tutti. raw: esattamente quello scritto.
M.hex = Style.color

function M.raw(h)
  return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255, 1 }
end

function M.mix(a, b, k)
  return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k,
           (a[4] or 1) + ((b[4] or 1) - (a[4] or 1)) * k }
end

-- Al posto di g.setColor per i colori "a numeri": così LIGHT e DARK
-- restano grigi e arancione anche lì
function M.color(r, gr, b, a)
  if type(r) == "table" then r, gr, b, a = r[1], r[2], r[3], r[4] end
  r, gr, b = Style.grade(r, gr, b)
  g.setColor(r, gr, b, a or 1)
end

function M.set(c, a) M.color(c[1], c[2], c[3], (c[4] or 1) * (a or 1)) end

-- Il velo dietro le scritte: scuro, o chiaro nei temi chiari
function M.veil(a) M.set(Style.shade, a) end

function M.clamp(x, a, b) return x < a and a or (x > b and b or x) end
function M.smooth(x)
  x = M.clamp(x, 0, 1)
  return x * x * (3 - 2 * x)
end

-- ---------------------------------------------------------
-- La finestra intera in coordinate della tela (bordi compresi, anche
-- sotto il notch) e la parte sicura per scritte e pulsanti.
-- ---------------------------------------------------------
function M.view()
  local s = Screen.scale
  local w, h = g.getDimensions()
  local sx, sy, sw, sh = Screen.safeArea()
  return { x = -Screen.ox / s, y = -Screen.oy / s, w = w / s, h = h / s,
           sx = (sx - Screen.ox) / s, sy = (sy - Screen.oy) / s, sw = sw / s, sh = sh / s }
end

-- ---------------------------------------------------------
-- Testo. I font si creano alla dimensione vera dei pixel, così sono
-- nitidi a ogni scala; se la scala cambia si rifanno.
-- ---------------------------------------------------------
local FILES = {
  title = "games/gambit/fonts/YesevaOne-Regular.ttf",
  text  = "games/gambit/fonts/FiraSans-Bold.ttf",
}
local fonts, fontScale = {}, nil

function M.font(name, size)
  if fontScale ~= Screen.scale then fonts, fontScale = {}, Screen.scale end
  local key = name .. size
  if not fonts[key] then fonts[key] = g.newFont(love.filesystem.newFileData(FILES[name]), math.max(4, math.floor(size * fontScale + 0.5))) end
  return fonts[key]
end

function M.textWidth(str, name, size) return M.font(name, size):getWidth(str) / fontScale end

--   align = "left" | "center" | "right": x è il bordo sinistro, il centro o il destro
--   y è il CENTRO della riga
function M.text(str, x, y, name, size, color, align, alpha)
  local f = M.font(name, size)
  local k = 1 / fontScale
  local w = f:getWidth(str) * k
  if align == "center" then x = x - w / 2 elseif align == "right" then x = x - w end
  g.setFont(f)
  M.set(color, alpha)
  g.print(str, x, y - f:getHeight() * k / 2, 0, k, k)
  return w
end

-- La stessa scritta con un'ombra sotto (sopra il paesaggio). Nei temi
-- chiari la scritta è scura e l'ombra la sporcherebbe: niente
function M.shadowText(str, x, y, name, size, color, align, alpha)
  if not Style.pale then M.text(str, x, y + math.max(1, size * 0.06), name, size, { Style.shade[1], Style.shade[2], Style.shade[3], 0.55 }, align, alpha) end
  return M.text(str, x, y, name, size, color, align, alpha)
end

-- ---------------------------------------------------------
-- Forme
-- ---------------------------------------------------------
-- Capsula con due raggi diversi: braccia, gambe, tronchi
function M.capsule(x1, y1, r1, x2, y2, r2)
  local dx, dy = x2 - x1, y2 - y1
  local d = math.sqrt(dx * dx + dy * dy)
  if d > 0.01 then
    local nx, ny = -dy / d, dx / d
    g.polygon("fill", x1 + nx * r1, y1 + ny * r1, x2 + nx * r2, y2 + ny * r2,
      x2 - nx * r2, y2 - ny * r2, x1 - nx * r1, y1 - ny * r1)
  end
  g.circle("fill", x1, y1, r1)
  g.circle("fill", x2, y2, r2)
end

-- Curva morbida (Catmull-Rom) per i punti { x, y, r }, disegnata come
-- una fila di capsule: corpi, code, liane, radici.
function M.spline(points, steps, grow)
  grow = grow or 0
  local n = #points
  local px, py, pr
  for i = 1, n - 1 do
    local a, b, c, d = points[math.max(1, i - 1)], points[i], points[i + 1], points[math.min(n, i + 2)]
    for k = (i == 1 and 0 or 1), steps do
      local t = k / steps
      local t2, t3 = t * t, t * t * t
      local function at(j)
        return 0.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t2
          + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t3)
      end
      local x, y, r = at(1), at(2), math.max(0.2, at(3)) + grow
      if px then M.capsule(px, py, pr, x, y, r) end
      px, py, pr = x, y, r
    end
  end
end

-- Un punto (e la direzione) su una spezzata morbida: serve per le macchie
function M.along(points, u)
  local n = #points - 1
  local i = math.min(n, math.floor(u * n) + 1)
  local t = u * n - (i - 1)
  local a, b = points[i], points[i + 1]
  return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t,
    math.atan2(b[2] - a[2], b[1] - a[1])
end

-- Una foglia a punta, dalla base (x, y) nella direzione a
function M.leaf(x, y, len, wide, a)
  local c, s = math.cos(a), math.sin(a)
  local p = {}
  local function add(u, v)
    p[#p + 1] = x + c * u * len - s * v * wide
    p[#p + 1] = y + s * u * len + c * v * wide
  end
  add(0, 0) add(0.22, 0.36) add(0.5, 0.5) add(0.78, 0.3)
  add(1, 0)
  add(0.78, -0.3) add(0.5, -0.5) add(0.22, -0.36)
  g.polygon("fill", p)
end

-- Poligono qualunque, anche concavo (diviso in triangoli una volta sola)
local triangles = setmetatable({}, { __mode = "k" })
function M.shape(poly)
  local t = triangles[poly]
  if not t then
    t = love.math.triangulate(poly)
    triangles[poly] = t
  end
  for _, tri in ipairs(t) do g.polygon("fill", tri) end
end

-- ---------------------------------------------------------
-- bake(w, h, res, draw): un'immagine w x h (disegnata a res pixel per
-- unità). Alla fine è una Image normale, non un Canvas: se il telefono
-- butta via la memoria grafica, LÖVE la ricarica da solo.
-- I colori sono "premoltiplicati": si disegna con M.stamp / M.tint.
-- ---------------------------------------------------------
function M.bake(w, h, res, draw, wrap)
  local pw, ph = math.ceil(w * res), math.ceil(h * res)
  local limit = g.getSystemLimits()
  local msaa = math.min(4, limit.canvasmsaa or 0)
  local canvas = g.newCanvas(pw, ph, { msaa = msaa, dpiscale = 1 })
  g.push("all")
  g.reset()
  g.setCanvas({ canvas, stencil = true })
  g.clear(0, 0, 0, 0)
  g.scale(pw / w, ph / h)
  draw()
  g.pop()
  local img = g.newImage(canvas:newImageData(), { mipmaps = true, dpiscale = 1 })
  canvas:release()
  img:setFilter("linear", "linear")
  if wrap then img:setWrap("repeat", "clamp") end
  return { img = img, w = w, h = h, res = pw / w }
end

function M.stamp(b, x, y, r, sx, sy, ox, oy)
  g.setBlendMode("alpha", "premultiplied")
  local k = 1 / b.res
  g.draw(b.img, x, y, r or 0, (sx or 1) * k, (sy or sx or 1) * k, (ox or 0) * b.res, (oy or 0) * b.res)
  g.setBlendMode("alpha")
end

-- ---------------------------------------------------------
-- L'immagine è in grigi: il grigio sceglie tra il colore d'ombra e
-- quello di luce. fog = colore della foschia, dal basso verso l'alto.
-- ---------------------------------------------------------
local tintShader
local TINT = [[
  extern vec3 shadow;
  extern vec3 light;
  extern vec3 fog;
  extern vec3 fogRange;   // da dove, fin dove (coordinata y), quanta
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 t = Texel(tex, tc);
    float l = t.a > 0.001 ? t.r / t.a : 0.0;
    vec3 c = mix(shadow, light, l);
    float f = smoothstep(fogRange.x, fogRange.y, tc.y) * fogRange.z;
    c = mix(c, fog, f);
    return vec4(c, 1.0) * (t.a * color.a);
  }
]]
local NOFOG = { 0, 1, 0 }

local function rgb(c) return { c[1], c[2], c[3] } end

function M.tint(shadow, light, fog, range)
  tintShader = tintShader or g.newShader(TINT)
  tintShader:send("shadow", rgb(shadow))
  tintShader:send("light", rgb(light))
  tintShader:send("fog", rgb(fog or shadow))
  tintShader:send("fogRange", range or NOFOG)
  g.setShader(tintShader)
  g.setBlendMode("alpha", "premultiplied")
end

function M.untint()
  g.setShader()
  g.setBlendMode("alpha")
end

-- Disegna un'immagine preparata mentre il tint è acceso
function M.put(b, x, y, r, sx, sy, ox, oy)
  local k = 1 / b.res
  g.draw(b.img, x, y, r or 0, (sx or 1) * k, (sy or sx or 1) * k, (ox or 0) * b.res, (oy or 0) * b.res)
end

-- ---------------------------------------------------------
-- Una sfera di luce sfumata (alone, polvere, ombre morbide)
-- ---------------------------------------------------------
local glow
function M.glow(x, y, rx, ry, color, alpha, add)
  if not glow then
    local data = love.image.newImageData(64, 64)
    data:mapPixel(function(px, py)
      local dx, dy = (px - 31.5) / 32, (py - 31.5) / 32
      local k = math.max(0, 1 - math.sqrt(dx * dx + dy * dy))
      return 1, 1, 1, k * k * (3 - 2 * k)
    end)
    glow = g.newImage(data)
  end
  if add then g.setBlendMode("add") end
  M.set(color, alpha)
  g.draw(glow, x, y, 0, rx / 32, ry / 32, 32, 32)
  if add then g.setBlendMode("alpha") end
end

-- Un rettangolo sfumato dall'alto (c1) in basso (c2)
local grad
function M.gradient(x, y, w, h, c1, c2)
  grad = grad or g.newMesh(4, "fan", "stream")
  grad:setVertices({
    { x, y, 0, 0, c1[1], c1[2], c1[3], c1[4] or 1 }, { x + w, y, 0, 0, c1[1], c1[2], c1[3], c1[4] or 1 },
    { x + w, y + h, 0, 0, c2[1], c2[2], c2[3], c2[4] or 1 }, { x, y + h, 0, 0, c2[1], c2[2], c2[3], c2[4] or 1 } })
  g.setColor(1, 1, 1)
  g.draw(grad)
end

-- Rettangolo in cui disegnare (coordinate della tela); nil = tutto
function M.clip(x, y, w, h)
  if not x then g.setScissor() return end
  local s = Screen.scale
  g.setScissor(math.floor(Screen.ox + x * s), math.floor(Screen.oy + y * s), math.ceil(w * s), math.ceil(h * s))
end

return M
