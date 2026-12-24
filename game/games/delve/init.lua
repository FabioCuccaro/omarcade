-- =========================================================
-- games/delve/init.lua – la "scheda" di DELVE
-- Un piccolo roguelike a turni: sei piani generati a caso, sette
-- nemici con un carattere ciascuno, una vita sola.
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================
local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.delve.registry")
local Scores       = require("games.delve.scores")
local Draw         = require("games.delve.draw")

local Game = {
  id    = "delve",
  title = "DELVE",
  info  = "ROGUELIKE · 1P",
  category = "arcade",
  rules = {
    { "GOAL",
      "Take the amulet on floor 6.",
      "Every dungeon is new. You have one life.",
    },
    { "TURNS",
      "You do one thing, then every enemy does.",
      "Think as long as you like.",
    },
    { "FIGHT",
      "Walk into an enemy to hit it. No dice:",
      "damage is attack minus defense, min 1.",
      "Asleep, it takes double. Noise wakes",
      "the others. Let them come to you: who",
      "steps close first gets hit first.",
    },
    { "WATCH OUT",
      "A marked square is hit next turn: move!",
      "OGRE winds up, ARCHER aims in a line.",
      "SLIME splits, GHOST goes through walls.",
    },
    { "GROW",
      "Kills give experience. At each level",
      "pick one of three powers.",
    },
    { "KEYS",
      "Arrows or WASD move and hit",
      "SPACE wait · 1-6 use an item",
      "E explore · ENTER take the stairs",
      "P pause · ESC menu (the run is saved)",
    },
    { "TOUCH",
      "Arrow pad: step and hit, hold to walk",
      "Middle of the pad: wait, or stairs down",
      "Or swipe to step, tap a square to go",
      "Tap an item to read it, again to use it",
    },
    { "SCORE",
      "Gold 10 · experience 10 · floor 100",
      "Amulet 1000",
    },
  },
}

function Game.load()
  Registry.menu = require("games.delve.states.menu")
  Registry.play = require("games.delve.states.play")
  Scores.load()
  -- Suoni (prefisso dv_)
  Sfx.define("dv_step",  Sfx.click(0.02),                                1500, "noise")
  Sfx.define("dv_door",  Sfx.pluck(110, 0.08, Sfx.square, 0.2),          110, "square")
  Sfx.define("dv_hit",   Sfx.pluck(220, 0.09, Sfx.square, 0.8),          220, "square")
  Sfx.define("dv_kill",  Sfx.arp({ 330, 220, 147 }, 0.04, Sfx.square),   220, "square")
  Sfx.define("dv_hurt",  Sfx.pluck(110, 0.22, Sfx.square, 1.4),          110, "square")
  Sfx.define("dv_aim",   Sfx.pluck(880, 0.07, Sfx.tri, -0.4),            880, "tri")
  Sfx.define("dv_arrow", Sfx.click(0.07),                                2200, "noise")
  Sfx.define("dv_pick",  Sfx.arp({ 523, 784 }, 0.05, Sfx.tri),           659, "tri")
  Sfx.define("dv_gear",  Sfx.arp({ 392, 523, 784 }, 0.07, Sfx.tri),      523, "tri")
  Sfx.define("dv_heal",  Sfx.arp({ 440, 554, 659 }, 0.06, Sfx.sine),     554, "sine")
  Sfx.define("dv_magic", Sfx.bell(660, 0.5),                             660, "fm")
  Sfx.define("dv_level", Sfx.arp({ 392, 523, 659, 784 }, 0.07, Sfx.tri), 659, "tri")
  Sfx.define("dv_down",  Sfx.arp({ 330, 262, 220, 165 }, 0.08, Sfx.tri), 262, "tri")
  Sfx.define("dv_dead",  Sfx.arp({ 262, 220, 175, 131, 98 }, 0.13, Sfx.tri), 175, "tri")
  Sfx.define("dv_won",   Sfx.arp({ 392, 523, 659, 784, 1047, 1319 }, 0.09, Sfx.tri), 784, "tri")
end

-- opts dai test: { demo = true } | { screen = "play" | "deep" | "levelup" | "pause" | "gameover" | "won" }
local PREVIEWS = { play = true, deep = true, levelup = true, pause = true, gameover = true, won = true }
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo", level = 2 })
  elseif PREVIEWS[opts.screen] then
    StateManager.switch(Registry.play, { mode = "play", level = 2, preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: un corridoio, l'eroe avanza e il goblin arretra
-- ---------------------------------------------------------
function Game.icon(x, y, w, h)
  local c = math.floor(math.min(w / 4, h / 3))
  local ox, oy = x + (w - 4 * c) / 2, y + (h - 3 * c) / 2
  for i = 0, 3 do
    Draw.wall(ox + i * c, oy, c, 1, true)
    Draw.floor(ox + i * c, oy + c, c, 1)
    Draw.wall(ox + i * c, oy + 2 * c, c, 1)
  end
  local k = math.max(0, math.sin(Ui.time * 2)) ^ 4
  Draw.item("amulet", ox + 3.5 * c, oy + 1.5 * c, c * 0.7)
  Draw.hero(ox + (0.6 + k * 0.45) * c, oy + 1.5 * c, c * 0.9, 2)
  Draw.foe("goblin", ox + (2.2 + k * 0.15) * c, oy + 1.5 * c, c * 0.85)
end

return Game
