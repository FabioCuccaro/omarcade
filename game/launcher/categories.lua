-- =========================================================
-- launcher/categories.lua – le "cassette" del launcher
-- Il launcher apre prima le CATEGORIE, poi i giochi di quella
-- scelta. Ogni gioco dice la sua nella scheda (games/*/init.lua):
--   category = "arcade"
-- Un gioco senza categoria (o con una che qui non c'è) finisce in OTHER.
-- Per una categoria nuova basta una riga in LIST.
-- =========================================================

local Registry = require("core.registry")

local M = {}

local LIST = {
  { id = "arcade", title = "ARCADE" },
  { id = "logic",  title = "LOGIC" },
  { id = "cards",  title = "CARDS" },
  { id = "board",  title = "BOARD" },
  { id = "other",  title = "OTHER", other = true },   -- solo se serve
}

-- I giochi di una categoria, nell'ordine di main.lua
function M.games(cat)
  local known = {}
  for _, c in ipairs(LIST) do if not c.other then known[c.id] = true end end
  local list = {}
  for _, game in ipairs(Registry.games) do
    local id = known[game.category] and game.category or "other"
    if id == cat.id then list[#list + 1] = game end
  end
  return list
end

-- La griglia del launcher usa per una categoria gli stessi campi di
-- un gioco: title, info, icon. Le categorie vuote (es. sul telefono,
-- se un gioco è desktopOnly) non si mostrano.
function M.list()
  local out = {}
  for _, cat in ipairs(LIST) do
    local games = M.games(cat)
    if #games > 0 then
      out[#out + 1] = {
        id = cat.id, title = cat.title, games = games,
        info = string.format("%02d GAME%s", #games, #games == 1 and "" or "S"),
        icon = function(x, y, w, h) M.icon(games, x, y, w, h) end,
      }
    end
  end
  return out
end

-- Icona di una categoria: le icone dei suoi primi 4 giochi, a metà
-- misura, in una griglia 2 x 2 (un "mosaico" di cartucce)
function M.icon(games, x, y, w, h)
  local hw, hh = w / 2, h / 2
  for k = 1, 4 do
    local game = games[k]
    local cx = x + ((k - 1) % 2) * hw
    local cy = y + math.floor((k - 1) / 2) * hh
    if game then
      local sx, sy, sw, sh = love.graphics.getScissor()
      local wx, wy = love.graphics.transformPoint(cx + 1, cy + 1)
      local wx2, wy2 = love.graphics.transformPoint(cx + hw - 1, cy + hh - 1)
      love.graphics.intersectScissor(wx, wy, math.max(0, wx2 - wx), math.max(0, wy2 - wy))
      love.graphics.push()
      love.graphics.translate(cx, cy)
      love.graphics.scale(0.5)
      game.icon(0, 0, w, h)
      love.graphics.pop()
      if sx then love.graphics.setScissor(sx, sy, sw, sh) else love.graphics.setScissor() end
    end
  end
  -- Le righe tra i quattro riquadri
  local Ui = require("core.ui")
  love.graphics.setColor(Ui.C.line)
  love.graphics.line(x + hw, y + 4, x + hw, y + h - 4)
  love.graphics.line(x + 4, y + hh, x + w - 4, y + hh)
end

return M
