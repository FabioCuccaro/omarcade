-- =========================================================
-- games/checkers/init.lua – la "scheda" di Checkers (la dama)
-- Stessi campi di ogni gioco (vedi games/pong/init.lua):
--   id, title, info, load(), start(opts), icon(x, y, w, h)
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.checkers.registry")
local Scores       = require("games.checkers.scores")
local Pieces       = require("games.checkers.pieces")
local BoardView    = require("core.boardview")

local Game = {
  id    = "checkers",
  title = "CHECKERS",
  info  = "JUMP · 1-2P",
  category = "board",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Take all the enemy pieces or leave",
      "them with no move. You are DARK.",
    },
    { "MOVES",
      "Pieces move one square forward on the",
      "diagonal. Jump to capture: captures",
      "are forced, and multi-jumps go on.",
      "At the far row a piece becomes a KING",
      "and moves forward and back.",
    },
    { "KEYS",
      "Arrows move · ENTER pick / move",
      "TAB next piece · BKSP cancel · P pause",
    },
    { "TOUCH",
      "Tap a piece, then tap an orange dot",
    },
    { "DRAW",
      "80 turns with no capture and no",
      "plain piece moving forward.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.checkers.states.menu")
  Registry.play = require("games.checkers.states.play")
  Scores.load()

  -- Suoni (prefisso "c_": i nomi di Sfx sono comuni a tutti i giochi)
  --   c_pick  prendi una pedina: un tic legnoso acuto
  --   c_drop  la pedina si posa: più basso (nere e bianche suonano diverse)
  --   c_jump  una presa: un colpo secco, sale di nota a ogni salto
  --   c_king  una pedina diventa dama: campana
  --   c_nope  mossa non valida
  --   c_draw  patta
  Sfx.define("c_pick",  Sfx.pluck(988, 0.05, Sfx.tri, 0.3),    988, "tri")
  Sfx.define("c_dropD", Sfx.pluck(196, 0.10, Sfx.sine, 0.8),   196, "sine")
  Sfx.define("c_dropL", Sfx.pluck(262, 0.10, Sfx.tri, 0.6),    262, "tri")
  Sfx.define("c_jump",  Sfx.pluck(523, 0.09, Sfx.square, 1.0), 523, "square")
  Sfx.define("c_king",  Sfx.bell(1047, 0.7),                  1047, "fm")
  Sfx.define("c_nope",  Sfx.pluck(110, 0.08, Sfx.square, 0.0), 110, "square")
  Sfx.define("c_draw",  Sfx.bell(262, 0.6),                    262, "fm")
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
-- Icona: un angolo di scacchiera 4x4; una pedina nera salta in
-- diagonale sopra una bianca, che svanisce, e si ricomincia.
-- ---------------------------------------------------------
local CYCLE = 2.2

function Game.icon(x, y, w, h)
  local n = 4
  local cell = math.floor(math.min(w - 8, h - 8) / n)
  local view = BoardView.new(n, n, cell, x + (w - cell * n) / 2, y + (h - cell * n) / 2)
  view:drawSquares(true, function(i)
    local c, r = (i - 1) % n, math.floor((i - 1) / n)
    return (c + r) % 2 == 1
  end)

  -- Caselle della mini scacchiera (1..16, riga per riga): la nera
  -- parte da 13 (in basso a sinistra), salta la bianca in 10 e
  -- atterra in 7; la dama bianca in 4 sta ferma.
  local t = Ui.time % CYCLE
  local k = math.max(0, math.min(1, (t - 0.6) / 0.5))   -- il salto: da 0,6 s a 1,1 s
  local e = k * k * (3 - 2 * k)
  local r = cell * 0.36
  local back = t >= 1.7                                 -- ultimo tratto: tutto torna al posto

  local kx, ky = view:center(4)
  Pieces.draw(-2, kx, ky, r)
  local wx, wy = view:center(10)
  if back or e < 1 then Pieces.draw(-1, wx, wy, r, back and 1 or 1 - e) end

  if t < 0.6 or back then view:dot(7, Ui.C.accent, cell * 0.1) end
  local fx, fy = view:center(13)
  local tx, ty = view:center(7)
  local px, py = fx + (tx - fx) * e, fy + (ty - fy) * e - math.sin(e * math.pi) * cell * 0.4
  if back then px, py = fx, fy end
  Pieces.draw(1, px, py, r, 1, (k > 0 and k < 1) and 1 or 0)
end

return Game
