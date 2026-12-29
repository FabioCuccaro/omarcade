-- =========================================================
-- Stato: MENU di LIGHTS
-- PLAY / DEMO / BACK e il livello (←/→, PGUP/PGDN a salti di 10).
-- Si sblocca un livello alla volta. Vedi core/levelmenu.lua.
-- =========================================================

local StateManager = require("core.state_manager")
local Ui           = require("core.ui")
local Registry     = require("games.lights.registry")
local Scores       = require("games.lights.scores")
local Logic        = require("games.lights.logic")

local pars = {}
local function par(i)
  if not pars[i] then pars[i] = select(2, Logic.level(i)) end
  return pars[i]
end

local M
M = require("core.levelmenu").new({
  title = "LIGHTS",
  hint  = "EVERY KEY FLIPS ITSELF AND ITS FOUR NEIGHBOURS · SWITCH THEM ALL OFF",
  items = {
    { id = "play", tag = "PLAY", text = "Switch off the grid, level by level" },
    { id = "demo", tag = "DEMO", text = "The computer solves it with maths" },
    { id = "rules", tag = "RULES", text = "How to play · keys · scoring" },
    { id = "back", tag = "BACK", text = "Back to the game collection" },
  },
  label = "LEVEL",
  count = function() return Logic.LEVELS end,
  open  = function(i) return i <= Scores.highest() + 1 end,
  name  = function(i) return string.format("LEVEL %02d", i) end,
  info  = function(i)
    local best = Scores.best[i]
    return string.format("PAR %d PRESSES", par(i)),
      best and string.format("YOUR BEST %d%s · %d OF %d CLEARED", best, best <= par(i) and " · PERFECT" or "",
        Scores.count(), Logic.LEVELS)
      or string.format("NOT CLEARED YET · %d OF %d CLEARED", Scores.count(), Logic.LEVELS)
  end,
  cells = function(i)
    return { { "PAR", par(i) }, { "YOUR BEST", Scores.best[i] or "--" },
      { "CLEARED", Scores.count() .. " / " .. Logic.LEVELS } }
  end,
  knobs = function(i)
    return { { (i - 1) / (Logic.LEVELS - 1), "mid", "LVL", string.format("%02d", i) },
             { Scores.count() / Logic.LEVELS, "white", "DONE", string.format("%02d", Scores.count()) } }
  end,
  art = function(cx, y)
    local c = 14
    local lit = { [2] = true, [6] = true, [7] = true, [8] = true, [12] = true }
    local t = math.floor(Ui.time / 0.6) % 2
    for i = 0, 14 do
      local gx, gy = i % 5, math.floor(i / 5)
      local on = lit[i] and t == 0
      love.graphics.setColor(on and Ui.C.accent or Ui.C.line)
      love.graphics.rectangle("fill", cx - 2.5 * c + gx * c + 1, y - 4 + gy * c + 1, c - 2, c - 2, 2)
    end
  end,
  choose = function(id, i)
    StateManager.switch(Registry.play, { mode = id, level = i })
  end,
})

local enter = M.enter
function M.enter(prev, params)
  if not M.touched then M.selection = math.min(Logic.LEVELS, Scores.highest() + 1) end
  if params and params.level then M.selection = params.level end
  M.touched = true
  enter(prev, params)
end

return M
