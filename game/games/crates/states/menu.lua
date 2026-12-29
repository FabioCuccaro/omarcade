-- =========================================================
-- Stato: MENU di CRATES
-- PLAY / DEMO / BACK e il livello (←/→). Si sblocca un livello
-- alla volta: quello dopo l'ultimo finito. Vedi core/levelmenu.lua.
-- =========================================================

local StateManager = require("core.state_manager")
local Registry     = require("games.crates.registry")
local Scores       = require("games.crates.scores")
local Levels       = require("games.crates.levels")
local Draw         = require("games.crates.draw")

local M
M = require("core.levelmenu").new({
  title = "CRATES",
  hint  = "PUSH EVERY CRATE ONTO A TARGET · YOU CAN'T PULL · UNDO IS UNLIMITED",
  items = {
    { id = "play", tag = "PLAY", text = "Push the crates, level by level" },
    { id = "demo", tag = "DEMO", text = "The computer shows the shortest way" },
    { id = "rules", tag = "RULES", text = "How to play · keys · scoring" },
    { id = "back", tag = "BACK", text = "Back to the game collection" },
  },
  label = "LEVEL",
  count = function() return #Levels end,
  open  = function(i) return i <= Scores.highest() + 1 end,
  name  = function(i) return string.format("%02d %s", i, Levels[i].name) end,
  info  = function(i)
    local best = Scores.best[i]
    return string.format("PAR %d MOVES", Levels[i].par),
      best and string.format("YOUR BEST %d%s · %d OF %d CLEARED", best, best <= Levels[i].par and " · PERFECT" or "",
        Scores.count(), #Levels)
      or string.format("NOT CLEARED YET · %d OF %d CLEARED", Scores.count(), #Levels)
  end,
  cells = function(i)
    return { { "PAR", Levels[i].par }, { "YOUR BEST", Scores.best[i] or "--" },
      { "CLEARED", Scores.count() .. " / " .. #Levels } }
  end,
  knobs = function(i)
    return { { (i - 1) / (#Levels - 1), "mid", "LVL", string.format("%02d", i) },
             { Scores.count() / #Levels, "white", "DONE", string.format("%02d", Scores.count()) } }
  end,
  art = function(cx, y)
    local c = 24
    Draw.player(cx - 1.5 * c, y + c / 2, c, "right")
    Draw.crate(cx - c, y, c, false)
    Draw.goal(cx + 1.5 * c, y + c / 2, c)
  end,
  choose = function(id, i)
    StateManager.switch(Registry.play, { mode = id, level = i })
  end,
})

-- Si riapre sull'ultimo livello sbloccato
local enter = M.enter
function M.enter(prev, params)
  if not M.touched then M.selection = math.min(#Levels, Scores.highest() + 1) end
  if params and params.level then M.selection = params.level end
  M.touched = true
  enter(prev, params)
end

return M
