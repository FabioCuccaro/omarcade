-- =========================================================
-- games/mines/init.lua – la "scheda" del Campo minato
-- Stessi campi di ogni gioco (vedi games/pong/init.lua):
--   id, title, info, load(), start(opts), icon(x, y, w, h)
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.mines.registry")
local Scores       = require("games.mines.scores")
local Tiles        = require("games.mines.tiles")

local Game = {
  id    = "mines",
  title = "MINESWEEPER",
  info  = "LOGIC · 1P",
  category = "logic",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Open every safe cell without",
      "touching a mine.",
      "A number tells how many mines touch it.",
    },
    { "KEYS",
      "Arrows move · SPACE open · F flag",
      "R new game · ESC menu",
    },
    { "MOUSE",
      "Left click opens · right click flags",
    },
    { "TOUCH",
      "Tap opens · hold flags a cell",
    },
    { "LEVELS",
      "EASY 9x9 · MEDIUM 16x16 · EXPERT 30x16",
      "The best times are saved per level.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.mines.states.menu")
  Registry.play = require("games.mines.states.play")
  Scores.load()

  -- Suoni: "dig" è il clic che scopre (più caselle apri, più sale
  -- la nota, vedi play.lua), la bandierina è una nota alta e pulita,
  -- l'esplosione un rumore lungo + una nota grave che crolla.
  Sfx.define("dig",    Sfx.pluck(392, 0.09, Sfx.tri, 0.6),     392, "tri")
  Sfx.define("flag",   Sfx.pluck(988, 0.08, Sfx.sine, 0.3),    988, "sine")
  Sfx.define("boom",   Sfx.pluck(55, 0.7, Sfx.square, 3.0),     55, "square")
  Sfx.define("noise",  Sfx.click(0.35),                        2000, "noise")
  Sfx.define("record", Sfx.bell(784, 0.8),                      784, "fm")
  Sfx.define("nope",   Sfx.pluck(110, 0.08, Sfx.square, 0.0),   110, "square")
end

-- ---------------------------------------------------------
-- opts dai test automatici:
--   { demo = true } | { screen = "play" | "gameover" | "won" }
-- ---------------------------------------------------------
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo", level = 1 })
  elseif opts.screen == "play" then
    StateManager.switch(Registry.play, { mode = "play", level = 2, preview = "play" })
  elseif opts.screen == "gameover" then
    StateManager.switch(Registry.play, { mode = "play", level = 2, preview = "lost" })
  elseif opts.screen == "won" then
    StateManager.switch(Registry.play, { mode = "play", level = 1, preview = "won" })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: un pezzetto di campo 5x4, con numeri, una bandierina
-- e una casella che si apre e si richiude di continuo.
-- ---------------------------------------------------------
local ICON = {
  "1F1  ",
  "111  ",
  "  12 ",
  "  1M ",
}

function Game.icon(x, y, w, h)
  local s = math.floor(math.min(w / 5.4, h / 4.4))
  local gx, gy = x + (w - s * 5) / 2, y + (h - s * 4) / 2
  local blink = (Ui.time % 2) < 1   -- ogni secondo cambia

  for row = 1, 4 do
    for col = 1, 5 do
      local ch = ICON[row]:sub(col, col)
      local cx, cy = gx + (col - 1) * s, gy + (row - 1) * s
      if ch == "F" then
        Tiles.closed(cx, cy, s)
        Tiles.flag(cx, cy, s)
      elseif ch == "M" then
        -- La casella "viva": chiusa, poi mostra la mina
        if blink then Tiles.closed(cx, cy, s) else Tiles.open(cx, cy, s, Ui.C.accent); Tiles.mine(cx, cy, s) end
      elseif ch == " " and (col >= 4 or row <= 2) then
        Tiles.closed(cx, cy, s)
      else
        Tiles.open(cx, cy, s)
        if tonumber(ch) then Tiles.number(tonumber(ch), cx, cy, s) end
      end
    end
  end
end

return Game
