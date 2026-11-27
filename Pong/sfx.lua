-- =========================================================
-- sfx.lua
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
local function sine(p) return math.sin(TAU * p) end
local function tri(p) return 1 - 4 * math.abs((p % 1) - 0.5) end
local function square(p) return ((p % 1) < 0.5) and 1 or -1 end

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
local function pluck(freq, duration, osc, drop)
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
local function bell(freq, duration)
  return render(duration, function(t)
    local env = math.exp(-t / (duration * 0.25))
    local mod = math.sin(TAU * freq * 3.5 * t) * 2.2 * env
    return math.sin(TAU * freq * t + mod) * env * 0.4
  end)
end

-- ---------------------------------------------------------
-- Sequenza di note (arpeggio) già "suonata" in un solo buffer.
-- ---------------------------------------------------------
local function arp(notes, step, osc)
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
local function click(duration)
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
-- Da chiamare UNA volta, in love.load().
-- Note: C5 = 523 Hz, E5 = 659, G5 = 784, C6 = 1047
-- ---------------------------------------------------------
function M.load()
  sounds.paddle = { src = pluck(660, 0.12, tri, 0.6),     freq = 660, shape = "tri" }
  sounds.wall   = { src = pluck(330, 0.07, sine, 0.3),    freq = 330, shape = "sine" }
  sounds.serve  = { src = pluck(1320, 0.04, square, 0.0), freq = 1320, shape = "square" }
  sounds.score  = { src = bell(392, 0.6),                 freq = 392, shape = "fm" }
  sounds.win    = { src = arp({523, 659, 784, 1047}, 0.09, sine), freq = 784, shape = "sine" }
  sounds.lose   = { src = arp({784, 659, 523, 392}, 0.11, tri),   freq = 392, shape = "tri" }
  sounds.move   = { src = click(0.03),                    freq = 2000, shape = "noise" }
  sounds.select = { src = pluck(880, 0.08, sine, 1.0),    freq = 880, shape = "sine" }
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
  if shape == "tri" then return tri(p) end
  if shape == "square" then return square(p) end
  if shape == "noise" then return love.math.noise(p * 7.3, love.timer.getTime() * 20) * 2 - 1 end
  if shape == "fm" then return math.sin(TAU * p + math.sin(TAU * p * 3.5) * 1.5) end
  return sine(p)
end

return M
