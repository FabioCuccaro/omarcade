-- =========================================================
-- Stato: GAMEOVER
-- Scopo: mostrare il vincitore e proporre una nuova partita.
-- Riceve in params: winner (1 o 2), mode, score1, score2.
-- =========================================================

local Registry     = require("games.pong.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local S            = require("games.pong.settings")
local Platform     = require("core.platform")
local Arrange      = require("core.arrange")
local Screen       = require("core.screen")

local M = {}
M.portrait = true
local FRAME_W = 440

local W, H = L.FIELD_W, L.FIELD_H

local result = nil
local timer = 0

function M.enter(previousState, params)
  result = params
  timer = 0
  print(string.format("Game over: vince il giocatore %d (%d - %d)",
    params.winner, params.score1, params.score2))

  -- Contro il computer: jingle che sale se vinci, che scende se perdi
  if params.mode == "cpu" and params.winner == 2 then
    Sfx.play("lose")
  else
    Sfx.play("win")
  end
end

function M.update(dt)
  timer = timer + dt
  -- In modalità demo si ricomincia da soli dopo 2 secondi
  if result.mode == "demo" and timer > 2 then
    StateManager.switch(Registry.play, { mode = "demo" })
  end
end

function M.draw()
  local title
  if result.mode == "cpu" then
    title = (result.winner == 1) and "YOU WIN!" or "CPU WINS"
  else
    title = "P" .. result.winner .. " WINS"
  end

  Ui.header("PONG", { { "END", true } }, "GAME OVER", false)
  Ui.panel()

  Arrange.pushFrame(FRAME_W)

  -- Il titolo "si accende" una lettera alla volta, come un display
  local shown = math.min(#title, math.floor(timer * 18))
  Dot.drawCentered(title:sub(1, shown) .. string.rep(" ", #title - shown),
    W / 2, 70, Screen.portrait and 7 or 9, Ui.C.ink, Ui.C.ghost)

  -- Punteggio finale: il vincitore in arancione
  local s1, s2 = string.format("%02d", result.score1), string.format("%02d", result.score2)
  local pitch = 7
  local c1 = result.winner == 1 and Ui.C.accent or Ui.C.ink
  local c2 = result.winner == 2 and Ui.C.accent or Ui.C.ink
  Dot.draw(s1, W / 2 - 40 - Dot.width(s1, pitch), 170, pitch, c1, Ui.C.ghost)
  Dot.drawCentered("-", W / 2, 170, pitch, Ui.C.mid)
  Dot.draw(s2, W / 2 + 40, 170, pitch, c2, Ui.C.ghost)

  Ui.text(Platform.touch and "TAP  PLAY AGAIN      BACK  MENU" or "ENTER  PLAY AGAIN      ESC  MENU",
    0, 270, Ui.C.mid, Fonts.small, "center", W)

  Arrange.pop()

  Ui.footer(
    { { result.score1 / S.WIN_SCORE, "ink", "P1", s1 },
      { result.score2 / S.WIN_SCORE, "mid", result.mode == "2p" and "P2" or "CPU", s2 },
      { 1, "white", "SET", "END" },
      Ui.volumeKnob() },
    { { "ENTER", "REPLAY" }, { "-/+", "VOL" }, { "ESC", "MENU" } },
    { { "TAP", "REPLAY" } })
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "return" or key == "kpenter" or key == "space" then
    Sfx.play("select")
    StateManager.switch(Registry.play, { mode = result.mode })
  elseif key == "escape" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

-- Un tocco (dopo un attimo, per non saltare la schermata) = rivincita
function M.mousepressed(x, y, button)
  if button == 1 and result.mode ~= "demo" and timer > 0.6 then M.keypressed("return") end
end

return M
