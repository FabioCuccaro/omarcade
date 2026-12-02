-- =========================================================
-- games/reversi/init.lua – la "scheda" di Reversi (Othello)
-- Stessi campi di ogni gioco (vedi games/pong/init.lua):
--   id, title, info, load(), start(opts), icon(x, y, w, h)
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local BoardView    = require("core.boardview")
local Registry     = require("games.reversi.registry")
local Scores       = require("games.reversi.scores")
local Discs        = require("games.reversi.discs")

local Game = {
  id    = "reversi",
  title = "REVERSI",
  info  = "FLIP · 1-2P",
  category = "board",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Have more discs than your opponent",
      "when no one can move. You are DARK.",
    },
    { "MOVES",
      "Place a disc so it closes a line of",
      "enemy discs: they all flip to your colour.",
      "Grey dots show legal moves.",
      "No legal move: you PASS.",
    },
    { "KEYS",
      "Arrows move · ENTER place",
      "TAB next legal move · P pause",
    },
    { "TOUCH",
      "Tap a dot to preview, tap again to place",
    },
  },
}

function Game.load()
  Registry.menu = require("games.reversi.states.menu")
  Registry.play = require("games.reversi.states.play")
  Scores.load()

  -- Suoni (prefisso "r_": i nomi di Sfx sono comuni a tutti i giochi)
  --   r_placeD / r_placeL  il disco si appoggia: una nota bassa, diversa per lato
  --   r_flip               ogni disco che si gira: un tic (il gioco alza il
  --                        pitch a ogni disco, l'onda "sale")
  --   r_pass               chi non ha mosse passa: due note che scendono
  --   r_nope               casella non valida
  --   r_corner             un angolo preso: campana
  --   r_draw               patta
  Sfx.define("r_placeD", Sfx.pluck(196, 0.12, Sfx.sine, 0.8),   196, "sine")
  Sfx.define("r_placeL", Sfx.pluck(262, 0.12, Sfx.tri, 0.6),    262, "tri")
  Sfx.define("r_flip",   Sfx.pluck(784, 0.04, Sfx.tri, 0.3),    784, "tri")
  Sfx.define("r_pass",   Sfx.pluck(147, 0.20, Sfx.square, 0.2), 147, "square")
  Sfx.define("r_nope",   Sfx.pluck(110, 0.08, Sfx.square, 0.0), 110, "square")
  Sfx.define("r_corner", Sfx.bell(1175, 0.7),                  1175, "fm")
  Sfx.define("r_draw",   Sfx.bell(262, 0.6),                    262, "fm")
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
    StateManager.switch(Registry.play, { mode = "cpu", level = 2, preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: una scacchiera 4x4. Una fila "chiaro chiaro" sta tra due
-- caselle; un disco scuro si appoggia in fondo e i due chiari si
-- girano uno dopo l'altro; poi si ricomincia.
-- ---------------------------------------------------------
local CYCLE = 2.6

function Game.icon(x, y, w, h)
  local n = 4
  local cell = math.floor(math.min(w - 8, h - 8) / n)
  local view = BoardView.new(n, n, cell, x + (w - cell * n) / 2, y + (h - cell * n) / 2)
  view:drawSquares(false)
  local r = cell * 0.36
  local t = Ui.time % CYCLE

  -- Fissi: due dischi in diagonale per fare "scena"
  local function at(i, side, sx) local cx, cy = view:center(i); Discs.draw(side, cx, cy, r, 1, sx) end
  at(6, -1); at(11, 1)

  -- La fila: 13 scuro (fisso), 14 e 15 chiari, il nuovo in 16
  at(13, 1)
  local placed = t >= 0.5 and t < 2.2
  if placed then at(16, 1) elseif t < 0.5 then view:dot(16, Ui.C.accent, cell * 0.1) end
  for k, i in ipairs({ 15, 14 }) do
    local p = math.max(0, math.min(1, (t - 0.6 - (k - 1) * 0.2) / 0.3))
    if t >= 2.2 then p = 0 end
    at(i, p < 0.5 and -1 or 1, math.abs(math.cos(p * math.pi)))
  end
end

return Game
