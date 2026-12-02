-- =========================================================
-- games/simon/init.lua – la "scheda" di Simon
-- Stessi campi di ogni gioco (vedi games/pong/init.lua):
--   id, title, info, load(), start(opts), icon(x, y, w, h)
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.simon.registry")
local Scores       = require("games.simon.scores")
local Pads         = require("games.simon.pads")
local S            = require("games.simon.settings")

local Game = {
  id    = "simon",
  title = "SIMON",
  info  = "LISTEN · REPEAT · 1P",
  category = "logic",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Watch the pads light up, then repeat",
      "the sequence. One more pad each round.",
    },
    { "KEYS",
      "1-4 or arrows press the pads",
      "P pause · R new game · ESC menu",
    },
    { "TOUCH",
      "Tap the pads",
    },
    { "SCORE",
      "The longest sequence you repeated.",
      "A wrong pad or a late press ends it.",
    },
    { "FREE",
      "FREE mode: play the pads like a synth.",
      "ENTER plays the loop · C clears it",
    },
  },
}

function Game.load()
  Registry.menu = require("games.simon.states.menu")
  Registry.play = require("games.simon.states.play")
  Scores.load()

  -- Suoni (prefisso sm_, i nomi sono comuni a tutti i giochi).
  -- Ogni pad ha la sua nota: un triangolo morbido, lungo abbastanza
  -- da sentirsi anche nella sequenza lenta.
  for i, f in ipairs(S.NOTES) do
    Sfx.define("sm_pad" .. i, Sfx.pluck(f, 0.7, Sfx.tri, 0.15), f, "tri")
  end
  -- errore: una quadra grave e sporca
  Sfx.define("sm_err",    Sfx.pluck(70, 0.7, Sfx.square, 1.5),       70, "square")
  -- round riuscito: due note veloci in su
  Sfx.define("sm_good",   Sfx.arp({ 784, 1047 }, 0.05, Sfx.sine),  1047, "sine")
  Sfx.define("sm_record", Sfx.bell(784, 0.8),                        784, "fm")
end

-- ---------------------------------------------------------
-- opts dai test automatici:
--   { demo = true } | { screen = "play" | "pause" | "gameover" | "free" }
-- ---------------------------------------------------------
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif opts.screen == "free" then
    StateManager.switch(Registry.play, { mode = "free", preview = "free" })
  elseif opts.screen == "play" or opts.screen == "pause" or opts.screen == "gameover" then
    StateManager.switch(Registry.play, { mode = "classic", speed = S.DEFAULT_SPEED, preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: i quattro pad a croce, che si accendono uno alla volta
-- seguendo una piccola sequenza che ricomincia.
-- ---------------------------------------------------------
local ICON_SEQ = { 1, 3, 2, 2, 4, 1, 3 }

function Game.icon(x, y, w, h)
  local size = math.floor(math.min(w, h) / 3.4)
  local gap = math.max(2, math.floor(size * 0.12))
  local cx, cy = x + w / 2, y + h / 2
  local step = math.floor(Ui.time / 0.35)
  local litPad = (step % (#ICON_SEQ + 3) < #ICON_SEQ) and ICON_SEQ[step % (#ICON_SEQ + 3) + 1] or 0
  local onPhase = (Ui.time % 0.35) < 0.25
  local pos = {
    { cx - size / 2, cy - size * 1.5 - gap },
    { cx + size / 2 + gap, cy - size / 2 },
    { cx - size / 2, cy + size / 2 + gap },
    { cx - size * 1.5 - gap, cy - size / 2 },
  }
  for i = 1, 4 do
    Pads.draw(i, pos[i][1], pos[i][2], size, (i == litPad and onPhase) and 1 or 0)
  end
end

return Game
