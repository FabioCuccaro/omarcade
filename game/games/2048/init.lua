-- =========================================================
-- games/2048/init.lua – la "scheda" di 2048
-- Stessi campi di ogni gioco (vedi games/pong/init.lua):
--   id, title, info, load(), start(opts), icon(x, y, w, h)
--
-- Nota: la cartella si chiama "2048", quindi il modulo è
-- require("games.2048"). In Lua un nome di modulo può iniziare
-- con una cifra (è solo il nome di un file), una variabile no.
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.2048.registry")
local Scores       = require("games.2048.scores")
local Tiles        = require("games.2048.tiles")

local Game = {
  id    = "2048",
  title = "2048",
  info  = "MERGE · 1P",
  category = "logic",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Slide the tiles: two equal tiles merge",
      "into one. Reach the 2048 tile.",
    },
    { "KEYS",
      "Arrows slide all tiles · U undo",
      "R new game · ESC menu",
    },
    { "TOUCH",
      "Swipe to slide · UNDO in the top bar",
    },
    { "SCORE",
      "Each merge adds the new tile value.",
      "Game over when no tile can move.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.2048.states.menu")
  Registry.play = require("games.2048.states.play")
  Scores.load()

  -- Suoni: "merge" è la nota della fusione. play.lua la suona più
  -- alta quando il valore cresce (scala pentatonica, vedi noteFor),
  -- così il 1024 "canta" più acuto del 4.
  Sfx.define("merge",  Sfx.pluck(262, 0.16, Sfx.tri, 0.3),   262, "tri")
  Sfx.define("spawn",  Sfx.pluck(1568, 0.03, Sfx.sine, 0.0), 1568, "sine")
  Sfx.define("undo",   Sfx.pluck(330, 0.12, Sfx.sine, -0.4),  330, "sine")
  Sfx.define("goal",   Sfx.bell(1047, 1.0),                  1047, "fm")
  Sfx.define("record", Sfx.bell(784, 0.8),                    784, "fm")
  Sfx.define("nope",   Sfx.pluck(110, 0.08, Sfx.square, 0.0), 110, "square")
end

-- ---------------------------------------------------------
-- opts dai test automatici:
--   { demo = true } | { screen = "play" | "gameover" }
-- ---------------------------------------------------------
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif opts.screen == "play" or opts.screen == "gameover" then
    StateManager.switch(Registry.play, { mode = "play", preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: una mini griglia 3x3; la tessera arancione al centro
-- raddoppia ogni secondo (2, 4, 8 ... 2048) e poi ricomincia.
-- ---------------------------------------------------------
local ICON = { 2, 4, 0,
               8, 0, 2,
               0, 16, 4 }

function Game.icon(x, y, w, h)
  local gap = 4
  local s = math.floor((math.min(w, h) - 2 * gap - 8) / 3)
  local gx, gy = x + (w - 3 * s - 2 * gap) / 2, y + (h - 3 * s - 2 * gap) / 2

  local step = math.floor(Ui.time) % 11 + 1      -- da 1 a 11
  local pop = 1 + 0.12 * math.max(0, 1 - (Ui.time % 1) / 0.15)

  for i = 1, 9 do
    local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
    local cx, cy = gx + col * (s + gap), gy + row * (s + gap)
    Tiles.empty(cx, cy, s)
    if i == 5 then
      Tiles.tile(cx, cy, s, 2 ^ step, pop)
    elseif ICON[i] > 0 then
      Tiles.tile(cx, cy, s, ICON[i])
    end
  end
end

return Game
