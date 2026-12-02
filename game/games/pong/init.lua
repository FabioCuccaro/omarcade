-- =========================================================
-- games/pong/init.lua – la "scheda" di Pong per la piattaforma
--
-- Ogni gioco della piattaforma è una cartella in games/ con un
-- init.lua che restituisce una tabella con SEMPRE questi campi:
--   id, title, info  -> testi per il launcher
--   load()           -> chiamata UNA volta all'avvio (suoni, stati)
--   start(opts)      -> il launcher la chiama per aprire il gioco
--   icon(x, y, w, h) -> disegna l'icona nella griglia del launcher
-- Dentro la cartella il gioco è libero: stati, settings, ecc.
-- require("games.pong") carica proprio questo file (init.lua).
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.pong.registry")

local Game = {
  id    = "pong",
  title = "PONG",
  info  = "PADDLES · 1-2P",
  category = "arcade",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Hit the ball past the other paddle.",
      "First to 5 points wins the match.",
    },
    { "KEYS",
      "W/S move your paddle (A/D if vertical)",
      "2P: player two uses ↑/↓ (←/→)",
      "P pause · ESC menu",
    },
    { "TOUCH",
      "Drag in your half to move your paddle",
      "2P: lay the phone flat between you",
    },
    { "TIP",
      "Hit with the paddle edge for a sharp angle",
    },
  },
}

function Game.load()
  -- Gli stati di Pong si conoscono tra loro tramite il suo registry
  Registry.menu     = require("games.pong.states.menu")
  Registry.play     = require("games.pong.states.play")
  Registry.gameover = require("games.pong.states.gameover")

  -- Suoni solo di Pong, fatti con gli strumenti di core/sfx.lua
  Sfx.define("paddle", Sfx.pluck(660, 0.12, Sfx.tri, 0.6),     660, "tri")
  Sfx.define("wall",   Sfx.pluck(330, 0.07, Sfx.sine, 0.3),    330, "sine")
  Sfx.define("serve",  Sfx.pluck(1320, 0.04, Sfx.square, 0.0), 1320, "square")
  Sfx.define("score",  Sfx.bell(392, 0.6),                     392, "fm")
end

-- ---------------------------------------------------------
-- opts arriva dai test automatici (vedi main.lua):
--   { demo = true } oppure { screen = "gameover" }
-- ---------------------------------------------------------
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif opts.screen == "gameover" then
    StateManager.switch(Registry.gameover, { winner = 1, mode = "cpu", score1 = 5, score2 = 3 })
  elseif opts.screen == "play" then
    StateManager.switch(Registry.play, { mode = "cpu" })
  elseif opts.screen == "2p" then
    StateManager.switch(Registry.play, { mode = "2p" })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: due racchette, la linea a punti e la palla arancione.
-- La palla va avanti e indietro, così l'icona è "viva".
-- ---------------------------------------------------------
function Game.icon(x, y, w, h)
  love.graphics.setColor(Ui.C.line)
  for py = y + 6, y + h - 6, 10 do
    love.graphics.rectangle("fill", x + w / 2 - 1.5, py, 3, 3)
  end
  love.graphics.setColor(Ui.C.ink)
  love.graphics.rectangle("fill", x + 10, y + h * 0.25, 6, h * 0.4, 1)
  love.graphics.rectangle("fill", x + w - 16, y + h * 0.4, 6, h * 0.4, 1)

  local k = (math.sin(Ui.time * 2) + 1) / 2
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", x + 22 + k * (w - 52), y + h * 0.3 + k * h * 0.3, 8, 8, 1)
end

return Game
