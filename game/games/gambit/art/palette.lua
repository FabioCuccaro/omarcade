-- =========================================================
-- games/gambit/art/palette.lua – le ore del giorno
--
-- Ogni zona della giungla (cinque ostacoli) ha la sua luce. Un'ora è una
-- tabella di colori: cielo, sole, foschia e, per ogni strato del
-- paesaggio, ombra e luce (vedi Kit.tint). Passando il portone i colori
-- scivolano dall'una all'altra (M.blend).
-- =========================================================

local Kit = require("games.gambit.art.kit")
local h = Kit.hex

local M = {}

--   far, wood, mid, near: { ombra, luce } dal più lontano al più vicino
--   sun: { x, y } in frazioni della scena; stars, rain, flies: 0..1
M.HOURS = {
  { name = "FIRST LIGHT",
    top = h "4F7C94", middle = h "F2B08A", low = h "FFE3B0", sun = h "FFF3D2", sunAt = { 0.66, 0.44 }, sunR = 0.085,
    fog = h "FBCB9C", ray = h "FFE0A8",
    far = { h "B98C93", h "DDAF9F" }, wood = { h "7C7C86", h "B99E8E" }, mid = { h "2F5E62", h "8FA377" },
    near = { h "123A42", h "5B8A55" }, ground = { h "16343A", h "C79A5C" }, front = { h "071D24", h "164148" },
    ambient = h "FFD9B0", panel = h "1D3B40", stars = 0, rain = 0, flies = 0.2 },
  { name = "HIGH SUN",
    top = h "2E8FA3", middle = h "8FD0B8", low = h "F3F3C4", sun = h "FFFFF0", sunAt = { 0.74, 0.20 }, sunR = 0.07,
    fog = h "DDF0C2", ray = h "FFFBD0",
    far = { h "7DB3A6", h "ACD3B2" }, wood = { h "4C9482", h "93C38C" }, mid = { h "1E6B58", h "86BD5C" },
    near = { h "0C4436", h "5FA544" }, ground = { h "123C2C", h "D9B566" }, front = { h "05281F", h "14533B" },
    ambient = h "FFFBE6", panel = h "17403A", stars = 0, rain = 0, flies = 0 },
  { name = "THE RAINS",
    top = h "3A5661", middle = h "6F8F92", low = h "B4C6B8", sun = h "DCE6D8", sunAt = { 0.6, 0.26 }, sunR = 0.05,
    fog = h "A5BBB0", ray = h "C8D8CC",
    far = { h "6B8787", h "8BA39D" }, wood = { h "4B6E6F", h "7D9A8C" }, mid = { h "234C50", h "5F8B6B" },
    near = { h "0E2F36", h "3E7456" }, ground = { h "14313A", h "94865F" }, front = { h "061A20", h "123A3E" },
    ambient = h "BFD0CC", panel = h "1B343A", stars = 0, rain = 1, flies = 0 },
  { name = "RED EVENING",
    top = h "4A2F5E", middle = h "D8574A", low = h "FFC062", sun = h "FFE9A6", sunAt = { 0.62, 0.56 }, sunR = 0.12,
    fog = h "F58F4E", ray = h "FFB45C",
    far = { h "A34B55", h "D67A55" }, wood = { h "6E3753", h "B45E4E" }, mid = { h "3A2447", h "93504A" },
    near = { h "1D1733", h "6A4344" }, ground = { h "1F1830", h "C7723F" }, front = { h "0E0B1E", h "33203C" },
    ambient = h "FFB887", panel = h "33233F", stars = 0.15, rain = 0, flies = 0.4 },
  { name = "JAGUAR MOON",
    top = h "0B1533", middle = h "1F3F66", low = h "5C8C9C", sun = h "F4F6E4", sunAt = { 0.70, 0.27 }, sunR = 0.075,
    fog = h "4D8292", ray = h "9CC8D4",
    far = { h "2A4C6C", h "3E6A84" }, wood = { h "1C3A58", h "35637A" }, mid = { h "0F2740", h "2F6470" },
    near = { h "081830", h "255560" }, ground = { h "0A1A30", h "55778A" }, front = { h "030A18", h "0E2A3C" },
    ambient = h "9DBBD6", panel = h "14243A", stars = 1, rain = 0, flies = 1 },
}

function M.hour(area) return M.HOURS[(area - 1) % #M.HOURS + 1] end

-- Una via di mezzo tra due ore (k da 0 a 1), colore per colore
local function blend(a, b, k)
  if type(a) == "number" then return a + (b - a) * k end
  if type(a) ~= "table" then return k < 0.5 and a or b end
  local out = {}
  for key, v in pairs(a) do out[key] = blend(v, b[key], k) end
  return out
end

function M.blend(a, b, k)
  if k <= 0 then return a end
  if k >= 1 then return b end
  return blend(a, b, k)
end

return M
