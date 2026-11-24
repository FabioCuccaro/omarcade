-- =========================================================
-- sfx.lua
-- Scopo: effetti sonori generati dal codice, senza file audio.
-- Come funziona: riempiamo un buffer di campioni con un'onda quadra
-- (il classico "beep" anni '70) e la sfumiamo verso la fine.
-- =========================================================

local M = {}

local sounds = {}

-- ---------------------------------------------------------
-- Crea un suono "beep".
-- Parametri:
--   freq     = frequenza in Hz (più alta = più acuto)
--   duration = durata in secondi
-- ---------------------------------------------------------
local function makeBeep(freq, duration)
  local rate = 44100
  local samples = math.floor(rate * duration)
  local data = love.sound.newSoundData(samples, rate, 16, 1)

  for i = 0, samples - 1 do
    local t = i / rate
    -- Onda quadra: +1 per metà periodo, -1 per l'altra metà
    local wave = (math.sin(2 * math.pi * freq * t) >= 0) and 1 or -1
    -- Sfumatura lineare per evitare il "click" finale
    local fade = 1 - i / samples
    data:setSample(i, wave * 0.25 * fade)
  end

  return love.audio.newSource(data, "static")
end

-- ---------------------------------------------------------
-- Da chiamare UNA volta, in love.load().
-- ---------------------------------------------------------
function M.load()
  sounds.paddle = makeBeep(440, 0.06)  -- colpo di racchetta
  sounds.wall   = makeBeep(220, 0.05)  -- rimbalzo sul muro
  sounds.score  = makeBeep(110, 0.35)  -- punto
end

-- ---------------------------------------------------------
-- Suona un effetto per nome: "paddle", "wall" o "score".
-- clone() permette di sovrapporre due suoni uguali ravvicinati.
-- ---------------------------------------------------------
function M.play(name)
  local s = sounds[name]
  if s then
    s:clone():play()
  end
end

return M
