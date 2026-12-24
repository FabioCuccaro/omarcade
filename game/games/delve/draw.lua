-- =========================================================
-- games/delve/draw.lua – i disegni di DELVE
-- Forme lisce in "unità": ogni figura sta in un quadrato 16 x 16 con
-- (0, 0) al centro, e si ingrandisce alla misura della casella: resta
-- nitida dal telefono al 4K.
--
-- Il dettaglio nasce da tre trucchi, senza una sola immagine:
--   1) TONI: da ogni colore del tema se ne ricavano altri mescolandolo
--      col fondo (mix), quindi le sfumature vanno bene in tutti i temi;
--   2) CASO FISSO: ogni casella ha un numero suo (hash), che decide
--      crepe, sassi, mattoni e torce: sempre gli stessi, senza salvarli;
--   3) LUCE: una "mesh" con un'intensità per ogni angolo di casella.
-- Ogni nemico ha una SAGOMA sua: in LIGHT e DARK sono tutti grigi e si
-- riconoscono da quella; in PAPER e TABLE hanno anche una tinta.
-- L'eroe è l'unico color "accent", in tutti i temi.
-- =========================================================
local Ui    = require("core.ui")
local Theme = require("core.theme")

local M = {}
local g = love.graphics
local sin, cos, PI = math.sin, math.cos, math.pi

local function mix(a, b, k)
  return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k, 1 }
end
local BLACK, WHITE = { 0, 0, 0, 1 }, { 1, 1, 1, 1 }

-- ---------------------------------------------------------
-- I colori del dungeon: "muro pieno, pavimento illuminato" si dice in
-- modo diverso su bianco e su nero. Si ricalcolano solo se cambia tema.
-- ---------------------------------------------------------
local ROLES = {
  light = { wall = "mid",    face = "dark",   floor = "white",    warm = 0.42, dim = 0.16 },
  dark  = { wall = "square", face = "absent", floor = "cardBack", warm = 0.60, dim = 0.30 },
  paper = { wall = "square", face = "dark",   floor = "white",    warm = 0.42, dim = 0.16 },
  table = { wall = "sunken", face = "body",   floor = "white",    warm = 0.24, dim = 0.24 },
}
local HUES = {
  paper = { rat = "orange", bat = "purple", slime = "green", goblin = "teal", archer = "blue", ogre = "purple", ghost = "blue" },
  table = { rat = "orange", bat = "purple", slime = "green", goblin = "teal", archer = "blue", ogre = "red", ghost = "blue" },
}
local pal, palName
local function P()
  if palName == Theme.name then return pal end
  local r = ROLES[Theme.name] or ROLES.light
  local wall, face, floor = Ui.C[r.wall], Ui.C[r.face], Ui.C[r.floor]
  -- "scuro" = verso il nero, tranne dove il muro è già quasi nero
  pal = {
    top = mix(wall, wall, 0), topHi = mix(wall, WHITE, Theme.dark and 0.10 or 0.28), topLo = mix(wall, BLACK, 0.16),
    face = mix(face, face, 0), faceHi = mix(face, WHITE, 0.16), faceLo = mix(face, BLACK, 0.38),
    floor = mix(floor, floor, 0), floorAlt = mix(floor, wall, 0.07), seam = mix(floor, wall, Theme.dark and 0.55 or 0.24),
    prop = mix(floor, wall, 0.55),
    wood = Theme.name == "dark" and mix(Ui.C.dark, BLACK, 0.35) or mix(Ui.C.dark, Ui.C.dark, 0),
    warm = Theme.name == "table" and mix(Ui.C.accent, WHITE, 0.2) or mix(Ui.C.trail, Ui.C.trail, 0),
    warmK = r.warm, dimK = r.dim,
  }
  palName = Theme.name
  return pal
end

function M.foeColor(kind)
  if Theme.classic then return Theme.hue(HUES[Theme.name][kind]) end
  return Ui.C.ink
end

local function set(c, a) g.setColor(c[1], c[2], c[3], (c[4] or 1) * (a or 1)) end

-- Il numero fisso di una casella (0..9999), diverso per ogni piano
function M.hash(i, salt)
  local v = (i * 7919 + (salt or 0) * 104729 + 12345) % 2147483647
  v = (v * 48271) % 2147483647
  return math.floor(v / 7) % 10000
end

-- ---------------------------------------------------------
-- Le caselle (x, y = angolo in alto a sinistra, c = lato)
-- a = 1 in vista, meno se è solo un ricordo. opt facoltativo:
--   h = hash · cave = grotta · up, left, right, down = da quel lato c'è
--   un muro (per il pavimento) o una casella aperta (per il muro)
-- ---------------------------------------------------------
local NONE = { h = 5 }

