-- =========================================================
-- games/mill/init.lua – la "scheda" di Mill (il Mulino,
-- Nine Men's Morris). Stessi campi di ogni gioco (vedi
-- games/pong/init.lua): id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.mill.registry")
local Scores       = require("games.mill.scores")
local Discs        = require("games.reversi.discs")

local Game = {
  id    = "mill",
  title = "MILL",
  info  = "3 IN A ROW · 1-2P",
  category = "board",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Leave your opponent with only two men,",
      "or with no legal move. You are DARK.",
    },
    { "PLAY",
      "1. PLACE: put your 9 men on empty points,",
      "one per turn.",
      "2. MOVE: slide a man along a line to a",
      "free neighbour point.",
      "3. FLY: down to 3 men, jump anywhere.",
    },
    { "MILLS",
      "Three of your men in a line = a MILL:",
      "take one enemy man. Men inside a mill",
      "are safe unless all of them are.",
      string.format("%d moves without a mill: draw.", require("games.mill.settings").DRAW_PLIES),
    },
    { "KEYS",
      "Arrows move · ENTER place / pick / take",
      "TAB next useful point · P pause",
    },
    { "TOUCH",
      "Tap a point to place, tap a man and then",
      "where it goes, tap a lit man to take it",
    },
  },
}

function Game.load()
  Registry.menu = require("games.mill.states.menu")
  Registry.play = require("games.mill.states.play")
  Scores.load()

  -- Suoni (prefisso "m_": i nomi di Sfx sono comuni a tutti i giochi)
  --   m_placeD / m_placeL  una pedina posata: nota bassa, diversa per lato
  --   m_slide              una pedina che scivola o vola
  --   m_mill               tre in fila: campana
  --   m_take               una pedina tolta: due note che scendono
  --   m_nope               punto non valido
  --   m_draw               patta
  Sfx.define("m_placeD", Sfx.pluck(196, 0.12, Sfx.sine, 0.8),   196, "sine")
  Sfx.define("m_placeL", Sfx.pluck(262, 0.12, Sfx.tri, 0.6),    262, "tri")
  Sfx.define("m_slide",  Sfx.pluck(392, 0.07, Sfx.tri, 0.4),    392, "tri")
  Sfx.define("m_mill",   Sfx.bell(988, 0.6),                    988, "fm")
  Sfx.define("m_take",   Sfx.pluck(147, 0.18, Sfx.square, 0.2), 147, "square")
  Sfx.define("m_nope",   Sfx.pluck(110, 0.08, Sfx.square, 0.0), 110, "square")
  Sfx.define("m_draw",   Sfx.bell(262, 0.6),                    262, "fm")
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
-- Icona: il tavoliere in piccolo. Due pedine scure sono già in
-- fila sul lato alto; la terza scivola al suo posto, il mulino si
-- accende in arancio e una pedina chiara sparisce; poi si ricomincia.
-- ---------------------------------------------------------
local CYCLE = 3.0

function Game.icon(x, y, w, h)
  local size = math.floor(math.min(w, h) - 12)
  local step = size / 6
  local ox, oy = x + (w - size) / 2, y + (h - size) / 2
  local function at(c, r) return ox + c * step, oy + r * step end
  local t = Ui.time % CYCLE

  love.graphics.setColor(Ui.C.square)
  love.graphics.setLineWidth(2)
  for r = 0, 2 do
    local a, b = at(r, r)
    local s = (6 - 2 * r) * step
    love.graphics.rectangle("line", a, b, s, s)
  end
  local function seg(c1, r1, c2, r2)
    local ax, ay = at(c1, r1); local bx, by = at(c2, r2)
    love.graphics.line(ax, ay, bx, by)
  end
  seg(3, 0, 3, 2); seg(3, 4, 3, 6); seg(0, 3, 2, 3); seg(4, 3, 6, 3)

  local rr = step * 0.42
  local slide = math.max(0, math.min(1, (t - 0.5) / 0.4))
  local mill = t >= 0.9 and t < 2.6
  if mill then
    love.graphics.setColor(Ui.C.accent)
    love.graphics.setLineWidth(3)
    seg(0, 0, 6, 0)
  end
  love.graphics.setLineWidth(1)

  local function piece(side, c, r, a)
    local px, py = at(c, r)
    Discs.draw(side, px, py, rr, a or 1)
  end
  piece(1, 0, 0); piece(1, 3, 0)
  -- la terza scende dall'angolo del quadrato medio (5,1) a (6,0)
  local sx, sy = at(5, 1); local tx, ty = at(6, 0)
  Discs.draw(1, sx + (tx - sx) * slide, sy + (ty - sy) * slide, rr, 1)
  piece(1, 2, 4)
  piece(-1, 6, 3); piece(-1, 4, 4); piece(-1, 1, 5)
  local fade = t < 1.3 and 1 or (t < 1.7 and 1 - (t - 1.3) / 0.4 or (t >= 2.6 and 1 or 0))
  if fade > 0 then piece(-1, 3, 6, fade) end
end

return Game
