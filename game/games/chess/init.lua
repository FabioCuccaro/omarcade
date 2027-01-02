-- =========================================================
-- games/chess/init.lua – la "scheda" di Chess: in due o contro il computer
-- Le mosse stanno in core/chess.lua, i pezzi in core/chesspieces.lua
-- (gli stessi di Chess Puzzles); la partita intera in logic.lua.
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local BoardView    = require("core.boardview")
local Pieces       = require("core.chesspieces")
local Registry     = require("games.chess.registry")
local Scores       = require("games.chess.scores")

local Game = {
  id    = "chess",
  title = "CHESS",
  info  = "CHECKMATE · 1-2P",
  category = "board",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Against the computer or two players.",
      "Checkmate: attack the king so it",
      "can't escape.",
    },
    { "PIECES",
      "ROOK straight · BISHOP diagonal",
      "QUEEN both · KING one step, any way",
      "KNIGHT 2 + 1, jumps over pieces",
      "PAWN one step forward (two from its",
      "start), takes on the diagonal.",
    },
    { "SPECIAL",
      "CASTLE: king two steps to a rook, if",
      "neither moved and the way is safe.",
      "EN PASSANT: take a pawn that just",
      "moved two, as if it had moved one.",
      "PROMOTION: a pawn on the last row",
      "becomes a queen, rook, bishop, knight.",
    },
    { "DRAW",
      "No legal move but no check, too few",
      "pieces to mate, same position 3 times,",
      "50 moves with no capture or pawn move,",
      "or both players agree.",
    },
    { "VIEW",
      "FIXED: White always at the bottom.",
      "TURN: the board turns every move.",
      "FACING: Black sits on the other side.",
    },
    { "KEYS",
      "Arrows move · ENTER pick / move",
      "BKSP cancel · Z undo · V view",
      "D draw · R resign · P pause",
    },
    { "TOUCH",
      "Tap a piece, then a dot, or drag it.",
      "DRAW and RESIGN ask for a second tap.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.chess.states.menu")
  Registry.play = require("games.chess.states.play")
  Scores.load()

  -- Suoni (prefisso ch_): legno sul legno, e una campana per il matto
  Sfx.define("ch_pick",  Sfx.pluck(880, 0.04, Sfx.tri, 0.3),    880, "tri")
  Sfx.define("ch_white", Sfx.pluck(247, 0.09, Sfx.sine, 0.8),   247, "sine")
  Sfx.define("ch_black", Sfx.pluck(196, 0.09, Sfx.sine, 0.8),   196, "sine")
  Sfx.define("ch_take",  Sfx.pluck(330, 0.10, Sfx.square, 0.9), 330, "square")
  Sfx.define("ch_check", Sfx.arp({ 659, 880 }, 0.06, Sfx.tri),  880, "tri")
  Sfx.define("ch_nope",  Sfx.pluck(110, 0.08, Sfx.square, 0.0), 110, "square")
  Sfx.define("ch_undo",  Sfx.pluck(392, 0.07, Sfx.tri, -0.3),   392, "tri")
  Sfx.define("ch_ask",   Sfx.bell(587, 0.3),                    587, "fm")
  Sfx.define("ch_mate",  Sfx.arp({ 392, 523, 659, 784, 1047 }, 0.08, Sfx.tri), 1047, "tri")
  Sfx.define("ch_draw",  Sfx.bell(262, 0.6),                    262, "fm")
end

-- opts dai test: { demo = true } | { screen = "play" | "check" | "promo"
-- | "pause" | "gameover" | "draw" | "facing" | "cpu" }
local PREVIEWS = { play = true, check = true, promo = true, pause = true, gameover = true, draw = true, facing = true }

function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif opts.screen == "cpu" then
    StateManager.switch(Registry.play, { mode = "cpu", level = 2, side = "b" })
  elseif PREVIEWS[opts.screen] then
    StateManager.switch(Registry.play, { mode = "2p", preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: un angolo di scacchiera 4x4. Il cavallo bianco salta a L,
-- mangia il pedone e il re nero si accende: scacco.
-- ---------------------------------------------------------
local CYCLE = 2.6

function Game.icon(x, y, w, h)
  local n = 4
  local cell = math.floor(math.min(w - 8, h - 8) / n)
  local view = BoardView.new(n, n, cell, x + (w - cell * n) / 2, y + (h - cell * n) / 2)
  view:drawSquares(true, function(i)
    local c, r = (i - 1) % n, math.floor((i - 1) / n)
    return (c + r) % 2 == 1
  end)
  local t = Ui.time % CYCLE
  local k = math.max(0, math.min(1, (t - 0.6) / 0.5))
  if t > 2.3 then k = 0 end
  local e = k * k * (3 - 2 * k)
  if k == 1 then view:fill(1, Ui.C.mark, 0.4 + 0.2 * math.sin(Ui.time * 9)) end
  local function put(p, i, alpha)
    local cx, cy = view:center(i)
    Pieces.draw(p, cx, cy, cell, alpha)
  end
  put("k", 1)
  put("r", 4)
  put("K", 16)
  if k < 1 then put("p", 7, 1 - e) end
  local fx, fy = view:center(14)
  local tx, ty = view:center(7)
  Pieces.draw("N", fx + (tx - fx) * e, fy + (ty - fy) * e - math.sin(e * math.pi) * cell * 0.35, cell, 1, math.sin(e * math.pi))
end

return Game
