-- =========================================================
-- games/haunt/init.lua – la "scheda" di Haunt
-- Una casa infestata: raccogli le scintille nel labirinto, evita
-- quattro fantasmi con quattro caratteri, spaventali con le batterie.
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.haunt.registry")
local Scores       = require("games.haunt.scores")
local Sprites      = require("games.haunt.sprites")

local Game = {
  id    = "haunt",
  title = "HAUNT",
  info  = "ESCAPE · 1P",
  category = "arcade",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Collect every spark in the house.",
      "Don't let the ghosts touch you. 3 lives.",
    },
    { "GHOSTS",
      "HUNTER follows you",
      "SLY cuts you off",
      "TWIN comes from the other side",
      "GUARD watches the batteries",
    },
    { "BATTERY",
      "Your light gets strong: for a while",
      "ghosts are scared and you catch them",
    },
    { "KEYS",
      "Arrows or WASD turn, even in advance",
      "P pause · ESC menu",
    },
    { "TOUCH",
      "Swipe to turn, without lifting",
    },
    { "SCORE",
      "Spark 10 · battery 50 · gem 100 and up",
      "Ghosts 100, 200, 400, 800",
      "Extra life at 5000 points",
    },
  },
}

function Game.load()
  Registry.menu = require("games.haunt.states.menu")
  Registry.play = require("games.haunt.states.play")
  Scores.load()

  -- Suoni (prefisso hn_):
  --   hn_spark1/2  scintille: due note che si alternano
  --   hn_battery   batteria;  hn_calm  la paura è finita
  --   hn_catch     fantasma preso (sale con la catena);  hn_gem_on/hn_gem  gemma
  --   hn_hit       preso tu;  hn_extra  vita in più;  hn_clear  casa finita
  Sfx.define("hn_spark1",  Sfx.pluck(523, 0.05, Sfx.tri, 0.2),                 523, "tri")
  Sfx.define("hn_spark2",  Sfx.pluck(659, 0.05, Sfx.tri, 0.2),                 659, "tri")
  Sfx.define("hn_battery", Sfx.arp({ 262, 392, 523, 784 }, 0.05, Sfx.square),  523, "square")
  Sfx.define("hn_calm",    Sfx.arp({ 392, 330, 262 }, 0.06, Sfx.sine),         330, "sine")
  Sfx.define("hn_catch",   Sfx.arp({ 440, 660, 880 }, 0.05, Sfx.tri),          660, "tri")
  Sfx.define("hn_gem_on",  Sfx.bell(988, 0.4),                                 988, "fm")
  Sfx.define("hn_gem",     Sfx.arp({ 784, 988, 1175, 1568 }, 0.05, Sfx.tri),   1175, "tri")
  Sfx.define("hn_start",   Sfx.arp({ 220, 262, 311, 262, 220 }, 0.09, Sfx.tri), 262, "tri")
  Sfx.define("hn_hit",     Sfx.pluck(196, 0.7, Sfx.square, 1.8),               196, "square")
  Sfx.define("hn_extra",   Sfx.bell(1047, 0.6),                                1047, "fm")
  Sfx.define("hn_clear",   Sfx.arp({ 440, 523, 659, 880, 1047 }, 0.07, Sfx.tri), 880, "tri")
end

-- opts dai test: { demo = true } | { screen = "play" | "power" | "pause" | "clear" | "gameover" }
local PREVIEWS = { play = true, power = true, pause = true, clear = true, gameover = true }
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif PREVIEWS[opts.screen] then
    StateManager.switch(Registry.play, { mode = "play", preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: il robot raccoglie scintille lungo un corridoio, con un
-- fantasma alle calcagna
-- ---------------------------------------------------------
function Game.icon(x, y, w, h)
  local u = math.min(w, h * 1.5) / 60
  local cx, cy = x + w / 2, y + h / 2
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("fill", cx - 30 * u, cy - 15 * u, 60 * u, 4 * u, 2 * u)
  love.graphics.rectangle("fill", cx - 30 * u, cy + 11 * u, 60 * u, 4 * u, 2 * u)
  local step = (Ui.time * 12) % 10
  love.graphics.setColor(Ui.C.ink)
  for i = 0, 2 do
    local sx = 10 + i * 10 - step
    if sx > 4 then love.graphics.rectangle("fill", cx + (sx - 1) * u, cy - u, 2.5 * u, 2.5 * u) end
  end
  Sprites.robot(cx, cy, 14 * u, "right")
  Sprites.ghost("hunter", cx - 20 * u, cy, 1.4 * u, "right")
end

return Game
