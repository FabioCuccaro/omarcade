-- =========================================================
-- Stato: MENU di SWARM (core/cardmenu.lua: al posto delle carte una
-- torre e un insetto; al posto della difficoltà si sceglie la mappa)
-- =========================================================
local Registry     = require("games.swarm.registry")
local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Ui           = require("core.ui")
local Scores       = require("games.swarm.scores")
local Sprites      = require("games.swarm.sprites")
local S            = require("games.swarm.settings")

local names = {}
for i, m in ipairs(S.MAPS) do names[i] = m.name end

local function get(map, what) return Scores.best[S.MAPS[map].id .. "-" .. what] or 0 end

return CardMenu.new({
  title = "SWARM",
  tagline = "BUILD TOWERS · SPEND WELL · KEEP THE BUGS AWAY FROM THE CORE",
  portrait = true,
  items = {
    { id = "play",  tag = "PLAY",  text = "Survive 15 waves" },
    { id = "demo",  tag = "DEMO",  text = "Watch the computer defend" },
    { id = "rules", tag = "RULES", text = "Towers · bugs · money · keys" },
    { id = "back",  tag = "BACK",  text = "Back to the game collection" },
  },
  modes = names, mode = S.DEFAULT_MAP, modeLabel = "MAP",
  art = function(cx, cy, side)
    local c = Sprites.colors()
    love.graphics.setColor(c.edge)
    love.graphics.rectangle("fill", cx - 39, cy + 1, 78, 26, 5)
    love.graphics.setColor(c.road)
    love.graphics.rectangle("fill", cx - 38, cy + 2, 76, 24, 4)
    Sprites.tower(side == 1 and "dart" or "blast", cx, cy - 15, 32, side == 1 and 1 or 3, side == 1 and 2.2 or 1)
    Sprites.bug(side == 1 and "ant" or "beetle", cx - 20, cy + 14, side == 1 and 19 or 24, 0, Ui.time * 0.6)
    Sprites.bug(side == 1 and "ant" or "mite", cx + 16, cy + 14, side == 1 and 19 or 14, 0, Ui.time * 0.6 + 1)
  end,
  stats = function(map)
    local games, wins, wave = get(map, "games"), get(map, "wins"), get(map, "wave")
    if games == 0 then return "NOT PLAYED YET", "THE THREE MAPS GET HARDER FROM LEFT TO RIGHT" end
    return string.format("WON %d OF %d  ·  STARS %d/3", wins, games, get(map, "stars")),
      string.format("BEST WAVE %02d OF %d", wave, #S.WAVES)
  end,
  cells = function(map)
    return { { "WON", get(map, "wins") .. " / " .. get(map, "games") }, { "STARS", get(map, "stars") .. " / 3" },
      { "BEST WAVE", get(map, "wave") > 0 and get(map, "wave") .. " / " .. #S.WAVES or "--" } }
  end,
  knob = function(map)
    return { get(map, "stars") / 3, "white", "STARS", get(map, "stars") .. "/3" }
  end,
  choose = function(id, map) StateManager.switch(Registry.play, { mode = id, map = map }) end,
})