function M.floor(x, y, c, a, opt)
  opt = opt or NONE
  local p, h = P(), opt.h or 5
  set(h % 5 == 0 and p.floorAlt or p.floor, a)
  g.rectangle("fill", x, y, c, c)
  g.setLineWidth(math.max(0.6, c / 40))
  if opt.cave then
    -- terra battuta: sassolini e ciuffi
    set(p.seam, a)
    for k = 1, 1 + h % 4 do
      local u, v = (h * (k * 37 + 11)) % 97 / 97, (h * (k * 53 + 29)) % 89 / 89
      g.ellipse("fill", x + c * (0.1 + 0.8 * u), y + c * (0.12 + 0.76 * v), c * (0.02 + 0.03 * v), c * 0.02, 8)
    end
    if h % 9 == 0 then
      set(p.prop, a)
      for k = -1, 1 do g.line(x + c * (0.5 + 0.05 * k), y + c * 0.8, x + c * (0.5 + 0.15 * k), y + c * (0.6 + 0.05 * math.abs(k))) end
    end
  else
    -- lastre di pietra: una grande, o divisa in due o tre
    set(p.seam, a)
    g.line(x, y, x + c, y); g.line(x, y, x, y + c)
    local kind = h % 7
    if kind == 1 then g.line(x + c * 0.5, y, x + c * 0.5, y + c)
    elseif kind == 2 then g.line(x, y + c * 0.5, x + c, y + c * 0.5)
    elseif kind == 3 then g.line(x, y + c * 0.55, x + c, y + c * 0.55); g.line(x + c * 0.45, y, x + c * 0.45, y + c * 0.55)
    elseif kind == 4 and h % 3 == 0 then   -- crepa
      g.line(x + c * 0.2, y, x + c * 0.36, y + c * 0.3, x + c * 0.28, y + c * 0.52, x + c * 0.5, y + c * 0.74)
      g.line(x + c * 0.36, y + c * 0.3, x + c * 0.58, y + c * 0.38)
    end
  end
  -- cose abbandonate: poco contrasto, non devono sembrare oggetti
  if opt.prop then
    set(p.prop, a)
    if h % 2 == 0 then                     -- ossa
      g.setLineWidth(c * 0.06)
      g.line(x + c * 0.28, y + c * 0.62, x + c * 0.7, y + c * 0.76)
      g.line(x + c * 0.32, y + c * 0.78, x + c * 0.66, y + c * 0.58)
      for _, q in ipairs({ { 0.28, 0.62 }, { 0.7, 0.76 }, { 0.32, 0.78 }, { 0.66, 0.58 } }) do
        g.circle("fill", x + c * q[1], y + c * q[2], c * 0.045, 8)
      end
    else                                    -- macerie
      g.polygon("fill", x + c * 0.2, y + c * 0.8, x + c * 0.28, y + c * 0.6, x + c * 0.44, y + c * 0.64, x + c * 0.46, y + c * 0.8)
      g.polygon("fill", x + c * 0.54, y + c * 0.82, x + c * 0.6, y + c * 0.7, x + c * 0.72, y + c * 0.74, x + c * 0.74, y + c * 0.82)
      g.circle("fill", x + c * 0.5, y + c * 0.52, c * 0.04, 8)
    end
  end
  -- l'ombra dei muri: sfuma in tre strisce
  for k = 1, 3 do
    g.setColor(0, 0, 0, a * (Theme.dark and 0.13 or 0.06))
    if opt.up then g.rectangle("fill", x, y, c, c * 0.11 * k) end
    if opt.left then g.rectangle("fill", x, y, c * 0.07 * k, c) end
  end
  g.setLineWidth(1)
end

function M.wall(x, y, c, a, opt)
  opt = type(opt) == "table" and opt or { down = opt, h = 5 }
  local p, h = P(), opt.h or 5
  set(p.top, a)
  g.rectangle("fill", x, y, c, c)
  -- la cima: grana della pietra
  for k = 1, 3 do
    local u, v = (h * (k * 41 + 7)) % 83 / 83, (h * (k * 59 + 3)) % 79 / 79
    set((h + k) % 2 == 0 and p.topLo or p.topHi, a * 0.55)
    if opt.cave then g.circle("fill", x + c * (0.18 + 0.64 * u), y + c * (0.12 + 0.4 * v), c * (0.05 + 0.08 * v), 9)
    else g.rectangle("fill", x + c * (0.06 + 0.7 * u), y + c * (0.08 + 0.46 * v), c * 0.18, c * 0.05) end
  end
  local e = math.max(1, c * 0.07)
  if opt.down then
    local fy, fh = y + c * 0.58, c * 0.42
    set(p.face, a)
    g.rectangle("fill", x, fy, c, fh)
    if opt.cave then
      -- roccia: scaglie irregolari
      set(p.faceLo, a * 0.8)
      local m = 0.3 + (h % 40) / 100
      g.polygon("fill", x, fy + fh, x + c * m * 0.6, fy + fh * 0.35, x + c * m, fy + fh)
      set(p.faceHi, a * 0.7)
      g.polygon("fill", x + c * m, fy + fh, x + c * (m + 0.18), fy + fh * 0.2, x + c * math.min(1, m + 0.42), fy + fh)
    else
      -- due file di mattoni sfalsati, qualcuno più chiaro
      local bh = fh / 2
      set(p.faceHi, a * 0.8)
      if h % 3 == 0 then g.rectangle("fill", x, fy, c * 0.5, bh) end
      if h % 4 == 1 then g.rectangle("fill", x + c * 0.25, fy + bh, c * 0.5, bh) end
      set(p.faceLo, a)
      local t = math.max(0.7, c * 0.035)
      g.rectangle("fill", x, fy + bh - t / 2, c, t)
      g.rectangle("fill", x + c * 0.5 - t / 2, fy, t, bh)
      g.rectangle("fill", x + c * 0.25 - t / 2, fy + bh, t, bh)
      g.rectangle("fill", x + c * 0.75 - t / 2, fy + bh, t, bh)
    end
    set(p.topHi, a)                         -- lo spigolo prende luce
    g.rectangle("fill", x, fy - e * 0.7, c, e * 0.7)
    set(p.faceLo, a)
    g.rectangle("fill", x, fy + fh - e * 0.6, c, e * 0.6)
  end
  set(p.topHi, a)
  if opt.up then g.rectangle("fill", x, y, c, e * 0.7) end
  if opt.left then g.rectangle("fill", x, y, e * 0.7, c) end
  set(p.topLo, a)
  if opt.right then g.rectangle("fill", x + c - e * 0.7, y, e * 0.7, c) end
end

-- Una torcia sulla facciata di un muro. phase = perché non tremino insieme
function M.torch(x, y, c, a, phase)
  local p = P()
  local cx, cy = x + c / 2, y + c * 0.72
  set(p.faceLo, a)
  g.rectangle("fill", cx - c * 0.09, cy + c * 0.06, c * 0.18, c * 0.06, 1)
  g.rectangle("fill", cx - c * 0.035, cy, c * 0.07, c * 0.2)
  if a < 1 then return end                 -- nel ricordo è spenta
  local f = sin(Ui.time * 11 + phase) * 0.02 + sin(Ui.time * 17 + phase * 2) * 0.015
  set(Ui.C.mark)
  g.ellipse("fill", cx + f * c, cy - c * 0.05, c * 0.085, c * (0.13 + f), 14)
  g.polygon("fill", cx - c * 0.07, cy - c * 0.08, cx + c * 0.07, cy - c * 0.08, cx + f * c * 2, cy - c * (0.27 + f * 2))
  set(mix(Ui.C.mark, WHITE, 0.65))
  g.ellipse("fill", cx + f * c, cy - c * 0.01, c * 0.04, c * 0.07, 10)
end

