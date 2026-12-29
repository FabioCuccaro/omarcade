-- =========================================================
-- core/ui.lua
-- Scopo: lo "chassis" del gioco, disegnato come un piccolo
-- strumento elettronico: corpo grigio chiaro, display bianco
-- con griglia a punti, manopole colorate e scritte monospace.
--
-- Regole di stile (tenerle semplici è il trucco):
--   - pochi colori: grigi + UN accento arancione
--   - tutto allineato a una griglia di 8 px
--   - linee sottili, angoli appena arrotondati
--   - animazioni brevi e "meccaniche", niente esagerazioni
-- È condiviso da tutti i giochi della piattaforma: cambi un
-- colore qui e cambia ovunque.
-- =========================================================

local S     = require("core.layout")   -- misure del display
local Fonts = require("core.fonts")
local Sfx   = require("core.sfx")
local Screen = require("core.screen") -- display allargato a tutta finestra
local Platform = require("core.platform")

local M = {}

-- ---------------------------------------------------------
-- Palette (valori 0..1, come vuole LÖVE)
-- ---------------------------------------------------------
-- I colori stanno in core/theme.lua (il tema si sceglie in
-- GRAPHICS). M.C è la stessa tabella: cambia tema e cambia ovunque.
local Theme = require("core.theme")
M.C = Theme.C

-- Colore con trasparenza: M.alpha(M.C.ink, 0.5)
function M.alpha(c, a)
  return {c[1], c[2], c[3], a}
end

M.time = 0

function M.update(dt)
  M.time = M.time + dt
end

-- ---------------------------------------------------------
-- Testo monospace. align: "left" | "center" | "right"
-- ---------------------------------------------------------
-- Il font è creato già ingrandito (vedi fonts.lua), quindi lo
-- disegniamo con scala 1/k: la larghezza per printf va moltiplicata per k.
function M.text(str, x, y, color, font, align, width)
  local k = Fonts.scale
  font = font or Fonts.small
  if Theme.classic and font == Fonts.small then y = y - 2 end   -- centrato nelle barre dei menu
  love.graphics.setFont(font)
  love.graphics.setColor(color or M.C.ink)
  if align then
    love.graphics.printf(str, x, y, (width or 200) * k, align, 0, 1 / k, 1 / k)
  else
    love.graphics.print(str, x, y, 0, 1 / k, 1 / k)
  end
end

-- ---------------------------------------------------------
-- Etichetta a "pillola": riempita di arancio se attiva.
-- Restituisce la larghezza, così si possono mettere in fila.
-- ---------------------------------------------------------
function M.chip(str, x, y, active, h, font, pad)
  font, pad = font or Fonts.tiny, pad or 8
  local w = Fonts.width(font, str) + 2 * pad
  h = h or 18
  local ty = y + math.floor((h - (font == Fonts.tiny and 14 or 18)) / 2)
  if Theme.classic and font == Fonts.small then ty = ty + 2 end   -- (vedi M.text)
  if active then
    love.graphics.setColor(M.C.accent)
    love.graphics.rectangle("fill", x, y, w, h, h / 2)
    M.text(str, x + pad, ty, M.C.white, font)
  else
    love.graphics.setColor(M.C.line)
    love.graphics.setLineWidth(1)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, h / 2)
    M.text(str, x + pad, ty, M.C.mid, font)
  end
  return w
end

