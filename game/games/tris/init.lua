-- =========================================================
-- games/tris/init.lua – la "scheda" del Tris per la piattaforma
-- Stessi campi di ogni gioco (vedi games/pong/init.lua):
--   id, title, info, load(), start(opts), icon(x, y, w, h)
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.tris.registry")
local Marks        = require("games.tris.marks")

local Game = {
  id    = "tris",
  title = "TIC TAC TOE",
  info  = "3 IN A ROW · 1-2P",
  category = "logic",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Get three marks in a row, column",
      "or diagonal before your opponent.",
      "Win 3 of 5 rounds to win the match.",
    },
    { "KEYS",
      "Arrows move · ENTER marks the cell",
      "1-9 mark a cell directly · ESC menu",
    },
    { "TOUCH",
      "Tap a cell to place your mark",
    },
    { "MODES",
      "VS CPU at three levels, or two players",
      "on the same screen. Who starts alternates.",
    },
  },
}

function Game.load()
  Registry.menu     = require("games.tris.states.menu")
  Registry.play     = require("games.tris.states.play")
  Registry.gameover = require("games.tris.states.gameover")

  -- Suoni del Tris: la X è un "pluck" a triangolo, la O una nota
  -- più bassa e morbida. Così si riconosce chi ha mosso a occhi chiusi.
  Sfx.define("markX", Sfx.pluck(587, 0.12, Sfx.tri, 0.5),  587, "tri")
  Sfx.define("markO", Sfx.pluck(440, 0.14, Sfx.sine, 0.4), 440, "sine")
  Sfx.define("line",  Sfx.arp({659, 784, 1047}, 0.07, Sfx.tri), 1047, "tri")
  Sfx.define("draw",  Sfx.bell(262, 0.5),                  262, "fm")
  Sfx.define("nope",  Sfx.pluck(110, 0.08, Sfx.square, 0.0), 110, "square")
end

-- ---------------------------------------------------------
-- opts dai test automatici: { demo = true } | { screen = "play" | "gameover" }
-- ---------------------------------------------------------
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo", level = 2 })
  elseif opts.screen == "play" then
    StateManager.switch(Registry.play, { mode = "cpu", level = 2, preview = true })
  elseif opts.screen == "gameover" then
    StateManager.switch(Registry.gameover, { mode = "cpu", level = 2, winsX = 3, winsO = 1, draws = 1 })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: mini griglia con qualche segno; la O arancione "si scrive"
-- di continuo, come se qualcuno stesse giocando.
-- ---------------------------------------------------------
function Game.icon(x, y, w, h)
  local cell = math.min(w, h) / 3.4
  local gx, gy = x + (w - cell * 3) / 2, y + (h - cell * 3) / 2

  love.graphics.setColor(Ui.C.mid)
  love.graphics.setLineWidth(2)
  for i = 1, 2 do
    love.graphics.line(gx + i * cell, gy + 3, gx + i * cell, gy + cell * 3 - 3)
    love.graphics.line(gx + 3, gy + i * cell, gx + cell * 3 - 3, gy + i * cell)
  end
  love.graphics.setLineWidth(1)

  local function center(i)
    local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
    return gx + (col + 0.5) * cell, gy + (row + 0.5) * cell
  end
  local r = cell * 0.28
  local cx, cy = center(1); Marks.x(cx, cy, r, 3, Ui.C.ink)
  cx, cy = center(5);       Marks.o(cx, cy, r, 3, Ui.C.accent)
  cx, cy = center(9);       Marks.x(cx, cy, r, 3, Ui.C.ink)
  cx, cy = center(3)
  Marks.o(cx, cy, r, 3, Ui.C.accent, math.min(1, (Ui.time % 2) * 1.2))
end

return Game
