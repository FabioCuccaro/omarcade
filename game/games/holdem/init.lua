-- =========================================================
-- games/holdem/init.lua – la "scheda" di Hold'em (poker Texas Hold'em)
-- Stessi campi di ogni gioco (vedi games/pong/init.lua). Le carte
-- sono quelle di Solitaire (core/cards.lua). Suoni: prefisso he_.
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Registry     = require("games.holdem.registry")
local Scores       = require("games.holdem.scores")
local Draw         = require("games.holdem.draw")

local Game = {
  id    = "holdem",
  title = "HOLDEM",
  info  = "POKER · 1P",
  category = "cards",
  rules = {
    { "GOAL",
      "Texas Hold'em poker, no limit. Five",
      "players, 1500 chips each. Out of chips,",
      "out of the game: be the last one left.",
    },
    { "A HAND",
      "You get 2 cards. Then 3, 1 and 1 more",
      "come face up for everybody. The best 5",
      "of those 7 win the pot. You bet before",
      "and after each step.",
    },
    { "BETS",
      "CHECK: stay in for free. CALL: match",
      "the bet. RAISE: make it higher. FOLD:",
      "give up. All others fold: you win.",
      "Two players must bet first (blinds),",
      "and that goes up every 8 hands.",
    },
    { "RANKS",
      "Straight flush · Four of a kind",
      "Full house (3 + 2) · Flush (one suit)",
      "Straight (5 in a row) · Three of a kind",
      "Two pair · Pair · High card",
    },
    { "ODDS",
      "WIN: how often you win against random",
      "cards. NEED: how often you must win",
      "for the call to pay off.",
    },
    { "KEYS",
      "F fold · C check or call · R raise",
      "←/→ raise size · 1-4 MIN 1/2 POT ALL",
      "ENTER next hand · O odds · P pause",
    },
    { "TOUCH",
      "Tap the buttons · ODDS, PAUSE on top",
    },
  },
}

-- Le opzioni nella pausa (OPTIONS, launcher/graphics.lua)
function Game.options()
  return { { tag = "ODDS", value = Registry.play.odds() and "ON" or "OFF",
    text = "Your chance to win, price of a call", change = Registry.play.toggleOdds } }
end

function Game.load()
  Registry.menu = require("games.holdem.states.menu")
  Registry.play = require("games.holdem.states.play")
  Scores.load()
  --   he_deal carta · he_flip carte comuni · he_chip fiches · he_check
  --   colpetto sul tavolo · he_fold carte via · he_turn tocca a te
  --   he_allin tutto · he_win / he_lose la mano · he_out qualcuno esce
  --   he_champ torneo vinto · he_bad non si può
  Sfx.define("he_deal",  Sfx.click(0.035),                             1400, "noise")
  Sfx.define("he_flip",  Sfx.click(0.06),                              1000, "noise")
  Sfx.define("he_chip",  Sfx.pluck(1320, 0.06, Sfx.tri, 0.4),          1320, "tri")
  Sfx.define("he_check", Sfx.pluck(180, 0.06, Sfx.sine, 0.4),           180, "sine")
  Sfx.define("he_fold",  Sfx.click(0.05),                               700, "noise")
  Sfx.define("he_turn",  Sfx.arp({ 659, 880 }, 0.05, Sfx.sine),         880, "sine")
  Sfx.define("he_allin", Sfx.arp({ 392, 587, 784 }, 0.05, Sfx.square),  784, "square")
  Sfx.define("he_win",   Sfx.arp({ 523, 659, 784 }, 0.06, Sfx.tri),     784, "tri")
  Sfx.define("he_lose",  Sfx.arp({ 330, 247 }, 0.08, Sfx.tri),          247, "tri")
  Sfx.define("he_out",   Sfx.bell(196, 0.4),                            196, "fm")
  Sfx.define("he_champ", Sfx.arp({ 523, 659, 784, 1047, 1319, 1568 }, 0.08, Sfx.tri), 1047, "tri")
  Sfx.define("he_bad",   Sfx.pluck(110, 0.12, Sfx.square, 0.2),         110, "square")
end

-- opts dai test: { demo = true } | { screen = "play" | "deal" | "showdown"
-- | "folded" | "pause" | "over" | "won" }
local PREVIEWS = { play = true, deal = true, showdown = true, folded = true, pause = true, over = true, won = true }

function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif PREVIEWS[opts.screen] then
    StateManager.switch(Registry.play, { mode = "play", preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

Game.icon = Draw.icon

return Game
