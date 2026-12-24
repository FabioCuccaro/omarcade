-- =========================================================
-- games/drift/art.lua – i disegni di Drift (forme lisce, niente
-- sprite): rocce sfaccettate, navetta, cristalli, ladro.
-- I colori vengono dal tema, così vanno bene in tutti e quattro:
-- nei temi classici le rocce sono di pietra calda (come il legno
-- delle scacchiere), in LIGHT e DARK sono grigie.
-- =========================================================

local Theme = require("core.theme")
local Ui    = require("core.ui")

local M = {}

local C = Ui.C
local TAU = 2 * math.pi
local cos, sin = math.cos, math.sin

local function mix(a, b, k)
  return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k, 1
end

-- Il fondo del campo: il "vetro" del display; nei temi scuri è incavato
function M.space() return Theme.dark and C.sunken or C.white end

-- Le rocce: faccia in ombra, faccia in luce, bordo (colori del tema)
local function rockColors()
  if Theme.classic then return C.square, C.boardLight, C.stoneRing end
  if Theme.dark then return C.body, C.mid, C.dark end
  return C.mid, C.white, C.dark
end

-- I cristalli e il minerale: l'accento del tema
local function gemColor() return Theme.classic and Theme.hue("teal") or C.accent end
M.gemColor = gemColor

-- La luce arriva da in alto a sinistra e NON gira con la roccia:
-- ogni faccia cambia tono mentre la roccia ruota
local LX, LY = -0.6, -0.8

function M.rock(rock, x, y, scale)
  local shade, light, edge = rockColors()
  local n, r = #rock.shape, rock.r * (scale or 1)
  local px, py, line = {}, {}, {}
  for k = 1, n do
    local a = rock.a + TAU * k / n
    px[k], py[k] = x + cos(a) * r * rock.shape[k], y + sin(a) * r * rock.shape[k]
    line[#line + 1], line[#line + 2] = px[k], py[k]
  end
  local inner = 0.56      -- la faccia piatta in cima, più piccola
  local top = {}
  for k = 1, n do
    top[#top + 1] = x + (px[k] - x) * inner
    top[#top + 1] = y + (py[k] - y) * inner
  end
  for k = 1, n do
    local j = k % n + 1
    local mx, my = (px[k] + px[j]) / 2 - x, (py[k] + py[j]) / 2 - y
    local l = math.max(0.01, math.sqrt(mx * mx + my * my))
    local lit = 0.5 + 0.5 * (mx / l * LX + my / l * LY)
    love.graphics.setColor(mix(shade, light, lit))
    love.graphics.polygon("fill", x, y, px[k], py[k], px[j], py[j])
  end
  love.graphics.setColor(mix(shade, light, 0.66))
  for k = 1, n do
    local j = k % n + 1
    love.graphics.polygon("fill", x, y, top[2 * k - 1], top[2 * k], top[2 * j - 1], top[2 * j])
  end
  love.graphics.setColor(edge)
  love.graphics.setLineWidth(1.2)
  love.graphics.setLineJoin("bevel")
  love.graphics.polygon("line", line)

  -- il minerale che affiora: un cristallo per ogni pezzo dentro
  for k = 1, rock.ore do
    local a = rock.a + (k - 1) * TAU / math.max(1, rock.ore)
    local d = rock.ore > 1 and r * 0.36 or 0
    M.crystal(x + cos(a) * d, y + sin(a) * d, math.max(3.2, r * 0.2), rock.a + k)
  end
end

-- Un cristallo: rombo con una faccia chiara e una scura
function M.crystal(x, y, r, a, alpha)
  local c = gemColor()
  alpha = alpha or 1
  love.graphics.push()
  love.graphics.translate(x, y)
  love.graphics.rotate(a or 0)
  local w = r * 0.72
  love.graphics.setColor(c[1], c[2], c[3], alpha)
  love.graphics.polygon("fill", 0, -r, w, 0, 0, r, -w, 0)
  love.graphics.setColor(1, 1, 1, 0.45 * alpha)
  love.graphics.polygon("fill", 0, -r, 0, r, -w, 0)
  love.graphics.setColor(0, 0, 0, 0.55 * alpha)
  love.graphics.setLineWidth(0.8)
  love.graphics.polygon("line", 0, -r, w, 0, 0, r, -w, 0)
  love.graphics.pop()
end

-- La navetta: una goccia di metallo con due motori ai lati.
-- flame = 0..1 quanto è lunga la fiamma; size 1 = quella del gioco
function M.ship(x, y, a, flame, size, alpha)
  alpha = alpha or 1
  local ink, acc = C.ink, C.accent
  love.graphics.push()
  love.graphics.translate(x, y)
  love.graphics.rotate(a)
  love.graphics.scale(size or 1)
  if flame and flame > 0 then
    for side = -1, 1, 2 do
      love.graphics.setColor(acc[1], acc[2], acc[3], 0.35 * alpha)
      love.graphics.polygon("fill", -7, side * 5 - 3, -7, side * 5 + 3, -9 - 12 * flame, side * 5)
      love.graphics.setColor(acc[1], acc[2], acc[3], alpha)
      love.graphics.polygon("fill", -7, side * 5 - 1.8, -7, side * 5 + 1.8, -8 - 7 * flame, side * 5)
    end
  end
  -- motori
  love.graphics.setColor(C.dark[1], C.dark[2], C.dark[3], alpha)
  for side = -1, 1, 2 do
    love.graphics.rectangle("fill", -8, side * 5 - 2.4, 9, 4.8, 1.8)
  end
  -- corpo: ovale davanti, tagliato dietro
  love.graphics.setColor(ink[1], ink[2], ink[3], alpha)
  love.graphics.polygon("fill", 11, 0, 8.5, -2.6, 4, -4.6, -2, -5, -6, -3, -6, 3, -2, 5, 4, 4.6, 8.5, 2.6)
  -- cabina
  love.graphics.setColor(acc[1], acc[2], acc[3], alpha)
  love.graphics.circle("fill", 3.2, 0, 2.3, 16)
  love.graphics.pop()
end

-- Il ladro: un guscio con due chele che si aprono e chiudono
function M.raider(q, x, y, size)
  local a = math.atan2(q.vy, q.vx)
  local grip = 0.35 + 0.25 * math.sin(Ui.time * 7)
  local shell = Theme.classic and Theme.hue("purple") or C.ink
  love.graphics.push()
  love.graphics.translate(x, y)
  love.graphics.rotate(a)
  love.graphics.scale(size or 1)
  love.graphics.setColor(shell)
  love.graphics.setLineWidth(3)
  for side = -1, 1, 2 do
    love.graphics.push()
    love.graphics.scale(1, side)            -- la seconda chela è allo specchio
    love.graphics.translate(2, 7)
    love.graphics.rotate(grip - 0.35)
    love.graphics.line(0, 0, 4, 4.5, 9, 4.5, 13, 0.5)
    love.graphics.pop()
  end
  love.graphics.circle("fill", -1, 0, 8.5, 24)
  love.graphics.setColor(M.space())
  love.graphics.circle("fill", 1, 0, 4.4, 20)
  love.graphics.setColor(C.accent)
  love.graphics.circle("fill", 2.4, 0, 2.2, 14)
  love.graphics.pop()
  -- il bottino, che gli gira attorno
  for k = 1, q.loot or 0 do
    local b = Ui.time * 2 + TAU * k / q.loot
    M.crystal(x + cos(b) * 16, y + sin(b) * 16, 4, b)
  end
end

return M
