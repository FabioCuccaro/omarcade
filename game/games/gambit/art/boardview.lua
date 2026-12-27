-- =========================================================
-- games/gambit/art/boardview.lua – la scacchiera: lastre di pietra,
-- pezzi che scivolano, mosse possibili, minacce
--
-- Tiene una COPIA della scacchiera (shown) e la aggiorna quando le
-- animazioni finiscono: le regole (run.lua) cambiano subito, gli occhi
-- vedono il pezzo arrivare.
-- =========================================================

local Kit    = require("games.gambit.art.kit")
local Pieces = require("games.gambit.art.pieces")
local Logic  = require("games.gambit.logic")
local g = love.graphics

local M = {}
M.__index = M

local SLIDE = 0.17
local GOLD, RED = Kit.hex "FFC65A", Kit.hex "E8452A"
local LIGHT_A, LIGHT_B = Kit.hex "CDB98F", Kit.hex "E6D5AC"
local DARK_A, DARK_B = Kit.hex "4B6F68", Kit.hex "66897B"

-- La scacchiera n x n, su un lato di 500, disegnata una volta
local SIDE = 500
local boards = {}
local function bakeBoard(n)
  local gen = love.math.newRandomGenerator(n)
  local function r(a, b) return a + (b - a) * gen:random() end
  boards[n] = Kit.bake(SIDE, SIDE, 2, function()
    Kit.color(0.10, 0.13, 0.13)
    g.rectangle("fill", 0, 0, SIDE, SIDE)
    local s = SIDE / n
    for row = 0, n - 1 do
      for col = 0, n - 1 do
        local x, y = col * s, row * s
        local light = (row + col) % 2 == 0
        local c = Kit.mix(light and LIGHT_A or DARK_A, light and LIGHT_B or DARK_B, r(0.25, 0.9))
        Kit.set(Kit.mix(c, { 0, 0, 0 }, 0.34))
        g.rectangle("fill", x + 0.7, y + 0.7, s - 1.4, s - 1.4, 3)
        Kit.set(Kit.mix(c, { 1, 1, 0.92 }, 0.34))
        g.rectangle("fill", x + 0.7, y + 0.7, s - 2.6, s - 2.6, 3)
        Kit.set(c)
        g.rectangle("fill", x + 2.2, y + 2.2, s - 4.4, s - 4.4, 2.5)
        -- venature e grana
        for _ = 1, 16 do
          local l = gen:random() < 0.5 and 0 or 1
          g.setColor(l, l, l * 0.9, 0.035)
          local w, h = r(4, s * 0.3), r(2, s * 0.12)
          g.ellipse("fill", r(x + w + 3, x + s - w - 3), r(y + h + 3, y + s - h - 3), w, h)
        end
        for _ = 1, 26 do
          g.setColor(0, 0, 0, r(0.04, 0.16))
          g.circle("fill", r(x + 4, x + s - 4), r(y + 4, y + s - 4), r(0.4, 1.1))
        end
        if gen:random() < 0.3 then
          g.setColor(0, 0, 0, 0.2)
          g.setLineWidth(0.9)
          local cx, cy = x + 3, r(y + s * 0.2, y + s * 0.8)
          g.line(cx, cy, cx + r(5, 12), cy + r(-5, 5), cx + r(14, 24), cy + r(-9, 9))
        end
      end
    end
  end)
end

function M.prepare()
  if not boards[5] then bakeBoard(5) return 1 end
  if not boards[8] then bakeBoard(8) end
  return 0
end

-- Cambio di tema: via le scacchiere con i vecchi colori
function M.reset()
  for n, b in pairs(boards) do b.img:release() boards[n] = nil end
end

function M.new()
  return setmetatable({ shown = {}, n = 5, moves = {}, puffs = {}, age = 0, shake = 0 }, M)
end

function M:set(board, n)
  self.shown, self.n = Logic.copy(board), n
  self.moves, self.threat, self.good, self.hint = {}, nil, nil, nil
end

