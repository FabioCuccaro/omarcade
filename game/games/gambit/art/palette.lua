-- =========================================================
-- games/gambit/art/palette.lua – le ore del giorno
--
-- Ogni zona della giungla (cinque ostacoli) ha la sua luce. Un'ora è una
-- tabella di colori: cielo, sole, foschia e, per ogni strato del
-- paesaggio, ombra e luce (vedi Kit.tint). Passando il portone i colori
-- scivolano dall'una all'altra (M.blend).
-- M.apply(tema) sceglie i colori delle ore secondo il tema.
-- =========================================================

local Kit = require("games.gambit.art.kit")
local h = Kit.raw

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

-- ---------------------------------------------------------
-- Le stesse cinque ore nei quattro temi. Sole, pioggia, stelle e nome
-- restano quelli di sopra: qui ci sono solo i colori.
--   cielo { alto, mezzo, basso }, sole, foschia,
--   { far, wood, mid, near, ground, front } ciascuno { ombra, luce }
-- ---------------------------------------------------------
local LAYERS = { "far", "wood", "mid", "near", "ground", "front" }
local function H(sky, sun, fog, layers, rest)
  local t = { top = h(sky[1]), middle = h(sky[2]), low = h(sky[3]), sun = h(sun), fog = h(fog),
    ray = h(rest.ray), ambient = h(rest.ambient or "FFFFFF"), panel = h(rest.panel) }
  for i, name in ipairs(LAYERS) do t[name] = { h(layers[i][1]), h(layers[i][2]) } end
  return t
