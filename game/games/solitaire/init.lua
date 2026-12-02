-- =========================================================
-- games/solitaire/init.lua – la "scheda" del solitario (Klondike)
-- Stessi campi di ogni gioco (vedi games/pong/init.lua):
--   id, title, info, load(), start(opts), icon(x, y, w, h)
-- Sul telefono il solitario gioca solo in orizzontale: i suoi stati
-- hanno landscape = true (main.lua gira il telefono di lato).
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.solitaire.registry")
local Scores       = require("games.solitaire.scores")
local Cards        = require("games.solitaire.cards")

local Game = {
  id    = "solitaire",
  title = "SOLITAIRE",
  info  = "CARDS · 1P",
  category = "cards",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Move all 52 cards to the four",
      "foundations, by suit, from A to K.",
    },
    { "MOVES",
      "Tableau: build down, alternating colour.",
      "Only a K goes into an empty column.",
      "DRAW 1 or DRAW 3 from the stock.",
    },
    { "KEYS",
      "←/→ pile · ↑/↓ how many cards",
      "ENTER take / drop · SPACE draw",
      "F to foundation · Z undo · H hint",
    },
    { "MOUSE",
      "Drag cards · click the stock to draw",
      "Double click or right click: foundation",
    },
    { "TOUCH",
      "Drag · double tap = best move",
      "Long press = foundation",
    },
  },
}

function Game.load()
  Registry.menu = require("games.solitaire.states.menu")
  Registry.play = require("games.solitaire.states.play")
  Scores.load()

  -- Suoni (prefisso "s_": i nomi di Sfx sono comuni a tutti i giochi)
  --   s_pick   carta presa;  s_place  carta posata
  --   s_flip   carta coperta che si gira
  --   s_draw   pesca dal mazzo;  s_recycle  il mazzo si rigira
  --   s_found  carta in fondazione: il gioco alza il pitch col valore
  --            (asso grave, re acuto), così l'auto-completamento "sale"
  --   s_bad    mossa non valida;  s_undo  annulla
  --   s_hint   suggerimento;  s_win  vittoria (arpeggio)
  Sfx.define("s_pick",    Sfx.pluck(880, 0.04, Sfx.sine, 0.3),          880, "sine")
  Sfx.define("s_place",   Sfx.pluck(220, 0.09, Sfx.tri, 0.6),           220, "tri")
  Sfx.define("s_flip",    Sfx.click(0.05),                             1200, "noise")
  Sfx.define("s_draw",    Sfx.click(0.03),                             1500, "noise")
  Sfx.define("s_recycle", Sfx.arp({ 784, 587, 392 }, 0.04, Sfx.tri),    392, "tri")
  Sfx.define("s_found",   Sfx.bell(523, 0.3),                           523, "fm")
  Sfx.define("s_bad",     Sfx.pluck(110, 0.12, Sfx.square, 0.2),        110, "square")
  Sfx.define("s_undo",    Sfx.arp({ 659, 440 }, 0.05, Sfx.sine),        440, "sine")
  Sfx.define("s_hint",    Sfx.arp({ 1047, 1319 }, 0.05, Sfx.sine),     1319, "sine")
  Sfx.define("s_win",     Sfx.arp({ 523, 659, 784, 1047, 1319, 1568 }, 0.07, Sfx.tri), 1047, "tri")
end

-- ---------------------------------------------------------
-- opts dai test automatici:
--   { demo = true } | { screen = "play" | "pause" | "won" | "stuck" }
-- ---------------------------------------------------------
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif opts.screen == "play" or opts.screen == "pause" or opts.screen == "won" or opts.screen == "stuck" then
    StateManager.switch(Registry.play, { mode = "play", preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: tre carte a ventaglio; ogni tanto quella davanti si
-- gira e mostra il dorso.
-- ---------------------------------------------------------
local ICON_CARDS = { { r = 13, s = 3 }, { r = 12, s = 1 }, { r = 1, s = 2 } }

function Game.icon(x, y, w, h)
  local ch = math.min(h - 6, w * 0.6)
  local cw = ch * 64 / 94
  local cx, cy = x + w / 2, y + h / 2 + 2
  local t = Ui.time % 3
  for i, c in ipairs(ICON_CARDS) do
    love.graphics.push()
    love.graphics.translate(cx + (i - 2) * cw * 0.42, cy)
    love.graphics.rotate((i - 2) * 0.2)
    if i == 3 and t > 2.2 then
      Cards.back(-cw / 2, -ch / 2, cw, ch)
    else
      Cards.face(c, -cw / 2, -ch / 2, cw, ch)
    end
    love.graphics.pop()
  end
end

return Game
