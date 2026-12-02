-- =========================================================
-- games/invaders/init.lua – la "scheda" di Invaders
-- Difendi la base: un cannone, quattro protezioni che si
-- sbriciolano, e ondate di alieni che marciano sempre più svelti.
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.invaders.registry")
local Scores       = require("games.invaders.scores")
local Sprites      = require("games.invaders.sprites")
local S            = require("games.invaders.settings")

local Game = {
  id    = "invaders",
  title = "INVADERS",
  info  = "DEFEND · 1P",
  category = "arcade",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Shoot every invader before they land.",
      "Hide behind the bunkers. 3 lives.",
    },
    { "KEYS",
      "←/→ or A/D move · SPACE or ↑ fire",
      "P pause · ESC menu",
    },
    { "MOUSE",
      "The cannon follows the pointer",
      "Click to fire",
    },
    { "TOUCH",
      "The cannon follows your finger",
      "and fires by itself",
    },
    { "SCORE",
      "Invaders 10 to 30 · UFO up to 300",
      "Extra life at 1500 points",
    },
  },
}

function Game.load()
  Registry.menu = require("games.invaders.states.menu")
  Registry.play = require("games.invaders.states.play")
  Scores.load()

  -- Suoni (prefisso i_):
  --   i_step1..4  la marcia: quattro note basse, una per passo, che
  --               accelerano insieme agli alieni
  --   i_shot      il cannone;  i_alien  alieno colpito;  i_bunker  protezione
  --   i_ufo_on    la nave passa;  i_ufo  nave colpita (arpeggio)
  --   i_hit       cannone colpito;  i_extra  vita in più;  i_clear  ondata finita
  for k, f in ipairs(S.MARCH) do
    Sfx.define("i_step" .. k, Sfx.pluck(f, 0.09, Sfx.square, 0.9), f, "square")
  end
  Sfx.define("i_shot",   Sfx.pluck(1568, 0.05, Sfx.square, 0.0), 1568, "square")
  Sfx.define("i_alien",  Sfx.pluck(330, 0.12, Sfx.tri, 0.6),     330, "tri")
  Sfx.define("i_bunker", Sfx.click(0.03),                         1800, "noise")
  Sfx.define("i_cancel", Sfx.pluck(988, 0.04, Sfx.sine, 0.2),     988, "sine")
  Sfx.define("i_ufo_on", Sfx.arp({ 659, 784, 659, 784 }, 0.05, Sfx.sine), 784, "sine")
  Sfx.define("i_ufo",    Sfx.arp({ 784, 988, 1175, 1568 }, 0.05, Sfx.tri), 1175, "tri")
  Sfx.define("i_hit",    Sfx.pluck(82, 0.6, Sfx.square, 1.6),     82, "square")
  Sfx.define("i_extra",  Sfx.bell(1047, 0.6),                      1047, "fm")
  Sfx.define("i_clear",  Sfx.arp({ 523, 659, 784, 1047, 1319 }, 0.06, Sfx.tri), 1047, "tri")
end

-- opts dai test: { demo = true } | { screen = "play" | "pause" | "gameover" | "clear" }
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif opts.screen == "play" or opts.screen == "pause" or opts.screen == "gameover" or opts.screen == "clear" then
    StateManager.switch(Registry.play, { mode = "play", preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: due file di alieni che marciano, il cannone che spara
-- ---------------------------------------------------------
function Game.icon(x, y, w, h)
  local px = math.max(1, math.floor(math.min(w, h) / 40))
  local cell = 11 * px
  local cols = 4
  local t = Ui.time
  local frame = math.floor(t / 0.5) % 2 + 1
  local shift = (math.floor(t / 0.5) % 4 < 2) and 0 or px * 2
  local ox = x + (w - (cols - 1) * cell - 8 * px) / 2 - px + shift
  local oy = y + h * 0.2
  for r = 1, 2 do
    for c = 1, cols do
      local kind = r == 1 and 3 or 1
      Sprites.draw(Sprites.ALIENS[kind][frame], ox + (c - 1) * cell, oy + (r - 1) * 9 * px, Ui.C.ink, px)
    end
  end
  local cx = x + w / 2 - 4.5 * px
  local cy = y + h * 0.8
  Sprites.draw(Sprites.PLAYER, cx, cy, Ui.C.ink, px)
  local k = (t % 1)
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", cx + 4 * px, cy - px * 4 - k * h * 0.35, px, px * 3)
end

return Game
