-- =========================================================
-- games/chesspuzzles/init.lua – la "scheda" di Chess Puzzles
-- Problemi di scacchi: matto in 1, 2 o 3 mosse da una posizione
-- data. Le regole stanno in core/chess.lua (riusabili per la
-- partita a scacchi che verrà), i pezzi in core/chesspieces.lua.
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local BoardView    = require("core.boardview")
local Pieces       = require("core.chesspieces")
local Registry     = require("games.chesspuzzles.registry")
local Scores       = require("games.chesspuzzles.scores")

local Game = {
  id    = "chesspuzzles",
  title = "CHESS PUZZLES",
  info  = "MATE IN 1-2-3 · 1P",
  category = "logic",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Find the checkmate: mate in 1, 2 or 3.",
      "Every move you play must force it.",
    },
    { "MOVES",
      "Right move: the opponent answers.",
      "Wrong move: the piece goes back.",
    },
    { "KEYS",
      "Arrows move · ENTER pick / move",
      "BKSP cancel · H hint · N next puzzle",
      "P pause · ESC menu",
    },
    { "TOUCH",
      "Tap a piece, then tap a square",
      "Buttons: HINT, SOLUTION, RETRY, NEXT",
    },
    { "SCORE",
      "Solved alone: {accent} tile in the menu.",
      "With a hint or the solution: it shows.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.chesspuzzles.states.menu")
  Registry.play = require("games.chesspuzzles.states.play")
  Scores.load()

  -- Suoni (prefisso cp_): legno sul legno, e una campana per il matto
  Sfx.define("cp_pick",   Sfx.pluck(880, 0.04, Sfx.tri, 0.3),     880, "tri")
  Sfx.define("cp_move",   Sfx.pluck(220, 0.08, Sfx.sine, 0.8),    220, "sine")
  Sfx.define("cp_take",   Sfx.pluck(330, 0.10, Sfx.square, 0.9),  330, "square")
  Sfx.define("cp_check",  Sfx.pluck(659, 0.12, Sfx.tri, 0.4),     659, "tri")
  Sfx.define("cp_wrong",  Sfx.pluck(98, 0.22, Sfx.square, 1.0),   98, "square")
  Sfx.define("cp_hint",   Sfx.bell(784, 0.4),                     784, "fm")
  Sfx.define("cp_mate",   Sfx.arp({ 523, 659, 784, 1047, 1319 }, 0.08, Sfx.tri), 1047, "tri")
end

-- opts dai test: { demo = true } | { screen = "play" | "pause" | "solved" | "hint", puzzle = n }
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif opts.screen == "play" or opts.screen == "pause" or opts.screen == "solved" or opts.screen == "hint" then
    StateManager.switch(Registry.play, { mode = "play", index = 17, preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: un angolo di scacchiera 4x4. La torre bianca scivola
-- sull'ultima riga, il re nero si accende di arancione: matto.
-- ---------------------------------------------------------
local CYCLE = 2.4

function Game.icon(x, y, w, h)
  local n = 4
  local cell = math.floor(math.min(w - 8, h - 8) / n)
  local view = BoardView.new(n, n, cell, x + (w - cell * n) / 2, y + (h - cell * n) / 2)
  view:drawSquares(true, function(i)
    local c, r = (i - 1) % n, math.floor((i - 1) / n)
    return (c + r) % 2 == 1
  end)
  local t = Ui.time % CYCLE
  local k = math.max(0, math.min(1, (t - 0.5) / 0.45))
  local e = k * k * (3 - 2 * k)
  local mate = t > 1.0 and t < 2.1
  if mate then view:fill(4, Ui.C.accent, 0.35 + 0.25 * math.sin(Ui.time * 10)) end
  -- pedoni neri davanti al re (casella 7 e 8), il re in 4
  for _, i in ipairs({ 7, 8 }) do
    local cx, cy = view:center(i)
    Pieces.draw("p", cx, cy, cell)
  end
  local kx, ky = view:center(4)
  Pieces.draw("k", kx, ky, cell)
  -- la torre da 13 (in basso a sinistra) a 1 (in alto a sinistra)
  local fx, fy = view:center(13)
  local tx, ty = view:center(1)
  if t >= 2.1 then e = 0 end
  Pieces.draw("R", fx + (tx - fx) * e, fy + (ty - fy) * e, cell)
  local wx, wy = view:center(16)
  Pieces.draw("K", wx, wy, cell)
end

return Game