function M.door(x, y, c, a, open, across, opt)
  M.floor(x, y, c, a, opt)
  local p = P()
  local function plank(px, py, w, h, vertical)
    set(p.wood, a)
    g.rectangle("fill", px, py, w, h, c * 0.04)
    set(mix(p.wood, WHITE, 0.25), a)
    if vertical then g.rectangle("fill", px + w * 0.15, py, w * 0.18, h) else g.rectangle("fill", px, py + h * 0.15, w, h * 0.18) end
    set(mix(p.wood, BLACK, 0.45), a)
    for k = 1, 3 do
      if vertical then g.rectangle("fill", px, py + h * k / 4, w, c * 0.03) else g.rectangle("fill", px + w * k / 4, py, c * 0.03, h) end
    end
  end
  local t = c * 0.26
  if across then              -- il corridoio va in orizzontale: porta verticale
    if open then plank(x + c * 0.08, y + c * 0.02, c * 0.62, t * 0.55)
    else plank(x + c / 2 - t / 2, y, t, c, true); set(Ui.C.accent, a); g.circle("fill", x + c / 2, y + c * 0.66, c * 0.05, 10) end
    set(p.face, a)
    g.rectangle("fill", x + c * 0.3, y, c * 0.4, c * 0.07); g.rectangle("fill", x + c * 0.3, y + c * 0.93, c * 0.4, c * 0.07)
  else
    if open then plank(x + c * 0.02, y + c * 0.08, t * 0.55, c * 0.62, true)
    else plank(x, y + c * 0.24, c, c * 0.5); set(Ui.C.accent, a); g.circle("fill", x + c * 0.78, y + c * 0.52, c * 0.05, 10) end
    set(p.face, a)
    g.rectangle("fill", x, y + c * 0.2, c * 0.07, c * 0.58); g.rectangle("fill", x + c * 0.93, y + c * 0.2, c * 0.07, c * 0.58)
  end
end

-- Scale: una botola con cinque gradini che scendono nel buio
function M.stairs(x, y, c, a, opt)
  M.floor(x, y, c, a, opt)
  local p = P()
  set(p.face, a)
  g.rectangle("fill", x + c * 0.07, y + c * 0.07, c * 0.86, c * 0.86, c * 0.06)
  for i = 0, 4 do
    local step = mix(p.floor, Theme.dark and BLACK or Ui.C.stoneDark, 0.12 + i * 0.2)
    set(step, a)
    g.rectangle("fill", x + c * (0.14 + 0.145 * i), y + c * 0.14, c * 0.145, c * 0.72)
    set(mix(step, WHITE, 0.3), a)
    g.rectangle("fill", x + c * (0.14 + 0.145 * i), y + c * 0.14, c * 0.025, c * 0.72)
  end
  if a == 1 then                           -- una freccia che invita a scendere
    local k = (Ui.time * 0.9) % 1
    set(Ui.C.accent, 1 - k)
    g.setLineWidth(c * 0.07)
    local ax = x + c * (0.3 + 0.3 * k)
    g.line(ax, y + c * 0.36, ax + c * 0.14, y + c * 0.5, ax, y + c * 0.64)
    g.setLineWidth(1)
  end
end

-- La casella che sta per essere colpita: angoli da mirino e righe
function M.danger(x, y, c)
  local k = 0.5 + 0.5 * sin(Ui.time * 9)
  set(Ui.C.mark, 0.18 + 0.16 * k)
  g.rectangle("fill", x, y, c, c)
  set(Ui.C.mark, 0.95)
  g.setLineWidth(math.max(1.5, c * 0.07))
  local i, l = c * (0.05 + 0.04 * k), c * 0.26
  for _, q in ipairs({ { 0, 0, 1, 1 }, { 1, 0, -1, 1 }, { 0, 1, 1, -1 }, { 1, 1, -1, -1 } }) do
    local px, py = x + q[1] * c + q[3] * i, y + q[2] * c + q[4] * i
    g.line(px + q[3] * l, py, px, py, px, py + q[4] * l)
  end
  g.setLineWidth(1)
end

