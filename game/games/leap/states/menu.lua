-- =========================================================
-- Stato: MENU di Leap (core/cardmenu.lua, con la rana sulla foglia e
-- un'auto al posto delle carte)
-- =========================================================
local Registry     = require("games.leap.registry")
local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Ui           = require("core.ui")
local Scores       = require("games.leap.scores")
local Art          = require("games.leap.art")
local S            = require("games.leap.settings")

local names = {}
for i, l in ipairs(S.SPEEDS) do names[i] = l.name end

return CardMenu.new({
  title = "LEAP",
  tagline = "CROSS THE ROAD · RIDE THE RIVER · BRING FIVE FROGS HOME",
  portrait = true,
  items = {
    { id = "play",  tag = "PLAY",  text = "Three lives, a new road each stage" },
    { id = "demo",  tag = "DEMO",  text = "The computer plays by itself" },
    { id = "rules", tag = "RULES", text = "How to play · keys · scoring" },
    { id = "back",  tag = "BACK",  text = "Back to the game collection" },
  },
  modes = names, mode = S.DEFAULT_SPEED, modeLabel = "SPEED",
  art = function(cx, cy, side)
    love.graphics.push()
    love.graphics.translate(cx, cy)
    love.graphics.scale(1.7)
    if side == 1 then
      Art.lilypad(0, 0, 14, 1)
      local k = (Ui.time % 1.6) / 0.35
      Art.frog(0, 0, "up", k < 1 and k or 0, 0.95, 1)
    else
      Art.item({ kind = "car", len = S.LEN.car }, -S.LEN.car * S.CELL / 2, 0.5, -1, Ui.time, 0, 1)
    end
    love.graphics.pop()
  end,
  stats = function(level)
    local st = Scores.stats[S.SPEEDS[level].id]
    return string.format("BEST %06d   TOP STAGE %s   PLAYED %02d", st.best,
        st.stage > 0 and string.format("%02d", st.stage) or "--", st.played),
      st.played > 0 and ("YOUR RECORD AT " .. names[level] .. " SPEED") or ("NO GAMES AT " .. names[level] .. " SPEED YET")
  end,
  cells = function(level)
    local st = Scores.stats[S.SPEEDS[level].id]
    return { { "BEST", st.best }, { "TOP STAGE", st.stage > 0 and st.stage or "--" }, { "PLAYED", st.played } }
  end,
  knob = function(level)
    local st = Scores.stats[S.SPEEDS[level].id]
    return { math.min(1, st.stage / 10), "white", "STAGE", st.stage > 0 and string.format("%02d", st.stage) or "--" }
  end,
  choose = function(id, level) StateManager.switch(Registry.play, { mode = id, speed = level }) end,
})
