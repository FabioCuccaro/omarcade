-- =========================================================
-- games/quatris/logic.lua – le regole di Quatris
-- Niente love.* qui dentro: si prova da sola (love tests/quatris).
--
-- Il pozzo è una griglia s.grid[y][x] con x da 1 a cols e y da 1
-- a hidden + rows (y cresce verso il BASSO). Le prime "hidden"
-- righe sono nascoste sopra il display: lì un pezzo può finire
-- ruotando, ma se si blocca tutto lassù la partita è persa.
-- Una casella vale false (vuota) oppure la lettera del pezzo ("T").
--
-- Idee chiave:
--   - 7 pezzi da 4 quadretti (tetramini): I O T S Z J L
--   - rotazione "SRS": ruoti nel riquadro del pezzo, poi se urta
--     provi fino a 5 piccoli spostamenti ("wall kick")
--   - "sacchetto da 7": i 7 pezzi in ordine casuale, poi un
--     sacchetto nuovo. Mai 3 S di fila, mai 20 pezzi senza una I
--   - il tempo sta qui (tick): gravità per livello, caduta veloce,
--     "lock delay" (mezzo secondo per sistemare un pezzo appoggiato)
--   - righe piene: lock() le segna in s.clearing, finish() le toglie
--     e fa nascere il pezzo dopo. In mezzo, play.lua le anima.
-- =========================================================

local M = {}

M.KINDS = { "I", "O", "T", "S", "Z", "J", "L" }

