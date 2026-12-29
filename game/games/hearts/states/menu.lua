-- =========================================================
-- Stato: MENU di Hearts (il menu comune delle carte, core/cardmenu.lua)
-- =========================================================
local Registry     = require("games.hearts.registry")
local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Scores       = require("games.hearts.scores")
local S            = require("games.hearts.settings")

local function b(k) return Scores.best[k] or 0 end

return CardMenu.new({
  title = "HEARTS",
  tagline = "YOU AGAINST THREE CPUS · AVOID HEARTS AND THE QUEEN OF SPADES",
  portrait = true,
  items = {
    { id = "play",  tag = "PLAY",  text = "A game to 100 points" },
    { id = "demo",  tag = "DEMO",  text = "Four computers play" },
    { id = "rules", tag = "RULES", text = "How to play · keys" },
    { id = "back",  tag = "BACK",  text = "Back to the game collection" },
  },
  modes = S.LEVELS, mode = S.DEFAULT_LEVEL, modeLabel = "CPU",
  decor = { { { r = 12, s = 3 }, { r = 1, s = 1 } }, { { r = 2, s = 4 }, { r = 13, s = 1 } } },
  stats = function()
    local first = string.format("WON %d / %d", b("wins"), b("games"))
    if b("wins") == 0 then return first, b("games") > 0 and "NO WINS YET" or "NO GAMES YET" end
    return first, string.format("BEST SCORE %d   MOONS SHOT %d", Scores.best.best or 0, b("moons"))
  end,
  cells = function()
    return { { "WON", b("wins") .. " / " .. b("games") }, { "BEST SCORE", b("wins") > 0 and Scores.best.best or "--" },
      { "MOONS SHOT", b("moons") } }
  end,
  knob = function()
    local g = b("games")
    return { g > 0 and b("wins") / g or 0, "white", "WON", g > 0 and string.format("%d%%", math.floor(100 * b("wins") / g + 0.5)) or "--" }
  end,
  choose = function(id, level) StateManager.switch(Registry.play, { mode = id, level = level }) end,
})