-- ---------------------------------------------------------
-- Oscilloscopio: disegna la forma d'onda dell'ultimo suono.
-- ---------------------------------------------------------
function M.scope(x, y, w, h)
  if Theme.classic then return end   -- niente oscilloscopio
  love.graphics.setColor(M.C.panel)
  love.graphics.rectangle("fill", x, y, w, h, 4)
  love.graphics.setColor(M.C.line)
  love.graphics.line(x + 4, y + h / 2, x + w - 4, y + h / 2)

  local amp = Sfx.scope.amp
  -- Più acuto il suono, più periodi vediamo (limitato per leggibilità)
  local cycles = math.max(1.5, math.min(9, Sfx.scope.freq / 160))
  local points = {}
  for i = 0, 64 do
    local u = i / 64
    local v = Sfx.shapeAt(u * cycles) * amp * (h / 2 - 4)
    points[#points + 1] = x + 4 + u * (w - 8)
    points[#points + 1] = y + h / 2 - v
  end
  love.graphics.setColor(amp > 0.02 and M.C.accent or M.C.line)
  love.graphics.setLineWidth(1.5)
  love.graphics.line(points)
  love.graphics.setLineWidth(1)
end

-- ---------------------------------------------------------
-- Barra in alto: nome, modalità, oscilloscopio, "led".
--   title  = testo a sinistra
--   chips  = lista di { text, active }
--   status = testo a destra (es. "PRIMO A 05")
--   led    = true per far lampeggiare il led arancione
-- ---------------------------------------------------------
function M.header(title, chips, status, led)
  if S.PHONE then return M.headerPhone(title, chips, status) end
  if Screen.portrait then return M.headerTall(title, chips, status, led) end
  -- La barra segue il display allargato: sta sempre in cima alla finestra
  local fx, fy, fw = Screen.field()
  local y = fy - 36
  local chipH, ty = 18, y
  M.text(title, fx, ty - 2, M.C.ink, Fonts.bold)

  local x = fx + Fonts.width(Fonts.bold, title) + 20
  M.chipRects = {}
  for _, c in ipairs(chips or {}) do
    local w = M.chip(c[1], x, y, c[2], chipH)
    M.chipRects[#M.chipRects + 1] = { x = x, y = y, w = w, h = chipH, text = c[1] }
    x = x + w + 6
  end

  -- Led: lampeggia una volta al secondo
  local right = fx + fw
  local ledOn = led and (M.time % 1 < 0.5)
  love.graphics.setColor(ledOn and M.C.accent or M.C.line)
  love.graphics.circle("fill", right - 6, ty + 9, 5, 24)

  M.scope(right - 170, ty - 4, 140, 26)

  -- Un avviso breve (M.toast) prende il posto dello stato, in arancione
  local tw = 220
  if M.toastText and M.time < M.toastUntil then
    M.text(M.toastText, right - 180 - tw, ty + 1, M.C.accent, Fonts.tiny, "right", tw)
  elseif status then
    M.text(status, right - 180 - tw, ty + 1, M.C.mid, Fonts.tiny, "right", tw)
  end
end

-- ---------------------------------------------------------
-- La barra sul telefono: pillole alte e scritte grandi, da toccare
-- col pollice. A destra resta il posto del pulsante BACK, che lo
-- disegna M.footer (è lì che ogni schermata dice se si può tornare).
--   orizzontale: titolo, pillole, stato, BACK su una riga
--   verticale:   titolo e stato sopra; pillole e BACK sotto
-- ---------------------------------------------------------
local PHONE_CHIP_H = 34
local BACK_W = 92

function M.headerPhone(title, chips, status)
  local fx, fy, fw = Screen.field()
  local tall = Screen.portrait
  local h = PHONE_CHIP_H + (S.TABLE and 4 or 0)
  local y = fy - h - 6
  -- un po' più dentro: gli angoli dello schermo sono curvi
  local x, right = fx + (tall and 0 or 14), fx + fw - (tall and 0 or 14)
  local titleY = tall and fy - 78 or y + h / 2 - 11
  M.text(title, x, titleY, M.C.ink, Fonts.bold)
  local titleEnd = x + Fonts.width(Fonts.bold, title) + 18

  -- Le pillole: se sono troppe per la riga, scritte più piccole
  local cx = tall and x or titleEnd
  local limit = right - BACK_W - 8
  local font = Fonts.small
  local pad, gap, total, n = 8, 8, 0, #(chips or {})
  for _, c in ipairs(chips or {}) do total = total + Fonts.width(font, c[1]) end
  if cx + total + n * 24 > limit then pad, gap = 6, 4 end       -- più strette
  if cx + total + n * 16 > limit + 4 then font = Fonts.tiny end -- e poi più piccole
  M.chipRects = {}
  for _, c in ipairs(chips or {}) do
    local w = M.chip(c[1], cx, y, c[2], h, font, pad)
    M.chipRects[#M.chipRects + 1] = { x = cx, y = y, w = w, h = h, text = c[1] }
    cx = cx + w + gap
  end

  -- Stato (o avviso) nello spazio che resta; se non ci sta, si salta
  local text, color = status, M.C.mid
  local toast = M.toastText and M.time < M.toastUntil
  if toast then text, color = M.toastText, M.C.accent end
  if not text then return end
  local left = tall and titleEnd or cx + 6
  local room = (tall and right or limit) - left
  local f = Fonts.width(Fonts.small, text) <= room and Fonts.small or Fonts.tiny
  if toast or Fonts.width(f, text) <= room then
    M.text(text, left, tall and titleY + 3 or y + h / 2 - (f == Fonts.small and 9 or 7), color, f, "right", room)
  end
end

-- BACK a destra nella barra: come il gesto "indietro" di Android
local function phoneBack()
  local fx, fy, fw = Screen.field()
  local h = PHONE_CHIP_H + (S.TABLE and 4 or 0)
  local x, y = fx + fw - (Screen.portrait and 0 or 14) - BACK_W, fy - h - 6
  love.graphics.setColor(M.C.ink)
  love.graphics.rectangle("fill", x, y, BACK_W, h, h / 2)
  M.text("< BACK", x, y + h / 2 - (Theme.classic and 8 or 9), M.C.panel, Fonts.small, "center", BACK_W)
  M.backRect = { x = x - 6, y = y - 8, w = BACK_W + 20, h = h + 13 }
end

-- ---------------------------------------------------------
-- La stessa barra in verticale, su due righe:
--   1) titolo a sinistra, stato e led a destra
--   2) le pillole (più alte, per il pollice) e l'oscilloscopio
-- ---------------------------------------------------------
M.TALL_CHIP_H = 26

function M.headerTall(title, chips, status, led)
  local fx, fy, fw = Screen.field()
  local right = fx + fw
  local ty = fy - 72               -- riga del titolo
  local cy = fy - 38               -- riga delle pillole
  M.text(title, fx, ty, M.C.ink, Fonts.bold)

  local ledOn = led and (M.time % 1 < 0.5)
  love.graphics.setColor(ledOn and M.C.accent or M.C.line)
  love.graphics.circle("fill", right - 6, ty + 11, 5, 24)

  local text, color = status, M.C.mid
  if M.toastText and M.time < M.toastUntil then text, color = M.toastText, M.C.accent end
  if text then
    local left = fx + Fonts.width(Fonts.bold, title) + 16
    M.text(text, left, ty + 5, color, Fonts.tiny, "right", right - 20 - left)
  end

  local h = M.TALL_CHIP_H
  local x = fx
  M.chipRects = {}
  for _, c in ipairs(chips or {}) do
    local w = M.chip(c[1], x, cy, c[2], h)
    M.chipRects[#M.chipRects + 1] = { x = x, y = cy, w = w, h = h, text = c[1] }
    x = x + w + 8
  end
  -- L'oscilloscopio, se nella riga avanza posto
  if x + 90 < right then
    local sw = math.min(140, right - x - 8)
    M.scope(right - sw, cy, sw, h)
  end
end

-- ---------------------------------------------------------
-- Avviso breve nella barra in alto (es. "BACK AGAIN TO LEAVE").
-- ---------------------------------------------------------
function M.toast(text, seconds)
  M.toastText, M.toastUntil = text, M.time + (seconds or 2)
end

-- ---------------------------------------------------------
-- "Indietro" a metà partita, sul telefono, nei giochi senza pausa:
-- il primo avvisa, il secondo (entro 2 s) esce. Così un gesto
-- sbagliato non butta via la partita. Restituisce true se deve uscire.
-- ---------------------------------------------------------
function M.backAgain(playing)
  if not (Platform.touch and playing) then return true end
  if M.toastText == "BACK AGAIN TO LEAVE" and M.time < M.toastUntil then
    M.toastUntil = 0
    return true
  end
  M.toast("BACK AGAIN TO LEAVE")
  Sfx.play("move")
  return false
end

-- ---------------------------------------------------------
-- Quale pillola della barra in alto c'è sotto il punto (x, y)?
-- Restituisce il suo numero (1, 2, ...) o nil. Vale per l'ultima
-- barra disegnata: serve a rendere cliccabili GAMES / UPDATES.
-- ---------------------------------------------------------
function M.chipAt(x, y)
  for i, r in ipairs(M.chipRects or {}) do
    -- sul telefono la zona arriva al bordo dello schermo
    local up = S.PHONE and 10 or 4
    if x >= r.x - 3 and x < r.x + r.w + 3 and y >= r.y - up and y < r.y + r.h + 4 then return i end
  end
  return nil
end

-- Il testo della pillola sotto il punto (x, y), o nil
function M.chipTextAt(x, y)
  local i = M.chipAt(x, y)
  return i and M.chipRects[i].text or nil
end

-- ---------------------------------------------------------
-- Il display: pannello bianco con griglia di punti e
-- piccole crocette agli angoli (come i segni di taglio).
-- ---------------------------------------------------------
function M.panel()
  -- Il display riempie tutto lo spazio tra barra e manopole
  -- (vedi Screen.field): i giochi restano centrati al suo interno.
  local x, y, w, h = Screen.field()

  love.graphics.setColor(M.C.panel)
  love.graphics.rectangle("fill", x, y, w, h, 6)

  if Theme.classic then return end   -- display liscio, senza griglia né crocette

  -- Griglia a punti ogni 16 px, allineata alla tela (così i punti
  -- non "scivolano" sotto il gioco quando la finestra cambia)
  love.graphics.setColor(M.C.ghost)
  local startX = S.FIELD_X + 16 * math.ceil((x + 16 - S.FIELD_X) / 16)
  local startY = S.FIELD_Y + 16 * math.ceil((y + 16 - S.FIELD_Y) / 16)
  for gx = startX, x + w - 16, 16 do
    for gy = startY, y + h - 16, 16 do
      love.graphics.rectangle("fill", gx, gy, 2, 2)
    end
  end

  -- Crocette agli angoli
  love.graphics.setColor(M.C.mid)
  local m, l = 8, 6
  for _, c in ipairs({{x + m, y + m}, {x + w - m, y + m}, {x + m, y + h - m}, {x + w - m, y + h - m}}) do
    love.graphics.line(c[1] - l / 2, c[2], c[1] + l / 2, c[2])
    love.graphics.line(c[1], c[2] - l / 2, c[1], c[2] + l / 2)
  end
end

-- ---------------------------------------------------------
-- Cornice del campo: un rettangolo sottile attorno all'area
-- 880x360 dove si gioca davvero. Serve ai giochi con un campo
-- dalle misure fisse (Pong): se il display è più grande della
-- tela, si vede dove sono i bordi. Con finestra 16:9 non disegna nulla.
-- ---------------------------------------------------------
function M.court()
  if Screen.mx < 1 and Screen.my < 1 then return end
  love.graphics.setColor(M.C.line)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", S.FIELD_X + 0.5, S.FIELD_Y + 0.5, S.FIELD_W - 1, S.FIELD_H - 1, 4)
end

-- ---------------------------------------------------------
-- Velo semitrasparente su tutto il display (es. pausa).
-- Va chiamato con l'origine già spostata in L.FIELD_X, L.FIELD_Y.
-- ---------------------------------------------------------
function M.veil(alpha)
  local x, y, w, h = Screen.field()
  love.graphics.setColor(M.alpha(M.C.panel, alpha or 0.85))
  love.graphics.rectangle("fill", x - S.FIELD_X, y - S.FIELD_Y, w, h, 6)
end

-- ---------------------------------------------------------
-- Manopola (encoder) vista dall'alto.
--   value = 0..1 -> l'indicatore ruota da -135° a +135°
-- ---------------------------------------------------------
-- side = true: nome e valore a destra della manopola (fondo compatto)
function M.encoder(cx, cy, r, value, color, label, readout, side)
  if Theme.classic then
    -- Tema classico: solo nome e valore, niente manopola
    local x = side and cx - r or cx - 34
    M.text(label, x, cy - 16, M.C.mid, Fonts.tiny)
    M.text(readout or "", x, cy, M.C.ink, Fonts.bold)
    return
  end
  -- Tacche intorno (più corte sulle manopole piccole)
  local t1, t2 = side and 3 or 5, side and 6 or 9
  love.graphics.setColor(M.C.line)
  for i = 0, 10 do
    local a = math.rad(-225 + i * 27)
    love.graphics.line(cx + math.cos(a) * (r + t1), cy + math.sin(a) * (r + t1),
                       cx + math.cos(a) * (r + t2), cy + math.sin(a) * (r + t2))
  end

  -- Ombra e corpo
  love.graphics.setColor(0, 0, 0, 0.08)
  love.graphics.circle("fill", cx, cy + 2, r, 64)
  love.graphics.setColor(color)
  love.graphics.circle("fill", cx, cy, r, 64)
  love.graphics.setColor(1, 1, 1, 0.18)
  love.graphics.circle("fill", cx, cy, r * 0.62, 48)

  -- Indicatore
  local a = math.rad(-225 + 270 * math.max(0, math.min(1, value)))
  local light = color[1] + color[2] + color[3] > 2.2
  love.graphics.setColor(light and M.C.ink or M.C.white)
  love.graphics.setLineWidth(side and 2 or 3)
  love.graphics.line(cx + math.cos(a) * r * 0.25, cy + math.sin(a) * r * 0.25,
                     cx + math.cos(a) * r * 0.85, cy + math.sin(a) * r * 0.85)
  love.graphics.setLineWidth(1)

  if side then
    local tx = cx + r + t2 + 6
    M.text(label, tx, cy - 13, M.C.ink, Fonts.tiny)
    if readout then M.text(readout, tx, cy + 1, M.C.mid, Fonts.tiny) end
    return
  end

  M.text(label, cx - 40, cy + r + 12, M.C.ink, Fonts.tiny, "center", 80)
  if readout then
    M.text(readout, cx - 40, cy + r + 26, M.C.mid, Fonts.tiny, "center", 80)
  end
end

-- ---------------------------------------------------------
-- Sul telefono la legenda non parla di tasti ma di gesti.
--   taps = lista di { gesto, azione } (es. { "SWIPE", "MOVE" }),
--          scelta dallo stato; se manca, resta solo "BACK", con
--          l'azione che aveva ESC (il tasto indietro di Android).
-- ---------------------------------------------------------
local function touchLegend(keys, taps)
  local list = {}
  for _, t in ipairs(taps or {}) do list[#list + 1] = t end
  for _, k in ipairs(keys) do
    -- ESC diventa il pulsante BACK (toccabile, fa come il gesto indietro)
    -- (nel launcher ESC chiude l'app: lì niente pulsante, basta il gesto)
    if k[1] == "ESC" and k[2] ~= "QUIT" then list[#list + 1] = { "BACK", k[2], back = true } end
  end
  return list
end

-- ---------------------------------------------------------
-- Il pulsante BACK sul telefono: scuro, più alto della legenda,
-- con freccia. Toccarlo è come il gesto "indietro" di Android.
-- Restituisce la larghezza (anche senza disegnare).
-- ---------------------------------------------------------
M.BACK_H = 32
local function backButton(action, x, y, draw)
  local label = "< BACK"
  if action == "BACK" then action = "" end   -- niente "BACK BACK" nei menu
  local wl = Fonts.width(Fonts.tiny, label)
  local wa = Fonts.width(Fonts.tiny, action)
  local w = 14 + wl + (wa > 0 and 10 + wa or 0) + 14
  if draw then
    local h = M.BACK_H
    love.graphics.setColor(M.C.ink)
    love.graphics.rectangle("fill", x, y, w, h, h / 2)
    M.text(label, x + 14, y + (h - 12) / 2, M.C.white, Fonts.tiny)
    M.text(action, x + 14 + wl + 10, y + (h - 12) / 2,
      Theme.classic and M.alpha(M.C.white, 0.75) or M.C.accent, Fonts.tiny)
    -- area di tocco più generosa del disegno
    M.backRect = { x = x - 8, y = y - 10, w = w + 16, h = h + 20 }
  end
  return w
end
M.backButtonWidth = function(action) return backButton(action, 0, 0, false) end

-- ---------------------------------------------------------
-- Riga di manopole in basso + legenda dei tasti a destra.
--   knobs = lista di { value, colorName, label, readout }
--   keys  = lista di { tasto, azione }
--   taps  = (facoltativa) la legenda per il touch, vedi sopra
-- ---------------------------------------------------------
function M.footer(knobs, keys, taps)
  if S.PHONE then
    -- senza fondo: via anche le zone da toccare della schermata di prima
    M.volumeRect, M.backRect = nil, nil
    if S.TABLE then return end      -- (questi stati hanno la loro via d'uscita)
    for _, k in ipairs(keys) do
      if k[1] == "ESC" and k[2] == "QUIT" then return end
    end
    phoneBack()
    return
  end
  if Platform.touch then keys = touchLegend(keys, taps) end
  if Screen.portrait then return M.footerTall(knobs, keys) end
  -- Le manopole stanno subito sotto il display allargato
  local fx, fy, fw, fh = Screen.field()
  local compact = S.COMPACT
  local cy = fy + fh + (compact and 28 or 42)
  M.volumeRect = nil
  local knobsEnd = fx
  for i, k in ipairs(knobs) do
    if compact then
      -- PC: manopola piccola, nome e valore accanto (non sotto)
      local cx = fx + 16 + (i - 1) * (Theme.classic and 78 or 92)
      M.encoder(cx, cy, 12, k[1], M.C[k[2]], k[3], k[4], true)
      if k[3] == "VOL" then M.volumeRect = { x = cx - 20, y = cy - 22, w = 80, h = 44 } end
      knobsEnd = cx + (Theme.classic and 40 or 76)
    else
      local cx = fx + 30 + (i - 1) * 96
      M.encoder(cx, cy, 22, k[1], M.C[k[2]], k[3], k[4])
      -- la manopola VOL si può anche toccare (vedi M.volumeTap)
      if k[3] == "VOL" then M.volumeRect = { x = cx - 40, y = cy - 32, w = 80, h = 72 } end
      knobsEnd = fx + 420 - 20
    end
  end

  -- Legenda: tasto in un riquadro + azione
  local x = fx + fw
  local y = compact and cy - 10 or cy - 20
  M.backRect = nil
  for i = #keys, 1, -1 do
    local key, action = keys[i][1], keys[i][2]
    if keys[i].back then
      x = x - backButton(action, 0, 0, false)
      backButton(action, x, y - (M.BACK_H - 20) / 2, true)
      x = x - 22
    else
      local wa = Fonts.width(Fonts.tiny, action)
      local wk = Fonts.width(Fonts.tiny, key) + 12
      x = x - wa
      M.text(action, x, y + 3, M.C.mid, Fonts.tiny)
      x = x - wk - 6
      love.graphics.setColor(M.C.white)
      love.graphics.rectangle("fill", x, y, wk, 20, 3)
      love.graphics.setColor(M.C.line)
      love.graphics.rectangle("line", x + 0.5, y + 0.5, wk - 1, 19, 3)
      M.text(key, x + 6, y + 3, M.C.ink, Fonts.tiny)
      x = x - 22
    end
    if x < knobsEnd + 20 then break end
  end
end

-- Un tasto della legenda: riquadro con il tasto + azione.
-- Restituisce la larghezza (anche senza disegnare, con draw = false).
local function legendItem(key, action, x, y, draw, back)
  if back then return backButton(action, x, y - (M.BACK_H - 20) / 2, draw) end
  local wk = Fonts.width(Fonts.tiny, key) + 12
  local wa = Fonts.width(Fonts.tiny, action)
  if draw then
    love.graphics.setColor(M.C.white)
    love.graphics.rectangle("fill", x, y, wk, 20, 3)
    love.graphics.setColor(M.C.line)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, wk - 1, 19, 3)
    M.text(key, x + 6, y + 3, M.C.ink, Fonts.tiny)
    M.text(action, x + wk + 6, y + 3, M.C.mid, Fonts.tiny)
  end
  return wk + 6 + wa
end

-- ---------------------------------------------------------
-- Il fondo in verticale: manopole distribuite su tutta la
-- larghezza, legenda centrata sotto (al massimo due righe).
-- ---------------------------------------------------------
function M.footerTall(knobs, keys)
  local fx, fy, fw, fh = Screen.field()
  local cy = fy + fh + 40
  M.volumeRect = nil
  M.backRect = nil
  local n = #knobs
  for i, k in ipairs(knobs) do
    local cx = fx + fw * (i - 0.5) / n
    M.encoder(cx, cy, 22, k[1], M.C[k[2]], k[3], k[4])
    if k[3] == "VOL" then M.volumeRect = { x = cx - 40, y = cy - 32, w = 80, h = 72 } end
  end

  -- Legenda: riempie una riga, poi va a capo (massimo due righe)
  local GAP = 16
  local lines, line, lw = {}, {}, 0
  for _, k in ipairs(keys) do
    local w = legendItem(k[1], k[2], 0, 0, false, k.back)
    if #line > 0 and lw + GAP + w > fw then
      lines[#lines + 1] = { items = line, w = lw }
      line, lw = {}, 0
    end
    line[#line + 1] = { k = k, w = w }
    lw = lw + (#line > 1 and GAP or 0) + w
  end
  if #line > 0 then lines[#lines + 1] = { items = line, w = lw } end

  local y = cy + 68
  for li = 1, math.min(2, #lines) do
    local l = lines[li]
    local x = fx + (fw - l.w) / 2
    for _, it in ipairs(l.items) do
      legendItem(it.k[1], it.k[2], x, y, true, it.k.back)
      x = x + it.w + GAP
    end
    y = y + 26
  end
end

-- ---------------------------------------------------------
-- Le frasi "come si continua", con i tasti o con il dito
-- ---------------------------------------------------------
function M.again(what)
  what = what or "NEW GAME"
  return Platform.touch and "TAP  " .. what .. "  ·  BACK  MENU" or "ENTER / TAP  " .. what .. "  ·  ESC  MENU"
end

function M.demoHelp()
  return Platform.touch and "THE COMPUTER IS PLAYING" or "THE COMPUTER IS PLAYING\nP PAUSE · ESC MENU"
end

-- ---------------------------------------------------------
-- Manopola del volume, uguale in tutte le schermate.
-- ---------------------------------------------------------
function M.volumeKnob()
  return { Sfx.volume / 10, "accent", "VOL", string.format("%02d", Sfx.volume) }
end

-- ---------------------------------------------------------
-- Regola del dito: "tocca per scegliere, tocca di nuovo per
-- confermare". Sul telefono un tocco su una voce NON selezionata la
-- seleziona soltanto (suono "move"); un tocco sulla voce già scelta
-- la conferma. Col mouse si conferma al primo clic, come sempre.
-- Restituisce true se il tocco ha solo selezionato.
-- ---------------------------------------------------------
function M.firstTap(istouch, index, selected)
  if istouch and index ~= selected then
    Sfx.play("move")
    return true
  end
  return false
end

-- ---------------------------------------------------------
-- Tocco (o clic) sulla manopola VOL: metà sinistra abbassa,
-- metà destra alza. Restituisce true se il tocco era lì.
-- (main.lua la chiama prima di passare il clic allo stato)
-- ---------------------------------------------------------
function M.backTap(x, y)
  local r = M.backRect
  return r and x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

function M.volumeTap(x, y)
  local r = M.volumeRect
  if not r or x < r.x or x > r.x + r.w or y < r.y or y > r.y + r.h then return false end
  Sfx.setVolume(Sfx.volume + (x < r.x + r.w / 2 and -1 or 1))
  Sfx.play("move")
  return true
end

-- ---------------------------------------------------------
-- Tasti del volume, gestiti uguali ovunque.
-- Restituisce true se il tasto è stato usato.
-- ---------------------------------------------------------
function M.volumeKey(key)
  if key == "-" or key == "kp-" then
    Sfx.setVolume(Sfx.volume - 1)
  elseif key == "=" or key == "+" or key == "kp+" then
    Sfx.setVolume(Sfx.volume + 1)
  else
    return false
  end
  Sfx.play("move")
  return true
end

return M
