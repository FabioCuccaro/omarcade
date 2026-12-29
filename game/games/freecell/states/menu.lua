-- =========================================================
-- Stato: MENU di FreeCell (il menu comune delle carte, core/cardmenu.lua)
-- =========================================================
local Registry     = require("games.freecell.registry")
local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Scores       = require("games.freecell.scores")

local function b(k) return Scores.best[k] or 0 end

return CardMenu.new({
  title = "FREECELL",
  tagline = "EVERY CARD FACE UP · FOUR FREE CELLS · ALMOST EVERY DEAL CAN BE WON",
  landscape = true,
  items = {
    { id = "play",  tag = "PLAY",  text = "A new numbered deal" },
    { id = "demo",  tag = "DEMO",  text = "The computer solves a deal" },
    { id = "rules", tag = "RULES", text = "How to play · keys" },
    { id = "back",  tag = "BACK",  text = "Back to the game collection" },
  },
  decor = { { { r = 13, s = 4 }, { r = 12, s = 2 } }, { { r = 1, s = 3 }, { r = 11, s = 1 } } },
  stats = function()
    local first = string.format("WON %d / %d   STREAK %d (BEST %d)", b("won"), b("played"), b("streak"), b("bestStreak"))
    if b("won") == 0 then return first, b("played") > 0 and "NO WINS YET" or "NO GAMES YET" end
    return first, string.format("BEST TIME %s   FEWEST MOVES %d", Scores.clock(b("time")), b("moves"))
  end,
  cells = function()
    return { { "WON", b("won") .. " / " .. b("played") }, { "STREAK", b("streak") },
      { "BEST TIME", b("won") > 0 and Scores.clock(b("time")) or "--" }, { "FEWEST MOVES", b("won") > 0 and b("moves") or "--" } }
  end,
  knob = function()
    local p = b("played")
    return { p > 0 and b("won") / p or 0, "white", "WON", p > 0 and string.format("%d%%", math.floor(100 * b("won") / p + 0.5)) or "--" }
  end,
  choose = function(id) StateManager.switch(Registry.play, { mode = id }) end,
})
