-- =========================================================
-- games/battleship/init.lua – la "scheda" di BATTLESHIP
-- La battaglia navale contro il computer: metti le navi, poi un
-- colpo a testa. Suoni: prefisso bs_.
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.battleship.registry")
local Scores       = require("games.battleship.scores")
local Sea          = require("games.battleship.sea")
local S            = require("games.battleship.settings")

local Game = {
  id    = "battleship",
  title = "BATTLESHIP",
  info  = "SINK THE FLEET · 1P",
  category = "board",
  rules = {
    { "GOAL",
      "Sink the five enemy ships before the",
      "computer sinks yours.",
      "Ships are 5, 4, 3, 3 and 2 cells long.",
    },
    { "YOUR FLEET",
      "Place your ships first. They can touch",
      "but not overlap. SHUFFLE mixes them.",
    },
    { "BATTLE",
      "One shot each, you go first.",
      "Dot = miss, round cross = hit,",
      "square crosses = the ship is sunk.",
    },
    { "CPU",
      "It only knows the result of its shots.",
      "HARD works out where ships can still be.",
    },
    { "KEYS",
      "Arrows move · ENTER pick, drop or fire",
      "R rotate · S shuffle · SPACE start",
      "P pause · ESC menu",
    },
    { "TOUCH",
      "Drag a ship to move it, tap to rotate.",
      "Press on the sea, slide to aim, lift",
      "your finger to fire.",
    },
    { "SCORE",
      "Fewest shots in a win, for each level.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.battleship.states.menu")
  Registry.play = require("games.battleship.states.play")
  Scores.load()
  --   bs_place nave posata · bs_turn girata · bs_shuffle mescolate
  --   bs_miss acqua · bs_hit colpita · bs_sunk affondata
  --   bs_win / bs_lose fine · bs_record record
  Sfx.define("bs_place",   Sfx.pluck(294, 0.08, Sfx.tri, 0.3),            294, "tri")
  Sfx.define("bs_turn",    Sfx.pluck(440, 0.06, Sfx.tri, 0.4),            440, "tri")
  Sfx.define("bs_shuffle", Sfx.arp({ 294, 370, 440 }, 0.04, Sfx.tri),     370, "tri")
  Sfx.define("bs_miss",    Sfx.click(0.18),                               700, "noise")
  Sfx.define("bs_hit",     Sfx.pluck(147, 0.25, Sfx.square, 1.2),         147, "square")
  Sfx.define("bs_sunk",    Sfx.arp({ 294, 220, 147, 98 }, 0.08, Sfx.square), 147, "square")
  Sfx.define("bs_win",     Sfx.arp({ 392, 523, 659, 784, 1047 }, 0.08, Sfx.tri), 784, "tri")
  Sfx.define("bs_lose",    Sfx.arp({ 330, 262, 196, 131 }, 0.12, Sfx.tri), 196, "tri")
  Sfx.define("bs_record",  Sfx.bell(1047, 0.8),                          1047, "fm")
end

-- opts dai test: { demo = true } | { screen = "place" | "play" | "pause" | "gameover" | "lost" }
function Game.start(opts)
  opts = opts or {}
  local scr = opts.screen
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo", level = S.DEFAULT_LEVEL })
  elseif scr == "place" or scr == "play" or scr == "pause" or scr == "gameover" or scr == "lost" then
    StateManager.switch(Registry.play, { mode = "play", level = S.DEFAULT_LEVEL, preview = scr })
  else
    StateManager.switch(Registry.menu)
  end
end

-- Icona: un pezzetto di mare con una nave, colpita casella per casella
function Game.icon(x, y, w, h)
  local cell = math.floor(math.min((h - 8) / 3, (w - 8) / 5))
  local x0, y0 = math.floor(x + (w - 5 * cell) / 2), math.floor(y + (h - 3 * cell) / 2)
  local c = Sea.colors()
  love.graphics.setColor(c.water)
  love.graphics.rectangle("fill", x0, y0, 5 * cell, 3 * cell, 3)
  love.graphics.setColor(c.grid)
  for i = 0, 5 do love.graphics.line(x0 + i * cell, y0, x0 + i * cell, y0 + 3 * cell) end
  for i = 0, 3 do love.graphics.line(x0, y0 + i * cell, x0 + 5 * cell, y0 + i * cell) end
  Sea.ship(x0 + cell, y0 + cell, 3, false, cell)
  love.graphics.setColor(c.miss)
  love.graphics.circle("fill", x0 + cell * 0.5, y0 + cell * 0.5, cell * 0.14, 12)
  love.graphics.circle("fill", x0 + cell * 3.5, y0 + cell * 2.5, cell * 0.14, 12)
  for k = 1, math.floor(Ui.time / 0.6) % 5 do
    if k <= 3 then
      love.graphics.setColor(c.hit)
      love.graphics.circle("fill", x0 + cell * (k + 0.5), y0 + cell * 1.5, cell * 0.32, 16)
    end
  end
end

return Game
