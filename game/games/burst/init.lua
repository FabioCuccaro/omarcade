-- =========================================================
-- games/burst/init.lua – la "scheda" di Burst
-- Bolle appese al soffitto: se ne spara una alla volta, tre uguali
-- vicine scoppiano e quelle rimaste senza appiglio cadono.
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.burst.registry")
local Scores       = require("games.burst.scores")
local Art          = require("games.burst.art")

local Game = {
  id    = "burst",
  title = "BURST",
  info  = "BUBBLES · 1P",
  category = "arcade",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Clear all the bubbles. 3 or more alike",
      "burst. What hung below them falls.",
      "Too many misses and the press comes",
      "down. Don't let bubbles cross the line!",
    },
    { "BOMB",
      "Burst 4 times in a row to get one",
    },
    { "KEYS",
      "←/→ or A/D aim · SPACE shoot",
      "↓, S or X swap · P pause · ESC menu",
    },
    { "MOUSE",
      "Aim with the pointer · click to shoot",
      "Right click: swap with the next bubble",
    },
    { "TOUCH",
      "Drag to aim, lift to shoot",
      "Drag down to the launcher: no shot",
      "Tap the launcher to swap",
    },
    { "SCORE",
      "10 each bubble that bursts",
      "20 each falling one, x how many fall",
      "Fewer shots, bigger round bonus",
    },
  },
}

function Game.load()
  Registry.menu = require("games.burst.states.menu")
  Registry.play = require("games.burst.states.play")
  Scores.load()

  -- Suoni (prefisso u_): lo scoppio si ripete per ogni bolla, sempre più acuto
  Sfx.define("u_shoot", Sfx.pluck(392, 0.09, Sfx.tri, 0.9),     392, "tri")
  Sfx.define("u_wall",  Sfx.pluck(587, 0.04, Sfx.sine, 0.3),    587, "sine")
  Sfx.define("u_stick", Sfx.pluck(175, 0.07, Sfx.sine, 0.6),    175, "sine")
  Sfx.define("u_pop",   Sfx.pluck(523, 0.10, Sfx.tri, 0.7),     523, "tri")
  Sfx.define("u_drop",  Sfx.arp({ 784, 659, 523, 440 }, 0.05, Sfx.sine), 659, "sine")
  Sfx.define("u_press", Sfx.pluck(73, 0.35, Sfx.square, 1.2),   73,  "square")
  Sfx.define("u_blast", Sfx.pluck(65, 0.6, Sfx.square, 3.0),    65,  "square")
  Sfx.define("u_bomb",  Sfx.arp({ 392, 784 }, 0.07, Sfx.square), 784, "square")
  Sfx.define("u_clear", Sfx.arp({ 523, 659, 784, 1047, 1319 }, 0.06, Sfx.tri), 1047, "tri")
end

-- opts dai test: { demo = true } | { screen = "play" | "bomb" | "pause" | "gameover" }
function Game.start(opts)
  opts = opts or {}
  local screens = { play = true, bomb = true, pause = true, gameover = true }
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif screens[opts.screen or ""] then
    StateManager.switch(Registry.play, { mode = "play", preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- Icona: una bolla sale e completa il tris, che scoppia
function Game.icon(x, y, w, h)
  local k = math.min(w, h) / 80
  local t = Ui.time % 2.6
  local r = 10.5
  local d = 2 * r
  love.graphics.push()
  love.graphics.translate(x + w / 2 - 40 * k, y + h / 2 - 40 * k)
  love.graphics.scale(k)
  local cols = { { 3, 1, 1, 2 }, { 2, 1, 3 } }
  local up = math.min(1, t / 0.7)
  local gone = t > 0.7 and math.min(1, (t - 0.7) / 0.25) or 0
  if t > 2.3 then gone = 1 - (t - 2.3) / 0.3 end
  for row, list in ipairs(cols) do
    for c, kind in ipairs(list) do
      local bx = 40 + (c - (#list + 1) / 2) * d
      local by = 17 + (row - 1) * d * 0.87
      local size = kind == 1 and r * (1 - gone) or r
      if size > 0.5 then Art.bubble(kind, bx, by, size) end
    end
  end
  if t < 0.7 then
    Art.bubble(1, 40 + 10.5 * up, 68 - 15 * up, r)
  else
    Art.bubble(1, 40, 68, r * math.min(1, math.max(0.1, (t - 1.2) / 0.3)))   -- la prossima
  end
  love.graphics.pop()
end

return Game
