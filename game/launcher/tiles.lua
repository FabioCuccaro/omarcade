-- =========================================================
-- launcher/tiles.lua – i quadrati dei giochi
-- Scopo: disegnare l'anteprima di un gioco in un quadrato con gli
-- angoli tondi. Due modi (GRAPHICS > TILES):
--   PHOTO  uno scatto della partita, assets/tiles/<tema>/<id>.jpg
--          (li fa tools/make-tiles.py)
--   ICON   il disegno della scheda del gioco, game.icon()
-- Un gioco senza scatto usa sempre il suo disegno.
-- =========================================================

local Theme   = require("core.theme")
local Display = require("core.display")
local Ui      = require("core.ui")

local M = {}

local ROUND = 0.2          -- raggio degli angoli, in parti del lato
local ICON_W, ICON_H = 104, 92   -- il riquadro per cui sono pensate le icone

-- Le immagini del tema in uso, caricate quando servono. Cambiando
-- tema quelle vecchie si buttano. false = il gioco non ha lo scatto.
local images, imagesTheme = {}, nil

local function path(id) return "assets/tiles/" .. Theme.name .. "/" .. id .. ".jpg" end

local function image(game)
  if imagesTheme ~= Theme.name then images, imagesTheme = {}, Theme.name end
  local img = images[game.id]
  if img == nil then
    img = false
    if love.filesystem.getInfo(path(game.id)) then
      -- mipmap: nitida anche quando il quadrato è più piccolo dello scatto
      img = love.graphics.newImage(path(game.id), { mipmaps = true })
      img:setFilter("linear", "linear")
    end
    images[game.id] = img
  end
  return img
end

-- Carica UNA immagine che manca tra quelle dei giochi dati: chiamata a
-- ogni frame prepara le pagine vicine senza scatti mentre si sfoglia
function M.preload(games)
  if Display.values.tiles ~= "photo" then return end
  for _, game in ipairs(games) do
    if imagesTheme ~= Theme.name or images[game.id] == nil then image(game) return true end
  end
  return false
end

-- Gli angoli si arrotondano coprendoli con il colore del display:
-- un ventaglio di triangoli dal vertice all'arco. Qui per lato 1.
local STEPS = 10
local corners
local function cornerMesh()
  if corners then return corners end
  local v = {}
  for _, c in ipairs({ { 0, 0, 1, 1 }, { 1, 0, -1, 1 }, { 1, 1, -1, -1 }, { 0, 1, 1, -1 } }) do
    local cx, cy = c[1] + c[3] * ROUND, c[2] + c[4] * ROUND      -- centro dell'arco
    local function arc(i)
      local a = i / STEPS * math.pi / 2
      return { cx - c[3] * ROUND * math.cos(a), cy - c[4] * ROUND * math.sin(a) }
    end
    for i = 0, STEPS - 1 do
      v[#v + 1] = { c[1], c[2] }
      v[#v + 1] = arc(i)
      v[#v + 1] = arc(i + 1)
    end
  end
  corners = love.graphics.newMesh({ { "VertexPosition", "float", 2 } }, v, "triangles", "static")
  return corners
end

-- Il quadrato di un gioco, di lato s, con l'angolo in alto a sinistra in (x, y)
function M.draw(game, x, y, s)
  local img = Display.values.tiles == "photo" and image(game)
  if img then
    love.graphics.setColor(1, 1, 1)
    love.graphics.draw(img, x, y, 0, s / img:getWidth(), s / img:getHeight())
  else
    love.graphics.setColor(Ui.C.panel)
    love.graphics.rectangle("fill", x, y, s, s)
    -- L'icona si disegna alla sua misura e si ingrandisce; lo scissor
    -- (in pixel della finestra) taglia chi esce dal quadrato
    local sx, sy, sw, sh = love.graphics.getScissor()
    local wx, wy = love.graphics.transformPoint(x, y)
    local wx2, wy2 = love.graphics.transformPoint(x + s, y + s)
    love.graphics.intersectScissor(wx, wy, math.max(0, wx2 - wx), math.max(0, wy2 - wy))
    love.graphics.push()
    love.graphics.translate(x, y)
    love.graphics.scale(s / ICON_W)
    game.icon(0, (ICON_W - ICON_H) / 2, ICON_W, ICON_H)
    love.graphics.pop()
    love.graphics.setLineWidth(1)
    if sx then love.graphics.setScissor(sx, sy, sw, sh) else love.graphics.setScissor() end
  end
  love.graphics.setColor(Ui.C.panel)
  love.graphics.draw(cornerMesh(), x, y, 0, s, s)
  love.graphics.setColor(Ui.C.line)
  M.frame(x, y, s, 0)
end

-- Il contorno tondo di un quadrato, allargato di d
function M.frame(x, y, s, d)
  love.graphics.rectangle("line", x - d, y - d, s + 2 * d, s + 2 * d, s * ROUND + d)
end

return M
