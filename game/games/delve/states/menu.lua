-- =========================================================
-- Stato: MENU di DELVE (core/cardmenu.lua, con eroe e nemici al posto
-- delle carte). GO ON riprende la partita salvata, se c'è.
-- =========================================================
local Registry     = require("games.delve.registry")
local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Scores       = require("games.delve.scores")
local Run          = require("games.delve.run")
local Draw         = require("games.delve.draw")
local S            = require("games.delve.settings")

local names = {}
for i, l in ipairs(S.LEVELS) do names[i] = l.name end

local saved, sureUntil
local items = {
  { id = "play",     tag = "NEW",   text = "" },
  { id = "continue", tag = "GO ON", text = "" },
  { id = "demo",     tag = "DEMO",  text = "The computer goes down" },
  { id = "rules",    tag = "RULES", text = "How to play · keys · enemies" },
  { id = "back",     tag = "BACK",  text = "Back to the game collection" },
}

local function get(level, what) return Scores.best[S.LEVELS[level].id .. "-" .. what] end

return CardMenu.new({
  title = "DELVE",
  tagline = "SIX FLOORS DOWN, ONE LIFE · BRING BACK THE AMULET",
  portrait = true,
  items = items,
  modes = names, mode = S.DEFAULT_LEVEL, modeLabel = "LEVEL",
  enter = function()
    saved, sureUntil = Run.load(), 0
    items[1].text = saved and "A new dungeon, the old run is lost" or "A new dungeon every time"
    items[2].text = saved and string.format("Floor %d, health %d of %d, %s", saved.depth, saved.hero.hp,
      saved.hero.max, saved.level) or "No run in progress"
  end,
  art = function(cx, cy, side)
    Draw.floor(cx - 38, cy - 19, 38, 1)
    Draw.floor(cx, cy - 19, 38, 1)
    if side == 1 then
      Draw.hero(cx - 19, cy, 32, 2)
      Draw.item("potion", cx + 19, cy, 24)
    else
      Draw.foe("goblin", cx - 19, cy, 32)
      Draw.foe("ogre", cx + 19, cy, 36)
    end
  end,
  stats = function(level)
    local runs, wins = get(level, "runs") or 0, get(level, "wins") or 0
    return runs > 0 and string.format("BEST %d POINTS · DEEPEST FLOOR %d", get(level, "score") or 0, get(level, "floor") or 1)
        or "NO RUNS YET ON " .. names[level],
      runs > 0 and string.format("%d RUNS · %d AMULETS", runs, wins) or "MOST RUNS END BADLY, AND THAT IS FINE"
  end,
  cells = function(level)
    return { { "BEST SCORE", get(level, "score") or 0 }, { "DEEPEST FLOOR", get(level, "floor") or "--" },
      { "RUNS", get(level, "runs") or 0 }, { "AMULETS", get(level, "wins") or 0 } }
  end,
  saved = function() return saved end,
  knob = function(level)
    local floor = get(level, "floor") or 0
    return { floor / S.FLOORS, "white", "DEEP", floor > 0 and floor .. "/" .. S.FLOORS or "--" }
  end,
  choose = function(id, level)
    if id == "continue" then
      if not saved then
        Sfx.play("nope")
        Ui.toast("NO RUN IN PROGRESS")
        return
      end
      StateManager.switch(Registry.play, { mode = "play", saved = saved })
    elseif id == "play" and saved and Ui.time > sureUntil then
      -- una partita in corso non si butta con un tocco solo
      sureUntil = Ui.time + 3
      Ui.toast("AGAIN TO DROP THE OLD RUN", 3)
    else
      StateManager.switch(Registry.play, { mode = id, level = level })
    end
  end,
})
