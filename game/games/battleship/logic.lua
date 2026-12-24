-- =========================================================
-- games/battleship/logic.lua – le regole di BATTLESHIP
-- Due mari 10 x 10, cinque navi a testa (5, 4, 3, 3, 2), un colpo a
-- turno. Le navi stanno dritte e non si sovrappongono (possono
-- toccarsi). Niente love.* qui: si prova nei test (tests/battleship).
--
-- Caselle: numeri 1..100, riga per riga (1 = A1, 11 = B1).
--
-- Il computer NON bara: sceglie guardando solo M.view(), cioè quello
-- che vedrebbe un giocatore (mancato, colpito, affondata).
-- =========================================================

local M = {}

M.N = 10
M.FLEET = {
  { name = "CARRIER",    size = 5 },
  { name = "BATTLESHIP", size = 4 },
  { name = "CRUISER",    size = 3 },
  { name = "SUBMARINE",  size = 3 },
  { name = "DESTROYER",  size = 2 },
}
M.CELLS = 17     -- caselle occupate da tutta la flotta

local N = M.N

function M.xy(c) return (c - 1) % N, math.floor((c - 1) / N) end       -- da 0
function M.cell(x, y)
  if x < 0 or y < 0 or x >= N or y >= N then return nil end
  return y * N + x + 1
end
function M.name(c)
  local x, y = M.xy(c)
  return string.char(65 + y) .. (x + 1)
end

