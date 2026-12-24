-- =========================================================
-- games/sudoku/init.lua – la "scheda" di SUDOKU
-- Schemi creati al momento, sempre con una soluzione sola, a tre
-- livelli. Appunti, undo, aiuti che spiegano il perché, e lo schema
-- lasciato a metà si riprende. Suoni: prefisso sd_.
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Fonts        = require("core.fonts")
local Registry     = require("games.sudoku.registry")
local Scores       = require("games.sudoku.scores")
local S            = require("games.sudoku.settings")

local Game = {
  id    = "sudoku",
  title = "SUDOKU",
  info  = "1 TO 9 · 1P",
  category = "logic",
  rules = {
    { "GOAL",
      "Fill the grid so that every row, column",
      "and 3x3 box has the digits 1 to 9 once.",
      "There is always exactly one solution,",
      "and you never need to guess.",
    },
    { "LEVELS",
      "EASY: find the only place for a digit.",
      "NORMAL: also cells with one choice left.",
      "HARD: also pairs and aligned digits.",
    },
    { "HELP",
      "Digits that clash turn {mark}.",
      "HINT shows a mistake, or writes a digit",
      "and says why it goes there.",
      "NOTES writes small reminders.",
    },
    { "KEYS",
      "Arrows or WASD move · 1-9 write",
      "0 or BACKSPACE erase · N notes on/off",
      "U undo · Y redo · H hint",
      "P pause · ESC menu (it is saved)",
    },
    { "TOUCH",
      "Tap a cell, then a digit on the pad",
      "UNDO, REDO, HINT in the top bar",
    },
    { "SCORE",
      "Best time for each level, no hints used.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.sudoku.states.menu")
  Registry.play = require("games.sudoku.states.play")
  Scores.load()
  --   sd_put cifra · sd_note appunto · sd_erase cancella · sd_clash
  --   contrasto · sd_undo / sd_redo · sd_hint aiuto · sd_unit riga,
  --   colonna o riquadro completi · sd_won fine · sd_record record
  Sfx.define("sd_put",    Sfx.pluck(587, 0.09, Sfx.tri, 0.2),            587, "tri")
  Sfx.define("sd_note",   Sfx.pluck(1175, 0.04, Sfx.sine, 0.1),         1175, "sine")
  Sfx.define("sd_erase",  Sfx.pluck(330, 0.07, Sfx.sine, -0.3),          330, "sine")
  Sfx.define("sd_clash",  Sfx.pluck(139, 0.14, Sfx.square, 0.2),         139, "square")
  Sfx.define("sd_undo",   Sfx.pluck(392, 0.08, Sfx.sine, -0.5),          392, "sine")
  Sfx.define("sd_redo",   Sfx.pluck(392, 0.08, Sfx.sine, 0.5),           392, "sine")
  Sfx.define("sd_hint",   Sfx.bell(880, 0.3),                            880, "fm")
  Sfx.define("sd_unit",   Sfx.arp({ 587, 784, 988 }, 0.05, Sfx.sine),    784, "sine")
  Sfx.define("sd_won",    Sfx.arp({ 523, 659, 784, 988, 1175 }, 0.08, Sfx.tri), 988, "tri")
  Sfx.define("sd_record", Sfx.bell(1047, 0.8),                          1047, "fm")
end

-- opts dai test: { demo = true } | { screen = "play" | "notes" | "pause" | "gameover" }
function Game.start(opts)
  opts = opts or {}
  local scr = opts.screen
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo", level = 1 })
  elseif scr == "play" or scr == "notes" or scr == "pause" or scr == "gameover" then
    StateManager.switch(Registry.play, { mode = "play", level = 2, preview = scr })
  else
    StateManager.switch(Registry.menu)
  end
end

-- Icona: un riquadro 3x3 dove le cifre mancanti compaiono una alla volta
local DIGITS = { 4, 9, 1, 7, 5, 3, 2, 8, 6 }
local ORDER  = { [2] = 1, [4] = 2, [6] = 3, [8] = 4, [9] = 5 }   -- le altre ci sono già

function Game.icon(x, y, w, h)
  local c = math.floor(math.min(w, h - 6) / 3)
  local x0, y0 = math.floor(x + (w - 3 * c) / 2), math.floor(y + (h - 3 * c) / 2)
  love.graphics.setColor(Ui.C.white)
  love.graphics.rectangle("fill", x0, y0, 3 * c, 3 * c)
  love.graphics.setColor(Ui.C.line)
  for i = 1, 2 do
    love.graphics.line(x0 + i * c, y0, x0 + i * c, y0 + 3 * c)
    love.graphics.line(x0, y0 + i * c, x0 + 3 * c, y0 + i * c)
  end
  love.graphics.setColor(Ui.C.ink)
  love.graphics.setLineWidth(2)
  love.graphics.rectangle("line", x0, y0, 3 * c, 3 * c)
  love.graphics.setLineWidth(1)
  local shown = math.floor(Ui.time / 0.7) % 8
  for i, d in ipairs(DIGITS) do
    if not ORDER[i] or ORDER[i] <= shown then
      -- testo e non punti: a metà misura (nel mosaico della categoria)
      -- i punti sarebbero più piccoli di un pixel e sparirebbero
      Ui.text(tostring(d), x0 + (i - 1) % 3 * c, y0 + math.floor((i - 1) / 3) * c + c / 2 - 12,
        ORDER[i] and Ui.C.accent or Ui.C.ink, Fonts.bold, "center", c)
    end
  end
end

return Game
