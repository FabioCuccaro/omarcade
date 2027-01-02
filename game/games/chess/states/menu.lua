-- =========================================================
-- Stato: MENU di Chess (il menu comune, core/cardmenu.lua)
-- GO ON riprende la partita lasciata a metà. Le pillole dicono quanto è
-- forte il computer; SIDE il colore con cui lo si sfida. Come si guarda
-- la scacchiera in due si cambia in partita, col pulsante VIEW.
-- =========================================================
local Registry     = require("games.chess.registry")
local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Pieces       = require("core.chesspieces")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Scores       = require("games.chess.scores")
local S            = require("games.chess.settings")

local names = {}
for i, v in ipairs(S.LEVELS) do names[i] = v.name end

local saved
local items = {
  { id = "cpu",      tag = "CPU",   text = "A new game against the computer" },
  { id = "2p",       tag = "2P",    text = "A new game for two, taking turns" },
  { id = "continue", tag = "GO ON", text = "" },
  { id = "side",     tag = "SIDE",  text = "" },
  { id = "demo",     tag = "DEMO",  text = "Four famous games, move by move" },
  { id = "rules",    tag = "RULES", text = "How to play · draws · keys" },
  { id = "back",     tag = "BACK",  text = "Back to the game collection" },
}

local function sideText()
  local color = Scores.best.side == 2 and "BLACK" or "WHITE"
  items[4].text = "Against the CPU you play " .. color
  items[4].phoneTag = "PLAY AS " .. color
end

local cfg
cfg = {
  title = "CHESS",
  tagline = "BEAT THE COMPUTER OR A FRIEND · CHECKMATE THE KING",
  portrait = true,
  items = items,
  modes = names, mode = S.DEFAULT_LEVEL, modeLabel = "CPU",
  enter = function()
    cfg.mode = Scores.best.level
    sideText()
    saved = Scores.loadRun()
    items[3].text = saved and string.format("Move %d, %s to play%s", math.floor(#saved.list / 2) + 1,
      saved.pos.turn == "w" and "White" or "Black", Scores.best.runlevel > 0 and " · vs CPU" or "")
      or "No game in progress"
  end,
  -- (due pezzi per lato: i Bianchi a sinistra, i Neri a destra)
  art = function(cx, cy, side)
    Pieces.draw(side == 1 and "Q" or "k", cx - 19, cy, 46)
    Pieces.draw(side == 1 and "K" or "q", cx + 19, cy, 46)
  end,
  stats = function()
    local b = Scores.best
    return string.format("VS CPU  WON %02d · LOST %02d · DRAWN %02d     2P GAMES %02d",
      b.cwon, b.clost, b.cdraw, b.white + b.black + b.draws)
  end,
  cells = function()
    local b = Scores.best
    return { { "YOU WON", b.cwon }, { "CPU WON", b.clost }, { "DRAWN", b.cdraw + b.draws }, { "2P GAMES", b.white + b.black + b.draws } }
  end,
  saved = function() return saved end,
  knob = function()
    local b = Scores.best
    local n = b.cwon + b.clost + b.cdraw
    return { n > 0 and b.cwon / n or 0, "white", "WON", string.format("%02d", b.cwon) }
  end,
  choose = function(id, mode)
    if mode ~= Scores.best.level then Scores.set("level", mode) end
    if id == "side" then
      Scores.set("side", Scores.best.side == 2 and 1 or 2)
      sideText()
      return
    end
    if id == "continue" and not saved then
      Sfx.play("ch_nope")
      Ui.toast("NO GAME IN PROGRESS")
      return
    end
    local side = Scores.best.side == 2 and "b" or "w"
    if id == "continue" then
      local level = Scores.best.runlevel
      StateManager.switch(Registry.play, { mode = level > 0 and "cpu" or "2p", saved = saved,
        level = level > 0 and level or nil, side = Scores.best.runside == 2 and "b" or "w" })
    else
      StateManager.switch(Registry.play, { mode = id, level = mode, side = side })
    end
  end,
}

return CardMenu.new(cfg)
