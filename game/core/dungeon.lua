-- =========================================================
-- core/dungeon.lua
-- Scopo: MAPPE generate a caso, sempre percorribili tutte, più i tre
-- attrezzi che servono a ogni gioco su griglia: vedere, misurare le
-- distanze, trovare la strada. Usata da DELVE, ma non sa nulla di
-- nemici e oggetti: serve a qualunque gioco a caselle.
--
--   local map = Dungeon.rooms(w, h, rng, { cols = 3, rows = 2 })
--   local map = Dungeon.cave(w, h, rng)
--     map = { w, h, cells }     cells[i], con i = (y - 1) * w + x
--   Dungeon.distances(map, da, passabile)     -- "mappa delle distanze"
--   Dungeon.path(map, da, a, passabile)       -- lista di caselle
--   Dungeon.fov(map, da, raggio, trasparente) -- insieme delle viste
--   Dungeon.line(map, a, b)                   -- caselle tra due punti
--
-- rng = core/rng.lua: stesso seme, stessa mappa. Niente love.* qui.
-- =========================================================
local M = {}

M.WALL, M.FLOOR, M.DOOR, M.STAIRS = 0, 1, 2, 3
M.DIRS = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }

function M.index(map, x, y)
  if x < 1 or y < 1 or x > map.w or y > map.h then return nil end
  return (y - 1) * map.w + x
end
function M.xy(map, i) return (i - 1) % map.w + 1, math.floor((i - 1) / map.w) + 1 end

function M.step(map, i, d)
  local x, y = M.xy(map, i)
  return M.index(map, x + d[1], y + d[2])
end

local function blank(w, h)
  local map = { w = w, h = h, cells = {} }
  for i = 1, w * h do map.cells[i] = M.WALL end
  return map
end

local function open(map) return function(i) return map.cells[i] ~= M.WALL end end

