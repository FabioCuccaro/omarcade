-- =========================================================
-- Stato: MENU di Burst (core/cardmenu.lua, con due grappoli di bolle
-- al posto delle carte)
-- =========================================================
local Registry     = require("games.burst.registry")
local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Ui           = require("core.ui")
local Scores       = require("games.burst.scores")
local Art          = require("games.burst.art")
local S            = require("games.burst.settings")

local names = {}
for i, l in ipairs(S.LEVELS) do names[i] = l.name end

return CardMenu.new({
  title = "BURST",
  tagline = "MATCH THREE BUBBLES · CUT THE REST LOOSE",
  portrait = true,
  items = {
    { id = "play",  tag = "PLAY",  text = "Clear round after round" },
    { id = "demo",  tag = "DEMO",  text = "The computer plays by itself" },
    { id = "rules", tag = "RULES", text = "How to play · keys · scoring" },
    { id = "back",  tag = "BACK",  text = "Back to the game collection" },
  },
  modes = names, mode = S.DEFAULT_LEVEL, modeLabel = "LEVEL",
  art = function(cx, cy, side)
    local r = 14
    local bob = 1.5 * math.sin(Ui.time * 2 + side)
    local k = side == 1 and { 1, 3, 2 } or { 5, 1, 4 }
    Art.bubble(k[1], cx - r, cy - 10 + bob, r)
    Art.bubble(k[2], cx + r, cy - 10 + bob, r)
    Art.bubble(k[3], cx, cy + 14 + bob, r)
  end,
  stats = function(level)
    local st = Scores.stats[S.LEVELS[level].id]
    return string.format("BEST %06d   TOP ROUND %s   PLAYED %02d", st.best,
        st.stage > 0 and string.format("%02d", st.stage) or "--", st.played),
      st.played > 0 and ("YOUR RECORD ON " .. names[level]) or ("NO GAMES ON " .. names[level] .. " YET")
  end,
  cells = function(level)
    local st = Scores.stats[S.LEVELS[level].id]
    return { { "BEST", st.best }, { "TOP ROUND", st.stage > 0 and st.stage or "--" }, { "PLAYED", st.played } }
  end,
  knob = function(level)
    local st = Scores.stats[S.LEVELS[level].id]
    return { math.min(1, st.stage / 10), "white", "ROUND", st.stage > 0 and string.format("%02d", st.stage) or "--" }
  end,
  choose = function(id, level) StateManager.switch(Registry.play, { mode = id, level = level }) end,
})
