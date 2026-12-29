-- =========================================================
-- Stato: MENU di Hold'em (il menu comune delle carte, core/cardmenu.lua)
-- GO ON riprende il torneo lasciato a metà.
-- =========================================================
local Registry     = require("games.holdem.registry")
local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Scores       = require("games.holdem.scores")
local Run          = require("games.holdem.run")
local Logic        = require("games.holdem.logic")
local S            = require("games.holdem.settings")

local names = {}
for i, l in ipairs(S.LEVELS) do names[i] = l.name end

local saved
local items = {
  { id = "play",     tag = "NEW",   text = "A new game: 5 players, 1 winner" },
  { id = "continue", tag = "GO ON", text = "" },
  { id = "demo",     tag = "DEMO",  text = "The computer plays your seat" },
  { id = "rules",    tag = "RULES", text = "How to play · hand ranks · keys" },
  { id = "back",     tag = "BACK",  text = "Back to the game collection" },
}

local function b(level, k) return Scores.best[S.LEVELS[level].id .. "-" .. k] or 0 end

return CardMenu.new({
  title = "HOLDEM",
  tagline = "TEXAS HOLD'EM POKER · TAKE ALL THE CHIPS",
  portrait = true,
  items = items,
  modes = names, mode = S.DEFAULT_LEVEL, modeLabel = "LEVEL",
  enter = function()
    saved = Run.load()
    items[2].text = saved and string.format("%s, hand %d, %d left, %d chips", names[saved.level], saved.hand,
      Logic.alive(saved), saved.seats[1].stack) or "No game in progress"
  end,
  decor = { { { r = 1, s = 3 }, { r = 13, s = 3 } }, { { r = 10, s = 1 }, { r = 10, s = 4 } } },
  stats = function(level)
    local games = b(level, "games")
    if games == 0 then return "NO GAMES FINISHED ON " .. names[level], "1500 CHIPS EACH, BLINDS UP EVERY 8 HANDS" end
    return string.format("%s: WON %d OF %d   2ND %d", names[level], b(level, "wins"), games, b(level, "second")),
      string.format("HANDS %d   BIGGEST POT %d", b(level, "hands"), b(level, "pot"))
  end,
  cells = function(level)
    return { { "WON", b(level, "wins") .. " / " .. b(level, "games") }, { "SECOND", b(level, "second") },
      { "HANDS", b(level, "hands") }, { "BIGGEST POT", b(level, "pot") } }
  end,
  saved = function() return saved end,
  knob = function(level)
    local games = b(level, "games")
    local rate = games > 0 and b(level, "wins") / games or 0
    return { rate, "white", "WON", games > 0 and string.format("%d%%", math.floor(100 * rate + 0.5)) or "--" }
  end,
  choose = function(id, level)
    if id == "continue" then
      if not saved then
        Sfx.play("he_bad")
        Ui.toast("NO GAME IN PROGRESS")
        return
      end
      StateManager.switch(Registry.play, { mode = "play", saved = saved })
    else
      StateManager.switch(Registry.play, { mode = id, level = level })
    end
  end,
})
