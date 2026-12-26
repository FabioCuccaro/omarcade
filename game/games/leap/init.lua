-- =========================================================
-- games/leap/init.lua – la "scheda" di Leap
-- Una rana deve tornare a casa: cinque corsie di traffico, un'isola,
-- cinque file di tronchi e tartarughe, cinque tane.
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.leap.registry")
local Scores       = require("games.leap.scores")
local Art          = require("games.leap.art")

local Game = {
  id    = "leap",
  title = "LEAP",
  info  = "CROSS · 1P",
  category = "arcade",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Take 5 frogs home, before time runs out.",
      "Road: don't get hit.",
      "River: stay on logs and turtles.",
      "Some turtles dive. Ride a gator on its",
      "back, never on the jaws. 3 lives.",
    },
    { "KEYS",
      "Arrows or WASD hop · P pause · ESC menu",
    },
    { "MOUSE",
      "Click: hop towards the pointer",
    },
    { "TOUCH",
      "Tap anywhere to hop forward",
      "Swipe to hop left, right or back",
    },
    { "SCORE",
      "10 each new row · 50 a frog home",
      "10 for every second left",
      "Firefly 200 · baby frog 200",
      "All 5 homes 1000",
      "New life every 10000 points",
    },
  },
}

function Game.load()
  Registry.menu = require("games.leap.states.menu")
  Registry.play = require("games.leap.states.play")
  Scores.load()

  -- Suoni (prefisso l_): salto, atterraggio su legno, tonfo, urto, casa
  Sfx.define("l_hop",   Sfx.pluck(330, 0.09, Sfx.tri, -0.45),   330, "tri")
  Sfx.define("l_bonk",  Sfx.pluck(147, 0.07, Sfx.square, 0.5),  147, "square")
  Sfx.define("l_crash", Sfx.pluck(82, 0.45, Sfx.square, 2.2),   82,  "square")
  Sfx.define("l_splash", Sfx.click(0.45),                       900, "noise")
  Sfx.define("l_home",  Sfx.arp({ 523, 659, 784 }, 0.07, Sfx.tri), 784, "tri")
  Sfx.define("l_baby",  Sfx.arp({ 988, 1319 }, 0.06, Sfx.sine), 1319, "sine")
  Sfx.define("l_fly",   Sfx.bell(1568, 0.25),                   1568, "fm")
  Sfx.define("l_tick",  Sfx.pluck(1047, 0.04, Sfx.square, 0),   1047, "square")
  Sfx.define("l_extra", Sfx.bell(1047, 0.6),                    1047, "fm")
  Sfx.define("l_clear", Sfx.arp({ 392, 494, 587, 784, 988 }, 0.07, Sfx.tri), 784, "tri")
end

-- opts dai test: { demo = true } | { screen = "play" | "river" | "pause" | "gameover" }
function Game.start(opts)
  opts = opts or {}
  local screens = { play = true, river = true, pause = true, gameover = true }
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif screens[opts.screen or ""] then
    StateManager.switch(Registry.play, { mode = "play", preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- Icona: la rana che salta da una foglia all'altra
function Game.icon(x, y, w, h)
  local k = math.min(w, h) / 80
  local t = Ui.time % 2.4
  local forth = t < 1.2
  local u = math.min(1, math.max(0, ((t % 1.2) - 0.75) / 0.4))
  local ax, ay, bx, by = 20, 58, 60, 24
  love.graphics.push()
  love.graphics.translate(x + w / 2 - 40 * k, y + h / 2 - 40 * k)
  love.graphics.scale(k)
  Art.lilypad(ax, ay, 18, 1)
  Art.lilypad(bx, by, 18, 3)
  if not forth then ax, ay, bx, by = bx, by, ax, ay end
  Art.frog(ax + (bx - ax) * u, ay + (by - ay) * u, forth and "right" or "left", u < 1 and u or 0, 1.5, 1)
  love.graphics.pop()
end

return Game
