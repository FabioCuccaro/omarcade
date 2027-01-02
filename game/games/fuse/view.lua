-- I disegni e i comandi di FUSE
local Ui     = require("core.ui")
local Arcade = require("core.arcade")
local Logic  = require("games.fuse.logic")
local S = Logic.S
local G = love.graphics
local C = S.CELL

local function set(c, a) G.setColor(c[1], c[2], c[3], a or 1) end

local V = { W = S.W, H = S.H }

V.keys = { left = { "left", "a" }, right = { "right", "d" }, up = { "up", "w" }, down = { "down", "s" },
           bomb = { "space", "return" } }
V.buttons = Arcade.dpad()
V.buttons[5] = { id = "bomb", label = "BOMB", side = "right", x = 26, y = 216, w = 100, h = 100 }
V.help = "ARROWS MOVE\nSPACE DROPS A BOMB"
V.legend = { { "←↑↓→", "MOVE" }, { "SPACE", "BOMB" } }
V.taps = { { "HOLD", "ARROWS" } }

function V.crate(x, y)
  set(Ui.C.square); G.rectangle("fill", x + 1, y + 1, C - 2, C - 2, 3)
  set(Ui.C.mid); G.setLineWidth(1.5)
  G.rectangle("line", x + 3.5, y + 3.5, C - 7, C - 7, 2)
  G.line(x + 5, y + C - 5, x + C - 5, y + 5)
  G.setLineWidth(1)
end

function V.bomb(x, y, t)
  local r = 10 + 1.3 * math.sin(t * 12)
  set(Ui.C.stoneDark); G.circle("fill", x, y + 2, r, 24)
  set(Ui.C.stoneEdge, Ui.C.stoneEdge[4]); G.circle("line", x, y + 2, r, 24)
  set(Ui.C.sheen, 0.35); G.circle("fill", x - 3, y - 1, 3, 10)
  set(Ui.C.ink); G.setLineWidth(1.5); G.line(x + 3, y - 6, x + 6, y - 11, x + 9, y - 10); G.setLineWidth(1)
  set(Ui.C.accent); G.circle("fill", x + 9, y - 10, 2 + math.abs(math.sin(t * 25)) * 1.5, 8)
end

function V.hero(x, y, face, t)
  set(Ui.C.ink)
  local s = math.sin(t * 12) * 1.5
  G.rectangle("fill", x - 7, y + 8 + s, 5, 4); G.rectangle("fill", x + 2, y + 8 - s, 5, 4)
  set(Ui.C.accent); G.rectangle("fill", x - 8, y - 1, 16, 11, 4)
  set(Ui.C.white); G.circle("fill", x, y - 5, 8, 20)
  set(Ui.C.ink); G.circle("line", x, y - 5, 8, 20)
  G.rectangle("fill", x - 5 + face[1] * 2, y - 8 + face[2] * 2, 10, 5, 2)
  set(Ui.C.accent); G.circle("fill", x, y - 15, 2.5, 8)
end

function V.enemy(x, y, t)
  local b = math.sin(t * 7) * 1.5
  set(Ui.C.dark)
  G.circle("fill", x, y - 1 + b, 10, 20)
  G.rectangle("fill", x - 10, y - 1 + b, 20, 9)
  for i = -1, 1 do G.circle("fill", x + i * 6.5, y + 8 + b, 3.4, 10) end
  set(Ui.C.white); G.circle("fill", x - 4, y - 2 + b, 3, 10); G.circle("fill", x + 4, y - 2 + b, 3, 10)
  set(Ui.C.stoneDark); G.circle("fill", x - 4, y - 1 + b, 1.4, 6); G.circle("fill", x + 4, y - 1 + b, 1.4, 6)
end

local ITEM = { bomb = "+B", range = "+F", speed = "+S" }

function V.draw(g, time)
  for y = 0, S.ROWS - 1 do
    for x = 0, S.COLS - 1 do
      local px, py = x * C, y * C
      local k = y * 100 + x
      if Logic.wall(x, y) then
        set(Ui.C.dark); G.rectangle("fill", px, py, C, C)
        set(Ui.C.white, 0.18); G.rectangle("fill", px + 2, py + 2, C - 4, 3)
        set(Ui.C.stoneDark, 0.25); G.rectangle("fill", px + 2, py + C - 5, C - 4, 3)
      elseif g.crates[k] then
        V.crate(px, py)
      else
        if k == g.exit then
          local open = #g.enemies == 0
          set(Ui.C.ink); G.rectangle("fill", px + 5, py + 3, C - 10, C - 5, 5)
          set(open and Ui.C.accent or Ui.C.mid)
          if open then G.rectangle("fill", px + 8, py + 6, C - 16, C - 11, 3)
          else G.setLineWidth(2); G.line(px + 11, py + 8, px + 11, py + C - 5, px + 19, py + C - 5, px + 19, py + 8); G.setLineWidth(1) end
        end
        local item = g.items[k]
        if item then
          set(Ui.C.accent); G.rectangle("fill", px + 4, py + 4, C - 8, C - 8, 5)
          Ui.text(ITEM[item], px, py + 7, Ui.C.white, nil, "center", C)
        end
      end
    end
  end
  for k, t in pairs(g.flames) do
    local x, y = (k % 100) * C, math.floor(k / 100) * C
    local m = 2 + (1 - t / S.FLAME) * 7
    set(Ui.C.accent); G.rectangle("fill", x + m / 2, y + m / 2, C - m, C - m, 7)
    set(Ui.C.white, 0.85); G.rectangle("fill", x + m + 3, y + m + 3, C - 2 * m - 6, C - 2 * m - 6, 4)
  end
  for _, b in ipairs(g.bombs) do V.bomb((b.x + 0.5) * C, (b.y + 0.5) * C, time) end
  for i, e in ipairs(g.enemies) do
    local x, y = Logic.pos(e)
    V.enemy((x + 0.5) * C, (y + 0.5) * C, time + i)
  end
  if not g.deadT and ((g.safe or 0) <= 0 or math.floor(time * 12) % 2 == 0) then
    local x, y = Logic.pos(g.p)
    V.hero((x + 0.5) * C, (y + 0.5) * C, g.p.face, g.p.t < 1 and time or 0)
  end
end

function V.info(g)
  return { { "STAGE", string.format("%02d", g.stage) }, { "LIVES", tostring(g.lives), g.lives <= 1 },
           { "BOMBS·FLAME", g.maxBombs .. "-" .. g.range } }
end

return V