end
local LG = { panel = "DBDBD7", ray = "FFFFFF" }
local DG = { panel = "242423", ray = "FF9A66", ambient = "D8D8D4" }
local PG = { panel = "E9E1D0", ray = "FFF6DC", ambient = "FFF3DC" }
local TG = { panel = "1C5440", ray = "FFE9A6", ambient = "F4F0D0" }
local SETS = {
  light = {
    H({ "D4D4D0", "ECECE9", "FBFBF9" }, "FF5D17", "F4F4F1", { {"C9C9C5","DCDCD8"}, {"ABABA7","C9C9C5"}, {"7C7C79","B9B9B5"}, {"4A4A48","9C9C98"}, {"3C3C3A","D6D6D2"}, {"1C1C1C","4A4A48"} }, LG),
    H({ "F0F0ED", "FAFAF8", "FFFFFF" }, "FF5D17", "FFFFFF", { {"D6D6D2","E6E6E3"}, {"B9B9B5","D6D6D2"}, {"8C8C88","C9C9C5"}, {"545452","ABABA7"}, {"4A4A48","E6E6E3"}, {"242423","545452"} }, LG),
    H({ "9C9C98", "B9B9B5", "D2D2CE" }, "ECECE9", "C9C9C5", { {"A4A4A0","B9B9B5"}, {"8C8C88","A8A8A4"}, {"62625F","989894"}, {"3E3E3C","7C7C79"}, {"333331","B4B4B0"}, {"181818","3E3E3C"} }, LG),
    H({ "D0D0CC", "F2DDD2", "FFC2A0" }, "FF5D17", "FFD9C4", { {"CDB4A8","E6CBBE"}, {"A8958C","CDB4A8"}, {"6E6663","B09A90"}, {"3E3A38","867770"}, {"333130","E6B8A0"}, {"181818","453F3C"} }, LG),
    H({ "50504E", "7C7C79", "ABABA7" }, "FFFFFF", "989894", { {"6E6E6B","868682"}, {"565654","72726F"}, {"3A3A38","686865"}, {"242423","50504E"}, {"202020","8C8C88"}, {"0E0E0E","2A2A29"} }, LG),
  },
  dark = {
    H({ "141414", "2C2927", "5A3626" }, "FF5D17", "46352D", { {"383431","4A4441"}, {"2A2827","3E3A38"}, {"1C1C1B","3A3A38"}, {"0E0E0E","2C2C2B"}, {"121212","6A6A67"}, {"040404","181818"} }, DG),
    H({ "2A2A29", "4A4A48", "72726F" }, "FF5D17", "5E5E5B", { {"50504E","626260"}, {"3C3C3A","50504E"}, {"242423","4A4A48"}, {"121212","363634"}, {"161616","7C7C79"}, {"060606","1E1E1D"} }, DG),
    H({ "1A1A1A", "2E2E2D", "444442" }, "8C8C88", "3C3C3A", { {"333331","3F3F3D"}, {"282827","363634"}, {"1A1A1A","343432"}, {"0E0E0E","282827"}, {"121212","5C5C5A"}, {"040404","161616"} }, DG),
    H({ "1A1412", "5E2A14", "D9531B" }, "FFB48A", "8A3C18", { {"5E3120","7A3E26"}, {"3C2218","5A3020"}, {"221714","482A1E"}, {"100C0B","30201A"}, {"141010","A8481E"}, {"060404","1E1613"} }, DG),
    H({ "060606", "121212", "2A2A29" }, "ECECE8", "242423", { {"1E1E1D","2C2C2B"}, {"161616","242423"}, {"0E0E0E","262625"}, {"080808","1E1E1D"}, {"0C0C0C","50504E"}, {"020202","101010"} }, DG),
  },
  paper = {
    H({ "E4D3B4", "F6E6C8", "FFF6E0" }, "C8402E", "F8EAD0", { {"D6BE9C","E6D2B2"}, {"B89C78","D2B890"}, {"84704E","B8A274"}, {"54452F","92804E"}, {"4A3A2A","D8B684"}, {"2A2018","5E4A34"} }, PG),
    H({ "F0E6CC", "FBF3DE", "FFFCF0" }, "C8402E", "FFFAEA", { {"DCCBA8","EADCBE"}, {"BCA984","D8C6A0"}, {"88794F","C0B07C"}, {"564B30","9C8E58"}, {"4E3E2C","E2C494"}, {"2C2318","645036"} }, PG),
    H({ "B4AA94", "CCC2AA", "E2D8C0" }, "F6EEDC", "D4CAB2", { {"B4A890","C4B8A0"}, {"988C74","B2A68A"}, {"6E6448","9C9070"}, {"463E2C","7C7050"}, {"3E3428","B8A27C"}, {"221C14","4C4030"} }, PG),
    H({ "D8A88C", "F0B68A", "FFDCA0" }, "B3261E", "F6C492", { {"CC8A68","E0A47C"}, {"A46850","C88862"}, {"704836","A87450"}, {"46302A","7E5A40"}, {"3E2A22","D89860"}, {"241814","523A2C"} }, PG),
    H({ "5C5248", "8C7E6C", "BCAA8C" }, "FFF6E0", "A49478", { {"7E7060","94846E"}, {"645848","807260"}, {"463C30","766850"}, {"2C261E","5A4E3A"}, {"28221C","9C8866"}, {"14100C","342C22"} }, PG),
  },
  table = {
    H({ "1E5A48", "6F9A68", "E8CF82" }, "FFF0B8", "C8BE7A", { {"6A9070","8AA87A"}, {"3F7560","66906C"}, {"1F5A45","5A8E5E"}, {"0E3A2C","3E7A50"}, {"12382B","CDA758"}, {"06221A","14483A"} }, TG),
    H({ "2F7A62", "7FB58C", "E6E6B0" }, "FFF6CC", "CFE0AA", { {"72A88A","98C09A"}, {"468A70","78AC80"}, {"236A50","72A864"}, {"104434","4C9058"}, {"14402F","E0BC64"}, {"072A20","185440"} }, TG),
    H({ "234A40", "4B7F6A", "8CB09C" }, "D8E4D0", "7CA08C", { {"4F7C6C","6A9282"}, {"386456","557F6E"}, {"1C4A3C","46785E"}, {"0E3428","306450"}, {"12342A","9A9064"}, {"051E17","123E32"} }, TG),
    H({ "2A3A2C", "A8782E", "F2C14E" }, "FFF0B8", "CE9A40", { {"8A7238","B08E42"}, {"54603A","7E7A40"}, {"264A34","5E7040"}, {"10301F","3E5630"}, {"142E20","D8A040"}, {"061C14","1E4028"} }, TG),
    H({ "061A14", "12382B", "3A6E5A" }, "FBF5E3", "2C5C4A", { {"1C4A3A","2C604C"}, {"123A2D","215242"}, {"0A2A20","22563F"}, {"061C15","184434"}, {"08241B","6E8258"}, {"02100B","0C2C21"} }, TG),
  },
}

-- Le ore del tema in uso (M.HOURS cambia, chi lo legge no)
local OWN = M.HOURS
function M.apply(name)
  local set = SETS[name]
  if not set then M.HOURS = OWN return end
  M.HOURS = {}
  for i, own in ipairs(OWN) do
    M.HOURS[i] = {}
    for k, v in pairs(own) do M.HOURS[i][k] = v end
    for k, v in pairs(set[i]) do M.HOURS[i][k] = v end
  end
end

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
