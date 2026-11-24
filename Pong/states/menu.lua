-- =========================================================
-- Stato: MENU
-- Scopo: schermata iniziale, scelta della modalità.
-- =========================================================

local Registry     = require("registry")
local StateManager = require("state_manager")
local Settings     = require("settings")
local Fonts        = require("fonts")

local M = {}

function M.enter(previousState, params)
  print("Entered state: menu")
end

-- ---------------------------------------------------------
-- Disegna una riga di testo centrata orizzontalmente.
-- ---------------------------------------------------------
local function centered(text, font, y)
  love.graphics.setFont(font)
  love.graphics.printf(text, 0, y, Settings.WIDTH, "center")
end

function M.draw()
  love.graphics.setColor(1, 1, 1)
  centered("PONG", Fonts.large, 120)
  centered("1  -  Gioca contro il computer", Fonts.medium, 260)
  centered("2  -  Due giocatori", Fonts.medium, 310)
  centered("Esc  -  Esci", Fonts.medium, 360)
  centered("Primo a " .. Settings.WIN_SCORE .. " punti vince", Fonts.small, 460)
end

function M.keypressed(key)
  if key == "1" then
    StateManager.switch(Registry.play, { mode = "cpu" })
  elseif key == "2" then
    StateManager.switch(Registry.play, { mode = "2p" })
  elseif key == "escape" then
    love.event.quit()
  end
end

return M
