-- =========================================================
-- games/codebreaker/init.lua – la "scheda" di Codebreaker
-- Indovina il codice segreto: ogni tentativo ti dice quanti
-- simboli sono al posto giusto e quanti ci sono ma altrove.
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.codebreaker.registry")
local Scores       = require("games.codebreaker.scores")
local Pegs         = require("games.codebreaker.pegs")
local S            = require("games.codebreaker.settings")

local Game = {
  id    = "codebreaker",
  title = "CODEBREAKER",
  info  = "GUESS THE CODE · 1P",
  category = "logic",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Find the secret code of 4 symbols",
      "(5 in HARD) in 10 tries.",
    },
    { "CLUES",
      "Orange dot: right symbol, right place.",
      "Ring: right symbol, wrong place.",
      "Small grey dot: not in the code.",
    },
    { "KEYS",
      "1-6 put a symbol · ←/→ move the slot",
      "↑/↓ change it · BKSP delete · ENTER try",
    },
    { "TOUCH",
      "Use the keypad: 1-6, DEL, OK",
      "Tap a slot in the row to pick it",
    },
    { "LEVELS",
      "EASY: no repeats. NORMAL: repeats.",
      "HARD: 5 symbols, with repeats.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.codebreaker.states.menu")
  Registry.play = require("games.codebreaker.states.play")
  Scores.load()

  -- Suoni (prefisso cb_): ogni simbolo ha la sua nota, come un tastierino
  for i, f in ipairs(S.NOTES) do
    Sfx.define("cb_key" .. i, Sfx.pluck(f, 0.25, Sfx.tri, 0.2), f, "tri")
  end
  Sfx.define("cb_del",   Sfx.click(0.04),                          2000, "noise")
  Sfx.define("cb_exact", Sfx.pluck(1047, 0.10, Sfx.sine, 0.3),     1047, "sine")
  Sfx.define("cb_near",  Sfx.pluck(523, 0.10, Sfx.square, 0.2),    523, "square")
  Sfx.define("cb_none",  Sfx.pluck(196, 0.08, Sfx.sine, 0.1),      196, "sine")
  Sfx.define("cb_bad",   Sfx.pluck(98, 0.25, Sfx.square, 1.0),     98, "square")
  Sfx.define("cb_won",   Sfx.arp({ 523, 659, 784, 1047, 1319 }, 0.07, Sfx.tri), 1047, "tri")
  Sfx.define("cb_lost",  Sfx.arp({ 392, 330, 262, 196 }, 0.12, Sfx.square), 262, "square")
  Sfx.define("cb_record", Sfx.bell(1047, 0.8),                     1047, "fm")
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
-- Icona: tre righe di tentativi; l'ultima si riempie un piolo
-- alla volta e poi si accendono i segnalini
-- ---------------------------------------------------------
local ROWS = { { 1, 2, 3, 4 }, { 4, 5, 3, 1 }, { 4, 6, 3, 2 } }
local MARKS = { { "near", "near", "exact" }, { "exact", "exact", "near" }, { "exact", "exact", "exact", "exact" } }

function Game.icon(x, y, w, h)
  local d = math.floor(math.min(w / 7, h / 4.2))
  local step = math.floor(Ui.time / 0.45) % 10
  local ox = x + (w - (4 * d * 1.2 + d * 1.4)) / 2 + d / 2
  for r, row in ipairs(ROWS) do
    local cy = y + h / 2 + (r - 2) * d * 1.25
    local shown = r < 3 and 4 or math.min(4, step)
    for i = 1, 4 do
      local cx = ox + (i - 1) * d * 1.2
      if i <= shown then Pegs.draw(row[i], cx, cy, d) else Pegs.hole(cx, cy, d) end
    end
    local lit = r < 3 and 4 or math.max(0, step - 5)
    for k = 1, 4 do
      local mx = ox + 4 * d * 1.2 + ((k - 1) % 2) * d * 0.55
      local my = cy - d * 0.27 + math.floor((k - 1) / 2) * d * 0.55
      Pegs.mark(k <= lit and MARKS[r][k] or nil, mx, my, d * 0.2)
    end
  end
end

return Game
