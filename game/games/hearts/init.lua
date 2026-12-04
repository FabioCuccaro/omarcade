-- =========================================================
-- games/hearts/init.lua – la "scheda" di Hearts
-- Stessi campi di ogni gioco (vedi games/pong/init.lua). Le carte
-- sono quelle di Solitaire (core/cards.lua). Suoni: prefisso h_.
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.hearts.registry")
local Scores       = require("games.hearts.scores")
local Cards        = require("core.cards")

local Game = {
  id    = "hearts",
  title = "HEARTS",
  info  = "CARDS · 1P VS 3 CPU",
  category = "cards",
  rules = {
    { "GOAL",
      "Take as few points as you can.",
      "Each heart = 1, queen of spades = 13.",
      "At 100 points the lowest score wins.",
    },
    { "PASS",
      "Before each hand pass 3 cards: left,",
      "right, across, then no pass.",
    },
    { "TRICKS",
      "The 2 of clubs leads the first trick.",
      "Follow suit if you can, else play any.",
      "The highest card of the led suit wins.",
      "No points on the first trick. Hearts",
      "can't be led until one is thrown.",
    },
    { "MOON",
      "Take all 26 points: you get 0 and",
      "everybody else gets 26.",
    },
    { "KEYS",
      "←/→ card · ENTER play or pick",
      "SPACE pass the 3 cards · P pause",
    },
    { "TOUCH",
      "Tap a card to lift it, tap again to play",
    },
  },
}

function Game.load()
  Registry.menu = require("games.hearts.states.menu")
  Registry.play = require("games.hearts.states.play")
  Scores.load()
  --   h_deal smazzata · h_pass passaggio · h_card carta · h_heart cuori
  --   (più acuto se alto) · h_queen donna di picche · h_take presa con
  --   punti · h_moon luna · h_win / h_lose fine · h_bad non si può
  Sfx.define("h_deal",  Sfx.arp({ 392, 523, 659 }, 0.04, Sfx.tri),       523, "tri")
  Sfx.define("h_pass",  Sfx.arp({ 659, 784 }, 0.05, Sfx.sine),           784, "sine")
  Sfx.define("h_card",  Sfx.click(0.04),                                1300, "noise")
  Sfx.define("h_heart", Sfx.pluck(660, 0.1, Sfx.tri, 0.5),               660, "tri")
  Sfx.define("h_queen", Sfx.bell(196, 0.4),                              196, "fm")
  Sfx.define("h_take",  Sfx.pluck(220, 0.12, Sfx.square, 0.4),           220, "square")
  Sfx.define("h_moon",  Sfx.arp({ 523, 784, 1047, 1568 }, 0.08, Sfx.sine), 1047, "sine")
  Sfx.define("h_win",   Sfx.arp({ 523, 659, 784, 1047, 1319 }, 0.07, Sfx.tri), 1047, "tri")
  Sfx.define("h_lose",  Sfx.arp({ 392, 330, 262 }, 0.1, Sfx.tri),        262, "tri")
  Sfx.define("h_bad",   Sfx.pluck(110, 0.12, Sfx.square, 0.2),           110, "square")
end

-- opts dai test: { demo = true } | { screen = "pass" | "play" | "round" | "over" | "pause" }
function Game.start(opts)
  opts = opts or {}
  local scr = opts.screen
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif scr == "pass" or scr == "play" or scr == "round" or scr == "over" or scr == "pause" then
    StateManager.switch(Registry.play, { mode = "play", preview = scr })
  else
    StateManager.switch(Registry.menu)
  end
end

-- Icona: la donna di picche e un cuori a croce, come in una presa
function Game.icon(x, y, w, h)
  local ch = math.min(h - 10, w * 0.5)
  local cw = ch * 64 / 92
  local cx, cy = x + w / 2, y + h / 2 + 2
  local t = math.floor(Ui.time / 1.2) % 2
  local list = t == 0 and { { r = 12, s = 3 }, { r = 1, s = 1 } } or { { r = 1, s = 1 }, { r = 12, s = 3 } }
  for i, c in ipairs(list) do
    love.graphics.push()
    love.graphics.translate(cx + (i - 1.5) * cw * 0.6, cy)
    love.graphics.rotate((i - 1.5) * 0.35)
    Cards.face(c, -cw / 2, -ch / 2, cw, ch)
    love.graphics.pop()
  end
end

return Game
