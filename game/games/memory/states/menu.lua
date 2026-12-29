-- =========================================================
-- Stato: MENU di MEMORY (il menu comune delle carte, core/cardmenu.lua)
-- =========================================================
local Registry     = require("games.memory.registry")
local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Scores       = require("games.memory.scores")
local S            = require("games.memory.settings")

local names = {}
for i, l in ipairs(S.LEVELS) do names[i] = l.name end

local function best(level, what) return Scores.best[S.LEVELS[level].id .. "-" .. what] end

return CardMenu.new({
  title = "MEMORY",
  tagline = "TURN TWO CARDS AT A TIME · SAME NUMBER AND COLOR MAKE A PAIR",
  portrait = true,
  items = {
    { id = "play",  tag = "PLAY",  text = "Alone, in as few tries as you can" },
    { id = "cpu",   tag = "CPU",   text = "Against the computer's memory",
      phoneTag = "VS COMPUTER" },
    { id = "two",   tag = "DUEL",  text = "Two players, one table" },
    { id = "demo",  tag = "DEMO",  text = "The computer plays alone" },
    { id = "rules", tag = "RULES", text = "How to play · keys" },
    { id = "back",  tag = "BACK",  text = "Back to the game collection" },
  },
  modes = names, mode = S.DEFAULT_LEVEL, modeLabel = "LEVEL",
  decor = { { { r = 7, s = 1 }, { r = 7, s = 2 } }, { { r = 12, s = 3 }, { r = 12, s = 4 } } },
  stats = function(level)
    local tries, time = best(level, "tries"), best(level, "time")
    local games = best(level, "games") or 0
    return tries and string.format("BEST %d TRIES · %d:%02d", tries, math.floor(time / 60), time % 60)
        or string.format("%d PAIRS · NO RECORD YET", S.LEVELS[level].pairs),
      games > 0 and string.format("WON %d OF %d AGAINST THE CPU", best(level, "wins") or 0, games)
        or "NO GAMES AGAINST THE CPU YET"
  end,
  cells = function(level)
    local tries, time = best(level, "tries"), best(level, "time")
    return { { "FEWEST TRIES", tries or "--" },
      { "TIME", tries and string.format("%d:%02d", math.floor(time / 60), time % 60) or "--" },
      { "WON VS CPU", (best(level, "wins") or 0) .. " / " .. (best(level, "games") or 0) } }
  end,
  knob = function(level)
    local tries = best(level, "tries")
    return { tries and math.min(1, S.LEVELS[level].pairs / tries) or 0, "white", "BEST", tries and tostring(tries) or "--" }
  end,
  choose = function(id, level) StateManager.switch(Registry.play, { mode = id, level = level }) end,
})
