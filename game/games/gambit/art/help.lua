-- =========================================================
-- games/gambit/art/help.lua – "How to play", nello stile del gioco
--
-- Le regole sono quelle della scheda (init.lua, rules): le stesse che
-- controlla tests/rules. Qui cambia solo il vestito. Copre tutto; la
-- chiudono il pulsante, ESC o Invio. Una colonna in verticale, due in
-- orizzontale; le scritte si adattano allo spazio.
-- =========================================================

local Kit    = require("games.gambit.art.kit")
local Panel  = require("games.gambit.art.panel")
local Pieces = require("games.gambit.art.pieces")
local g = love.graphics

local M = { open = false }

local LINE, HEAD, GAP = 23, 30, 15          -- a grandezza piena

local function height(sec) return HEAD + (#sec - 1) * LINE + GAP end

local function column(list, x, y, k)
  for _, sec in ipairs(list) do
    Kit.text(sec[1]:sub(1, 1) .. sec[1]:sub(2):lower(), x, y + 11 * k, "title", math.floor(23 * k), Panel.GOLD)
    for i = 2, #sec do
      Kit.text(sec[i], x, y + (HEAD + (i - 1.5) * LINE) * k, "text", math.floor(17.5 * k), Panel.CREAM)
    end
    y = y + height(sec) * k
  end
end

function M.draw()
  local v = Kit.view()
  local rules = require("games.gambit").rules
  g.setColor(0.03, 0.08, 0.10, 0.95)
  g.rectangle("fill", v.x, v.y, v.w, v.h)
  Panel.begin()
  local cx = v.sx + v.sw / 2
  local upright = v.h > v.w * 1.02
  local columns = { rules }
  if not upright then
    columns = { {}, {} }
    for i, sec in ipairs(rules) do table.insert(columns[i <= 2 and 1 or 2], sec) end
  end
  local tall = 0
  for _, list in ipairs(columns) do
    local h = 0
    for _, sec in ipairs(list) do h = h + height(sec) end
    tall = math.max(tall, h)
  end
  local room = v.sh - 78 - 84
  local k = math.min(1.25, room / tall, (v.sw - 40) / (#columns * 340))
  Kit.text("How to play", cx, v.sy + 44, "title", 38, Panel.CREAM, "center")
  local side = Kit.textWidth("How to play", "title", 38) / 2 + 40
  Pieces.draw("N", cx - side, v.sy + 66, 52)
  Pieces.draw("n", cx + side, v.sy + 66, 52)
  local y = v.sy + 82 + (room - tall * k) * 0.35
  local cw = 340 * k
  for i, list in ipairs(columns) do
    column(list, cx - cw * #columns / 2 + (i - 1) * (cw + 14) + (upright and 14 or 0), y, k)
  end
  Panel.button("close", cx - 110, v.sy + v.sh - 72, 220, 56, "Got it", { gold = true })
end

-- Restituisce true se il tasto o il tocco era per questa pagina
function M.keypressed(key)
  if not M.open then return false end
  if key == "escape" or key == "return" or key == "kpenter" or key == "space" then M.open = false end
  return true
end

function M.mousepressed(x, y)
  if not M.open then return false end
  if Panel.hit(x, y) == "close" then M.open = false end
  return true
end

return M
