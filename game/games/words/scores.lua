-- =========================================================
-- games/words/scores.lua – i progressi di WORDS
--   words-record.txt   una riga per livello:
--     normal 12 10 3 6  0 1 4 3 2 0 0
--     partite, vinte, serie attuale, serie migliore, e quante
--     vinte in 1, 2, ... 7 tentativi (la "distribuzione")
--   words-current.txt  le partite lasciate a metà, una per livello:
--     normal crane slate        (segreto, poi i tentativi)
--     uscendo a metà la parola resta lì: PLAY la riprende.
-- La demo non conta. Si scrive con core/save.lua (scrittura atomica).
-- =========================================================

local Save = require("core.save")
local S    = require("games.words.settings")
local M = {}

local FILE, CURRENT = "words-record.txt", "words-current.txt"
local IDS = { "easy", "normal", "hard" }

M.stats, M.current = {}, {}

local function blank()
  for _, id in ipairs(IDS) do
    local dist = {}
    for k = 1, S.MAX_TRIES do dist[k] = 0 end
    M.stats[id] = { played = 0, won = 0, streak = 0, best = 0, dist = dist }
  end
  M.current = {}
end
blank()

function M.load()
  blank()
  if love.filesystem.getInfo(FILE) then
    for line in love.filesystem.lines(FILE) do
      local nums, id = {}, line:match("^(%a+)")
      for n in line:gmatch("%s(%d+)") do nums[#nums + 1] = tonumber(n) end
      if id and M.stats[id] and #nums >= 4 then
        local s = M.stats[id]
        s.played, s.won, s.streak, s.best = nums[1], nums[2], nums[3], nums[4]
        for k = 1, S.MAX_TRIES do s.dist[k] = nums[4 + k] or 0 end
      end
    end
  end
  if love.filesystem.getInfo(CURRENT) then
    for line in love.filesystem.lines(CURRENT) do
      local id, rest = line:match("^(%a+)%s+(.+)$")
      if id and M.stats[id] then M.current[id] = rest end
    end
  end
end

local function save()
  local out = {}
  for _, id in ipairs(IDS) do
    local s = M.stats[id]
    out[#out + 1] = string.format("%s %d %d %d %d  %s", id, s.played, s.won, s.streak, s.best,
      table.concat(s.dist, " "))
  end
  Save.write(FILE, table.concat(out, "\n") .. "\n")
end

local function saveCurrent()
  local out = {}
  for _, id in ipairs(IDS) do
    if M.current[id] then out[#out + 1] = id .. " " .. M.current[id] end
  end
  Save.write(CURRENT, table.concat(out, "\n") .. "\n")
end

-- Una partita a metà (text = Logic.encode(g)), o nil per toglierla
function M.keep(id, text)
  if M.current[id] == text then return end
  M.current[id] = text
  saveCurrent()
end

-- A fine partita: aggiorna serie e distribuzione
function M.submit(id, won, tries)
  local s = M.stats[id]
  if not s then return false end
  s.played = s.played + 1
  local record = false
  if won then
    s.won = s.won + 1
    s.streak = s.streak + 1
    record = s.streak > s.best and s.streak > 1
    s.best = math.max(s.best, s.streak)
    if s.dist[tries] then s.dist[tries] = s.dist[tries] + 1 end
  else
    s.streak = 0
  end
  save()
  M.keep(id, nil)
  return record
end

return M
