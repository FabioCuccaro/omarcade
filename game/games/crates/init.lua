-- =========================================================
-- games/crates/init.lua – la "scheda" di CRATES
-- Spingi tutte le casse sui bersagli. Si spinge e basta (non si
-- tira): una cassa in un angolo è persa, ma UNDO è illimitato.
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.crates.registry")
local Scores       = require("games.crates.scores")

local Game = {
  id    = "crates",
  title = "CRATES",
  info  = "PUSH · 1P",
  category = "logic",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Push every crate onto a target.",
      "You can push, never pull, one at a time.",
    },
    { "KEYS",
      "Arrows or WASD walk and push",
      "U undo · Y redo · R reset level",
      "N next level · P pause · ESC menu",
    },
    { "TOUCH",
      "Tap a square: walk there",
      "Tap a crate next to you: push it",
      "Swipe: one step",
    },
    { "SCORE",
      "Fewer moves is better. PAR is the best",
      "known solution. Finish to unlock the next.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.crates.states.menu")
  Registry.play = require("games.crates.states.play")
  Scores.load()
  -- Suoni (prefisso cr_)
  Sfx.define("cr_step",  Sfx.click(0.02),                            1800, "noise")
  Sfx.define("cr_push",  Sfx.pluck(147, 0.09, Sfx.square, 0.3),      147, "square")
  Sfx.define("cr_goal",  Sfx.pluck(784, 0.14, Sfx.tri, 0.1),         784, "tri")
  Sfx.define("cr_bump",  Sfx.pluck(82, 0.06, Sfx.square, 0.0),       82, "square")
  Sfx.define("cr_undo",  Sfx.pluck(392, 0.08, Sfx.sine, -0.5),       392, "sine")
  Sfx.define("cr_redo",  Sfx.pluck(392, 0.08, Sfx.sine, 0.5),        392, "sine")
  Sfx.define("cr_won",   Sfx.arp({ 392, 523, 659, 784, 1047 }, 0.07, Sfx.tri), 784, "tri")
  Sfx.define("cr_record", Sfx.bell(1047, 0.8),                       1047, "fm")
end

-- opts dai test: { demo = true } | { screen = "play" | "pause" | "gameover" }
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo", level = 1 })
  elseif opts.screen == "play" or opts.screen == "pause" or opts.screen == "gameover" then
    StateManager.switch(Registry.play, { mode = "play", level = 8, preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: un omino che spinge una cassa verso il bersaglio, avanti
-- e indietro (come se riavvolgesse il nastro)
-- ---------------------------------------------------------
function Game.icon(x, y, w, h)
  local Draw = require("games.crates.draw")
  local c = math.floor(math.min(w / 4, h / 3) * 0.95)
  local ox = x + (w - 4 * c) / 2
  local oy = y + (h - 3 * c) / 2
  local t = Ui.time % 4
  local k = t < 2 and math.min(1, t) or math.max(0, 3 - t)   -- 0..1..0
  for i = 0, 3 do
    Draw.wall(ox + i * c, oy, c)
    Draw.wall(ox + i * c, oy + 2 * c, c)
    Draw.floor(ox + i * c, oy + c, c)
  end
  Draw.goal(ox + 3.5 * c, oy + 1.5 * c, c)
  local bx = ox + (2 + k) * c
  Draw.crate(bx, oy + c, c, k >= 1)
  Draw.player(bx - c / 2, oy + 1.5 * c, c, "right")
end

return Game
