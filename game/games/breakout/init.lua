-- =========================================================
-- games/breakout/init.lua – la "scheda" di Breakout
-- Stessi campi di ogni gioco (vedi games/pong/init.lua):
--   id, title, info, load(), start(opts), icon(x, y, w, h)
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.breakout.registry")
local Scores       = require("games.breakout.scores")
local Bricks       = require("games.breakout.bricks")

local Game = {
  id    = "breakout",
  title = "BREAKOUT",
  info  = "BREAK · 1P",
  category = "arcade",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Bounce the ball to break every brick.",
      "Don't let the ball fall: 3 lives.",
    },
    { "BRICKS",
      "Darker bricks need 2 or 3 hits.",
      "Steel bricks never break.",
      "Marked bricks drop a power-up: catch it",
      "(wide paddle, slow ball, extra life...)",
    },
    { "KEYS",
      "←/→ or A/D move · SPACE launch",
      "P pause · ESC menu",
    },
    { "MOUSE",
      "The paddle follows the pointer · click",
      "launches the ball",
    },
    { "TOUCH",
      "Drag anywhere to move · lift to launch",
    },
    { "SCORE",
      "10 / 20 / 30 per brick, more for a combo",
      "of bricks without touching the paddle.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.breakout.states.menu")
  Registry.play = require("games.breakout.states.play")
  Scores.load()

  -- Suoni (prefisso "b_": i nomi di Sfx sono comuni a tutti i giochi)
  --   b_brick   mattone colpito: il gioco alza il pitch a ogni mattone
  --             della combo, su una pentatonica (la combo "sale")
  --   b_hard    mattone colpito ma non rotto: più secco e basso
  --   b_steel   acciaio: un tic metallico
  --   b_paddle  racchetta;  b_wall  muro;  b_serve  lancio
  --   b_power   bonus preso: due note che salgono
  --   b_lost    palla persa;  b_clear  livello finito (arpeggio)
  Sfx.define("b_brick",  Sfx.pluck(523, 0.10, Sfx.tri, 0.4),    523, "tri")
  Sfx.define("b_hard",   Sfx.pluck(262, 0.06, Sfx.square, 0.6), 262, "square")
  Sfx.define("b_steel",  Sfx.bell(1568, 0.25),                 1568, "fm")
  Sfx.define("b_paddle", Sfx.pluck(196, 0.10, Sfx.sine, 0.8),   196, "sine")
  Sfx.define("b_wall",   Sfx.pluck(392, 0.04, Sfx.sine, 0.2),   392, "sine")
  Sfx.define("b_serve",  Sfx.pluck(1320, 0.04, Sfx.square, 0.0), 1320, "square")
  Sfx.define("b_power",  Sfx.arp({ 784, 1175 }, 0.06, Sfx.sine), 1175, "sine")
  Sfx.define("b_lost",   Sfx.pluck(98, 0.5, Sfx.square, 1.5),    98, "square")
  Sfx.define("b_clear",  Sfx.arp({ 523, 659, 784, 1047, 1319 }, 0.06, Sfx.tri), 1047, "tri")
end

-- ---------------------------------------------------------
-- opts dai test automatici:
--   { demo = true } | { screen = "play" | "pause" | "gameover" | "clear" }
-- ---------------------------------------------------------
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif opts.screen == "play" or opts.screen == "pause" or opts.screen == "gameover" or opts.screen == "clear" then
    StateManager.switch(Registry.play, { mode = "play", preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: tre file di mattoni grigi (uno arancione), la racchetta
-- e la palla che sale, rompe un mattone e torna giù.
-- ---------------------------------------------------------
local CYCLE = 2.4

function Game.icon(x, y, w, h)
  local cols, bw, bh, gap = 5, 0, 0, 2
  local iw = math.min(w - 8, h - 4)
  bw = (iw - (cols - 1) * gap) / cols
  bh = bw * 0.42
  local ox = x + (w - iw) / 2
  local oy = y + (h - iw) / 2 + 4
  local t = Ui.time % CYCLE
  local hitTime = 0.9
  local kinds = { { 3, 3, 3, 3, 3 }, { 2, 2, "P", 2, 2 }, { 1, 1, 1, 1, 1 } }
  for r, row in ipairs(kinds) do
    for c, k in ipairs(row) do
      local gone = (r == 3 and c == 4) and t > hitTime and t < CYCLE - 0.2
      if not gone then
        Bricks.draw(k, ox + (c - 1) * (bw + gap), oy + (r - 1) * (bh + gap), bw, bh)
      end
    end
  end
  -- palla: dal centro della racchetta su fino al mattone (colonna 4), e giù
  local px = ox + iw / 2
  local py = oy + iw - 8
  local tx = ox + 3.5 * (bw + gap) - gap / 2
  local ty = oy + 3 * (bh + gap) + 3
  local k
  if t < hitTime then k = t / hitTime else k = math.max(0, 1 - (t - hitTime) / (CYCLE - hitTime)) end
  local bx, by = px + (tx - px) * k, py - 5 + (ty - py + 5) * k
  love.graphics.setColor(Ui.C.ink)
  love.graphics.rectangle("fill", px - iw * 0.18, py, iw * 0.36, 4, 2)
  love.graphics.circle("fill", bx, by, 3, 16)
end

return Game
