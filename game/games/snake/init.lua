-- =========================================================
-- games/snake/init.lua – la "scheda" di Snake
-- Stessi campi di ogni gioco (vedi games/pong/init.lua):
--   id, title, info, load(), start(opts), icon(x, y, w, h)
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.snake.registry")
local Scores       = require("games.snake.scores")

local Game = {
  id    = "snake",
  title = "SNAKE",
  info  = "EAT · GROW · 1P",
  category = "arcade",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Eat the {accent} food to grow.",
      "Don't bite yourself.",
      "WALLS: the edges kill. WRAP: you pass",
      "through and come out on the other side.",
    },
    { "KEYS",
      "Arrows turn · P pause · R new game",
      "ESC menu",
    },
    { "TOUCH",
      "Swipe to turn · PAUSE in the top bar",
    },
    { "SCORE",
      "Food = 10 x level. Faster every 5 food.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.snake.states.menu")
  Registry.play = require("games.snake.states.play")
  Scores.load()

  -- Suoni: "eat" è una nota che play.lua suona sempre più alta a
  -- ogni cibo (scala pentatonica, vedi noteFor); "level" un arpeggio
  -- quando il serpente accelera; "crash" un colpo basso e sporco.
  Sfx.define("eat",    Sfx.pluck(392, 0.12, Sfx.tri, 0.5),          392, "tri")
  Sfx.define("level",  Sfx.arp({ 523, 784, 1047, 1568 }, 0.05, Sfx.sine), 1047, "sine")
  Sfx.define("crash",  Sfx.pluck(82, 0.45, Sfx.square, 2.0),         82, "square")
  Sfx.define("turn",   Sfx.pluck(1760, 0.02, Sfx.sine, 0.0),       1760, "sine")
  Sfx.define("record", Sfx.bell(784, 0.8),                          784, "fm")
end

-- ---------------------------------------------------------
-- opts dai test automatici:
--   { demo = true } | { screen = "play" | "pause" | "gameover" }
-- ---------------------------------------------------------
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif opts.screen == "play" or opts.screen == "pause" or opts.screen == "gameover" then
    StateManager.switch(Registry.play, { mode = "walls", preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: un mini display 10x6 a punti; un serpente di 5 punti
-- gira lungo il bordo e il cibo arancione lampeggia al centro.
-- ---------------------------------------------------------
local ICON_COLS, ICON_ROWS = 10, 6
local PATH = {}
do
  -- il giro del rettangolo interno (x 1..8, y 1..4), in senso orario
  for x = 1, 8 do PATH[#PATH + 1] = { x, 1 } end
  for y = 2, 4 do PATH[#PATH + 1] = { 8, y } end
  for x = 7, 1, -1 do PATH[#PATH + 1] = { x, 4 } end
  for y = 3, 2, -1 do PATH[#PATH + 1] = { 1, y } end
end

function Game.icon(x, y, w, h)
  local p = math.floor(math.min((w - 8) / ICON_COLS, (h - 8) / ICON_ROWS))
  local gx = x + (w - ICON_COLS * p) / 2
  local gy = y + (h - ICON_ROWS * p) / 2
  local d = math.max(2, math.floor(p * 0.8))

  -- punti spenti
  love.graphics.setColor(Ui.C.line)
  for cy = 0, ICON_ROWS - 1 do
    for cx = 0, ICON_COLS - 1 do
      love.graphics.rectangle("fill", gx + cx * p + (p - 2) / 2, gy + cy * p + (p - 2) / 2, 2, 2)
    end
  end

  -- cibo
  if Ui.time % 0.8 < 0.55 then
    love.graphics.setColor(Ui.C.accent)
    love.graphics.rectangle("fill", gx + 4 * p + (p - d) / 2, gy + 2 * p + (p - d) / 2, d, d, 1)
  end

  -- serpente: la testa avanza di una casella ogni 0,12 s
  local head = math.floor(Ui.time / 0.12)
  for i = 0, 4 do
    local c = PATH[(head - i) % #PATH + 1]
    love.graphics.setColor(i == 0 and Ui.C.ink or Ui.alpha(Ui.C.ink, 0.85 - i * 0.1))
    love.graphics.rectangle("fill", gx + c[1] * p + (p - d) / 2, gy + c[2] * p + (p - d) / 2, d, d, 1)
  end
end

return Game
