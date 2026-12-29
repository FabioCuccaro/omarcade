-- =========================================================
-- Stato: MENU di SLIDE
-- PLAY / DEMO / BACK e la misura della griglia (←/→).
-- Vedi core/levelmenu.lua.
-- =========================================================

local StateManager = require("core.state_manager")
local Ui           = require("core.ui")
local Fonts        = require("core.fonts")
local Registry     = require("games.slide.registry")
local Scores       = require("games.slide.scores")
local S            = require("games.slide.settings")

local function clock(tenths)
  if not tenths then return "--" end
  local s = tenths / 10
  return string.format("%d:%04.1f", math.floor(s / 60), s % 60)
end

local M = require("core.levelmenu").new({
  title = "SLIDE",
  hint  = "SLIDE THE TILES INTO THE GAP UNTIL THEY ARE IN ORDER",
  items = {
    { id = "play", tag = "PLAY", text = "Put the tiles back in order" },
    { id = "demo", tag = "DEMO", text = "The computer searches the shortest way" },
    { id = "rules", tag = "RULES", text = "How to play · keys · scoring" },
    { id = "back", tag = "BACK", text = "Back to the game collection" },
  },
  label = "SIZE",
  count = function() return #S.SIZES end,
  open  = function() return true end,
  name  = function(i) return S.SIZES[i].name end,
  info  = function(i)
    local n = S.SIZES[i].n
    local k = n .. "x" .. n
    local solved = Scores.solvedCount(n)
    if solved == 0 then return string.format("%d TILES · ALWAYS SOLVABLE", n * n - 1), "NOT SOLVED YET" end
    return string.format("BEST %d MOVES · %s", Scores.best[k .. "-moves"], clock(Scores.best[k .. "-time"])),
      string.format("SOLVED %d %s", solved, solved == 1 and "TIME" or "TIMES")
  end,
  cells = function(i)
    local n = S.SIZES[i].n
    local k = n .. "x" .. n
    return { { "FEWEST MOVES", Scores.best[k .. "-moves"] or "--" }, { "BEST TIME", clock(Scores.best[k .. "-time"]) },
      { "SOLVED", Scores.solvedCount(n) } }
  end,
  knobs = function(i)
    local n = S.SIZES[i].n
    return { { (i - 1) / (#S.SIZES - 1), "mid", "SIZE", n .. "x" .. n },
             { math.min(1, Scores.solvedCount(n) / 20), "white", "DONE", string.format("%02d", Scores.solvedCount(n)) } }
  end,
  art = function(cx, y)
    local c = 15
    local order = { 1, 2, 3, 4, 5, 6, 7, 0 }
    for k, v in ipairs(order) do
      local x = cx - 4 * c + (k - 1) * c
      if v > 0 then
        love.graphics.setColor(Ui.C.white)
        love.graphics.rectangle("fill", x + 1, y + 1, c - 2, c - 2, 2)
        love.graphics.setColor(Ui.C.line)
        love.graphics.rectangle("line", x + 1.5, y + 1.5, c - 3, c - 3, 2)
        Ui.text(tostring(v), x, y + 1, v == 7 and Ui.C.accent or Ui.C.ink, Fonts.tiny, "center", c)
      end
    end
  end,
  choose = function(id, i)
    StateManager.switch(Registry.play, { mode = id, size = i })
  end,
})
M.selection = S.DEFAULT_SIZE

return M