-- ---------------------------------------------------------
-- La luce: solo sulle caselle in vista. cells = lista di { x, y } (angoli
-- in pixel), lamps = { x, y, raggio, forza }. Ogni angolo di casella ha la
-- sua intensità e la scheda grafica sfuma in mezzo.
-- ---------------------------------------------------------
local light
function M.light(cells, c, lamps, hx, hy, sight)
  local p, v = P(), {}
  local function corner(x, y)
    local warm = 0
    for _, l in ipairs(lamps) do
      local d = math.sqrt((x - l[1]) ^ 2 + (y - l[2]) ^ 2) / l[3]
      if d < 1 then warm = warm + (1 - d) ^ 1.6 * l[4] end
    end
    local far = math.min(1, math.sqrt((x - hx) ^ 2 + (y - hy) ^ 2) / sight)
    return math.min(1, warm) * p.warmK, far * far * p.dimK
  end
  -- caldo dove c'è luce, scuro dove manca: un solo colore per vertice
  local function vertex(x, y)
    local w, d = corner(x, y)
    d = d * (1 - math.min(1, w / p.warmK))
    local a = w + d
    local k = a > 0 and w / a or 0
    v[#v + 1] = { x, y, 0, 0, p.warm[1] * k, p.warm[2] * k, p.warm[3] * k, a }
  end
  for _, q in ipairs(cells) do
    local x, y = q[1], q[2]
    vertex(x, y); vertex(x + c, y); vertex(x + c, y + c)
    vertex(x, y); vertex(x + c, y + c); vertex(x, y + c)
  end
  if #v == 0 then return end
  if not light or light:getVertexCount() < #v then light = g.newMesh(math.max(#v, 2400), "triangles", "stream") end
  light:setVertices(v)
  light:setDrawRange(1, #v)
  g.setColor(1, 1, 1, 1)
  g.draw(light)
end

-- ---------------------------------------------------------
-- Figure. c = colore pieno; d = lo stesso colore schiarito verso il
-- fondo, per pieghe e muscoli: funziona su chiaro e su scuro.
-- ---------------------------------------------------------
local alpha = 1
local function eyes(x, y, gap, r, look)
  for _, s in ipairs({ -1, 1 }) do
    set(Ui.C.stoneDark, alpha)
    g.circle("fill", x + s * gap, y, r + 0.35, 14)
    set(Ui.C.stoneLight, alpha)
    g.circle("fill", x + s * gap, y, r, 14)
    set(Ui.C.stoneDark, alpha)
    g.circle("fill", x + s * gap + (look or 0) * r * 0.35, y + r * 0.15, r * 0.52, 10)
  end
end
local function closed(x, y, gap, r)          -- palpebre: chi dorme
  set(Ui.C.stoneLight, alpha)
  g.setLineWidth(0.7)
  for _, s in ipairs({ -1, 1 }) do g.arc("line", "open", x + s * gap, y - r * 0.3, r, 0.3, PI - 0.3, 8) end
end

-- Tutte guardano a destra: M.foe le gira. o = opzioni (asleep, aim...)
local FOES = {}
function FOES.rat(c, d, t, o)
  set(c, alpha)
  g.setLineWidth(1)
  local w = sin(t * 6)
  g.line(-4, 4.4, -6, 4.8, -7.2, 3 + w, -6.4, 1 + w)            -- coda
  g.ellipse("fill", -0.6, 2.8, 5.2, 3.5, 24)
  g.polygon("fill", 2, 0.2, 7.4, 3, 2.6, 5)                     -- muso
  g.circle("fill", 3, 1.8, 2.7, 18)
  g.circle("fill", 1.2, -1.4, 1.9, 14); g.circle("fill", 4, -1.3, 1.6, 14)
  set(d, alpha)
  g.circle("fill", 1.2, -1.3, 1, 12); g.circle("fill", 4, -1.2, 0.8, 12)
  g.arc("line", "open", -2.2, 3.4, 2.4, 3.4, 5.4, 10)           -- coscia
  for k = 0, 2 do g.line(-3 + k * 1.6, 0.6, -2.6 + k * 1.6, 1.5) end
  set(c, alpha)
  g.ellipse("fill", -2.6, 6.2, 1.5, 0.6, 10); g.ellipse("fill", 2.2, 6.2, 1.3, 0.6, 10)
  g.setLineWidth(0.4)
  g.line(6, 3, 7.8, 1.8); g.line(6, 3.4, 8, 3.6)                -- baffi
  set(Ui.C.mark, alpha); g.circle("fill", 7.2, 3, 0.7, 8)
  if o.asleep then closed(3.6, 1.4, 0.9, 0.8) else eyes(3.7, 1.2, 1, 0.8, 1) end
end
function FOES.bat(c, d, t, o)
  local w = o.asleep and 2 or sin(t * 14) * 2.4
  for _, s in ipairs({ -1, 1 }) do
    set(c, alpha)
    g.polygon("fill", s * 1, -1.8, s * 7.8, -4 - w, s * 7, 0.6 - w * 0.5)
    g.polygon("fill", s * 1, -1.8, s * 7, 0.6 - w * 0.5, s * 4.6, 0.6)
    g.polygon("fill", s * 1, -1.8, s * 4.6, 0.6, s * 3.6, 3, s * 1, 2.6)
    set(d, alpha); g.setLineWidth(0.5)                          -- le dita dell'ala
    g.line(s * 1.6, -1.2, s * 7.3, -3.4 - w); g.line(s * 1.6, -1, s * 6.4, 0.2 - w * 0.5); g.line(s * 1.6, -0.6, s * 3.7, 2.4)
    set(c, alpha)
    g.polygon("fill", s * 0.4, -3, s * 3, -6.4, s * 3, -2)
    set(d, alpha); g.polygon("fill", s * 1.4, -3.4, s * 2.6, -5.2, s * 2.6, -3)
  end
  set(c, alpha); g.ellipse("fill", 0, 0.2, 3.3, 3.9, 20)
  set(d, alpha); g.ellipse("fill", 0, 1.9, 1.7, 1.7, 14)
  set(Ui.C.stoneLight, alpha)
  g.polygon("fill", -1.1, 1.1, -0.3, 1.1, -0.7, 2.3); g.polygon("fill", 1.1, 1.1, 0.3, 1.1, 0.7, 2.3)
  if o.asleep then closed(0, -0.8, 1.4, 1) else eyes(0, -0.9, 1.45, 1.05) end
end
function FOES.slime(c, d, t, o)
  local k = sin(t * 4) * 0.07
  g.push(); g.translate(0, 6.6); g.scale(1 + k, 1 - k); g.translate(0, -6.6)
  set(c, alpha)
  g.arc("fill", "pie", 0, 4.8, 6.6, PI, 2 * PI, 28)
  g.circle("fill", 0, 1.4, 5.2, 24)
  g.rectangle("fill", -7, 4, 14, 2.7, 1.3)
  set(d, alpha)
  g.setLineWidth(1)
  g.arc("line", "open", 0, 1.8, 4.2, PI * 1.12, PI * 1.45, 10)   -- riflesso
  for i, q in ipairs({ { -3.6, 4.4, 0.8 }, { 3.9, 3.2, 1 }, { 1.4, 5, 0.6 } }) do
    g.circle("line", q[1], q[2] - (t * 0.8 + i) % 1.4, q[3], 10)  -- bolle
  end
  if o.asleep then closed(0.4, 1.4, 1.9, 1.2) else eyes(0.4, 1, 2, 1.35, 0.6) end
  set(Ui.C.stoneDark, alpha); g.arc("fill", "closed", 0.5, 3, 1.3, 0, PI, 10)
  g.pop()
end
function FOES.goblin(c, d, t, o)
  local b = o.asleep and 0 or sin(t * 5) * 0.3
  set(c, alpha)
  g.rectangle("fill", -3, 5.2, 2.2, 2.2, 0.6); g.rectangle("fill", 0.8, 5.2, 2.2, 2.2, 0.6)
  g.rectangle("fill", -3.7, 0.8, 7.4, 5.2, 1.8)
  g.polygon("fill", -3, -4 + b, -8, -6 + b, -3.6, -0.4 + b)     -- orecchie
  g.polygon("fill", 3, -4 + b, 8, -6 + b, 3.6, -0.4 + b)
  g.circle("fill", 0, -2.6 + b, 4.3, 22)
  set(d, alpha)
  g.polygon("fill", -3.6, -3 + b, -6.4, -4.9 + b, -3.8, -1.6 + b); g.polygon("fill", 3.6, -3 + b, 6.4, -4.9 + b, 3.8, -1.6 + b)
  g.rectangle("fill", -3.7, 3.6, 7.4, 1); g.line(-2.6, 1.2, 0.4, 3.6)  -- cintura e tracolla
  set(Ui.C.dark, alpha); g.setLineWidth(1.5); g.line(4, 3.6, 7, -0.8)  -- pugnale
  set(Ui.C.stoneLight, alpha); g.setLineWidth(0.5); g.line(4.9, 2.6, 7.2, -0.9)
  set(c, alpha); g.circle("fill", 4, 3.6, 1.2, 10)
  set(Ui.C.stoneLight, alpha)
  g.polygon("fill", -1.6, 0.2 + b, -0.7, 0.2 + b, -1.2, -0.9 + b); g.polygon("fill", 1.8, 0.2 + b, 0.9, 0.2 + b, 1.4, -0.9 + b)
  if o.asleep then closed(0.3, -3 + b, 1.8, 1.1) else
    eyes(0.3, -3 + b, 1.8, 1.15, 0.8)
    set(c, alpha); g.setLineWidth(0.9); g.line(-2.8, -4.9 + b, -0.6, -4 + b); g.line(3.4, -4.9 + b, 1.2, -4 + b)  -- sopracciglia
  end
end
function FOES.archer(c, d, t, o)
  set(c, alpha)
  g.polygon("fill", -1, -8, 3.6, -3.4, 4, 0, -4.6, 0, -4.2, -3.6)  -- cappuccio
  g.polygon("fill", -4.4, -0.6, 3.8, -0.6, 5, 7.2, -5.6, 7.2)      -- mantello
  set(d, alpha); g.setLineWidth(0.6)
  g.line(-2.6, 1, -3.4, 7); g.line(1.8, 1, 2.4, 7); g.line(-3.4, -4, -0.8, -7)
  set(c, alpha); g.setLineWidth(1.2); g.line(-4, 3, -6.6, -4.6)    -- faretra
  set(Ui.C.mark, alpha); g.circle("fill", -6.6, -4.8, 0.8, 8); g.circle("fill", -5.4, -5.2, 0.8, 8)
  set(Ui.C.stoneDark, alpha); g.ellipse("fill", 0.4, -2.2, 3, 2.4, 18)
  if o.asleep then closed(0.6, -2.2, 1.3, 0.9) else eyes(0.6, -2.2, 1.3, 0.9, 0.8) end
  -- l'arco: teso, con la freccia incoccata, quando mira
  local pull = o.aim and 2.6 or 0.4
  set(Ui.C.dark, alpha); g.setLineWidth(1.1)
  g.arc("line", "open", 2.6, 1.6, 5, -1.15, 1.15, 16)
  set(o.aim and Ui.C.mark or Ui.C.dark, alpha); g.setLineWidth(0.5)
  g.line(4.6, -3, 4.6 - pull, 1.6, 4.6, 6.2)
  if o.aim then g.setLineWidth(0.9); g.line(4.6 - pull, 1.6, 9, 1.6); g.polygon("fill", 8.4, 0.5, 10.2, 1.6, 8.4, 2.7) end
end
function FOES.ogre(c, d, t, o)
  local b = sin(t * 3) * 0.25
  -- la clava: a spalla, o alta sopra la testa quando sta per colpire
  local r = o.aim and -0.5 + sin(t * 30) * 0.05 or 0.35
  g.push(); g.translate(6, 1); g.rotate(r)
  set(Ui.C.dark, alpha); g.setLineWidth(1.6); g.line(0, 2, 0, -4)
  g.rectangle("fill", -1.7, -9, 3.4, 5.6, 1.5)
  set(Ui.C.stoneLight, alpha)
  for _, q in ipairs({ { -1.6, -7.6 }, { 1.6, -6.4 }, { -1.6, -5 } }) do g.circle("fill", q[1], q[2], 0.55, 8) end
  g.pop()
  set(c, alpha)
  g.rectangle("fill", -5, 5, 3.8, 2.8, 1); g.rectangle("fill", 1.2, 5, 3.8, 2.8, 1)
  g.rectangle("fill", -7.6, -1.4 + b, 15.2, 7.8, 3.4)
  g.polygon("fill", -4.6, -5 + b, -7.2, -8.2 + b, -2, -6.8 + b); g.polygon("fill", 4.6, -5 + b, 7.2, -8.2 + b, 2, -6.8 + b)
  g.rectangle("fill", -5, -7.2 + b, 10, 7.6, 3)
  set(d, alpha)
  g.ellipse("fill", 0, 3 + b, 3.9, 2.7, 20)                       -- pancia
  g.polygon("fill", -4.4, 5.2, 4.4, 5.2, 2.6, 7, 0, 5.9, -2.6, 7)  -- gonnellino
  set(c, alpha); g.circle("fill", 0, 3.6 + b, 0.45, 8)
  set(Ui.C.stoneLight, alpha)
  g.polygon("fill", -6, -6.6 + b, -7.2, -8.2 + b, -4.9, -7.5 + b); g.polygon("fill", 6, -6.6 + b, 7.2, -8.2 + b, 4.9, -7.5 + b)
  g.polygon("fill", -2.8, 0 + b, -1.5, 0 + b, -2.3, -2.2 + b); g.polygon("fill", 2.8, 0 + b, 1.5, 0 + b, 2.3, -2.2 + b)
  if o.asleep then closed(0, -4 + b, 2.1, 1.2) else
    eyes(0, -4 + b, 2.1, 1.2, 0.5)
    set(o.aim and Ui.C.mark or c, alpha); g.setLineWidth(1.1); g.line(-3.6, -6 + b, -0.8, -4.9 + b); g.line(3.6, -6 + b, 0.8, -4.9 + b)
  end
end
function FOES.ghost(c, d, t, o)
  g.translate(0, sin(t * 3) * 0.6)
  set(c, alpha * 0.22); g.circle("fill", 0, 0, 7.6, 24)
  set(c, alpha * 0.88)
  g.arc("fill", "pie", 0, -1.8, 5.4, PI, 2 * PI, 24)
  g.rectangle("fill", -5.4, -1.8, 10.8, 6)
  for i = 0, 2 do                                                 -- orlo a brandelli
    local x = -5.4 + i * 3.6
    g.polygon("fill", x, 4.2, x + 3.6, 4.2, x + 1.8 + sin(t * 5 + i * 2) * 0.8, 7.6)
  end
  set(d, alpha * 0.9); g.setLineWidth(0.7)
  g.line(-3.4, 1.6, -3.8, 5); g.line(0.2, 2.6, 0.1, 5.4); g.line(3.4, 1.6, 3.7, 5)
  g.arc("line", "open", 0, -1.8, 4.3, PI * 1.12, PI * 1.45, 10)
  set(c, alpha); g.ellipse("fill", -5.4, 1.4, 1.6, 1, 12); g.ellipse("fill", 5.8, 0.6, 1.6, 1, 12)
  if o.asleep then closed(0.3, -2, 2, 1.3) else
    eyes(0.3, -2, 2, 1.4, 0.7)
    set(Ui.C.stoneDark, alpha); g.ellipse("fill", 0.4, 1.2, 1, 1.4 + sin(t * 4) * 0.3, 12)
  end
end

local function shadow(w, a)
  g.setColor(0, 0, 0, (Theme.dark and 0.35 or 0.16) * a)
  g.ellipse("fill", 0, 7.2, w, 1.7, 20)
end
local SHADOW = { rat = 6, bat = 3.4, slime = 7, goblin = 5, archer = 5.8, ogre = 7.6, ghost = 3.6 }

-- opt: asleep, frozen, hp, max, aim, flip (guarda a sinistra), a
function M.foe(kind, cx, cy, size, opt)
  opt = opt or {}
  alpha = opt.a or 1
  local c = M.foeColor(kind)
  local still = opt.asleep or opt.frozen
  g.push()
  g.translate(cx, cy)
  g.scale(size / 16)
  shadow(SHADOW[kind], alpha)
  g.push()
  if opt.flip then g.scale(-1, 1) end
  if opt.asleep and kind ~= "slime" then g.translate(0, 0.6) end
  FOES[kind](c, mix(c, Ui.C.panel, 0.42), still and 0 or Ui.time + (opt.phase or 0), opt)
  g.pop()
  g.setLineWidth(1)
  if opt.frozen then                -- un blocco di ghiaccio, con riflessi e punte
    set(mix(Ui.C.panel, Ui.C.ink, 0.12), 0.55)
    g.polygon("fill", -7, 7.6, -7.8, -4, -3, -8, 5, -7.4, 7.8, -2, 7.2, 7.6)
    set(Ui.C.ink, 0.75); g.setLineWidth(0.8)
    g.polygon("line", -7, 7.6, -7.8, -4, -3, -8, 5, -7.4, 7.8, -2, 7.2, 7.6)
    set(Ui.C.stoneLight, 0.8)
    g.line(-5.6, -3, -2.6, -6); g.line(-5.8, 0, -1, -5); g.line(4, 5.4, 6, 2.6)
  end
  if opt.asleep then                -- "z z"
    for n = 0, 1 do
      local k = (Ui.time * 0.5 + (opt.phase or 0) + n * 0.5) % 1
      set(Ui.C.ink, (1 - k) * alpha)
      g.setLineWidth(0.8)
      local x, y, z = 3.4 + k * 2.4, -5 - k * 4, 1.4 + k * 1.4
      g.line(x, y, x + z, y, x, y + z, x + z, y + z)
    end
  end
  if opt.hp and opt.hp < opt.max then   -- la vita, una tacca per punto
    set(Ui.C.stoneDark, 0.85)
    g.rectangle("fill", -7, 7.6, 14, 2.4, 1)
    local w = 13 / opt.max
    set(Ui.C.mark)
    for k = 0, opt.hp - 1 do g.rectangle("fill", -6.5 + k * w, 8.1, w - math.min(0.5, w * 0.3), 1.4) end
  end
  g.setLineWidth(1)
  g.pop()
  alpha = 1
end

local FACE = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
-- L'eroe: mantello e cappuccio color accent, visiera scura, spada.
-- opt: a, atk (la lama si allunga), def (> 0: porta lo scudo), walk = 0..1
-- (il passo), swing = 0..1 (il fendente), dead
function M.hero(cx, cy, size, dir, opt)
  opt = opt or {}
  local d = FACE[dir or 3]
  local side = d[1] ~= 0 and d[1] or 1
  local a, t = opt.a or 1, Ui.time
  local hot, steel = Ui.C.accent, Ui.C.stoneDark
  local fold = mix(hot, Ui.C.stoneDark, 0.32)
  local shine = mix(hot, WHITE, 0.4)
  g.push()
  g.translate(cx, cy)
  g.scale(size / 16)
  shadow(5.4, a)
  if opt.dead then g.translate(0, 3); g.rotate(PI / 2) end
  g.scale(side, 1)                                          -- disegnato verso destra
  local b = opt.walk and -math.abs(sin(opt.walk * PI)) * 1.3 or sin(t * 2.6) * 0.22
  local s = opt.walk and sin(opt.walk * PI * 2) * 1.5 or 0
  -- stivali
  set(steel, a)
  g.rectangle("fill", -3.4 + s, 5.4, 2.8, 2.2, 0.8); g.rectangle("fill", 0.8 - s, 5.4, 2.8, 2.2, 0.8)
  -- mantello, che ondeggia
  local w = sin(t * 3.4) * 0.5 - (opt.walk and 1.4 or 0)
  set(hot, a)
  g.polygon("fill", -3, -1 + b, 3.2, -1 + b, 4.8, 6.4, -5.6 + w, 6.6)
  set(fold, a)
  g.polygon("fill", -3, -1 + b, -1.6, -1 + b, -2.8 + w * 0.5, 6.5, -5.6 + w, 6.6)
  g.setLineWidth(0.6); g.line(1, 1 + b, 1.6, 6.3)
  set(steel, a); g.rectangle("fill", -3.2, 2.7 + b, 6.8, 1.1)
  set(shine, a); g.rectangle("fill", 0.4, 2.5 + b, 1.5, 1.5, 0.3)      -- fibbia
  -- spada
  g.push()
  g.translate(4.4, 2.6 + b); g.rotate(0.3 + (opt.swing and sin(opt.swing * PI) * 1.7 or 0))
  local len = 6.4 + 0.7 * math.min(4, (opt.atk or 2) - 2)
  set(Ui.C.stoneDark, a); g.polygon("fill", -1.15, 0, 1.15, 0, 1.15, -len + 1, 0, -len - 1.2, -1.15, -len + 1)
  set(Ui.C.stoneLight, a); g.polygon("fill", -0.65, 0, 0.65, 0, 0.65, -len + 1.1, 0, -len - 0.4, -0.65, -len + 1.1)
  set(steel, a); g.rectangle("fill", -2, -0.5, 4, 1.1, 0.5); g.rectangle("fill", -0.5, 0.5, 1, 1.9)
  set(shine, a); g.circle("fill", 0, 2.5, 0.75, 8)
  g.pop()
  -- cappuccio dello stesso colore del mantello, con una fascia d'acciaio:
  -- da lontano l'eroe deve essere una macchia "accent" e basta
  set(hot, a); g.circle("fill", 0, -3.2 + b, 4.7, 24); g.rectangle("fill", -4.2, -3 + b, 8.4, 3.6, 1.4)
  set(shine, a); g.setLineWidth(0.8); g.arc("line", "open", 0, -3.4 + b, 3.7, PI * 1.1, PI * 1.5, 12)
  set(fold, a); g.rectangle("fill", -3.6, -0.6 + b, 7.2, 1, 0.4)
  if d[2] ~= -1 then                                        -- di spalle niente viso
    local ex = d[1] ~= 0 and 1 or 0
    set(steel, a); g.rectangle("fill", ex - 3.3, -4.4 + b, 6.6, 3.1, 1.3)
    set(WHITE, a); g.circle("fill", ex - 1.4, -2.85 + b, 0.85, 10); g.circle("fill", ex + 1.5, -2.85 + b, 0.85, 10)
  end
  set(fold, a)                                              -- pennacchio
  local f = sin(t * 4) * 0.5
  g.polygon("fill", -0.8, -7.2 + b, 1.2, -7.4 + b, -1.6, -9.4 + b + f * 0.3, -5.2 + f, -8 + b)
  g.polygon("fill", -0.8, -7.2 + b, -5.2 + f, -8 + b, -4.6 + f, -5.8 + b)
  if (opt.def or 0) > 0 then                                -- scudo
    set(steel, a); g.polygon("fill", -7.4, 0 + b, -2.4, 0 + b, -2.4, 3.4 + b, -4.9, 6 + b, -7.4, 3.4 + b)
    set(shine, a); g.rectangle("fill", -5.4, 0.8 + b, 1, 3.8); g.rectangle("fill", -6.6, 1.9 + b, 3.4, 1)
  end
  g.setLineWidth(1)
  g.pop()
end

-- ---------------------------------------------------------
-- Oggetti: ink = contorno, hot = la parte colorata, lit = riflesso
-- ---------------------------------------------------------
local ITEMS = {}
function ITEMS.potion(ink, hot, lit)
  set(ink); g.rectangle("fill", -1.7, -6, 3.4, 4, 0.5); g.circle("fill", 0, 2, 5.1, 26)
  set(mix(ink, Ui.C.panel, 0.5)); g.rectangle("fill", -2.4, -7.4, 4.8, 2, 0.8)
  set(hot); g.arc("fill", "closed", 0, 2, 3.9, -0.15, PI + 0.15, 20)
  set(lit); g.circle("fill", 1.5, 3.4, 0.7, 8); g.circle("fill", -0.4, 4.5, 0.5, 8)
  g.setLineWidth(0.9); g.arc("line", "open", 0, 2, 3.7, PI * 1.05, PI * 1.4, 8)
end
function ITEMS.fire(ink, hot, lit)
  set(hot); g.circle("fill", 0, 2.6, 4.6, 24)
  g.polygon("fill", -4.4, 1.6, -4.2, -3, -2, -0.6); g.polygon("fill", -3.4, 0, 0.4, -7.6, 2.4, -1.4); g.polygon("fill", 4.5, 1.8, 4, -4.4, 0.4, -1)
  set(lit); g.circle("fill", 0, 4, 2.7, 18); g.polygon("fill", -2.2, 2.8, 0.2, -1.8, 2.2, 2.8)
  set(hot); g.circle("fill", 0, 5, 1.1, 12)
end
function ITEMS.freeze(ink, hot, lit)
  set(ink); g.setLineWidth(1.2)
  for k = 0, 5 do
    local a = k * PI / 3 + PI / 2
    local x, y = cos(a), sin(a)
    g.line(0, 0, x * 7, y * 7)
    for _, s in ipairs({ -0.5, 0.5 }) do g.line(x * 4.2, y * 4.2, x * 4.2 + cos(a + s) * 2.3, y * 4.2 + sin(a + s) * 2.3) end
  end
  set(hot); g.circle("fill", 0, 0, 1.5, 6)
end
function ITEMS.blink(ink, hot, lit)
  set(ink); g.setLineWidth(1.3)
  g.arc("line", "open", 0, 0, 6, 0.4, 3.4, 20); g.arc("line", "open", 0, 0, 6, 0.4 + PI, 3.4 + PI, 20)
  set(hot); g.arc("line", "open", 0, 0, 3.6, 1.6, 4.6, 16); g.arc("line", "open", 0, 0, 3.6, 1.6 + PI, 4.6 + PI, 16)
  g.polygon("fill", 0, -2.2, 0.6, -0.6, 2.2, 0, 0.6, 0.6, 0, 2.2, -0.6, 0.6, -2.2, 0, -0.6, -0.6)
end
function ITEMS.knife(ink, hot, lit)
  set(ink); g.polygon("fill", 7.2, -7.2, 2.6, 0.8, -0.8, -2.6)
  set(lit); g.polygon("fill", 6.2, -6.2, 1.9, -0.6, 0.6, -1.8)
  set(hot); g.setLineWidth(2.4); g.line(-0.8, 0.8, -5.4, 5.4)
  set(ink); g.setLineWidth(1.4); g.line(-1.8, -2, 2, 1.8); g.circle("fill", -5.8, 5.8, 1.2, 10)
end
function ITEMS.sword(ink, hot, lit)
  set(ink); g.polygon("fill", 7.4, -7.4, 6.4, -3.2, -1, 4, -4, 1, 3.2, -6.4)
  set(lit); g.polygon("fill", 6.4, -6.4, 5.4, -3.6, -1.2, 2.8, -2, 2, 4.4, -4.6)
  set(hot); g.setLineWidth(2); g.line(-5.4, 0, 0, 5.4); g.line(-3, 3, -6.2, 6.2); g.circle("fill", -6.2, 6.2, 1.4, 10)
end
function ITEMS.shield(ink, hot, lit)
  local function shape(k)
    g.polygon("fill", -6 * k, -6.4 * k, 0, -7.4 * k, 6 * k, -6.4 * k, 6 * k, 0.8 * k, 3.6 * k, 4.8 * k, 0, 7.4 * k, -3.6 * k, 4.8 * k, -6 * k, 0.8 * k)
  end
  set(ink); shape(1); set(lit); shape(0.8); set(ink); shape(0.68)
  set(hot); g.rectangle("fill", -1.1, -4.6, 2.2, 9); g.rectangle("fill", -3.8, -2.4, 7.6, 2.2)
end
function ITEMS.gold(ink, hot, lit)
  for _, q in ipairs({ { -3, 3.6 }, { 3, 3.8 }, { 0, 4.8 }, { 0.2, 0.4 } }) do
    set(ink); g.ellipse("fill", q[1], q[2] + 0.9, 3.4, 2.4, 20)
    set(hot); g.ellipse("fill", q[1], q[2], 3, 2, 20)
    set(lit); g.setLineWidth(0.5); g.ellipse("line", q[1], q[2], 1.8, 1.1, 16)
  end
end
function ITEMS.amulet(ink, hot, lit)
  set(ink)
  for k = 0, 8 do local a = PI * (0.82 + 1.36 * k / 8); g.circle("fill", cos(a) * 5, -2.4 + sin(a) * 5, 0.8, 8) end
  g.circle("fill", 0, 2.6, 5, 26)
  set(lit); g.setLineWidth(0.6); g.circle("line", 0, 2.6, 4.2, 24)
  set(hot); g.polygon("fill", 0, -0.8, 3, 2.6, 0, 6, -3, 2.6)
  set(lit); g.polygon("fill", 0, -0.8, 1.2, 2, 0, 2.8, -1.6, 2)
end

-- ink = un colore solo (nella borsa, sopra la barra scelta)
function M.item(kind, cx, cy, size, ink)
  g.push()
  g.translate(cx, cy)
  g.scale(size / 16)
  local base = ink or Ui.C.ink
  ITEMS[kind](base, ink and mix(ink, Ui.C.accent, 0.55) or Ui.C.accent, ink or mix(Ui.C.accent, WHITE, 0.62))
  g.setLineWidth(1)
  g.pop()
end

-- A terra: galleggia sopra la sua ombra, e ogni tanto brilla
function M.itemOnFloor(kind, cx, cy, size, phase)
  g.push(); g.translate(cx, cy); g.scale(size / 16); shadow(4.4, 0.9); g.pop()
  if kind == "amulet" then
    for k = 3, 1, -1 do set(Ui.C.accent, 0.07 + 0.03 * sin(Ui.time * 3)); g.circle("fill", cx, cy, size * (0.45 + 0.16 * k), 28) end
  end
  M.item(kind, cx, cy - size * (0.06 + 0.04 * sin(Ui.time * 2.4 + phase)), size)
  local k = (Ui.time * 0.45 + phase * 0.37) % 1
  if k < 0.18 then
    local r = size * 0.17 * sin(k / 0.18 * PI)
    local x, y = cx + size * 0.28, cy - size * 0.32
    set(Ui.C.stoneLight)
    g.polygon("fill", x - r, y, x, y - r * 0.3, x + r, y, x, y + r * 0.3)
    g.polygon("fill", x, y - r, x + r * 0.3, y, x, y + r, x - r * 0.3, y)
  end
end

-- ---------------------------------------------------------
-- Le icone dei poteri (carte del livello e colonna a sinistra)
-- ---------------------------------------------------------
local PERKS = {}
function PERKS.tough(c)
  g.circle("fill", -2.8, -2, 3.4, 18); g.circle("fill", 2.8, -2, 3.4, 18)
  g.polygon("fill", -6, -0.6, 6, -0.6, 0, 7)
end
function PERKS.sharp()
  g.polygon("fill", 0, -7.6, 2, -4.6, 2, 2.6, -2, 2.6, -2, -4.6)
  g.rectangle("fill", -4.6, 2.6, 9.2, 1.8, 0.6); g.rectangle("fill", -1, 4.2, 2, 3.4, 0.6)
end
function PERKS.sweep()
  g.setLineWidth(1.8); g.arc("line", "open", 0, 0, 5.8, -0.4, 4, 24)
  g.polygon("fill", 8, -2, 3.2, -2.6, 5, -6.4); g.circle("fill", 0, 0, 2, 14)
end
function PERKS.thorns()
  g.circle("fill", 0, 0, 3.4, 18)
  for k = 0, 7 do
    local a = k * PI / 4
    g.polygon("fill", cos(a - 0.35) * 3.2, sin(a - 0.35) * 3.2, cos(a) * 7.4, sin(a) * 7.4, cos(a + 0.35) * 3.2, sin(a + 0.35) * 3.2)
  end
end
function PERKS.leech() g.circle("fill", 0, 2.4, 4.6, 24); g.polygon("fill", -4.1, 0.4, 0, -7.4, 4.1, 0.4) end
function PERKS.charge()
  for k = 0, 1 do local x = -5 + k * 5.4; g.polygon("fill", x, -5.6, x + 6, 0, x, 5.6, x + 0.1, 2, x + 1.6, 0) end
end
function PERKS.pockets()
  g.rectangle("fill", -5.4, -2.6, 10.8, 9.6, 2.4); g.setLineWidth(1.4); g.arc("line", "open", 0, -2.6, 3.2, PI, 2 * PI, 14)
end
function PERKS.scout()
  g.setLineWidth(1.4); g.ellipse("line", 0, 0, 7, 4.2, 28); g.circle("fill", 0, 0, 2.4, 16)
end
function M.perk(id, cx, cy, size, color)
  g.push(); g.translate(cx, cy); g.scale(size / 16)
  set(color or Ui.C.ink)
  PERKS[id]()
  g.setLineWidth(1)
  g.pop()
end

return M
