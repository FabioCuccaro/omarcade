-- =========================================================
-- core/display.lua
-- Scopo: le IMPOSTAZIONI GRAFICHE (schermata GRAPHICS del launcher),
-- salvate nella cartella dei salvataggi tra un avvio e l'altro.
--
--   vsync      ON / OFF     aspetta lo schermo prima di mostrare il frame
--                           (niente "strappi"; con OFF serve un limite FPS)
--   fps        60 / 120 / 144 / 240 / OFF   tetto ai frame al secondo
--                           (vale solo con VSYNC OFF)
--   antialias  OFF / 2X / 4X / 8X           bordi lisci delle forme (MSAA).
--                           Su un 4K il 4X costa parecchio alla scheda
--                           video: 2X basta e avanza.
--
-- Perché NON ci sono FIT / INTEGER / STRETCH o un filtro SHARP/SMOOTH:
-- OmArcade non disegna su una tela piccola poi ingrandita. Ogni forma e
-- ogni font vengono disegnati direttamente ai pixel veri della finestra
-- (vedi screen.lua e fonts.lua), quindi non c'è niente da stirare né
-- da filtrare: a qualunque dimensione l'immagine è già nitida.
-- Lo schermo intero resta F11 (o la riga DISPLAY della schermata).
--
--   orientation AUTO / PORTRAIT / LANDSCAPE  (riga visibile sul telefono)
--                           AUTO segue il telefono (e il suo blocco
--                           rotazione); PORTRAIT e LANDSCAPE chiedono
--                           ad Android di tenerlo in quel verso. In più
--                           LANDSCAPE non usa mai la tela verticale,
--                           anche se lo schermo è più alto che largo.
--
--   theme      LIGHT / DARK / PAPER / TABLE  l'aspetto di tutta la piattaforma
--                           (vedi core/theme.lua). DEFAULTS non lo tocca:
--                           è un gusto, non una questione di velocità.
--   tiles      PHOTO / ICON  i quadrati del launcher: la partita o il disegno
--                           (vedi launcher/tiles.lua). Un gusto anche questo.
-- =========================================================

local Save = require("core.save")
local Theme = require("core.theme")

local M = {}

local FILE = "arcade-graphics.txt"

-- I valori possibili, nell'ordine in cui girano premendo ENTER / ← →
M.CHOICES = {
  vsync     = { true, false },
  fps       = { 60, 120, 144, 240, 0 },      -- 0 = nessun limite
  antialias = { 0, 2, 4, 8 },
  orientation = { "auto", "portrait", "landscape" },
  theme     = { "light", "dark", "paper", "table" },
  tiles     = { "photo", "icon" },
}

-- Valori di partenza: buoni per tutti, anche per un 4K
M.DEFAULTS = { vsync = true, fps = 0, antialias = 2, orientation = "auto" }

M.values = { theme = "light", tiles = "photo" }
for k, v in pairs(M.DEFAULTS) do M.values[k] = v end

-- Testo da mostrare per un valore
function M.label(key, value)
  if value == nil then value = M.values[key] end
  if key == "vsync" then return value and "ON" or "OFF" end
  if key == "fps" then return value == 0 and "OFF" or tostring(value) end
  if key == "antialias" then return value == 0 and "OFF" or (value .. "X") end
  if key == "orientation" or key == "theme" or key == "tiles" then return value:upper() end
  return tostring(value)
end

-- ---------------------------------------------------------
-- Lettura e scrittura del file ("chiave valore" su ogni riga).
-- Un file rotto o un valore strano non fa danni: resta il default.
-- ---------------------------------------------------------
local function parse(key, text)
  for _, v in ipairs(M.CHOICES[key]) do
    if M.label(key, v) == text then return v end
  end
  return nil
end

function M.load()
  if not (love.filesystem and love.filesystem.getInfo(FILE)) then return end
  for key, text in love.filesystem.read(FILE):gmatch("(%w+)%s+(%w+)") do
    if M.CHOICES[key] then
      local v = parse(key, text)
      if v ~= nil then M.values[key] = v end
    end
  end
end

function M.save()
  local lines = {}
  for _, key in ipairs({ "vsync", "fps", "antialias", "orientation", "theme", "tiles" }) do
    lines[#lines + 1] = key .. " " .. M.label(key)
  end
  Save.write(FILE, table.concat(lines, "\n") .. "\n")
end

-- ---------------------------------------------------------
-- Applica le scelte alla finestra.
-- L'antialias cambia il "modo" della finestra (LÖVE ricrea il
-- contesto grafico): lo facciamo solo se è davvero diverso.
-- ---------------------------------------------------------
function M.apply()
  Theme.set(M.values.theme)
  local Fonts = require("core.fonts")
  Fonts.use(Fonts.scale)
  if not (love.window and love.window.isOpen and love.window.isOpen()) then return end
  local w, h, flags = love.window.getMode()
  if (flags.msaa or 0) ~= M.values.antialias then
    flags.msaa = M.values.antialias
    love.window.updateMode(w, h, flags)
  end
  love.window.setVSync(M.values.vsync and 1 or 0)
  M.applyOrientation(forced)
end

-- ---------------------------------------------------------
-- Orientamento (solo telefono). Per SDL una finestra
-- "ridimensionabile" può girare in tutti i versi (AUTO, come in
-- conf.lua); una fissa resta nel verso delle sue misure: più larga
-- che alta = orizzontale, più alta che larga = verticale.
-- All'avvio la finestra è già AUTO: si cambia solo se serve.
--
-- force = "landscape": le schermate solo orizzontali (campo
-- landscape = true nello stato, es. il solitario) bloccano il
-- telefono in orizzontale; main.lua lo chiama a ogni cambio di
-- schermata, quindi all'uscita torna la scelta di GRAPHICS.
-- ---------------------------------------------------------
local appliedOrientation = "auto"
local forced = nil     -- resta valido se le opzioni cambiano a partita aperta

function M.applyOrientation(force)
  forced = force
  local os = love.system and love.system.getOS()
  if os ~= "Android" and os ~= "iOS" then return end
  local o = force or M.values.orientation
  if o == appliedOrientation then return end
  local w, h, flags = love.window.getMode()
  local lo, hi = math.min(w, h), math.max(w, h)
  if o == "portrait" then w, h = lo, hi elseif o == "landscape" then w, h = hi, lo end
  flags.resizable = (o == "auto")
  love.window.updateMode(w, h, flags)
  appliedOrientation = o
end

-- Passa al valore dopo (d = 1) o prima (d = -1), salva e applica
function M.cycle(key, d)
  local list = M.CHOICES[key]
  local idx = 1
  for i, v in ipairs(list) do if v == M.values[key] then idx = i end end
  M.values[key] = list[(idx - 1 + (d or 1)) % #list + 1]
  M.save()
  M.apply()
end

-- ---------------------------------------------------------
-- Limite FPS: da chiamare all'inizio di love.update.
-- Se il frame è arrivato troppo presto, aspetta il giusto.
-- Con VSYNC ON non serve (ci pensa lo schermo).
-- ---------------------------------------------------------
local nextFrame = nil

function M.limit()
  local cap = M.values.fps
  if M.values.vsync or cap == 0 then nextFrame = nil return end
  local now = love.timer.getTime()
  if nextFrame and nextFrame > now then
    love.timer.sleep(nextFrame - now)
    now = nextFrame
  end
  -- se siamo molto in ritardo (finestra trascinata) non "recuperiamo"
  nextFrame = (nextFrame or now) + 1 / cap
  if nextFrame < now then nextFrame = now + 1 / cap end
end

return M
