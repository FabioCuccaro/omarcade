-- =========================================================
-- games/blackjack/init.lua – la "scheda" del Blackjack
-- Stessi campi di ogni gioco (vedi games/pong/init.lua). Le carte
-- sono quelle di Solitaire (core/cards.lua). Suoni: prefisso bj_.
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.blackjack.registry")
local Scores       = require("games.blackjack.scores")
local Cards        = require("core.cards")

local Game = {
  id    = "blackjack",
  title = "BLACKJACK",
  info  = "CARDS · 1P",
  category = "cards",
  rules = {
    { "GOAL",
      "Get closer to 21 than the dealer",
      "without going over. A = 1 or 11,",
      "J Q K = 10. You start with 1000 chips.",
    },
    { "PLAY",
      "HIT takes a card, STAND stops.",
      "DOUBLE: twice the bet, one more card.",
      "SPLIT a pair into two hands (up to 4).",
      "Split aces get one card each.",
    },
    { "PAYS",
      "Win 1:1 · Blackjack (A + 10) 3:2",
      "Same total: push, the bet comes back.",
      "Dealer draws to 16, stands on all 17s.",
      "No insurance. Leaving a hand loses it.",
    },
    { "KEYS",
      "←/→ bet or button · ENTER deal / press",
      "H hit · S stand · D double · X split",
      "T tip: the basic strategy move",
    },
    { "TOUCH",
      "Tap the big buttons · TIP on top",
    },
  },
}

function Game.load()
  Registry.menu = require("games.blackjack.states.menu")
  Registry.play = require("games.blackjack.states.play")
  Scores.load()
  --   bj_deal carta · bj_flip carta coperta girata · bj_chip fiches
  --   bj_win / bj_bj / bj_push / bj_lose esito · bj_bad non si può
  Sfx.define("bj_deal", Sfx.click(0.04),                              1400, "noise")
  Sfx.define("bj_flip", Sfx.click(0.06),                              1000, "noise")
  Sfx.define("bj_chip", Sfx.pluck(1320, 0.06, Sfx.tri, 0.4),          1320, "tri")
  Sfx.define("bj_win",  Sfx.arp({ 523, 659, 784 }, 0.06, Sfx.tri),     784, "tri")
  Sfx.define("bj_bj",   Sfx.arp({ 523, 659, 784, 1047, 1319 }, 0.06, Sfx.tri), 1047, "tri")
  Sfx.define("bj_push", Sfx.pluck(440, 0.1, Sfx.sine, 0.5),            440, "sine")
  Sfx.define("bj_lose", Sfx.arp({ 330, 247 }, 0.08, Sfx.square),       247, "square")
  Sfx.define("bj_bad",  Sfx.pluck(110, 0.12, Sfx.square, 0.2),         110, "square")
end

-- opts dai test: { demo = true } | { screen = "bet" | "turn" | "result" | "pause" }
function Game.start(opts)
  opts = opts or {}
  local scr = opts.screen
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif scr == "bet" or scr == "turn" or scr == "result" or scr == "pause" then
    StateManager.switch(Registry.play, { mode = "play", preview = scr })
  else
    StateManager.switch(Registry.menu)
  end
end

-- Icona: A e K a ventaglio, il K ogni tanto coperto
function Game.icon(x, y, w, h)
  local ch = math.min(h - 8, w * 0.55)
  local cw = ch * 64 / 92
  local cx, cy = x + w / 2, y + h / 2 + 2
  local hidden = Ui.time % 3 < 0.8
  for i, c in ipairs({ { r = 1, s = 3 }, { r = 13, s = 1 } }) do
    love.graphics.push()
    love.graphics.translate(cx + (i - 1.5) * cw * 0.55, cy)
    love.graphics.rotate((i - 1.5) * 0.25)
    if i == 2 and hidden then Cards.back(-cw / 2, -ch / 2, cw, ch) else Cards.face(c, -cw / 2, -ch / 2, cw, ch) end
    love.graphics.pop()
  end
end

return Game