-- ---------------------------------------------------------
-- Mappa delle distanze (BFS): quanti passi da "from" a ogni casella.
-- Le caselle irraggiungibili restano nil.
-- ---------------------------------------------------------
function M.distances(map, from, passable)
  passable = passable or open(map)
  local dist, queue, head = { [from] = 0 }, { from }, 1
  while queue[head] do
    local i = queue[head]
    head = head + 1
    for _, d in ipairs(M.DIRS) do
      local n = M.step(map, i, d)
      if n and not dist[n] and passable(n) then
        dist[n] = dist[i] + 1
        queue[#queue + 1] = n
      end
    end
  end
  return dist
end

-- La strada più corta, senza la partenza; nil se non c'è
function M.path(map, from, to, passable)
  local dist = M.distances(map, to, passable)
  if not dist[from] then return nil end
  local out, i = {}, from
  while i ~= to do
    for _, d in ipairs(M.DIRS) do
      local n = M.step(map, i, d)
      if n and dist[n] and dist[n] < dist[i] then i = n break end
    end
    out[#out + 1] = i
  end
  return out
end

-- ---------------------------------------------------------
-- Stanze e corridoi. La mappa si divide in cols x rows settori: una
-- stanza per settore, poi un albero che le collega TUTTE (così non
-- esistono zone isolate) e qualche corridoio in più, per avere anelli:
-- senza, scappare da un nemico sarebbe impossibile.
-- ---------------------------------------------------------
function M.rooms(w, h, rng, opts)
  opts = opts or {}
  local cols, rows = opts.cols or 3, opts.rows or 2
  local map = blank(w, h)
  local rooms = {}
  for r = 1, rows do
    for c = 1, cols do
      -- il settore, con i muri: da x0 a x1
      local x0, x1 = math.floor((c - 1) * (w - 1) / cols) + 1, math.floor(c * (w - 1) / cols) + 1
      local y0, y1 = math.floor((r - 1) * (h - 1) / rows) + 1, math.floor(r * (h - 1) / rows) + 1
      local rw = rng:int(3, x1 - x0 - 1)
      local rh = rng:int(3, y1 - y0 - 1)
      local rx, ry = rng:int(x0 + 1, x1 - rw), rng:int(y0 + 1, y1 - rh)
      local room = { x = rx, y = ry, w = rw, h = rh, c = c, r = r }
      room.px, room.py = rng:int(rx, rx + rw - 1), rng:int(ry, ry + rh - 1)
      rooms[#rooms + 1] = room
      for y = ry, ry + rh - 1 do
        for x = rx, rx + rw - 1 do map.cells[M.index(map, x, y)] = M.FLOOR end
      end
      room.id = #rooms
    end
  end

  -- tutti i collegamenti possibili fra settori vicini
  local links = {}
  for _, a in ipairs(rooms) do
    if a.c < cols then links[#links + 1] = { a, rooms[a.id + 1] } end
    if a.r < rows then links[#links + 1] = { a, rooms[a.id + cols] } end
  end
  rng:shuffle(links)
  -- albero: un collegamento serve se unisce due gruppi diversi
  local group = {}
  for i in ipairs(rooms) do group[i] = i end
  local extra = opts.loops or 1
  local carved = {}
  for _, l in ipairs(links) do
    local a, b = group[l[1].id], group[l[2].id]
    local use = a ~= b
    if use then
      for i in ipairs(rooms) do if group[i] == b then group[i] = a end end
    elseif extra > 0 then use, extra = true, extra - 1 end
    if use then carved[#carved + 1] = l end
  end

  local function dig(x, y)
    local i = M.index(map, x, y)
    if map.cells[i] == M.WALL then map.cells[i] = M.FLOOR end
  end
  for _, l in ipairs(carved) do
    local a, b = l[1], l[2]
    local x, y = a.px, a.py
    if a.r == b.r then          -- fianco a fianco: orizzontale, gomito a metà
      local mid = math.floor((a.x + a.w - 1 + b.x) / 2)
      while x ~= b.px do
        if x == mid then while y ~= b.py do dig(x, y); y = y + (b.py > y and 1 or -1) end end
        dig(x, y); x = x + (b.px > x and 1 or -1)
      end
    else
      local mid = math.floor((a.y + a.h - 1 + b.y) / 2)
      while y ~= b.py do
        if y == mid then while x ~= b.px do dig(x, y); x = x + (b.px > x and 1 or -1) end end
        dig(x, y); y = y + (b.py > y and 1 or -1)
      end
    end
    dig(b.px, b.py)
  end

  local function wall(x, y)
    local i = M.index(map, x, y)
    return not i or map.cells[i] == M.WALL
  end
  -- porte: una strettoia appena fuori da una stanza
  for _, room in ipairs(rooms) do
    for x = room.x - 1, room.x + room.w do
      for y = room.y - 1, room.y + room.h do
        local sideX = x == room.x - 1 or x == room.x + room.w
        local sideY = y == room.y - 1 or y == room.y + room.h
        if sideX ~= sideY and not wall(x, y) and rng:chance(opts.doors or 0.6) then
          local neck
          if sideX then neck = wall(x, y - 1) and wall(x, y + 1) else neck = wall(x - 1, y) and wall(x + 1, y) end
          local near = false
          for _, d in ipairs(M.DIRS) do
            local n = M.index(map, x + d[1], y + d[2])
            if n and map.cells[n] == M.DOOR then near = true end
          end
          if neck and not near then map.cells[M.index(map, x, y)] = M.DOOR end
        end
      end
    end
    -- un pilastro nelle stanze grandi: copre dagli arcieri
    if room.w >= 5 and room.h >= 4 and rng:chance(0.6) then
      local x, y = rng:int(room.x + 1, room.x + room.w - 2), rng:int(room.y + 1, room.y + room.h - 2)
      local i = M.index(map, x, y)
      map.cells[i] = M.WALL
      local count, reach = 0, 0
      local from
      for j, v in ipairs(map.cells) do if v ~= M.WALL then count = count + 1; from = from or j end end
      for _ in pairs(M.distances(map, from)) do reach = reach + 1 end
      if reach < count then map.cells[i] = M.FLOOR end   -- tagliava in due la mappa
    end
  end
  map.rooms = nil
  return map
end

-- ---------------------------------------------------------
-- Grotta: rumore casuale "levigato" (automa cellulare: una casella con
-- tanti muri attorno diventa muro). Si tiene solo la parte collegata
-- più grande; se è troppo piccola si riprova.
-- ---------------------------------------------------------
function M.cave(w, h, rng, opts)
  opts = opts or {}
  local need = (opts.fill or 0.4) * w * h
  for try = 1, 40 do
    local map = blank(w, h)
    for y = 2, h - 1 do
      for x = 2, w - 1 do
        if rng:chance(0.6) then map.cells[M.index(map, x, y)] = M.FLOOR end
      end
    end
    for _ = 1, 3 do
      local out = {}
      for i = 1, w * h do
        local x, y = M.xy(map, i)
        local n = 0
        for dy = -1, 1 do
          for dx = -1, 1 do
            local j = M.index(map, x + dx, y + dy)
            if not j or map.cells[j] == M.WALL then n = n + 1 end
          end
        end
        local border = x == 1 or y == 1 or x == w or y == h
        out[i] = (border or n >= 5) and M.WALL or M.FLOOR
      end
      map.cells = out
    end
    -- la zona più grande
    local best, bestN, done = nil, 0, {}
    for i = 1, w * h do
      if map.cells[i] ~= M.WALL and not done[i] then
        local zone, n = M.distances(map, i), 0
        for j in pairs(zone) do done[j] = true; n = n + 1 end
        if n > bestN then best, bestN = zone, n end
      end
    end
    if bestN >= need then
      for i = 1, w * h do if not best[i] then map.cells[i] = M.WALL end end
      return map
    end
  end
  return M.rooms(w, h, rng, opts)   -- quasi impossibile, ma mai senza mappa
end

-- ---------------------------------------------------------
-- Le caselle sulla linea da a a b (compreso b, senza a)
-- ---------------------------------------------------------
function M.line(map, a, b)
  local x0, y0 = M.xy(map, a)
  local x1, y1 = M.xy(map, b)
  local dx, dy = math.abs(x1 - x0), math.abs(y1 - y0)
  local sx, sy = x1 > x0 and 1 or -1, y1 > y0 and 1 or -1
  local err, out = dx - dy, {}
  while x0 ~= x1 or y0 ~= y1 do
    local e = 2 * err
    if e > -dy then err = err - dy; x0 = x0 + sx end
    if e < dx then err = err + dx; y0 = y0 + sy end
    out[#out + 1] = M.index(map, x0, y0)
  end
  return out
end

-- a vede b? Basta che la linea sia libera in uno dei due versi: così
-- la vista è simmetrica (se tu vedi lui, lui vede te).
-- (stessa strada di M.line, ma senza creare la lista: qui si passa
-- centinaia di volte a turno)
local function clear(map, a, b, transparent)
  local x0, y0 = M.xy(map, a)
  local x1, y1 = M.xy(map, b)
  local dx, dy = math.abs(x1 - x0), math.abs(y1 - y0)
  local sx, sy = x1 > x0 and 1 or -1, y1 > y0 and 1 or -1
  local err = dx - dy
  while x0 ~= x1 or y0 ~= y1 do
    local e = 2 * err
    if e > -dy then err = err - dy; x0 = x0 + sx end
    if e < dx then err = err + dx; y0 = y0 + sy end
    local i = (y0 - 1) * map.w + x0
    if i ~= b and not transparent(i) then return false end
  end
  return true
end
function M.sees(map, a, b, transparent)
  return clear(map, a, b, transparent) or clear(map, b, a, transparent)
end

-- ---------------------------------------------------------
-- Campo visivo: { [casella] = true } entro il raggio. I muri si vedono
-- se si vede una casella libera accanto (così le stanze hanno i bordi
-- completi, angoli compresi).
-- ---------------------------------------------------------
function M.fov(map, from, radius, transparent)
  local seen = { [from] = true }
  local fx, fy = M.xy(map, from)
  for y = math.max(1, fy - radius), math.min(map.h, fy + radius) do
    for x = math.max(1, fx - radius), math.min(map.w, fx + radius) do
      local i = M.index(map, x, y)
      if map.cells[i] ~= M.WALL and (x - fx) ^ 2 + (y - fy) ^ 2 <= (radius + 0.5) ^ 2
         and M.sees(map, from, i, transparent) then seen[i] = true end
    end
  end
  local walls = {}
  for i in pairs(seen) do
    if i == from or transparent(i) then
      local x, y = M.xy(map, i)
      for dy = -1, 1 do
        for dx = -1, 1 do
          local j = M.index(map, x + dx, y + dy)
          if j and map.cells[j] == M.WALL then walls[j] = true end
        end
      end
    end
  end
  for i in pairs(walls) do seen[i] = true end
  return seen
end

return M
