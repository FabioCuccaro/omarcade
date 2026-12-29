-- =========================================================
-- Stato: MENU di BATTLESHIP (core/cardmenu.lua, con due pezzetti di
-- mare al posto delle carte)
-- =========================================================
local Registry     = require("games.battleship.registry")
local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Scores       = require("games.battleship.scores")
local Sea          = require("games.battleship.sea")
local S            = require("games.battleship.settings")

local names = {}
for i, l in ipairs(S.LEVELS) do names[i] = l.name end

local function get(level, what) return Scores.best[S.LEVELS[level].id .. "-" .. what] end

return CardMenu.new({
  title = "BATTLESHIP",
  tagline = "HIDE YOUR FLEET · FIND AND SINK THE OTHER ONE FIRST",
  portrait = true,
  items = {
    { id = "play",  tag = "PLAY",  text = "You against the computer" },
    { id = "demo",  tag = "DEMO",  text = "Two computers fight" },
    { id = "rules", tag = "RULES", text = "How to play · keys" },
    { id = "back",  tag = "BACK",  text = "Back to the game collection" },
  },
  modes = names, mode = S.DEFAULT_LEVEL, modeLabel = "CPU",
  art = function(cx, cy, side)
    -- un po' d'acqua sotto: sul panno di TABLE le navi scure sparirebbero
    love.graphics.setColor(Sea.colors().water)
    love.graphics.rectangle("fill", cx - 38, cy - 29, 76, 58, 4)
    Sea.ship(cx - 33, cy - 24, side == 1 and 3 or 2, false, 22)
    Sea.ship(cx - 33, cy + 2, side == 1 and 2 or 3, false, 22)
  end,
  stats = function(level)
    local games, wins, shots = get(level, "games") or 0, get(level, "wins") or 0, get(level, "shots")
    return games > 0 and string.format("WON %d OF %d ON %s", wins, games, names[level]) or "NO BATTLES YET ON " .. names[level],
      shots and string.format("BEST WIN IN %d SHOTS", shots) or "NO WINS YET"
  end,
  cells = function(level)
    return { { "WON", get(level, "wins") or 0 }, { "PLAYED", get(level, "games") or 0 },
      { "FEWEST SHOTS", get(level, "shots") or "--" } }
  end,
  knob = function(level)
    local games, wins = get(level, "games") or 0, get(level, "wins") or 0
    return { games > 0 and wins / games or 0, "white", "WON", games > 0 and string.format("%d%%", math.floor(100 * wins / games + 0.5)) or "--" }
  end,
  choose = function(id, level) StateManager.switch(Registry.play, { mode = id, level = level }) end,
})
