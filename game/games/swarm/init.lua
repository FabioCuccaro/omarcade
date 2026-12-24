-- =========================================================
-- games/swarm/init.lua – la "scheda" di SWARM
-- Un piccolo tower defense: gli insetti marciano verso il core, tu
-- costruisci torri lungo il sentiero e decidi come spendere i soldi.
-- Stessi campi di ogni gioco: id, title, info, load(), start(opts), icon()
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.swarm.registry")
local Scores       = require("games.swarm.scores")
local Sprites      = require("games.swarm.sprites")
local S            = require("games.swarm.settings")

local Game = {
  id    = "swarm",
  title = "SWARM",
  info  = "DEFEND · 1P",
  category = "arcade",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Bugs march along the road to the core.",
      "Build towers and survive 15 waves.",
    },
    { "TOWERS",
      "DART fast, one bug at a time",
      "BLAST hits groups, not flyers",
      "CHILL slows the bugs around it",
      "LANCE reaches far, ignores armor",
      "Each has 3 levels. Selling gives 70%",
    },
    { "BUGS",
      "Beetles wear armor: darts barely hurt",
      "Moths fly straight to the core",
      "A dying queen frees her mites",
    },
    { "MONEY",
      "Kills and finished waves pay",
      "Savings earn 10% per wave, up to 30",
      "Calling a wave early pays 15",
    },
    { "KEYS",
      "1-4 tower · arrows + ENTER place it",
      "U upgrade · X sell · N next wave",
      "F speed · P pause · ESC back",
    },
    { "TOUCH",
      "Pick a tower, tap or drag to aim,",
      "then BUILD (or tap the square again)",
      "Tap a tower to upgrade or sell it",
    },
  },
}

function Game.load()
  Registry.menu = require("games.swarm.states.menu")
  Registry.play = require("games.swarm.states.play")
  Scores.load()

  -- Suoni (prefisso sw_): un colpo per torre (bassi: suonano spesso),
  -- costruire, potenziare, vendere, no; insetto morto, regina, morso
  Sfx.define("sw_dart",  Sfx.pluck(740, 0.03, Sfx.tri, 0.5),                 740, "tri")
  Sfx.define("sw_blast", Sfx.pluck(110, 0.16, Sfx.square, 1.2),              110, "square")
  Sfx.define("sw_chill", Sfx.pluck(988, 0.10, Sfx.sine, 0.2),                988, "sine")
  Sfx.define("sw_lance", Sfx.pluck(392, 0.12, Sfx.square, 2),                392, "square")
  Sfx.define("sw_build", Sfx.arp({ 262, 392 }, 0.05, Sfx.tri),               330, "tri")
  Sfx.define("sw_up",    Sfx.arp({ 392, 523, 659 }, 0.05, Sfx.tri),          523, "tri")
  Sfx.define("sw_sell",  Sfx.arp({ 392, 294 }, 0.06, Sfx.tri),               330, "tri")
  Sfx.define("sw_no",    Sfx.pluck(147, 0.10, Sfx.square, 0.3),              147, "square")
  Sfx.define("sw_kill",  Sfx.click(0.05),                                    900, "noise")
  Sfx.define("sw_queen", Sfx.arp({ 523, 392, 262, 131 }, 0.07, Sfx.square),  262, "square")
  Sfx.define("sw_leak",  Sfx.pluck(196, 0.4, Sfx.square, 1.5),               196, "square")
  Sfx.define("sw_wave",  Sfx.arp({ 196, 196, 294 }, 0.09, Sfx.tri),          220, "tri")
  Sfx.define("sw_clear", Sfx.arp({ 440, 554, 659 }, 0.07, Sfx.tri),          554, "tri")
end

-- opts dai test: { demo = true } | { screen = "play" | "tower" | "pause" | "gates" | "gameover" | "lost" }
local PREVIEWS = { play = 2, tower = 1, pause = 1, gates = 3, gameover = 1, lost = 3 }
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo", map = S.DEFAULT_MAP })
  elseif PREVIEWS[opts.screen] then
    StateManager.switch(Registry.play, { mode = "play", map = PREVIEWS[opts.screen], preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Icona: una fila di formiche passa sotto una torre che le segue
-- ---------------------------------------------------------
function Game.icon(x, y, w, h)
  local u = math.min(w, h * 1.5) / 60
  local cx, cy = x + w / 2, y + h / 2
  local c = Sprites.colors()
  love.graphics.setColor(c.edge)
  love.graphics.rectangle("fill", cx - 30 * u, cy + 3 * u, 60 * u, 14 * u, 3 * u)
  love.graphics.setColor(c.road)
  love.graphics.rectangle("fill", cx - 30 * u, cy + 4 * u, 60 * u, 12 * u, 3 * u)
  local walk = (Ui.time * 6) % 18
  for i = 0, 2 do
    Sprites.bug("ant", cx + (-22 + i * 18 + walk - 4) * u, cy + 10 * u, 12 * u, 0, Ui.time * 0.5)
  end
  Sprites.tower("dart", cx, cy - 8 * u, 21 * u, nil, math.atan2(18, -13 + walk))
end

return Game
