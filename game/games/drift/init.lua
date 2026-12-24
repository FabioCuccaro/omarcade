-- =========================================================
-- games/drift/init.lua – la "scheda" di Drift
-- Una navetta senza freni in un campo di rocce: si rompono per
-- liberare i cristalli, e i cristalli caricano l'onda che ti salva.
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.drift.registry")
local Scores       = require("games.drift.scores")
local Art          = require("games.drift.art")

local Game = {
  id    = "drift",
  title = "DRIFT",
  info  = "FLOAT · 1P",
  category = "arcade",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Break every rock. Catch the crystals.",
      "You keep drifting: turn, then push.",
      "4 crystals charge the PULSE: it",
      "pushes everything away from you.",
      "The raider steals crystals: shoot it",
      "to get them back. 3 ships.",
    },
    { "KEYS",
      "←/→ or A/D turn · ↑ or W engine",
      "SPACE fire · ↓, S or X pulse",
      "P pause · ESC menu",
    },
    { "MOUSE",
      "The ship turns to the pointer",
      "Left button fire · right engine",
    },
    { "TOUCH",
      "Drag anywhere: the ship turns that way",
      "Drag far for the engine · auto fire",
      "Tap PULSE, or a 2nd finger anywhere",
    },
    { "SCORE",
      "Rocks 20, 50, 100 · raider 300",
      "Crystals 50, 100... up to 400 in a row",
      "Lose one and the row starts again",
      "New ship every 10000 points",
    },
  },
}

function Game.load()
  Registry.menu = require("games.drift.states.menu")
  Registry.play = require("games.drift.states.play")
  Scores.load()

  -- Suoni (prefisso d_): colpo, motore, rocce (più piccole = più acute),
  -- cristalli (salgono con la catena), onda, ladro, urto
  Sfx.define("d_shot",   Sfx.pluck(1175, 0.05, Sfx.square, 0.4), 1175, "square")
  Sfx.define("d_engine", Sfx.pluck(55, 0.11, Sfx.tri, 0.3),      55,   "tri")
  Sfx.define("d_rock",   Sfx.pluck(110, 0.20, Sfx.square, 1.2),  110,  "square")
  Sfx.define("d_gem",    Sfx.bell(784, 0.25),                    784,  "fm")
  Sfx.define("d_lost",   Sfx.pluck(196, 0.18, Sfx.sine, -0.3),   196,  "sine")
  Sfx.define("d_ready",  Sfx.arp({ 784, 1175 }, 0.07, Sfx.tri),  1175, "tri")
  Sfx.define("d_pulse",  Sfx.pluck(131, 0.45, Sfx.sine, 3.0),    131,  "sine")
  Sfx.define("d_raider", Sfx.arp({ 233, 220, 233, 220 }, 0.09, Sfx.square), 233, "square")
  Sfx.define("d_bolt",   Sfx.pluck(440, 0.08, Sfx.tri, 1.0),     440,  "tri")
  Sfx.define("d_steal",  Sfx.arp({ 523, 392 }, 0.06, Sfx.square), 392, "square")
  Sfx.define("d_down",   Sfx.arp({ 392, 523, 784 }, 0.05, Sfx.tri), 784, "tri")
  Sfx.define("d_dead",   Sfx.pluck(65, 0.7, Sfx.square, 2.0),    65,   "square")
  Sfx.define("d_extra",  Sfx.bell(1047, 0.6),                    1047, "fm")
  Sfx.define("d_clear",  Sfx.arp({ 392, 494, 587, 784, 988 }, 0.06, Sfx.tri), 784, "tri")
end

-- opts dai test: { demo = true } | { screen = "play" | "pause" | "pulse" | "raider" | "gameover" }
function Game.start(opts)
  opts = opts or {}
  local screens = { play = true, pause = true, pulse = true, raider = true, gameover = true }
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif screens[opts.screen or ""] then
    StateManager.switch(Registry.play, { mode = "play", preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- Icona: la navetta che scivola di traverso accanto a una roccia
local big   = { ore = 2, shape = { 1.05, 0.9, 1.1, 0.95, 1.08, 0.88, 1.04, 1.1, 0.92, 1.02, 0.94 } }
local small = { ore = 0, shape = { 1, 1.1, 0.9, 1.05, 0.92, 1.08, 0.95 } }
function Game.icon(x, y, w, h)
  local t = Ui.time
  local k = math.min(w, h) / 80
  big.r, big.a = 22 * k, t * 0.4
  small.r, small.a = 10 * k, -t * 0.7
  Art.rock(big, x + w * 0.66, y + h * 0.40)
  Art.rock(small, x + w * 0.28, y + h * 0.24)
  Art.ship(x + w * 0.33 + math.sin(t * 0.8) * 3 * k, y + h * 0.70 + math.cos(t * 0.8) * 2 * k,
    -0.7 + 0.12 * math.sin(t * 0.8), 0.5 + 0.4 * math.sin(t * 25), 1.7 * k)
end

return Game
