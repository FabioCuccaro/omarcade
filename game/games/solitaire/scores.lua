-- =========================================================
-- games/solitaire/scores.lua – i record del solitario
-- Un file di testo nella cartella dei salvataggi:
--   solitaire-record.txt
--     draw1 31 12 3 5 1240 291 98
--     draw3 0 0 0 0 0 0 0
-- Una riga per modalità: giocate, vinte, serie attuale, serie
-- migliore, miglior punteggio, miglior tempo (secondi, 0 = nessuno),
-- meno mosse (0 = nessuna). La demo non conta.
-- Una partita conta come "giocata" alla prima mossa; se la lasci
-- senza vincerla, la serie di vittorie torna a zero.
-- =========================================================

local Save = require("core.save")
local M = {}

local FILE = "solitaire-record.txt"
local IDS = { "draw1", "draw3" }
local KEYS = { "played", "won", "streak", "bestStreak", "score", "time", "moves" }

M.stats = {}

local function blank()
  for _, id in ipairs(IDS) do
    local s = {}
    for _, k in ipairs(KEYS) do s[k] = 0 end
    M.stats[id] = s
  end
end
blank()

function M.load()
  blank()
  if not love.filesystem.getInfo(FILE) then return end
  for line in love.filesystem.lines(FILE) do
    local id, rest = line:match("^(%w+)%s+(.*)$")
    if id and M.stats[id] then
      local i = 0
      for n in rest:gmatch("%d+") do
        i = i + 1
        if KEYS[i] then M.stats[id][KEYS[i]] = tonumber(n) end
      end
    end
  end
end

local function save()
  local out = {}
  for _, id in ipairs(IDS) do
    local s, row = M.stats[id], { id }
    for _, k in ipairs(KEYS) do row[#row + 1] = tostring(s[k]) end
    out[#out + 1] = table.concat(row, " ")
  end
  Save.write(FILE, table.concat(out, "\n") .. "\n")
end

-- Prima mossa di una partita
function M.start(id)
  local s = M.stats[id]
  s.played = s.played + 1
  save()
end

-- Partita lasciata a metà (nuova smazzata, menu, restart)
function M.abandon(id)
  local s = M.stats[id]
  if s.streak > 0 then s.streak = 0; save() end
end

-- Vittoria. Restituisce la lista dei record battuti (testo per lo schermo).
function M.win(id, score, seconds, moves)
  local s, news = M.stats[id], {}
  s.won = s.won + 1
  s.streak = s.streak + 1
  s.bestStreak = math.max(s.bestStreak, s.streak)
  if score > s.score then s.score = score; news[#news + 1] = "BEST SCORE" end
  if s.time == 0 or seconds < s.time then s.time = seconds; news[#news + 1] = "BEST TIME" end
  if s.moves == 0 or moves < s.moves then s.moves = moves; news[#news + 1] = "FEWEST MOVES" end
  save()
  return news
end

function M.clock(seconds)
  seconds = math.floor(seconds)
  return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
end

return M
