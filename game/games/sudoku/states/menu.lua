-- =========================================================
-- Stato: MENU di SUDOKU (core/cardmenu.lua, con due riquadri 3x3 al
-- posto delle carte). GO ON riprende lo schema lasciato a metà.
-- =========================================================
local Registry     = require("games.sudoku.registry")
local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local Scores       = require("games.sudoku.scores")
local S            = require("games.sudoku.settings")

local names = {}
for i, l in ipairs(S.LEVELS) do names[i] = l.name end

local function clock(t) return string.format("%d:%02d", math.floor(t / 60), t % 60) end

local saved
local items = {
  { id = "play",     tag = "NEW",   text = "A new puzzle, one solution" },
  { id = "continue", tag = "GO ON", text = "" },
  { id = "demo",     tag = "DEMO",  text = "The computer explains each step" },
  { id = "rules",    tag = "RULES", text = "How to play · keys" },
  { id = "back",     tag = "BACK",  text = "Back to the game collection" },
}

local ART = { { 5, 3, 0, 6, 0, 0, 0, 9, 8 }, { 0, 6, 0, 8, 0, 3, 0, 2, 0 } }

return CardMenu.new({
  title = "SUDOKU",
  tagline = "EVERY ROW, COLUMN AND BOX: 1 TO 9, ONCE EACH",
  portrait = true,
  items = items,
  modes = names, mode = S.DEFAULT_LEVEL, modeLabel = "LEVEL",
  enter = function()
    saved = Scores.loadGame()
    items[2].text = saved and string.format("%s puzzle, %s so far", names[saved.level], clock(saved.time))
      or "No puzzle in progress"
  end,
  art = function(cx, cy, side)
    local c = 18
    for i, d in ipairs(ART[side]) do
      local x, y = cx - 27 + (i - 1) % 3 * c, cy - 27 + math.floor((i - 1) / 3) * c
      love.graphics.setColor(Ui.C.line)
      love.graphics.rectangle("line", x + 0.5, y + 0.5, c, c)
      if d > 0 then Dot.drawCentered(tostring(d), x + c / 2 + 1, y + 6, 1, Ui.C.ink) end
    end
    love.graphics.setColor(Ui.C.accent)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", cx - 27, cy - 27, 3 * c + 1, 3 * c + 1, 2)
    love.graphics.setLineWidth(1)
  end,
  stats = function(level)
    local id = S.LEVELS[level].id
    local solved, time = Scores.best[id .. "-solved"] or 0, Scores.best[id .. "-time"]
    return string.format("%d SOLVED ON %s", solved, names[level]),
      time and "BEST TIME " .. clock(time) or "NO BEST TIME YET"
  end,
  cells = function(level)
    local id = S.LEVELS[level].id
    local time = Scores.best[id .. "-time"]
    return { { "SOLVED", Scores.best[id .. "-solved"] or 0 }, { "BEST TIME", time and clock(time) or "--" } }
  end,
  saved = function() return saved end,
  knob = function(level)
    local time = Scores.best[S.LEVELS[level].id .. "-time"]
    return { time and math.min(1, 300 / math.max(1, time)) or 0, "white", "BEST", time and clock(time) or "--" }
  end,
  choose = function(id, level)
    if id == "continue" then
      if not saved then
        Sfx.play("nope")
        Ui.toast("NO PUZZLE IN PROGRESS")
        return
      end
      StateManager.switch(Registry.play, { mode = "play", level = saved.level, saved = saved })
    else
      StateManager.switch(Registry.play, { mode = id, level = level })
    end
  end,
})
