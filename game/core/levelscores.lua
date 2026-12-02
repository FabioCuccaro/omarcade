-- =========================================================
-- core/levelscores.lua
-- Scopo: i record dei giochi a livelli (CRATES, LIGHTS, SLIDE) in
-- un file di testo, una riga per record:
--   crates-record.txt
--     1 2
--     2 6
-- (chiave, valore: qui livello e minimo di passi). Più basso è meglio.
--   local Rec = require("core.levelscores").new("crates-record.txt")
--   Rec.load(); Rec.best[3]; Rec.submit(3, 41) -> true se è record
-- Le chiavi possono essere numeri o parole (es. "4x4-time").
-- =========================================================

local Save = require("core.save")
local F = {}

function F.new(file)
  local M = { best = {} }

  function M.load()
    M.best = {}
    if not love.filesystem.getInfo(file) then return end
    for line in love.filesystem.lines(file) do
      local k, v = line:match("^(%S+)%s+(%d+)")
      if k then M.best[tonumber(k) or k] = tonumber(v) end
    end
  end

  local function save()
    local keys = {}
    for k in pairs(M.best) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
      if type(a) == type(b) then return a < b end
      return type(a) == "number"
    end)
    local out = {}
    for _, k in ipairs(keys) do out[#out + 1] = string.format("%s %d", tostring(k), M.best[k]) end
    Save.write(file, table.concat(out, "\n") .. "\n")
  end

  function M.submit(key, value)
    local old = M.best[key]
    if old and old <= value then return false end
    M.best[key] = value
    save()
    return true
  end

  -- Scrive un valore qualsiasi (es. un contatore che cresce)
  function M.set(key, value)
    M.best[key] = value
    save()
  end

  -- Il livello più alto finito (per sbloccare il successivo)
  function M.highest()
    local h = 0
    for k in pairs(M.best) do if type(k) == "number" and k > h then h = k end end
    return h
  end

  function M.count()
    local c = 0
    for k in pairs(M.best) do if type(k) == "number" then c = c + 1 end end
    return c
  end

  return M
end

return F
