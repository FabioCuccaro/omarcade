-- =========================================================
-- games/freecell/init.lua – la "scheda" di FreeCell
-- Stessi campi di ogni gioco (vedi games/pong/init.lua). Le carte
-- e i suoni sono quelli di Solitaire (core/cards.lua, prefisso s_).
-- Sul telefono solo in orizzontale (landscape = true negli stati).
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.freecell.registry")
local Scores       = require("games.freecell.scores")
local Cards        = require("core.cards")

local Game = {
  id    = "freecell",
  title = "FREECELL",
  info  = "CARDS · 1P",
  category = "cards",
  rules = {
    { "GOAL",
      "Move all 52 cards to the four",
      "foundations, by suit, from A to K.",
    },
    { "MOVES",
      "Columns: build down, alternating colour.",
      "A free cell holds any one card.",
      "Any card can go to an empty column.",
      "Runs move together if there is room:",
      "(free cells + 1) x 2 per empty column.",
      "Safe cards go home by themselves.",
    },
    { "KEYS",
      "←/→ pile · ↑/↓ how many cards",
      "ENTER take / drop · F best place",
      "C to a free cell · Z undo · H hint",
    },
    { "MOUSE",
      "Drag cards · double click: best place",
      "Right click: foundation",
    },
    { "TOUCH",
      "Drag · double tap = best place",
      "Long press = foundation",
    },
  },
}

function Game.load()
  Registry.menu = require("games.freecell.states.menu")
  Registry.play = require("games.freecell.states.play")
  Scores.load()
  -- stessi suoni del solitario (se Solitaire non è caricato, li definisce qui)
  Sfx.define("s_pick",  Sfx.pluck(880, 0.04, Sfx.sine, 0.3),   880, "sine")
  Sfx.define("s_place", Sfx.pluck(220, 0.09, Sfx.tri, 0.6),    220, "tri")
  Sfx.define("s_flip",  Sfx.click(0.05),                      1200, "noise")
  Sfx.define("s_found", Sfx.bell(523, 0.3),                    523, "fm")
  Sfx.define("s_bad",   Sfx.pluck(110, 0.12, Sfx.square, 0.2), 110, "square")
  Sfx.define("s_undo",  Sfx.arp({ 659, 440 }, 0.05, Sfx.sine), 440, "sine")
  Sfx.define("s_hint",  Sfx.arp({ 1047, 1319 }, 0.05, Sfx.sine), 1319, "sine")
  Sfx.define("s_win",   Sfx.arp({ 523, 659, 784, 1047, 1319, 1568 }, 0.07, Sfx.tri), 1047, "tri")
end

-- opts dai test: { demo = true } | { screen = "play" | "pause" | "won" }
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif opts.screen == "play" or opts.screen == "pause" or opts.screen == "won" then
    StateManager.switch(Registry.play, { mode = "play", preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- Icona: quattro carte in fila (le celle), una sale ogni tanto
local ICON = { { r = 1, s = 3 }, { r = 13, s = 1 }, { r = 7, s = 4 }, { r = 12, s = 2 } }

function Game.icon(x, y, w, h)
  local ch = math.min(h - 10, w * 0.42)
  local cw = math.floor(ch * 60 / 86)
  local gap = math.max(2, math.floor(cw * 0.18))
  local x0 = x + (w - 4 * cw - 3 * gap) / 2
  local up = math.floor(Ui.time / 0.8) % 4 + 1
  for i, c in ipairs(ICON) do
    local dy = (i == up) and -4 or 0
    Cards.face(c, x0 + (i - 1) * (cw + gap), y + (h - ch) / 2 + 2 + dy, cw, ch)
  end
end

return Game
