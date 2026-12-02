-- =========================================================
-- games/crates/logic.lua – le regole di CRATES (spingi le casse)
-- Niente love.* qui: si prova nei test (tests/crates).
--
-- Il livello è scritto come testo (formato "XSB", il più usato):
--   #  muro          .  bersaglio      $  cassa       *  cassa sul bersaglio
--   @  giocatore     +  giocatore sul bersaglio     (spazio) pavimento
-- Le caselle sono numeri: i = (y - 1) * w + x.
--
-- Lo stato che cambia (e che va nella storia per UNDO) è piccolo:
--   { p = casella del giocatore, boxes = { [casella] = true },
--     moves = passi, pushes = spinte }
-- =========================================================

local M = {}

M.DIRS = {
  up    = { 0, -1, "u" }, down = { 0, 1, "d" },
  left  = { -1, 0, "l" }, right = { 1, 0, "r" },
}
local LETTER = { u = "up", d = "down", l = "left", r = "right" }
M.ORDER = { "up", "down", "left", "right" }

-- ---------------------------------------------------------
-- Dal testo al livello
-- ---------------------------------------------------------
function M.parse(rows)
  local w = 0
  for _, r in ipairs(rows) do w = math.max(w, #r) end
  local lv = { w = w, h = #rows, wall = {}, goal = {}, boxes = {}, player = nil, goals = 0 }
  for y, r in ipairs(rows) do
    for x = 1, w do
      local c = r:sub(x, x)
      if c == "" then c = " " end
      local i = (y - 1) * w + x
      if c == "#" then lv.wall[i] = true end
      if c == "." or c == "*" or c == "+" then lv.goal[i] = true; lv.goals = lv.goals + 1 end
      if c == "$" or c == "*" then lv.boxes[i] = true end
      if c == "@" or c == "+" then lv.player = i end
    end
  end
  -- Il "dentro": le caselle raggiungibili dal giocatore senza muri.
  -- Fuori dal muro esterno non si disegna il pavimento.
  lv.inside = {}
  local stack = { lv.player }
  while #stack > 0 do
    local i = table.remove(stack)
    if not lv.inside[i] and not lv.wall[i] then
      lv.inside[i] = true
      local x, y = M.xy(lv, i)
      for _, d in pairs(M.DIRS) do
        local nx, ny = x + d[1], y + d[2]
        if nx >= 1 and nx <= w and ny >= 1 and ny <= lv.h then stack[#stack + 1] = (ny - 1) * w + nx end
      end
    end
  end
  lv.dead = M.deadSquares(lv)
  return lv
end

function M.xy(lv, i) return (i - 1) % lv.w + 1, math.floor((i - 1) / lv.w) + 1 end

function M.neighbor(lv, i, dir)
  local d = M.DIRS[dir]
  local x, y = M.xy(lv, i)
  x, y = x + d[1], y + d[2]
  if x < 1 or x > lv.w or y < 1 or y > lv.h then return nil end
  return (y - 1) * lv.w + x
end

local function free(lv, i) return i and lv.inside[i] and not lv.wall[i] end

-- ---------------------------------------------------------
-- Caselle "morte": una cassa spinta lì non arriverà mai a un
-- bersaglio (si può solo tirare via, e qui non si tira).
-- Si calcola al contrario: da ogni bersaglio "tiriamo" una cassa
-- immaginaria; dove non arriva mai, è morta.
-- ---------------------------------------------------------
function M.deadSquares(lv)
  local alive = {}
  local stack = {}
  for i in pairs(lv.goal) do stack[#stack + 1] = i end
  while #stack > 0 do
    local i = table.remove(stack)
    if not alive[i] then
      alive[i] = true
      for _, dir in ipairs(M.ORDER) do
        local b = M.neighbor(lv, i, dir)          -- la cassa era qui...
        local p = b and M.neighbor(lv, b, dir)    -- ...e il giocatore dietro
        if free(lv, b) and free(lv, p) then stack[#stack + 1] = b end
      end
    end
  end
  local dead = {}
  for i in pairs(lv.inside) do if not alive[i] then dead[i] = true end end
  return dead
end

-- ---------------------------------------------------------
-- La partita
-- ---------------------------------------------------------
function M.copyState(s)
  local b = {}
  for i in pairs(s.boxes) do b[i] = true end
  return { p = s.p, boxes = b, moves = s.moves, pushes = s.pushes }
end

function M.new(lv)
  return { lv = lv, s = M.copyState({ p = lv.player, boxes = lv.boxes, moves = 0, pushes = 0 }) }
end

function M.solved(g)
  for i in pairs(g.s.boxes) do if not g.lv.goal[i] then return false end end
  return true
end

function M.onGoal(g)
  local n = 0
  for i in pairs(g.s.boxes) do if g.lv.goal[i] then n = n + 1 end end
  return n
end

-- Un passo. Restituisce "move", "push" oppure nil (bloccato),
-- e la casella da dove a dove è andata la cassa spinta.
function M.step(g, dir)
  local lv, s = g.lv, g.s
  local n = M.neighbor(lv, s.p, dir)
  if not free(lv, n) then return nil end
  if s.boxes[n] then
    local b = M.neighbor(lv, n, dir)
    if not free(lv, b) or s.boxes[b] then return nil end
    s.boxes[n] = nil
    s.boxes[b] = true
    s.p = n
    s.moves, s.pushes = s.moves + 1, s.pushes + 1
    return "push", n, b
  end
  s.p = n
  s.moves = s.moves + 1
  return "move"
end

-- La strada più corta per camminare fino a "target" senza spingere
-- niente (BFS). Restituisce la lista di direzioni o nil.
function M.pathTo(g, target)
  local lv, s = g.lv, g.s
  if target == s.p then return {} end
  if not free(lv, target) or s.boxes[target] then return nil end
  local from, queue, head = { [s.p] = false }, { s.p }, 1
  while head <= #queue do
    local i = queue[head]; head = head + 1
    for _, dir in ipairs(M.ORDER) do
      local n = M.neighbor(lv, i, dir)
      if free(lv, n) and not s.boxes[n] and from[n] == nil then
        from[n] = { i, dir }
        if n == target then
          local path, c = {}, n
          while from[c] do table.insert(path, 1, from[c][2]); c = from[c][1] end
          return path
        end
        queue[#queue + 1] = n
      end
    end
  end
  return nil
end

-- Le mosse scritte come testo: u d l r (passo), U D L R (spinta)
function M.dirOf(ch) return LETTER[ch:lower()] end

-- ---------------------------------------------------------
-- Il risolutore: BFS sugli stati (giocatore + casse), così trova
-- la soluzione con MENO PASSI. Usato dai test per provare che ogni
-- livello si può finire, e per calcolare il "par" scritto nei livelli.
-- Le caselle morte tagliano le spinte inutili.
-- Restituisce la stringa delle mosse (o nil) e quanti stati ha visto.
-- ---------------------------------------------------------
local function key(p, boxes)
  local list = {}
  for i in pairs(boxes) do list[#list + 1] = i end
  table.sort(list)
  return p .. ":" .. table.concat(list, ",")
end

function M.solve(lv, maxStates)
  maxStates = maxStates or 2000000
  local start = { p = lv.player, boxes = {} }
  for i in pairs(lv.boxes) do start.boxes[i] = true end
  local seen = { [key(start.p, start.boxes)] = true }
  local queue, parent, head = { start }, { [1] = false }, 1
  local count = 1
  while head <= #queue do
    local cur = queue[head]
    local done = true
    for i in pairs(cur.boxes) do if not lv.goal[i] then done = false break end end
    if done then
      local out, k = {}, head
      while parent[k] do table.insert(out, 1, parent[k][2]); k = parent[k][1] end
      return table.concat(out), count
    end
    for _, dir in ipairs(M.ORDER) do
      local n = M.neighbor(lv, cur.p, dir)
      if free(lv, n) then
        local nb, ch = cur.boxes, M.DIRS[dir][3]
        local ok = true
        if cur.boxes[n] then
          local b = M.neighbor(lv, n, dir)
          if not free(lv, b) or cur.boxes[b] or lv.dead[b] then ok = false
          else
            nb = {}
            for i in pairs(cur.boxes) do nb[i] = true end
            nb[n] = nil; nb[b] = true
            ch = ch:upper()
          end
        end
        if ok then
          local k = key(n, nb)
          if not seen[k] then
            seen[k] = true
            count = count + 1
            if count > maxStates then return nil, count end
            queue[#queue + 1] = { p = n, boxes = nb }
            parent[#queue] = { head, ch }
          end
        end
      end
    end
    queue[head] = true      -- libera la memoria dello stato già visto
    head = head + 1
  end
  return nil, count
end

-- Prova una soluzione scritta: true se alla fine è risolto
function M.check(lv, moves)
  local g = M.new(lv)
  for ch in moves:gmatch(".") do
    local res = M.step(g, M.dirOf(ch))
    if not res then return false end
    if (res == "push") ~= (ch:upper() == ch) then return false end
  end
  return M.solved(g)
end

return M