-- Forme nella posizione di partenza, dentro un riquadro n x n
-- (coordinate da 0, y verso il basso). Le altre 3 rotazioni si
-- calcolano: girare di 90° in senso orario porta (x, y) in (n-1-y, x).
local SHAPES = {
  I = { n = 4, cells = { { 0, 1 }, { 1, 1 }, { 2, 1 }, { 3, 1 } } },
  O = { n = 4, cells = { { 1, 0 }, { 2, 0 }, { 1, 1 }, { 2, 1 } } },
  T = { n = 3, cells = { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
  S = { n = 3, cells = { { 1, 0 }, { 2, 0 }, { 0, 1 }, { 1, 1 } } },
  Z = { n = 3, cells = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 2, 1 } } },
  J = { n = 3, cells = { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
  L = { n = 3, cells = { { 2, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
}

-- M.CELLS[kind][rot] = lista di { x, y } (rot da 0 a 3: 0, R, 2, L)
M.CELLS = {}
for kind, sh in pairs(SHAPES) do
  M.CELLS[kind] = {}
  local cur = sh.cells
  for rot = 0, 3 do
    M.CELLS[kind][rot] = cur
    if kind == "O" then
      -- la O non cambia girando (e non deve "ballare")
    else
      local nxt = {}
      for i, c in ipairs(cur) do nxt[i] = { sh.n - 1 - c[2], c[1] } end
      cur = nxt
    end
  end
end
M.SIZE = {}
for kind, sh in pairs(SHAPES) do M.SIZE[kind] = sh.n end

-- ---------------------------------------------------------
-- Wall kick SRS: per ogni rotazione "da -> a", i 5 spostamenti da
-- provare, nell'ordine. Sono scritti come nella guida ufficiale
-- (y verso l'ALTO), quindi più sotto la y si cambia di segno.
-- ---------------------------------------------------------
local KICKS = {
  ["0>1"] = { { 0, 0 }, { -1, 0 }, { -1, 1 }, { 0, -2 }, { -1, -2 } },
  ["1>0"] = { { 0, 0 }, { 1, 0 }, { 1, -1 }, { 0, 2 }, { 1, 2 } },
  ["1>2"] = { { 0, 0 }, { 1, 0 }, { 1, -1 }, { 0, 2 }, { 1, 2 } },
  ["2>1"] = { { 0, 0 }, { -1, 0 }, { -1, 1 }, { 0, -2 }, { -1, -2 } },
  ["2>3"] = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, -2 }, { 1, -2 } },
  ["3>2"] = { { 0, 0 }, { -1, 0 }, { -1, -1 }, { 0, 2 }, { -1, 2 } },
  ["3>0"] = { { 0, 0 }, { -1, 0 }, { -1, -1 }, { 0, 2 }, { -1, 2 } },
  ["0>3"] = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, -2 }, { 1, -2 } },
}
local KICKS_I = {
  ["0>1"] = { { 0, 0 }, { -2, 0 }, { 1, 0 }, { -2, -1 }, { 1, 2 } },
  ["1>0"] = { { 0, 0 }, { 2, 0 }, { -1, 0 }, { 2, 1 }, { -1, -2 } },
  ["1>2"] = { { 0, 0 }, { -1, 0 }, { 2, 0 }, { -1, 2 }, { 2, -1 } },
  ["2>1"] = { { 0, 0 }, { 1, 0 }, { -2, 0 }, { 1, -2 }, { -2, 1 } },
  ["2>3"] = { { 0, 0 }, { 2, 0 }, { -1, 0 }, { 2, 1 }, { -1, -2 } },
  ["3>2"] = { { 0, 0 }, { -2, 0 }, { 1, 0 }, { -2, -1 }, { 1, 2 } },
  ["3>0"] = { { 0, 0 }, { 1, 0 }, { -2, 0 }, { 1, -2 }, { -2, 1 } },
  ["0>3"] = { { 0, 0 }, { -1, 0 }, { 2, 0 }, { -1, -2 }, { 2, 1 } },
}

-- Punti per 0, 1, 2, 3, 4 righe (moltiplicati per il livello)
M.LINE_POINTS = { [0] = 0, 100, 300, 500, 800 }
M.LINE_NAMES  = { "SINGLE", "DOUBLE", "TRIPLE", "QUATRIS" }

-- Valori di default (play.lua passa quelli di settings.lua)
local DEFAULTS = {
  cols = 10, rows = 20, hidden = 2,
  lockDelay = 0.5, maxResets = 15, softStep = 0.05,
  linesPerLevel = 10, preview = 3,
}

-- ---------------------------------------------------------
-- Velocità: secondi per scendere di una riga al livello lv.
-- È la formula delle versioni moderne: 1 s al livello 1, circa
-- 0,36 s al 5, 0,064 al 10, poi quasi istantaneo ("20G").
-- ---------------------------------------------------------
function M.gravity(lv)
  lv = math.max(1, lv)
  return (0.8 - (lv - 1) * 0.007) ^ (lv - 1)
end

-- ---------------------------------------------------------
-- Il sacchetto: i 7 pezzi mescolati (Fisher-Yates).
-- rng() restituisce un numero tra 0 e 1 (come love.math.random()).
-- ---------------------------------------------------------
local function refill(s)
  while #s.queue < s.preview + 1 do
    local bag = {}
    for i, k in ipairs(M.KINDS) do bag[i] = k end
    for i = #bag, 2, -1 do
      local j = math.floor(s.rng() * i) + 1
      bag[i], bag[j] = bag[j], bag[i]
    end
    for _, k in ipairs(bag) do s.queue[#s.queue + 1] = k end
  end
end

local function emptyRow(cols)
  local row = {}
  for x = 1, cols do row[x] = false end
  return row
end

-- ---------------------------------------------------------
-- Nuova partita.
--   opts = { level = livello di partenza, e i campi di DEFAULTS }
--   rng  = funzione 0..1 (default math.random)
-- ---------------------------------------------------------
function M.new(opts, rng)
  opts = opts or {}
  local s = {}
  for k, v in pairs(DEFAULTS) do s[k] = opts[k] or v end
  s.rng = rng or math.random
  s.startLevel = opts.level or 1
  s.level = s.startLevel
  s.score, s.lines, s.pieces = 0, 0, 0
  s.combo, s.b2b = -1, false
  s.counts = { 0, 0, 0, 0 }           -- quante single, double, triple, quatris
  s.grid = {}
  for y = 1, s.hidden + s.rows do s.grid[y] = emptyRow(s.cols) end
  s.queue = {}
  s.hold, s.canHold = nil, true
  s.fall, s.lockClock, s.resets = 0, 0, 0
  s.clearing = nil
  s.over = false
  refill(s)
  M.spawn(s)
  return s
end

-- Copia profonda (la demo prova le mosse su una copia)
function M.copy(s)
  local c = {}
  for k, v in pairs(s) do c[k] = v end
  c.grid = {}
  for y, row in ipairs(s.grid) do
    local r = {}
    for x, v in ipairs(row) do r[x] = v end
    c.grid[y] = r
  end
  c.queue = {}
  for i, k in ipairs(s.queue) do c.queue[i] = k end
  c.counts = { s.counts[1], s.counts[2], s.counts[3], s.counts[4] }
  if s.piece then
    local p = s.piece
    c.piece = { kind = p.kind, rot = p.rot, x = p.x, y = p.y }
  end
  return c
end

-- ---------------------------------------------------------
-- Il pezzo "kind" girato "rot" sta nella posizione (x, y)?
-- (x, y) è l'angolo in alto a sinistra del suo riquadro.
-- ---------------------------------------------------------
function M.fits(s, kind, rot, x, y)
  for _, c in ipairs(M.CELLS[kind][rot]) do
    local cx, cy = x + c[1], y + c[2]
    if cx < 1 or cx > s.cols or cy < 1 or cy > s.hidden + s.rows then return false end
    if s.grid[cy][cx] then return false end
  end
  return true
end

-- Le caselle occupate dal pezzo attivo: lista di { x, y }
function M.pieceCells(s, p)
  p = p or s.piece
  local out = {}
  if not p then return out end
  for i, c in ipairs(M.CELLS[p.kind][p.rot]) do out[i] = { p.x + c[1], p.y + c[2] } end
  return out
end

-- Dove nasce un pezzo: centrato, con la riga più alta sulla prima
-- riga visibile del display
function M.spawnPos(s, kind)
  local x = math.floor((s.cols - M.SIZE[kind]) / 2) + 1
  local y = s.hidden + 1
  if kind == "I" then y = y - 1 end   -- la I sta nella seconda riga del suo riquadro
  return x, y
end

-- ---------------------------------------------------------
-- Fa nascere il pezzo dopo (o "kind", per lo scambio di HOLD).
-- Restituisce false se non c'è posto: partita persa ("top out").
-- ---------------------------------------------------------
function M.spawn(s, kind)
  if not kind then
    kind = table.remove(s.queue, 1)
    refill(s)
  end
  local x, y = M.spawnPos(s, kind)
  s.piece = { kind = kind, rot = 0, x = x, y = y }
  s.fall, s.lockClock, s.resets = 0, 0, 0
  s.lowest = y
  s.lastKick = nil
  if not M.fits(s, kind, 0, x, y) then
    s.over = true
    return false
  end
  return true
end

local function onGround(s)
  local p = s.piece
  return not M.fits(s, p.kind, p.rot, p.x, p.y + 1)
end
M.onGround = function(s) return s.piece ~= nil and onGround(s) end

-- Una mossa riuscita mentre il pezzo è appoggiato rinvia il blocco
-- (al massimo maxResets volte, così non si "gira" all'infinito)
local function moved(s)
  local p = s.piece
  if p.y > s.lowest then
    s.lowest, s.resets = p.y, 0
  end
  if s.resets < s.maxResets then
    s.lockClock = 0
    if onGround(s) then s.resets = s.resets + 1 end
  end
end

-- ---------------------------------------------------------
-- Sposta di dx colonne (-1 sinistra, +1 destra). true se riuscito.
-- ---------------------------------------------------------
function M.move(s, dx)
  local p = s.piece
  if not p or s.over then return false end
  if not M.fits(s, p.kind, p.rot, p.x + dx, p.y) then return false end
  p.x = p.x + dx
  moved(s)
  return true
end

-- ---------------------------------------------------------
-- Ruota: dir = 1 orario, -1 antiorario. Prova i 5 wall kick.
-- true se riuscito; s.lastKick = quale spostamento è servito (1..5).
-- ---------------------------------------------------------
function M.rotate(s, dir)
  local p = s.piece
  if not p or s.over then return false end
  if p.kind == "O" then return false end
  local to = (p.rot + dir) % 4
  local table_ = (p.kind == "I") and KICKS_I or KICKS
  for i, k in ipairs(table_[p.rot .. ">" .. to]) do
    local nx, ny = p.x + k[1], p.y - k[2]     -- y della guida verso l'alto
    if M.fits(s, p.kind, to, nx, ny) then
      p.x, p.y, p.rot = nx, ny, to
      s.lastKick = i
      moved(s)
      return true
    end
  end
  return false
end

-- Di quante righe può ancora scendere il pezzo (per il "fantasma")
function M.dropDistance(s)
  local p = s.piece
  if not p then return 0 end
  local d = 0
  while M.fits(s, p.kind, p.rot, p.x, p.y + d + 1) do d = d + 1 end
  return d
end

-- ---------------------------------------------------------
-- HOLD: mette da parte il pezzo attivo e prende quello messo da
-- parte prima (o il prossimo). Una volta sola per pezzo.
-- ---------------------------------------------------------
function M.hold(s)
  if not s.piece or s.over or not s.canHold then return false end
  local cur = s.piece.kind
  local held = s.hold
  s.hold = cur
  s.canHold = false
  if held then M.spawn(s, held) else M.spawn(s) end
  return true
end

-- ---------------------------------------------------------
-- Blocca il pezzo nel pozzo e conta le righe piene.
-- Restituisce un riassunto per suoni ed effetti:
--   { lines, rows, points, b2b, combo, levelUp, over, name }
-- Le righe piene restano al loro posto (s.clearing) finché
-- non si chiama M.finish(s).
-- ---------------------------------------------------------
function M.lock(s)
  local p = s.piece
  if not p then return nil end
  local allHidden = true
  for _, c in ipairs(M.pieceCells(s, p)) do
    s.grid[c[2]][c[1]] = p.kind
    if c[2] > s.hidden then allHidden = false end
  end
  s.piece = nil
  s.pieces = s.pieces + 1
  s.canHold = true

  local rows = {}
  for y = 1, s.hidden + s.rows do
    local full = true
    for x = 1, s.cols do
      if not s.grid[y][x] then full = false; break end
    end
    if full then rows[#rows + 1] = y end
  end

  local n = #rows
  local before = s.level
  local points = M.LINE_POINTS[n] * s.level
  local b2b = false
  if n > 0 then
    -- "back to back": due QUATRIS di fila valgono una volta e mezza
    if n == 4 and s.b2b then
      points = math.floor(points * 1.5)
      b2b = true
    end
    s.b2b = (n == 4)
    -- combo: righe fatte con pezzi consecutivi
    s.combo = s.combo + 1
    if s.combo > 0 then points = points + 50 * s.combo * s.level end
    s.counts[n] = s.counts[n] + 1
    s.lines = s.lines + n
    s.level = math.max(s.startLevel, math.floor(s.lines / s.linesPerLevel) + 1)
  else
    s.combo = -1
  end
  s.score = s.score + points
  s.clearing = (n > 0) and rows or nil

  -- Bloccato tutto sopra il display? Partita persa ("lock out")
  if allHidden and n == 0 then s.over = true end

  return {
    lines = n, rows = rows, points = points, b2b = b2b,
    combo = s.combo, levelUp = s.level > before, over = s.over,
    name = M.LINE_NAMES[n],
  }
end

-- ---------------------------------------------------------
-- Toglie le righe piene (se ce ne sono) e fa nascere il pezzo dopo.
-- Restituisce false se la partita è finita.
-- ---------------------------------------------------------
function M.finish(s)
  if s.clearing then
    local gone = {}
    for _, y in ipairs(s.clearing) do gone[y] = true end
    local grid = {}
    for y = 1, s.hidden + s.rows do
      if not gone[y] then grid[#grid + 1] = s.grid[y] end
    end
    while #grid < s.hidden + s.rows do table.insert(grid, 1, emptyRow(s.cols)) end
    s.grid = grid
    s.clearing = nil
  end
  if s.over then return false end
  return M.spawn(s)
end

-- ---------------------------------------------------------
-- Caduta secca: giù fino in fondo (2 punti a riga) e blocco.
-- ---------------------------------------------------------
function M.hardDrop(s)
  if not s.piece or s.over then return nil end
  local d = M.dropDistance(s)
  s.piece.y = s.piece.y + d
  s.score = s.score + 2 * d
  local res = M.lock(s)
  res.dropped = d
  return res
end

-- ---------------------------------------------------------
-- Il tempo che passa: gravità, caduta veloce (soft = true, 1 punto
-- a riga), lock delay. Restituisce il riassunto di M.lock se il
-- pezzo si è bloccato, altrimenti nil.
-- ---------------------------------------------------------
function M.tick(s, dt, soft)
  local p = s.piece
  if not p or s.over then return nil end
  local g = M.gravity(s.level)
  if soft then g = math.min(g, s.softStep) end

  s.fall = s.fall + dt
  while s.fall >= g do
    s.fall = s.fall - g
    if M.fits(s, p.kind, p.rot, p.x, p.y + 1) then
      p.y = p.y + 1
      if soft then s.score = s.score + 1 end
      if p.y > s.lowest then s.lowest, s.resets = p.y, 0 end
      s.lockClock = 0
    else
      s.fall = 0
      break
    end
  end

  if onGround(s) then
    s.lockClock = s.lockClock + dt
    if s.lockClock >= s.lockDelay then
      return M.lock(s)
    end
  else
    s.lockClock = 0
  end
  return nil
end

-- =========================================================
-- Demo: il computer gioca da solo.
-- Per ogni rotazione e ogni colonna fa cadere il pezzo "per finta"
-- e dà un voto alla griglia che ne esce, con 4 numeri (i pesi
-- sono quelli, famosi, trovati da Yiyuan Lee con un algoritmo
-- genetico):
--   altezza totale delle colonne  (meno è meglio)
--   righe completate              (più è meglio)
--   buchi coperti                 (meno è meglio)
--   "scalini" tra colonne vicine  (meno è meglio)
-- Prova anche il pezzo di HOLD: se va meglio, scambia.
-- =========================================================

local W_HEIGHT, W_LINES, W_HOLES, W_BUMPS = -0.510066, 0.760666, -0.35663, -0.184483

-- Voto di una griglia dopo aver bloccato un pezzo e tolto le righe
local function evaluate(s, grid, lines)
  local total, holes, bumps, prev = 0, 0, 0, nil
  local rowsTotal = s.hidden + s.rows
  for x = 1, s.cols do
    local h, seen = 0, false
    for y = 1, rowsTotal do
      if grid[y][x] then
        if not seen then h = rowsTotal - y + 1; seen = true end
      elseif seen then
        holes = holes + 1
      end
    end
    total = total + h
    if prev then bumps = bumps + math.abs(h - prev) end
    prev = h
  end
  return W_HEIGHT * total + W_LINES * lines + W_HOLES * holes + W_BUMPS * bumps
end

-- Il miglior posto per il pezzo kind: { rot, x, score } (o nil)
local function bestPlace(s, kind)
  local best
  local rots = (kind == "O") and 1 or 4
  local sx, sy = M.spawnPos(s, kind)
  for rot = 0, rots - 1 do
    for x = -2, s.cols do
      if M.fits(s, kind, rot, x, sy) then
        local y = sy
        while M.fits(s, kind, rot, x, y + 1) do y = y + 1 end
        -- griglia di prova
        local grid = {}
        for gy, row in ipairs(s.grid) do
          local r = {}
          for gx, v in ipairs(row) do r[gx] = v end
          grid[gy] = r
        end
        for _, c in ipairs(M.CELLS[kind][rot]) do grid[y + c[2]][x + c[1]] = kind end
        local lines, kept = 0, {}
        for gy = 1, #grid do
          local full = true
          for gx = 1, s.cols do if not grid[gy][gx] then full = false; break end end
          if full then lines = lines + 1 else kept[#kept + 1] = grid[gy] end
        end
        while #kept < #grid do table.insert(kept, 1, emptyRow(s.cols)) end
        local score = evaluate(s, kept, lines)
        if not best or score > best.score then
          best = { rot = rot, x = x, score = score }
        end
      end
    end
  end
  return best
end

-- ---------------------------------------------------------
-- Decide il piano per il pezzo attivo:
--   { hold = true } oppure { rot, x } (dove portarlo prima di farlo cadere)
-- ---------------------------------------------------------
function M.plan(s)
  if not s.piece or s.over then return nil end
  local here = bestPlace(s, s.piece.kind)
  if s.canHold then
    local other = s.hold or s.queue[1]
    if other and other ~= s.piece.kind then
      local there = bestPlace(s, other)
      if there and (not here or there.score > here.score + 0.5) then
        return { hold = true }
      end
    end
  end
  return here
end

-- ---------------------------------------------------------
-- Un passo verso il piano: ruota, poi sposta. Restituisce
-- "rotate" | "move" | "hold" | "drop" (quando è al suo posto,
-- o quando non riesce più ad avvicinarsi).
-- ---------------------------------------------------------
function M.autoStep(s, plan)
  local p = s.piece
  if not p or not plan then return "drop" end
  if plan.hold then
    if M.hold(s) then return "hold" end
    return "drop"
  end
  if p.rot ~= plan.rot then
    local dir = ((plan.rot - p.rot) % 4 == 3) and -1 or 1
    if M.rotate(s, dir) then return "rotate" end
    return "drop"
  end
  if p.x ~= plan.x then
    if M.move(s, plan.x > p.x and 1 or -1) then return "move" end
    return "drop"
  end
  return "drop"
end

return M
