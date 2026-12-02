-- =========================================================
-- games/connect4/init.lua – la "scheda" di Connect 4 (Forza 4)
-- Stessi campi di ogni gioco (vedi games/pong/init.lua):
--   id, title, info, load(), start(opts), icon(x, y, w, h)
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.connect4.registry")
local Scores       = require("games.connect4.scores")
local Discs        = require("games.connect4.discs")

local Game = {
  id    = "connect4",
  title = "CONNECT 4",
  info  = "DROP · 1-2P",
  category = "board",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Drop discs to make four in a row:",
      "across, down or diagonal. You are DARK.",
    },
    { "KEYS",
      "←/→ choose the column · ENTER drop",
      "1-7 drop directly · P pause · ESC menu",
    },
    { "TOUCH",
      "Tap a column to drop the disc",
    },
    { "DRAW",
      "The grid is full and no one has four.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.connect4.states.menu")
  Registry.play = require("games.connect4.states.play")
  Scores.load()

  -- Suoni (prefisso "c4_": i nomi di Sfx sono comuni a tutti i giochi)
  --   c4_dropD / c4_dropL  il disco tocca: una nota (il gioco cambia il
  --                        pitch in base alla riga, più in alto = più acuta)
  --   c4_tick              il disco rimbalza: un tic leggero
  --   c4_full              colonna piena: un "no" basso
  --   c4_line              4 in fila: campana acuta, prima dell'arpeggio
  --   c4_draw              patta
  Sfx.define("c4_dropD", Sfx.pluck(220, 0.16, Sfx.sine, 0.6),   220, "sine")
  Sfx.define("c4_dropL", Sfx.pluck(220, 0.16, Sfx.tri, 0.5),    220, "tri")
  Sfx.define("c4_tick",  Sfx.pluck(1320, 0.03, Sfx.tri, 0.2),  1320, "tri")
  Sfx.define("c4_full",  Sfx.pluck(110, 0.08, Sfx.square, 0.0), 110, "square")
  Sfx.define("c4_line",  Sfx.bell(1319, 0.8),                  1319, "fm")
  Sfx.define("c4_draw",  Sfx.bell(262, 0.6),                    262, "fm")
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
    StateManager.switch(Registry.play, { mode = "cpu", level = 2, preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: una mini griglia 5x4. Tre dischi neri in fondo, un disco
-- nero cade nella quarta colonna, la fila si accende d'arancione,
-- e si ricomincia.
-- ---------------------------------------------------------
local CYCLE = 2.4
local COLS, ROWS = 5, 4
-- { colonna, riga, lato } già in griglia (riga 4 = in fondo)
local FIXED = { { 1, 4, 1 }, { 2, 4, 1 }, { 3, 4, 1 }, { 1, 3, -1 }, { 2, 3, -1 }, { 5, 4, -1 }, { 3, 3, -1 } }

function Game.icon(x, y, w, h)
  local cell = math.floor(math.min((w - 8) / COLS, (h - 8) / (ROWS + 0.6)))
  local gw, gh = cell * COLS, cell * ROWS
  local gx = x + (w - gw) / 2
  local gy = y + (h - gh) / 2 + cell * 0.3
  local r = cell * 0.38

  love.graphics.setColor(Ui.C.square)                     -- il telaio grigio
  love.graphics.rectangle("fill", gx, gy, gw, gh, 2)
  for c = 1, COLS do
    for rr = 1, ROWS do
      Discs.hole(gx + (c - 0.5) * cell, gy + (rr - 0.5) * cell, r)
    end
  end

  local t = Ui.time % CYCLE
  local fall = math.max(0, math.min(1, (t - 0.4) / 0.45))  -- da 0,4 s a 0,85 s
  local won = t > 0.85 and t < 2.1
  local glow = won and (0.6 + 0.4 * math.sin((t - 0.85) * 12)) or 0

  for _, d in ipairs(FIXED) do
    Discs.draw(d[3], gx + (d[1] - 0.5) * cell, gy + (d[2] - 0.5) * cell, r, 1,
      (won and d[3] == 1 and d[2] == 4) and glow or 0)
  end
  if t < 2.1 then
    local ty = gy + 3.5 * cell
    local sy = gy - 0.55 * cell
    Discs.draw(1, gx + 3.5 * cell, sy + (ty - sy) * fall * fall, r, 1, won and glow or 0)
  end
end

return Game
