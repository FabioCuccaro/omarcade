-- =========================================================
-- games/hangman/logic.lua – regole di HANGMAN (niente love.*)
-- Indovina la parola una lettera alla volta: 7 errori e si perde.
-- s.moves = lettere sbagliate (il record: meno è meglio).
-- =========================================================

local Words = require("games.hangman.words")

local M = { LEVELS = #Words, MAX = 7 }

local tries = {}      -- quante volte è stato aperto ogni livello

function M.load(level)
  local list = {}
  for w in Words[level][2]:gmatch("%a+") do list[#list + 1] = w end
  tries[level] = (tries[level] or 0) + 1
  return { word = list[(tries[level] - 1) % #list + 1], topic = Words[level][1], used = {}, moves = 0 }
end

function M.guess(s, letter)
  if s.used[letter] or M.solved(s) or M.lost(s) then return false end
  local hit = s.word:find(letter, 1, true) ~= nil
  s.used[letter] = true
  if not hit then s.moves = s.moves + 1 end
  return true, hit
end

function M.solved(s)
  for i = 1, #s.word do if not s.used[s.word:sub(i, i)] then return false end end
  return true
end

function M.lost(s) return s.moves >= M.MAX end

function M.step(s)
  for i = 1, #s.word do
    local c = s.word:sub(i, i)
    if not s.used[c] then return M.guess(s, c) end
  end
  return false
end

return M