function M:event(e, r)
  local kind = e[1]
  if kind == "puzzle" then
    self:set(r.puzzle.board, r.puzzle.n)
    self.age = 0
  elseif kind == "move" then
    self.moves[#self.moves + 1] = { from = e[2], to = e[3], piece = e[4], wait = 0, t = 0 }
    self.good = nil
  elseif kind == "retake" then
    self.moves[#self.moves + 1] = { from = e[2], to = e[3], piece = e[4], wait = 0.42, t = 0 }
    self.threat = { e[2], e[3] }
  elseif kind == "solved" then
    self.good = { r.puzzle.from, r.puzzle.to }
  elseif kind == "slip" then
    self.shake = 0.3
  elseif kind == "reset" then
    self:set(r.puzzle.board, r.puzzle.n)
  elseif kind == "crash" then
    self.hint = { r.puzzle.from, r.puzzle.to }
  end
end

function M:update(dt)
  self.age = self.age + dt
  self.shake = math.max(0, self.shake - dt)
  for i = #self.moves, 1, -1 do
    local m = self.moves[i]
    if m.wait > 0 then
      m.wait = m.wait - dt
    else
      if m.t == 0 then self.shown[m.from] = "" end
      m.t = m.t + dt / SLIDE
      if m.t >= 1 then
        if self.shown[m.to] ~= "" then self.puffs[#self.puffs + 1] = { i = m.to, t = 0, foe = Logic.foe(self.shown[m.to]) } end
        self.shown[m.to] = m.piece
        table.remove(self.moves, i)
      end
    end
  end
  for i = #self.puffs, 1, -1 do
    local p = self.puffs[i]
    p.t = p.t + dt / 0.5
    if p.t >= 1 then table.remove(self.puffs, i) end
  end
end

-- Dove sta la scacchiera (ultimo disegno) e quale casella c'è sotto (x, y)
function M:at(x, y)
  if not self.s then return nil end
  local c, r = math.floor((x - self.x) / self.s), math.floor((y - self.y) / self.s)
  if c < 0 or r < 0 or c >= self.n or r >= self.n then return nil end
  return r * self.n + c + 1
end

-- ---------------------------------------------------------
-- view = { sel, legal = {caselle}, cursor, drag = { i, x, y }, time }
-- ---------------------------------------------------------
function M:draw(x, y, side, view)
  local n, s = self.n, side / self.n
  self.x, self.y, self.s = x, y, s
  local time = view.time
  g.push()
  if self.shake > 0 then g.translate(math.sin(self.shake * 70) * 7 * self.shake / 0.3, 0) end

  -- cornice di legno scuro con il filo d'oro
  g.setColor(0, 0, 0, 0.45)
  g.rectangle("fill", x - 10, y - 6, side + 20, side + 20, 9)
  Kit.set(Kit.hex "3A2418")
  g.rectangle("fill", x - 9, y - 9, side + 18, side + 18, 8)
  Kit.set(Kit.hex "5C3A24")
  g.rectangle("fill", x - 9, y - 9, side + 18, side + 14, 8)
  Kit.set(GOLD, 0.75)
  g.setLineWidth(1.4)
  g.rectangle("line", x - 4, y - 4, side + 8, side + 8, 4)
  g.setColor(1, 1, 1)
  Kit.stamp(boards[n], x, y, 0, side / SIDE)

  local function cell(i)
    local r, c = Logic.rowCol(i, n)
    return x + c * s, y + r * s
  end
  local function fill(i, c, a)
    local cx, cy = cell(i)
    Kit.set(c, a)
    g.rectangle("fill", cx + 1.5, cy + 1.5, s - 3, s - 3, 3)
  end
  local function frame(i, c, a, w)
    local cx, cy = cell(i)
    Kit.set(c, a)
    g.setLineWidth(w)
    g.rectangle("line", cx + w / 2 + 1, cy + w / 2 + 1, s - w - 2, s - w - 2, 4)
  end

  if view.sel then
    fill(view.sel, GOLD, 0.55)
    frame(view.sel, GOLD, 1, 2.5)
  end
  if self.good then for _, i in ipairs(self.good) do fill(i, GOLD, 0.6) end end
  if self.hint then
    local a = 0.45 + 0.3 * math.sin(time * 7)
    for _, i in ipairs(self.hint) do fill(i, GOLD, a) frame(i, GOLD, 1, 3) end
  end
  if self.threat then for _, i in ipairs(self.threat) do fill(i, RED, 0.55) end end

  for _, i in ipairs(view.legal) do
    local cx, cy = cell(i)
    if self.shown[i] == "" then
      g.setColor(0, 0, 0, 0.25)
      g.circle("fill", cx + s / 2, cy + s / 2 + 1.5, s * 0.115)
      Kit.set(GOLD)
      g.circle("fill", cx + s / 2, cy + s / 2, s * 0.11)
    else
      -- una preda: gli angoli della casella
      local l, o = s * 0.24, 4
      Kit.set(RED)
      g.setLineWidth(math.max(3, s * 0.05))
      g.setLineJoin("miter")
      for sx = 0, 1 do
        for sy = 0, 1 do
          local px, py = cx + (sx == 0 and o or s - o), cy + (sy == 0 and o or s - o)
          local dx, dy = sx == 0 and l or -l, sy == 0 and l or -l
          g.line(px + dx, py, px, py, px, py + dy)
        end
      end
    end
  end
  if view.cursor then frame(view.cursor, { 1, 1, 1 }, 0.9, 3) end

  -- i pezzi, riga per riga. All'inizio cadono al loro posto uno dopo l'altro
  local function piece(p, cx, cy, i, scale)
    local k = i and Kit.clamp((self.age - (i % (n + 2)) * 0.022) / 0.2, 0, 1) or 1
    if k <= 0 then return end
    local drop = (1 - k) * (1 - k) * s * 0.7
    Pieces.draw(p, cx + s / 2, cy + s * 0.925 - drop, s * 0.99 * (scale or 1), k)
  end
  for i = 1, n * n do
    local p = self.shown[i]
    if p ~= "" and not (view.drag and view.drag.i == i) then
      local cx, cy = cell(i)
      piece(p, cx, cy, i)
    end
  end
  for _, m in ipairs(self.moves) do
    if m.t > 0 then
      local x1, y1 = cell(m.from)
      local x2, y2 = cell(m.to)
      local k = Kit.smooth(m.t)
      piece(m.piece, x1 + (x2 - x1) * k, y1 + (y2 - y1) * k - math.sin(k * math.pi) * s * 0.18, nil, 1.05)
    end
  end
  for _, q in ipairs(self.puffs) do
    local cx, cy = cell(q.i)
    local c = q.foe and GOLD or RED
    for k = 1, 12 do
      local a = k / 12 * 2 * math.pi + q.i
      local d = s * (0.2 + 0.55 * (1 - (1 - q.t) ^ 2)) * (0.75 + 0.25 * (k % 3))
      Kit.set(c, 1 - q.t)
      Kit.leaf(cx + s / 2 + math.cos(a) * d, cy + s / 2 + math.sin(a) * d, s * 0.17 * (1 - q.t * 0.5), s * 0.07, a)
    end
  end
  if view.drag then
    local d = view.drag
    piece(self.shown[d.i], d.x - s / 2, d.y - s * 0.95, nil, 1.25)
  end
  g.pop()
end

return M
