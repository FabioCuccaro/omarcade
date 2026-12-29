-- =========================================================
-- Stato: MENU del Blackjack (il menu comune delle carte, core/cardmenu.lua)
-- =========================================================
local Registry     = require("games.blackjack.registry")
local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Scores       = require("games.blackjack.scores")
local S            = require("games.blackjack.settings")

local function b(k) return Scores.best[k] or 0 end

return CardMenu.new({
  title = "BLACKJACK",
  tagline = "BEAT THE DEALER WITHOUT GOING OVER 21 · SIX DECKS",
  portrait = true,
  items = {
    { id = "play",  tag = "PLAY",  text = "Sit at the table" },
    { id = "tip",   tag = "LEARN", text = "Play with the basic strategy tip" },
    { id = "demo",  tag = "DEMO",  text = "The computer plays by the book" },
    { id = "rules", tag = "RULES", text = "How to play · keys" },
    { id = "back",  tag = "BACK",  text = "Back to the game collection" },
  },
  decor = { { { r = 1, s = 3 }, { r = 13, s = 1 } }, { { r = 1, s = 2 }, { r = 11, s = 4 } } },
  stats = function()
    local bank = Scores.best.bank or S.START_BANK
    local first = string.format("BANK %d   BEST %d", bank, math.max(b("peak"), S.START_BANK))
    if b("hands") == 0 then return first, "NO HANDS PLAYED YET" end
    return first, string.format("HANDS %d   WON %d   BLACKJACKS %d   REFILLS %d", b("hands"), b("wins"), b("blackjacks"), b("refills"))
  end,
  cells = function()
    return { { "BANK", Scores.best.bank or S.START_BANK }, { "BEST BANK", math.max(b("peak"), S.START_BANK) },
      { "HANDS WON", b("wins") .. " / " .. b("hands") }, { "BLACKJACKS", b("blackjacks") } }
  end,
  knob = function()
    local h = b("hands")
    return { h > 0 and b("wins") / h or 0, "white", "WON", h > 0 and string.format("%d%%", math.floor(100 * b("wins") / h + 0.5)) or "--" }
  end,
  choose = function(id)
    StateManager.switch(Registry.play, { mode = id == "demo" and "demo" or "play", tip = id == "tip" })
  end,
})
