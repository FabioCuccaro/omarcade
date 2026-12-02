-- =========================================================
-- games/quatris/init.lua – la "scheda" di Quatris
-- Il nostro "Tetris": 7 pezzi da 4 quadretti (da qui il nome),
-- righe piene che spariscono, sempre più veloce.
-- Stessi campi di ogni gioco (vedi games/pong/init.lua):
--   id, title, info, load(), start(opts), icon(x, y, w, h)
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.quatris.registry")
local Scores       = require("games.quatris.scores")

local Game = {
  id    = "quatris",
  title = "QUATRIS",
  info  = "LINES · 1P",
  category = "arcade",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Fit the falling pieces together.",
      "A full row clears. Don't reach the top.",
    },
    { "KEYS",
      "←/→ move · ↑ or X rotate · Z rotate back",
      "↓ soft drop · SPACE hard drop",
      "C hold the piece · P pause · R restart",
    },
    { "TOUCH",
      "Drag to move · tap to rotate",
      "Drag down = soft drop · flick = drop",
      "Tap the HOLD box to hold",
    },
    { "SCORE",
      "1-4 rows: 100 / 300 / 500 / 800 x level",
      "Combos and back-to-back QUATRIS add more.",
      "The level goes up every 10 rows.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.quatris.states.menu")
  Registry.play = require("games.quatris.states.play")
  Scores.load()

  -- Suoni (con il prefisso "q_": i nomi di Sfx sono comuni a tutti
  -- i giochi, così non copriamo per sbaglio quelli di Snake o 2048).
  --   q_move   un tic leggero a ogni colonna
  --   q_rotate un "blip" acuto
  --   q_lock   un colpo sordo quando il pezzo si blocca
  --   q_drop   lo stesso, più basso e lungo (caduta secca)
  --   q_hold   una nota media
  --   q_lineN  arpeggi sempre più lunghi per 1, 2, 3 righe
  --   q_quatris l'arpeggio di 4 righe: due ottave
  Sfx.define("q_move",    Sfx.pluck(1320, 0.018, Sfx.sine, 0.0), 1320, "sine")
  Sfx.define("q_rotate",  Sfx.pluck(1760, 0.035, Sfx.tri, -0.3), 1760, "tri")
  Sfx.define("q_lock",    Sfx.pluck(147, 0.07, Sfx.square, 1.2),  147, "square")
  Sfx.define("q_drop",    Sfx.pluck(82, 0.16, Sfx.square, 2.2),    82, "square")
  Sfx.define("q_hold",    Sfx.pluck(659, 0.08, Sfx.sine, 0.4),    659, "sine")
  Sfx.define("q_line1",   Sfx.arp({ 523, 784 }, 0.05, Sfx.tri), 784, "tri")
  Sfx.define("q_line2",   Sfx.arp({ 523, 659, 784 }, 0.05, Sfx.tri), 784, "tri")
  Sfx.define("q_line3",   Sfx.arp({ 523, 659, 784, 1047 }, 0.05, Sfx.tri), 1047, "tri")
  Sfx.define("q_quatris", Sfx.arp({ 523, 659, 784, 1047, 1319, 1568, 2093 }, 0.045, Sfx.sine), 1568, "sine")
  Sfx.define("q_level",   Sfx.arp({ 784, 1047, 1568 }, 0.06, Sfx.sine), 1047, "sine")
  Sfx.define("q_over",    Sfx.pluck(65, 0.6, Sfx.square, 2.5),   65, "square")
  Sfx.define("q_record",  Sfx.bell(784, 0.8),                    784, "fm")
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
    StateManager.switch(Registry.play, { mode = "marathon", preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: un mini pozzo 10x6 a punti. In fondo due righe piene
-- con un buco largo 2; un quadrato arancione cade nel buco, le
-- righe lampeggiano e spariscono, e si ricomincia.
-- ---------------------------------------------------------
local ICON_COLS, ICON_ROWS = 10, 6
local GAP_X = 6                 -- il buco: colonne 6 e 7 (da 0)
local CYCLE = 2.4               -- secondi di un giro dell'animazione

function Game.icon(x, y, w, h)
  local p = math.floor(math.min((w - 8) / ICON_COLS, (h - 8) / ICON_ROWS))
  local gx = x + (w - ICON_COLS * p) / 2
  local gy = y + (h - ICON_ROWS * p) / 2
  local d = math.max(2, math.floor(p * 0.8))
  local function dot(cx, cy)
    love.graphics.rectangle("fill", gx + cx * p + (p - d) / 2, gy + cy * p + (p - d) / 2, d, d, 1)
  end

  -- punti spenti
  love.graphics.setColor(Ui.C.line)
  for cy = 0, ICON_ROWS - 1 do
    for cx = 0, ICON_COLS - 1 do
      love.graphics.rectangle("fill", gx + cx * p + (p - 2) / 2, gy + cy * p + (p - 2) / 2, 2, 2)
    end
  end

  local t = Ui.time % CYCLE
  local fallRows = math.min(5, math.floor(t / 0.15))     -- il pezzo scende di una riga ogni 0,15 s
  local landed = t >= 0.9
  local cleared = t >= 1.4

  -- le due righe in fondo (lampeggiano quando sono piene)
  if not cleared then
    local flash = landed and (t * 10) % 2 < 1
    love.graphics.setColor(flash and Ui.C.white or Ui.C.ink)
    for cy = 4, 5 do
      for cx = 0, ICON_COLS - 1 do
        if cx ~= GAP_X and cx ~= GAP_X + 1 then dot(cx, cy) end
      end
    end
    love.graphics.setColor(flash and Ui.C.white or Ui.C.accent)
    local top = landed and 4 or (fallRows - 1)
    for cy = top, top + 1 do
      if cy >= 0 then dot(GAP_X, cy); dot(GAP_X + 1, cy) end
    end
  end
end

return Game
