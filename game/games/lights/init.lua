-- =========================================================
-- games/lights/init.lua – la "scheda" di LIGHTS
-- Spegni tutte le luci. Ogni tasto cambia sé stesso e i quattro
-- vicini. 50 livelli, sempre risolvibili (costruiti al contrario).
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.lights.registry")
local Scores       = require("games.lights.scores")
local S            = require("games.lights.settings")

local Game = {
  id    = "lights",
  title = "LIGHTS",
  info  = "SWITCH OFF · 1P",
  category = "logic",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Turn every light off.",
      "Pressing a key flips it and the keys",
      "above, below, left and right of it.",
    },
    { "KEYS",
      "Arrows or WASD move · ENTER press",
      "U undo · Y redo · R reset · H hint",
      "N next level · P pause · ESC menu",
    },
    { "TOUCH",
      "Tap a key to press it",
      "UNDO, REDO, RESET, HINT in the top bar",
    },
    { "SCORE",
      "Fewer presses is better. PAR is the",
      "fewest possible. Finish to unlock next.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.lights.states.menu")
  Registry.play = require("games.lights.states.play")
  Scores.load()
  -- Suoni (prefisso lt_): ogni riga ha la sua nota
  for i, f in ipairs(S.NOTES) do
    Sfx.define("lt_key" .. i, Sfx.pluck(f, 0.12, Sfx.tri, 0.1), f, "tri")
  end
  Sfx.define("lt_undo",  Sfx.pluck(392, 0.08, Sfx.sine, -0.5),       392, "sine")
  Sfx.define("lt_redo",  Sfx.pluck(392, 0.08, Sfx.sine, 0.5),        392, "sine")
  Sfx.define("lt_hint",  Sfx.bell(880, 0.3),                         880, "fm")
  Sfx.define("lt_won",   Sfx.arp({ 1047, 784, 659, 523, 392 }, 0.07, Sfx.tri), 523, "tri")
  Sfx.define("lt_record", Sfx.bell(1047, 0.8),                       1047, "fm")
end

-- opts dai test: { demo = true } | { screen = "play" | "pause" | "gameover" }
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo", level = 1 })
  elseif opts.screen == "play" or opts.screen == "pause" or opts.screen == "gameover" then
    StateManager.switch(Registry.play, { mode = "play", level = 12, preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: una griglia 5x5 dove una croce di luci si accende e si
-- spegne, spostandosi
-- ---------------------------------------------------------
local CROSSES = { 7, 13, 19, 9, 17 }

function Game.icon(x, y, w, h)
  local c = math.floor(math.min(w, h * 1.4) / 7.5)
  local ox = x + (w - 5 * c) / 2
  local oy = y + (h - 5 * c) / 2
  local center = CROSSES[math.floor(Ui.time / 0.7) % #CROSSES + 1]
  local cx, cy = (center - 1) % 5, math.floor((center - 1) / 5)
  for i = 0, 24 do
    local gx, gy = i % 5, math.floor(i / 5)
    local lit = math.abs(gx - cx) + math.abs(gy - cy) <= 1
    love.graphics.setColor(lit and Ui.C.accent or Ui.C.line)
    love.graphics.rectangle("fill", ox + gx * c + 1, oy + gy * c + 1, c - 2, c - 2, 2)
  end
end

return Game
