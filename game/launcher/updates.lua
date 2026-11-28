-- =========================================================
-- launcher/updates.lua – la schermata UPDATES ("check for updates")
-- Dal launcher: tasto U, oppure clic sulla pillola UPDATES in alto.
--
-- Mostra lo stato in grande (a punti), la versione che hai e
-- quella su GitHub, e una lista di azioni come i menu dei giochi:
--   CHECK    controlla adesso (solo quando lo chiedi tu)
--   UPDATE   installa la versione nuova (se c'è e si può)
--   RESTART  riavvia OmArcade dopo l'aggiornamento
--   BACK     torna ai giochi
-- Il lavoro vero lo fa core/update.lua, in un thread.
-- =========================================================

local Registry     = require("core.registry")
local StateManager = require("core.state_manager")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local Update       = require("core.update")

local M = {}

local BLOCK_W = 560       -- larghezza del blocco centrale
local ROW_H = 34

local selected = 1
local cursorY = nil
local lastMouse = { x = -1, y = -1 }
local lastStatus = nil

-- Parola grande e frase di spiegazione per ogni stato
local WORDS = {
  idle = "UPDATES", checking = "CHECKING", uptodate = "UP TO DATE",
  available = "NEW VERSION", offline = "OFFLINE", auth = "SIGN IN",
  nogit = "NO GIT", norepo = "NO REPO", error = "ERROR",
  updating = "UPDATING", updated = "RESTART", failed = "FAILED",
  apk = "NEW APK",
}

local function sentence()
  local s, info, ctx = Update.status, Update.info, Update.ctx
  -- Telefono: si aggiorna installando un APK nuovo, non da qui
  if s == "apk" or (ctx and ctx.installer == "apk") then
    return "ON ANDROID A NEW VERSION IS A NEW APK.",
      "DOWNLOAD IT FROM GITHUB ACTIONS, INSTALL IT OVER THIS ONE."
  end
  if s == "idle" then
    return "PRESS ENTER TO CHECK GITHUB FOR A NEWER VERSION.",
      "NOTHING IS DOWNLOADED WITHOUT ASKING."
  elseif s == "checking" then
    return "ASKING GITHUB FOR THE LATEST VERSION OF MAIN" .. string.rep(".", math.floor(Ui.time * 3) % 4), ""
  elseif s == "uptodate" then
    return "YOU HAVE THE LATEST VERSION.", ""
  elseif s == "available" then
    local n = info.behind
    local what = n and string.format("%d NEW %s ON MAIN.", n, n == 1 and "CHANGE" or "CHANGES")
      or "A NEWER VERSION IS ON MAIN."
    if Update.canApply(ctx, s, info) then return what, "PRESS ENTER TO INSTALL IT." end
    if info.branch and info.branch ~= Update.BRANCH then
      return what, "YOU ARE ON BRANCH " .. info.branch:upper() .. ": SWITCH TO MAIN, THEN git pull"
    end
    return what, Update.manualHint(ctx)
  elseif s == "offline" then
    return "NO CONNECTION TO GITHUB.", "CHECK THE NETWORK AND TRY AGAIN."
  elseif s == "auth" then
    return "GITHUB DID NOT LET US IN (PRIVATE REPO).", "SIGN IN ONCE IN A TERMINAL: gh auth login"
  elseif s == "nogit" then
    return "GIT IS NEEDED TO CHECK FOR UPDATES.", "INSTALL GIT AND TRY AGAIN."
  elseif s == "norepo" then
    return "THIS COPY DOES NOT COME FROM A GIT CLONE.", Update.manualHint(ctx)
  elseif s == "error" then
    return "SOMETHING WENT WRONG:", (info.message or "?")
  elseif s == "updating" then
    return "DOWNLOADING AND INSTALLING" .. string.rep(".", math.floor(Ui.time * 3) % 4),
      "DON'T CLOSE OMARCADE."
  elseif s == "updated" then
    return "UPDATE INSTALLED.", "PRESS ENTER TO RESTART OMARCADE."
  elseif s == "failed" then
    return (info.message or "THE UPDATE DID NOT WORK."), Update.manualHint(ctx)
  end
  return "", ""
end

-- Le azioni possibili adesso (cambiano con lo stato)
local function items()
  local s = Update.status
  local list = {}
  if s == "updated" then
    list[#list + 1] = { id = "restart", tag = "RESTART", text = "Reload OmArcade with the new version" }
  end
  if Update.canApply(Update.ctx, s, Update.info) then
    list[#list + 1] = { id = "apply", tag = "UPDATE", text = "Download and install it now" }
  end
  local apk = Update.ctx and Update.ctx.installer == "apk"
  if s ~= "updated" and not apk then
    local text = "Check GitHub for a newer version"
    if Update.busy() then text = "Working..." elseif s ~= "idle" then text = "Check again" end
    list[#list + 1] = { id = "check", tag = "CHECK", text = text }
  end
  list[#list + 1] = { id = "back", tag = "BACK", text = "Back to the game collection" }
  return list
end

-- Posizione del blocco centrale nel display allargato
local function block()
  local fx, fy, fw, fh = Screen.field()
  local bh = 300
  return fx + (fw - BLOCK_W) / 2, fy + math.max(16, (fh - bh) / 2)
end

local function listY()
  local _, by = block()
  return by + 168
end

function M.enter(previousState, params)
  print("Entered state: updates")
  selected = 1
  cursorY = nil
  lastStatus = Update.status
  lastMouse.x, lastMouse.y = Screen.mouse()
  if not Update.ctx then Update.ctx = Update.detect() end
  if Update.ctx.installer == "apk" then Update.check() end   -- mette solo lo stato "apk"
  lastStatus = Update.status
end

local function back()
  Sfx.play("select", 0.5)
  StateManager.switch(Registry.launcher)
end

local function choose(index)
  local item = items()[index]
  if not item then return end
  if item.id == "back" then
    back()
  elseif item.id == "check" then
    if Update.busy() then Sfx.play("select", 0.5) return end
    Sfx.play("select")
    Update.check()
  elseif item.id == "apply" then
    Sfx.play("select")
    Update.apply()
  elseif item.id == "restart" then
    Sfx.play("select")
    Update.restart()
  end
end

-- Quale riga c'è sotto il mouse? (coordinate della tela)
local function rowAt(x, y)
  local bx = block()
  if x < bx - 4 or x > bx + BLOCK_W then return nil end
  local i = math.floor((y - listY() + 6) / ROW_H) + 1
  return items()[i] and i or nil
end

function M.update(dt)
  -- Lo stato è cambiato (es. trovato un aggiornamento): la
  -- selezione torna alla prima azione, che è quella giusta
  if Update.status ~= lastStatus then
    lastStatus = Update.status
    selected = 1
    if Update.status == "uptodate" or Update.status == "updated" then Sfx.play("select") end
  end
  local list = items()
  if selected > #list then selected = #list end

  local target = listY() + (selected - 1) * ROW_H
  cursorY = cursorY and cursorY + (target - cursorY) * (1 - math.exp(-dt * 18)) or target

  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local i = rowAt(mx, my)
    if i and i ~= selected then selected = i; Sfx.play("move") end
  end
end

-- Accorcia un testo troppo lungo (es. un errore di git) con "..."
local function fit(text, font)
  if Fonts.width(font, text) <= BLOCK_W then return text end
  while #text > 1 and Fonts.width(font, text .. "...") > BLOCK_W do text = text:sub(1, -2) end
  return text .. "..."
end

-- Riga "etichetta ........ valore"
local function infoRow(label, value, x, y, color)
  Ui.text(label, x, y, Ui.C.mid, Fonts.tiny)
  Ui.text(value, x + 130, y, color or Ui.C.ink, Fonts.tiny)
end

function M.draw()
  local s, info = Update.status, Update.info
  local status = "MANUAL CHECK"
  if s == "available" then status = "UPDATE AVAILABLE" end
  Ui.header("OMARCADE", { { "GAMES", false }, { "UPDATES", true }, { "GRAPHICS", false } }, status, Update.busy() or s == "available")
  Ui.panel()

  local bx, by = block()
  local hot = (s == "available" or s == "updated")
  Dot.draw(WORDS[s] or s:upper(), bx, by, 6, hot and Ui.C.accent or Ui.C.ink, Ui.C.ghost)

  local a, b = sentence()
  Ui.text(fit(a, Fonts.small), bx, by + 58, Ui.C.ink, Fonts.small)
  Ui.text(fit(b, Fonts.small), bx, by + 80, Ui.C.mid, Fonts.small)

  -- Versioni
  local y = by + 112
  local ctx = Update.ctx or {}
  infoRow("YOU HAVE", info.localShort or (ctx.ref and ctx.ref ~= "HEAD" and ctx.ref:sub(1, 7)) or "-", bx, y)
  local latest = "-"
  if info.latest then
    latest = info.latest .. "  " .. (info.date or "")
    if info.subject and info.subject ~= "" then latest = latest .. "  " .. info.subject end
    if #latest > 60 then latest = latest:sub(1, 57) .. "..." end
  end
  if ctx.installer == "apk" then
    infoRow("BUILT", ctx.built or "-", bx, y + 18)
  else
    infoRow("LATEST ON MAIN", latest, bx, y + 18, hot and Ui.C.accent or Ui.C.ink)
  end

  -- Azioni (stessa grafica dei menu dei giochi)
  local list = items()
  local ly = listY()
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", bx - 4, (cursorY or ly) - 6, BLOCK_W, ROW_H - 6, 3)
  for i, item in ipairs(list) do
    local iy = ly + (i - 1) * ROW_H
    local active = (i == selected)
    local main = active and Ui.C.white or Ui.C.ink
    local soft = active and Ui.C.white or Ui.C.mid
    Ui.text(string.format("%02d", i), bx + 8, iy, soft, Fonts.small)
    Ui.text(item.tag, bx + 52, iy, main, Fonts.small)
    Ui.text(item.text, bx + 150, iy, soft, Fonts.small)
  end

  local spin = Update.busy() and (Ui.time * 0.8) % 1 or 0
  Ui.footer(
    { { selected / #list, "ink", "SEL", string.format("%02d", selected) },
      { spin, Update.busy() and "accent" or "mid", "NET", Update.busy() and "RUN" or "---" },
      { (Ui.time * 0.1) % 1, "white", "T", string.format("%03d", math.floor(Ui.time) % 1000) },
      Ui.volumeKnob() },
    { { "↑/↓", "SELECT" }, { "ENTER", "OK" }, { "-/+", "VOL" }, { "ESC", "BACK" } },
    { { "TAP", "CHOOSE" } })
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  local n = #items()
  if key == "up" or key == "w" then
    selected = (selected - 2) % n + 1
    Sfx.play("move")
  elseif key == "down" or key == "s" then
    selected = selected % n + 1
    Sfx.play("move")
  elseif key == "return" or key == "kpenter" or key == "space" then
    choose(selected)
  elseif tonumber(key) and items()[tonumber(key)] then
    selected = tonumber(key)
    choose(selected)
  elseif key == "escape" or key == "u" or key == "tab" then
    back()
  end
end

function M.mousepressed(x, y, button, istouch)
  if button ~= 1 then return end
  if Ui.chipAt(x, y) == 1 then back() return end
  if Ui.chipAt(x, y) == 3 then Sfx.play("select"); StateManager.switch(require("launcher.graphics")) return end
  local i = rowAt(x, y)
  if i then
    -- col dito: il primo tocco sceglie la riga, il secondo conferma
    if Ui.firstTap(istouch, i, selected) then selected = i return end
    selected = i
    choose(i)
  end
end

return M
