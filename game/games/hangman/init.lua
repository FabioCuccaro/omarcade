-- =========================================================
-- games/hangman/init.lua – la "scheda" di HANGMAN (l'impiccato)
-- Il resto viene da core/puzzle.lua.
-- =========================================================

local Ui    = require("core.ui")
local Fonts = require("core.fonts")
local Sfx   = require("core.sfx")
local Dot   = require("core.dotfont")
local Logic = require("games.hangman.logic")

local Game = {
  id    = "hangman",
  title = "HANGMAN",
  info  = "GUESS THE WORD · 1P",
  category = "logic",
  rules = {
    { "GOAL",
      "Guess the hidden word one letter at a",
      "time. Seven wrong letters and you lose.",
      "The topic is your only clue.",
    },
    { "KEYS", "Type a letter · ESC menu" },
    { "TOUCH", "Tap a letter", "HINT in the top bar gives one away" },
    { "SCORE", "Fewer wrong letters is better." },
  },
}

local ROWS = { "QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM" }
local KW, KH, KY = 48, 52, 200

local function keyRect(row, i)
  local x = 440 - #ROWS[row] * KW / 2 + (i - 1) * KW
  return x + 2, KY + (row - 1) * KH + 2, KW - 4, KH - 4
end

local function guess(P, letter)
  local ok, hit = Logic.guess(P.s, letter)
  if not ok then Sfx.play("nope") return end
  P.data.last, P.data.t = letter, 0
  P.commit(hit and "pz_good" or "pz_undo")
end

-- La forca, un pezzo per ogni errore (i pezzi mancanti restano in ombra)
local function gallows(x, y, wrong, k)
  local parts = {
    function() love.graphics.line(x, y + 120, x + 80, y + 120) love.graphics.line(x + 20, y + 120, x + 20, y) end,
    function() love.graphics.line(x + 20, y, x + 75, y) love.graphics.line(x + 20, y + 20, x + 40, y) end,
    function() love.graphics.line(x + 75, y, x + 75, y + 18) end,
    function() love.graphics.circle("line", x + 75, y + 31, 13, 32) end,
    function() love.graphics.line(x + 75, y + 44, x + 75, y + 80) end,
    function() love.graphics.line(x + 55, y + 66, x + 75, y + 50, x + 95, y + 66) end,
    function() love.graphics.line(x + 58, y + 106, x + 75, y + 80, x + 92, y + 106) end,
  }
  love.graphics.setLineWidth(k or 4)
  for i, part in ipairs(parts) do
    love.graphics.setColor(i <= wrong and (i <= 2 and Ui.C.ink or Ui.C.accent) or Ui.C.ghost)
    part()
  end
  love.graphics.setLineWidth(1)
end

require("core.puzzle").game(Game, {
  logic = Logic,
  hint = "GUESS THE WORD BEFORE THE DRAWING IS DONE",
  demoText = "Watch the computer (it peeks)",
  won = "SAVED", lost = "HANGED",
  endTop = true,
  undo = false,
  demoWait = 0.8,
  par = function() return nil end,
  keys = { { "A-Z", "GUESS" }, { "ESC", "MENU" } },
  help = "TYPE OR CLICK\nA LETTER",
  touchHelp = "TAP A LETTER",
  board = function() return { x = 200, y = 0, w = 480, h = 360 } end,
  endText = function(P)
    if Logic.lost(P.s) then return "THE WORD WAS " .. P.s.word end
    return string.format("%s · %d WRONG", P.s.word, P.s.moves)
  end,
  stats = function(P) return { { "TOPIC", P.s.topic }, { "WRONG", P.s.moves .. " / " .. Logic.MAX } } end,
  update = function(P, dt) P.data.t = (P.data.t or 1) + dt end,
  draw = function(P)
    local s = P.s
    gallows(390, 4, s.moves)
    local n = #s.word
    local w = math.min(44, 480 / n)
    for i = 1, n do
      local x = 440 - n * w / 2 + (i - 1) * w
      local c = s.word:sub(i, i)
      love.graphics.setColor(Ui.C.line)
      love.graphics.rectangle("fill", x + 4, 174, w - 8, 3)
      if s.used[c] then
        Dot.drawCentered(c, x + w / 2, 142, 4, c == P.data.last and (P.data.t or 1) < 0.6 and Ui.C.accent or Ui.C.ink)
      end
    end
    for r, row in ipairs(ROWS) do
      for i = 1, #row do
        local c = row:sub(i, i)
        local x, y, kw, kh = keyRect(r, i)
        local used = s.used[c]
        local hit = used and s.word:find(c, 1, true)
        love.graphics.setColor(hit and Ui.C.accent or used and Ui.C.ghost or Ui.C.white)
        love.graphics.rectangle("fill", x, y, kw, kh, 5)
        love.graphics.setColor(hit and Ui.C.accent or Ui.C.line)
        love.graphics.rectangle("line", x + 0.5, y + 0.5, kw - 1, kh - 1, 5)
        Ui.text(c, x, y + kh / 2 - Fonts.bold:getHeight() / Fonts.scale / 2,
          hit and Ui.C.white or used and Ui.C.line or Ui.C.ink, Fonts.bold, "center", kw)
      end
    end
  end,
  tap = function(P, x, y)
    if P.over() then return end
    for r, row in ipairs(ROWS) do
      for i = 1, #row do
        local kx, ky, kw, kh = keyRect(r, i)
        if x >= kx - 2 and x < kx + kw + 2 and y >= ky - 2 and y < ky + kh + 2 then
          guess(P, row:sub(i, i))
          return
        end
      end
    end
  end,
  key = function(P, key)
    if #key == 1 and key:match("%a") then guess(P, key:upper()) return true end
    return false
  end,
  art = function(cx, y) gallows(cx - 25, y - 6, 7, 2) end,
})

-- l'icona: la forca che si disegna pezzo dopo pezzo
function Game.icon(x, y, w, h)
  local k = math.min(w / 110, h / 135)
  love.graphics.push()
  love.graphics.translate(x + (w - 96 * k) / 2, y + (h - 120 * k) / 2)
  love.graphics.scale(k)
  gallows(0, 0, 2 + math.floor(Ui.time * 2) % 7, 6)
  love.graphics.pop()
end

return Game