-- Le caselle di una nave con la prua in (x, y); nil se esce dal mare
function M.span(x, y, size, down)
  if x < 0 or y < 0 or x + (down and 0 or size - 1) >= N or y + (down and size - 1 or 0) >= N then return nil end
  local list = {}
  for k = 0, size - 1 do list[#list + 1] = M.cell(x + (down and 0 or k), y + (down and k or 0)) end
  return list
end

-- ---------------------------------------------------------
-- Un mare: ships[i] = { x, y, down, cells, hits }, at[casella] = i,
-- shots[casella] = "miss" | "hit"
-- ---------------------------------------------------------
function M.newSea() return { ships = {}, at = {}, shots = {}, fired = 0 } end

-- Si può mettere la nave i lì? (la nave i stessa non dà fastidio)
function M.fits(sea, i, x, y, down)
  local cells = M.span(x, y, M.FLEET[i].size, down)
  if not cells then return nil end
  for _, c in ipairs(cells) do if sea.at[c] and sea.at[c] ~= i then return nil end end
  return cells
end

function M.place(sea, i, x, y, down)
  local cells = M.fits(sea, i, x, y, down)
  if not cells then return false end
  if sea.ships[i] then for _, c in ipairs(sea.ships[i].cells) do sea.at[c] = nil end end
  sea.ships[i] = { x = x, y = y, down = down and true or false, cells = cells, hits = 0 }
  for _, c in ipairs(cells) do sea.at[c] = i end
  return true
end

-- Gira la nave i tenendo ferma la prua; se non ci sta prova a
-- spostarla di poco. false se lì attorno non c'è posto.
function M.rotate(sea, i)
  local s = sea.ships[i]
  local size = M.FLEET[i].size
  for d = 0, size - 1 do
    local x, y = s.x, s.y
    if s.down then x = x - d else y = y - d end
    if M.place(sea, i, x, y, not s.down) then return true end
  end
  return false
end

-- Flotta a caso (random(n) -> 1..n)
function M.shuffleFleet(random)
  local sea = M.newSea()
  for i, ship in ipairs(M.FLEET) do
    repeat
      local down = random(2) == 1
      local ok = M.place(sea, i, random(down and N or N - ship.size + 1) - 1,
                         random(down and N - ship.size + 1 or N) - 1, down)
    until ok
  end
  return sea
end

-- Un colpo: "miss", "hit", "sunk" (e il numero della nave), o nil se
-- lì si è già sparato
function M.fire(sea, c)
  if not c or sea.shots[c] then return nil end
  sea.fired = sea.fired + 1
  local i = sea.at[c]
  if not i then
    sea.shots[c] = "miss"
    return "miss"
  end
  sea.shots[c] = "hit"
  local s = sea.ships[i]
  s.hits = s.hits + 1
  return s.hits == M.FLEET[i].size and "sunk" or "hit", i
end

function M.sunk(sea, i) return sea.ships[i] ~= nil and sea.ships[i].hits == M.FLEET[i].size end

function M.afloat(sea)
  local n = 0
  for i = 1, #M.FLEET do if not M.sunk(sea, i) then n = n + 1 end end
  return n
end

function M.hits(sea)
  local n = 0
  for _, s in ipairs(sea.ships) do n = n + s.hits end
  return n
end

-- Quello che si vede da fuori: mark[c] = "miss" | "hit" | "sunk" | nil
-- e le misure delle navi ancora a galla
function M.view(sea)
  local v = { mark = {}, sizes = {} }
  for c, m in pairs(sea.shots) do
    v.mark[c] = (m == "hit" and M.sunk(sea, sea.at[c])) and "sunk" or m
  end
  for i, ship in ipairs(M.FLEET) do if not M.sunk(sea, i) then v.sizes[#v.sizes + 1] = ship.size end end
  return v
end

-- =========================================================
-- Il computer. rnd() -> 0..1
--   easy    a caso; dopo un colpo a segno prova spesso lì vicino
--   medium  caccia a scacchiera, e finisce le navi che ha trovato
--   hard    conta in quanti modi le navi rimaste possono stare su
--           ogni casella, e spara dove ce ne sono di più
-- =========================================================

local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function pick(list, rnd) return list[math.floor(rnd() * #list) + 1] end

-- Caselle buone per finire una nave colpita: se due colpi sono in
-- fila, quelle ai due capi della fila; altrimenti le vicine
local function targets(v)
  local line, near = {}, {}
  for c = 1, N * N do
    if v.mark[c] == "hit" then
      local x, y = M.xy(c)
      for _, d in ipairs(DIRS) do
        local n = M.cell(x + d[1], y + d[2])
        if n and not v.mark[n] then
          near[#near + 1] = n
          local back = M.cell(x - d[1], y - d[2])
          if back and v.mark[back] == "hit" then line[#line + 1] = n end
        end
      end
    end
  end
  return #line > 0 and line or near
end

-- Voto di ogni casella: le posizioni possibili delle navi rimaste.
-- Quelle che passano su colpi non ancora affondati valgono molto di più.
function M.heat(v)
  local heat = {}
  for c = 1, N * N do heat[c] = 0 end
  for _, size in ipairs(v.sizes) do
    for dir = 1, 2 do
      for c = 1, N * N do
        local x, y = M.xy(c)
        local cells = M.span(x, y, size, dir == 2)
        local hits = 0
        for _, k in ipairs(cells or {}) do
          local m = v.mark[k]
          if m == "miss" or m == "sunk" then cells = nil break end
          if m == "hit" then hits = hits + 1 end
        end
        if cells then
          local w = hits == 0 and 1 or 50 ^ hits
          for _, k in ipairs(cells) do if not v.mark[k] then heat[k] = heat[k] + w end end
        end
      end
    end
  end
  return heat
end

function M.choose(v, level, rnd)
  local free = {}
  for c = 1, N * N do if not v.mark[c] then free[#free + 1] = c end end
  if #free == 0 then return nil end

  if level == "hard" then
    local heat, best, list = M.heat(v), -1, {}
    for _, c in ipairs(free) do
      if heat[c] > best then best, list = heat[c], { c }
      elseif heat[c] == best then list[#list + 1] = c end
    end
    return pick(list, rnd)
  end

  local t = targets(v)
  if level == "easy" then
    if #t > 0 and rnd() < 0.6 then return pick(t, rnd) end
    return pick(free, rnd)
  end
  if #t > 0 then return pick(t, rnd) end
  -- una nave lunga almeno 2 tocca per forza una casella "nera"
  local even = {}
  for _, c in ipairs(free) do
    local x, y = M.xy(c)
    if (x + y) % 2 == 0 then even[#even + 1] = c end
  end
  return pick(#even > 0 and even or free, rnd)
end

return M
