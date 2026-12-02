-- =========================================================
-- games/slide/init.lua – la "scheda" di SLIDE
-- Le tessere scorrevoli: rimettile in ordine facendole scivolare
-- nel buco. 3x3, 4x4 (il classico da quindici) o 5x5. Mescolamento
-- sempre risolvibile (regola della parità, vedi logic.lua).
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.slide.registry")
local Scores       = require("games.slide.scores")
local S            = require("games.slide.settings")

local Game = {
  id    = "slide",
  title = "SLIDE",
  info  = "IN ORDER · 1P",
  category = "logic",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Put the tiles in order, 1 to the last,",
      "with the hole in the bottom right corner.",
    },
    { "KEYS",
      "Arrows or WASD slide a tile into the hole",
      "(↑ moves up the tile below it)",
      "U undo · Y redo · R reset · N new · P pause",
    },
    { "TOUCH",
      "Tap a tile in the hole's row or column",
      "(the tiles between slide too) or swipe",
    },
    { "SCORE",
      "Fewer moves and less time is better.",
      "Sizes: 3x3, 4x4 and 5x5.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.slide.states.menu")
  Registry.play = require("games.slide.states.play")
  Scores.load()
  -- Suoni (prefisso sl_)
  Sfx.define("sl_slide", Sfx.click(0.03),                            1200, "noise")
  Sfx.define("sl_home",  Sfx.pluck(659, 0.10, Sfx.tri, 0.1),         659, "tri")
  Sfx.define("sl_undo",  Sfx.pluck(392, 0.08, Sfx.sine, -0.5),       392, "sine")
  Sfx.define("sl_redo",  Sfx.pluck(392, 0.08, Sfx.sine, 0.5),        392, "sine")
  Sfx.define("sl_won",   Sfx.arp({ 523, 659, 784, 1047, 1319 }, 0.07, Sfx.tri), 1047, "tri")
  Sfx.define("sl_record", Sfx.bell(1047, 0.8),                       1047, "fm")
end

-- opts dai test: { demo = true } | { screen = "play" | "pause" | "gameover" }
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo", size = S.DEFAULT_SIZE })
  elseif opts.screen == "play" or opts.screen == "pause" or opts.screen == "gameover" then
    StateManager.switch(Registry.play, { mode = "play", size = S.DEFAULT_SIZE, preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: un 3x3 dove una tessera scivola nel buco e torna
-- ---------------------------------------------------------
function Game.icon(x, y, w, h)
  local c = math.floor(math.min(w, h * 1.4) / 4.6)
  local ox = x + (w - 3 * c) / 2
  local oy = y + (h - 3 * c) / 2
  local t = Ui.time % 3
  local k = t < 1 and 0 or (t < 1.3 and (t - 1) / 0.3 or (t < 2.3 and 1 or math.max(0, 1 - (t - 2.3) / 0.3)))
  for i = 1, 8 do
    local gx, gy = (i - 1) % 3, math.floor((i - 1) / 3)
    if i == 8 then gx = gx + k end     -- la tessera 8 va nel buco e torna
    love.graphics.setColor(Ui.C.white)
    love.graphics.rectangle("fill", ox + gx * c + 1, oy + gy * c + 1, c - 2, c - 2, 2)
    love.graphics.setColor(i == 8 and Ui.C.accent or Ui.C.mid)
    love.graphics.rectangle("line", ox + gx * c + 1.5, oy + gy * c + 1.5, c - 3, c - 3, 2)
    Ui.text(tostring(i), ox + gx * c, oy + gy * c + c / 2 - 7, i == 8 and Ui.C.accent or Ui.C.ink,
      require("core.fonts").tiny, "center", c)
  end
end

return Game
