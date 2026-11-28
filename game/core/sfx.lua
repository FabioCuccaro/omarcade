-- =========================================================
-- core/sfx.lua
-- Scopo: un piccolo "sintetizzatore" che crea i suoni dal codice,
-- senza file audio. Ogni suono è una funzione del tempo t
-- che restituisce un campione tra -1 e 1.
--
-- Ingredienti (gli stessi di un synth vero):
--   - oscillatori: sinusoide (morbida), triangolo, quadra, rumore
--   - inviluppo: il volume parte subito e decade (exp)
--   - pitch envelope: la nota scende un po' all'inizio -> suono "pluck"
--   - FM: un'onda che modula la frequenza di un'altra -> suono "campana"
--
-- In più M.scope tiene traccia dell'ultimo suono suonato,
-- così il display può disegnare l'oscilloscopio.
--
-- Nella piattaforma: qui ci sono i suoni COMUNI (menu, vittoria...).
-- Ogni gioco aggiunge i suoi con M.define(), usando gli stessi
-- "strumenti": M.pluck, M.bell, M.arp, M.click.
-- =========================================================

local M = {}

local RATE = 44100
local TAU = 2 * math.pi
local sounds = {}

-- Ultimo suono: frequenza (per il disegno) e ampiezza che si spegne
M.scope = { freq = 220, amp = 0, shape = "sine" }

-- Volume generale da 0 a 10 (manopola arancione)
M.volume = 7

-- ---------------------------------------------------------
-- Oscillatori: fase da 0 a 1 -> campione da -1 a 1
-- ---------------------------------------------------------
function M.sine(p) return math.sin(TAU * p) end
function M.tri(p) return 1 - 4 * math.abs((p % 1) - 0.5) end
function M.square(p) return ((p % 1) < 0.5) and 1 or -1 end

-- ---------------------------------------------------------
-- Crea un suono riempiendo un buffer campione per campione.
--   duration = secondi
--   fn(t)    = funzione che dà il campione al tempo t
-- ---------------------------------------------------------
local function render(duration, fn)
  local n = math.floor(RATE * duration)
  local data = love.sound.newSoundData(n, RATE, 16, 1)
  for i = 0, n - 1 do
    local t = i / RATE
    -- Micro sfumatura agli ultimi 3 ms: evita il "click" finale
    local tail = math.min(1, (n - i) / (RATE * 0.003))
    local s = fn(t) * tail
    data:setSample(i, math.max(-1, math.min(1, s)))
  end
  return love.audio.newSource(data, "static")
end

-- ---------------------------------------------------------
-- "Pluck": nota con attacco secco, pitch che scende e coda breve.
-- ---------------------------------------------------------
function M.pluck(freq, duration, osc, drop)
  local phase = 0
  local lastT = 0
  return render(duration, function(t)
    -- La frequenza parte più alta di "drop" e scende in 15 ms
    local f = freq * (1 + drop * math.exp(-t / 0.015))
    phase = phase + f * (t - lastT)
    lastT = t
    local env = math.exp(-t / (duration * 0.3))
    return osc(phase) * env * 0.5
  end)
end

-- ---------------------------------------------------------
-- Campana FM: portante + modulante con rapporto 3.5 (metallico).
-- ---------------------------------------------------------
function M.bell(freq, duration)
  return render(duration, function(t)
    local env = math.exp(-t / (duration * 0.25))
    local mod = math.sin(TAU * freq * 3.5 * t) * 2.2 * env
    return math.sin(TAU * freq * t + mod) * env * 0.4
  end)
end

-- ---------------------------------------------------------
-- Sequenza di note (arpeggio) già "suonata" in un solo buffer.
-- ---------------------------------------------------------
function M.arp(notes, step, osc)
  local duration = #notes * step + 0.25
  return render(duration, function(t)
    local s = 0
    for i, f in ipairs(notes) do
      local start = (i - 1) * step
      if t >= start then
        local lt = t - start
        s = s + osc(f * lt) * math.exp(-lt / 0.09) * 0.35
      end
    end
    return s
  end)
end

-- ---------------------------------------------------------
-- Click di rumore: come il tasto di una drum machine.
-- ---------------------------------------------------------
function M.click(duration)
  local last = 0
  return render(duration, function(t)
    local noise = love.math.random() * 2 - 1
    -- Filtro "passa alto" grezzo: sottraggo il campione precedente
    local hp = noise - last
    last = noise
    return hp * math.exp(-t / (duration * 0.25)) * 0.25
  end)
end

-- ---------------------------------------------------------
-- Registra un suono con un nome.
--   name  = es. "paddle"
--   src   = la Source creata con M.pluck / M.bell / M.arp / M.click
--   freq  = frequenza "di disegno" per l'oscilloscopio
--   shape = "sine" | "tri" | "square" | "fm" | "noise"
-- ---------------------------------------------------------
function M.define(name, src, freq, shape)
  sounds[name] = { src = src, freq = freq, shape = shape }
end

-- ---------------------------------------------------------
-- Da chiamare UNA volta, in love.load(): i suoni comuni a tutti.
-- Note: C5 = 523 Hz, E5 = 659, G5 = 784, C6 = 1047
-- ---------------------------------------------------------
function M.load()
  M.define("move",   M.click(0.03),                          2000, "noise")
  M.define("select", M.pluck(880, 0.08, M.sine, 1.0),         880, "sine")
  M.define("win",    M.arp({523, 659, 784, 1047}, 0.09, M.sine), 784, "sine")
  M.define("lose",   M.arp({784, 659, 523, 392}, 0.11, M.tri),   392, "tri")
  M.setVolume(M.volume)
end

-- ---------------------------------------------------------
-- Suona un effetto per nome. pitch (opzionale) = 1 normale, 2 un'ottava sopra.
-- clone() permette di sovrapporre due suoni uguali ravvicinati.
-- ---------------------------------------------------------
function M.play(name, pitch)
  local s = sounds[name]
  if not s then return end
  local src = s.src:clone()
  src:setPitch(pitch or 1)
  src:play()

  M.scope.freq = s.freq * (pitch or 1)
  M.scope.shape = s.shape
  M.scope.amp = 1
end

-- ---------------------------------------------------------
-- Volume 0..10 (usa love.audio.setVolume, il volume "master").
-- ---------------------------------------------------------
function M.setVolume(v)
  M.volume = math.max(0, math.min(10, v))
  love.audio.setVolume(M.volume / 10)
end

-- ---------------------------------------------------------
-- L'oscilloscopio si spegne piano piano.
-- ---------------------------------------------------------
function M.update(dt)
  M.scope.amp = M.scope.amp * math.exp(-dt * 5)
end

-- ---------------------------------------------------------
-- Campione "finto" per disegnare la forma d'onda sul display.
-- p = fase (0..1 = un periodo)
-- ---------------------------------------------------------
function M.shapeAt(p)
  local shape = M.scope.shape
  if shape == "tri" then return M.tri(p) end
  if shape == "square" then return M.square(p) end
  if shape == "noise" then return love.math.noise(p * 7.3, love.timer.getTime() * 20) * 2 - 1 end
  if shape == "fm" then return math.sin(TAU * p + math.sin(TAU * p * 3.5) * 1.5) end
  return M.sine(p)
end

return M
