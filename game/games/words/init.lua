-- =========================================================
-- games/words/init.lua – la "scheda" di WORDS
-- Indovina la parola inglese di cinque lettere: ogni tentativo
-- colora le lettere (giusta, al posto sbagliato, assente).
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.words.registry")
local Scores       = require("games.words.scores")
local Tiles        = require("games.words.tiles")
local S            = require("games.words.settings")

local Game = {
  id    = "words",
  title = "WORDS",
  info  = "5 LETTERS · 1P",
  category = "logic",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Guess the secret 5-letter word.",
      "Each try must be a real word.",
    },
    { "CLUES",
      "Orange: right letter, right place.",
      "Orange border: in the word, wrong place.",
      "Grey: not in the word.",
    },
    { "KEYS",
      "A-Z type · BKSP delete · ENTER try",
      "TAB pause (P is a letter) · ESC menu",
    },
    { "TOUCH",
      "Type on the keyboard under the grid",
    },
    { "LEVELS",
      "EASY 7 tries · NORMAL 6 tries",
      "HARD 6 tries, found letters must be used",
    },
  },
}

function Game.load()
  Registry.menu = require("games.words.states.menu")
  Registry.play = require("games.words.states.play")
  Scores.load()

  -- Suoni (prefisso w_): ogni tasto ha la sua nota, le caselle che
  -- si girano suonano secondo il colore
  Sfx.define("w_key",     Sfx.pluck(523, 0.06, Sfx.tri, 0.3),        523, "tri")
  Sfx.define("w_del",     Sfx.click(0.04),                            2000, "noise")
  Sfx.define("w_exact",   Sfx.pluck(1047, 0.10, Sfx.sine, 0.3),      1047, "sine")
  Sfx.define("w_present", Sfx.pluck(659, 0.10, Sfx.square, 0.2),     659, "square")
  Sfx.define("w_absent",  Sfx.pluck(196, 0.08, Sfx.sine, 0.1),       196, "sine")
  Sfx.define("w_bad",     Sfx.pluck(98, 0.25, Sfx.square, 1.0),      98, "square")
  Sfx.define("w_won",     Sfx.arp({ 523, 659, 784, 1047, 1319 }, 0.07, Sfx.tri), 1047, "tri")
  Sfx.define("w_lost",    Sfx.arp({ 392, 330, 262, 196 }, 0.12, Sfx.square), 262, "square")
  Sfx.define("w_record",  Sfx.bell(1047, 0.8),                        1047, "fm")
end

-- opts dai test: { demo = true } | { screen = "play" | "pause" | "gameover" | "lost" }
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif opts.screen == "play" or opts.screen == "pause" or opts.screen == "gameover" or opts.screen == "lost" then
    StateManager.switch(Registry.play, { mode = "play", level = S.DEFAULT_LEVEL, preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: tre righe di caselle; l'ultima si gira una alla volta
-- ---------------------------------------------------------
local ROWS = {
  { "c", "r", "a", "n", "e" }, { "s", "h", "o", "u", "t" }, { "w", "o", "r", "d", "s" } }
local MARKS = {
  { "absent", "present", "absent", "absent", "absent" },
  { "present", "absent", "exact", "absent", "absent" },
  { "exact", "exact", "exact", "exact", "exact" } }

function Game.icon(x, y, w, h)
  local s = math.floor(math.min((w - 12) / 5.6, h / 3.9))
  local step = s * 1.15
  local ox = x + (w - (4 * step + s)) / 2
  local oy = y + (h - (2 * step + s)) / 2
  local t = math.floor(Ui.time / 0.35) % 12
  for r = 1, 3 do
    for i = 1, 5 do
      local mark = MARKS[r][i]
      if r == 3 and i > t - 2 then mark = nil end
      Tiles.tile((r < 3 or i <= t) and ROWS[r][i] or nil, mark, ox + (i - 1) * step, oy + (r - 1) * step, s)
    end
  end
end

return Game
