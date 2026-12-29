-- =========================================================
-- Stato: MENU di Drift (core/cardmenu.lua, con la navetta e una
-- roccia al posto delle carte)
-- =========================================================
local Registry     = require("games.drift.registry")
local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Ui           = require("core.ui")
local Scores       = require("games.drift.scores")
local Art          = require("games.drift.art")
local S            = require("games.drift.settings")

local names = {}
for i, l in ipairs(S.SPEEDS) do names[i] = l.name end

local rock = { r = 27, a = 0, ore = 2, shape = { 1.05, 0.9, 1.1, 0.95, 1.08, 0.88, 1.04, 1.1, 0.92, 1.02, 0.94 } }

return CardMenu.new({
  title = "DRIFT",
  tagline = "BREAK THE ROCKS · CATCH THE CRYSTALS · THERE ARE NO BRAKES",
  portrait = true,
  items = {
    { id = "play",  tag = "PLAY",  text = "Three ships, endless waves" },
    { id = "demo",  tag = "DEMO",  text = "The computer plays by itself" },
    { id = "rules", tag = "RULES", text = "How to play · keys · scoring" },
    { id = "back",  tag = "BACK",  text = "Back to the game collection" },
  },
  modes = names, mode = S.DEFAULT_SPEED, modeLabel = "ROCKS",
  art = function(cx, cy, side)
    if side == 1 then
      Art.ship(cx - 4, cy, -0.35, 0.6 + 0.4 * math.sin(Ui.time * 30), 2.2)
    else
      rock.a = Ui.time * 0.4
      Art.rock(rock, cx, cy)
    end
  end,
  stats = function(level)
    local st = Scores.stats[S.SPEEDS[level].id]
    return string.format("BEST %06d   TOP WAVE %s   PLAYED %02d", st.best,
        st.stage > 0 and string.format("%02d", st.stage) or "--", st.played),
      st.played > 0 and ("YOUR RECORD WITH " .. names[level] .. " ROCKS") or ("NO GAMES WITH " .. names[level] .. " ROCKS YET")
  end,
  cells = function(level)
    local st = Scores.stats[S.SPEEDS[level].id]
    return { { "BEST", st.best }, { "TOP WAVE", st.stage > 0 and st.stage or "--" }, { "PLAYED", st.played } }
  end,
  knob = function(level)
    local st = Scores.stats[S.SPEEDS[level].id]
    return { math.min(1, st.stage / 10), "white", "WAVE", st.stage > 0 and string.format("%02d", st.stage) or "--" }
  end,
  choose = function(id, level) StateManager.switch(Registry.play, { mode = id, speed = level }) end,
})
