-- =========================================================
-- games/memory/init.lua – la "scheda" di MEMORY
-- Le coppie da ritrovare, con le carte di Solitaire (core/cards.lua).
-- Da soli, contro il computer o in due. Suoni: prefisso mm_.
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Cards        = require("core.cards")
local Registry     = require("games.memory.registry")
local Scores       = require("games.memory.scores")
local S            = require("games.memory.settings")

local Game = {
  id    = "memory",
  title = "MEMORY",
  info  = "FIND PAIRS · 1-2P",
  category = "cards",
  rules = {
    { "GOAL",
      "Turn two cards at a time and find",
      "all the pairs.",
      "A pair is the same number in the same",
      "color: 7 of hearts + 7 of diamonds.",
    },
    { "TURNS",
      "A pair stays open. Two different cards",
      "are covered again: remember them.",
      "Against the CPU or a friend, a pair",
      "gives you another go. Most pairs wins.",
    },
    { "LEVELS",
      "EASY 9 pairs, NORMAL 12, HARD 18.",
      "The CPU remembers more on each level,",
      "but only cards that were turned.",
    },
    { "KEYS",
      "Arrows or WASD move · ENTER turn",
      "P pause · ESC menu",
    },
    { "TOUCH",
      "Tap a card to turn it",
    },
    { "SCORE",
      "Alone: fewest tries and best time.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.memory.states.menu")
  Registry.play = require("games.memory.states.play")
  Scores.load()
  --   mm_flip carta girata · mm_pair coppia · mm_miss diverse
  --   mm_cover ricoperte · mm_win / mm_lose fine · mm_record record
  Sfx.define("mm_flip",   Sfx.click(0.05),                               1500, "noise")
  Sfx.define("mm_pair",   Sfx.arp({ 659, 988 }, 0.07, Sfx.sine),          988, "sine")
  Sfx.define("mm_miss",   Sfx.pluck(196, 0.14, Sfx.tri, 0.3),             196, "tri")
  Sfx.define("mm_cover",  Sfx.click(0.03),                               1000, "noise")
  Sfx.define("mm_win",    Sfx.arp({ 523, 659, 784, 1047, 1319 }, 0.07, Sfx.tri), 1047, "tri")
  Sfx.define("mm_lose",   Sfx.arp({ 392, 330, 262 }, 0.1, Sfx.tri),       262, "tri")
  Sfx.define("mm_record", Sfx.bell(1047, 0.8),                           1047, "fm")
end

-- opts dai test: { demo = true } | { screen = "play" | "versus" | "pause" | "gameover" }
function Game.start(opts)
  opts = opts or {}
  local scr = opts.screen
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo", level = S.DEFAULT_LEVEL })
  elseif scr == "play" or scr == "versus" or scr == "pause" or scr == "gameover" then
    StateManager.switch(Registry.play, { mode = scr == "versus" and "cpu" or "play", level = S.DEFAULT_LEVEL, preview = scr })
  else
    StateManager.switch(Registry.menu)
  end
end

-- Icona: tre carte, e ogni tanto si scoprono le due uguali
local FACES = { { r = 7, s = 1 }, false, { r = 7, s = 2 } }

function Game.icon(x, y, w, h)
  local ch = math.min(h - 10, (w - 20) / 3 / S.RATIO)
  local cw = ch * S.RATIO
  local x0 = x + (w - 3 * cw - 12) / 2
  local y0 = y + (h - ch) / 2
  local open = math.floor(Ui.time / 1.2) % 2 == 0
  for i = 1, 3 do
    local cx = x0 + (i - 1) * (cw + 6)
    if FACES[i] and open then Cards.face(FACES[i], cx, y0, cw, ch) else Cards.back(cx, y0, cw, ch) end
  end
end

return Game
