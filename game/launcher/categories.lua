-- =========================================================
-- launcher/categories.lua – le "cassette" del launcher
-- I pulsanti sempre in vista accanto alla griglia. Ogni gioco
-- dice la sua nella scheda (games/*/init.lua):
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

-- Le categorie da mostrare: { id, title, games }. Quelle vuote (es. sul
-- telefono, se un gioco è desktopOnly) non si mostrano.
function M.list()
  local out = {}
  for _, cat in ipairs(LIST) do
    local games = M.games(cat)
    if #games > 0 then
      out[#out + 1] = { id = cat.id, title = cat.title, games = games }
    end
  end
  return out
end

return M
