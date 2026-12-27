-- =========================================================
-- core/update.lua – "CHECK FOR UPDATES"
-- Scopo: dire se su GitHub (ramo main) c'è una versione più nuova
-- di quella che stai usando, e come aggiornare.
--
-- SICUREZZA: OmArcade CONTROLLA soltanto. Non installa mai niente da
-- solo: niente git pull, niente script scaricati, niente
-- "omarchy plugin update" lanciato dal gioco. L'unico comando di rete
-- è "git fetch", che scarica i commit nella cartella .git ma non
-- cambia i file del gioco e non esegue niente di quello che scarica.
-- Per aggiornare, la schermata UPDATES dice il comando da scrivere tu
-- in un terminale (per il plugin: il flusso ufficiale di Omarchy,
-- "omarchy plugin update <id>", che rivalida il plugin).
-- (Richiesto dalla review di sicurezza del catalogo di Omarchy.)
--
-- Come funziona, in breve:
--   * LÖVE non sa parlare HTTPS. Ma OmArcade viene sempre da una copia
--     della repo (git clone), e git sa già parlare con GitHub, anche
--     con la repo privata (usa le credenziali di gh / git).
--     Quindi chiediamo a git: "git fetch origin main" e poi
--     "quanti commit ha main che io non ho?".
--   * git può metterci qualche secondo (o non rispondere se sei
--     offline): lo facciamo girare in un THREAD (core/update_thread.lua),
--     così la finestra non si blocca. Qui leggiamo i risultati.
--   * Niente parte da solo: il controllo avviene solo quando premi
--     CHECK nella schermata UPDATES.
--
-- Da dove sappiamo quale versione stai usando?
--   * Installato con tools/install-linux.sh: lo script scrive il file
--     VERSION nella copia del gioco (sha del commit + percorso della repo).
--   * Avviato dalla repo (love game): la repo è la cartella sopra
--     game/, e la versione è il suo HEAD.
--   * Installato come plugin di Omarchy (omarchy plugin add): il plugin
--     è una copia git della repo, in ~/.config/omarchy/plugins/<id>/.
--     Si controlla come dalla repo; l'utente aggiorna con
--     "omarchy plugin update <id>", che poi rivalida il plugin.
--   * Altrimenti (es. omarcade.exe o .love scaricato): non c'è una repo,
--     mostriamo solo dove scaricare la versione nuova.
--
-- Le funzioni "pure" (comandi, lettura dei risultati) non toccano
-- LÖVE, così tests/update le prova una per una.
-- =========================================================

local M = {}

M.REMOTE = "origin"
M.BRANCH = "main"
-- La repo su GitHub. Se cambia nome GitHub fa il redirect, e il
-- controllo usa comunque il remote "origin" della copia locale.
M.PAGE   = "github.com/FabioCuccaro/omarcade"
-- L'id del plugin nel catalogo di Omarchy (manifest.json alla radice)
M.PLUGIN_ID = "io.github.fabiocuccaro.omarcade"

-- Stato attuale, letto dalla schermata UPDATES e dal launcher:
--   idle, checking, uptodate, available, offline, auth, nogit,
--   norepo, error, apk (telefono)
M.status = "idle"
M.info = {}       -- dettagli: localShort, latest, date, subject, behind, message, branch
M.ctx = nil       -- da dove arriviamo (vedi M.detect)

-- Il file del thread (i test lo cambiano: girano da un'altra cartella)
M.threadSource = "core/update_thread.lua"
local thread, channel, job, steps, results

-- ---------------------------------------------------------
-- Virgolette per la shell, così un percorso con spazi
-- ("Game Dev/LUA") resta un argomento solo.
-- ---------------------------------------------------------
function M.quote(s, os)
  if os == "Windows" then
    return '"' .. s:gsub('"', '') .. '"'
  end
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- "git -C <repo>" con le opzioni per non restare mai appeso:
-- niente richiesta di password nel terminale, ssh senza domande.
-- (prefix = qualcosa da mettere subito prima di "git", es. un timeout)
local function git(ctx, args, prefix)
  local q = M.quote(ctx.repo, ctx.os)
  if ctx.os == "Windows" then
    return "set GIT_TERMINAL_PROMPT=0&& git -C " .. q .. " " .. args
  end
  return "export GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND=\"${GIT_SSH_COMMAND:-ssh -o BatchMode=yes -o ConnectTimeout=10}\"; "
    .. (prefix or "") .. "git -C " .. q .. " " .. args
end

-- ---------------------------------------------------------
-- I comandi del controllo, in ordine. Ognuno ha un nome (id)
-- che M.interpret usa per leggere la sua uscita.
-- ---------------------------------------------------------
-- Un commit valido per git: solo cifre esadecimali (4-40), oppure HEAD.
-- Il valore arriva da un file (VERSION) e finisce in un comando della
-- shell: qualunque altra cosa diventa HEAD, così niente può "uscire".
function M.safeRef(ref)
  if type(ref) == "string" and (ref == "HEAD" or ref:match("^%x%x%x%x+$")) and #ref <= 40 then return ref end
  return "HEAD"
end

-- Il percorso della repo si può mettere in un comando? (Windows: no se
-- contiene caratteri speciali di cmd.exe). Restituisce il percorso o nil.
function M.safeRepo(repo, os)
  if repo and os == "Windows" and repo:find('[%%&|<>^!"]') then return nil end
  return repo
end

function M.checkSteps(ctx)
  local ref = M.safeRef(ctx.ref)
  local fetch = "-c http.lowSpeedLimit=1000 -c http.lowSpeedTime=15 fetch --quiet --no-tags "
    .. M.REMOTE .. " " .. M.BRANCH
  -- se c'è il comando timeout (Linux), al massimo 40 secondi
  local fetchCmd = ctx.os == "Windows" and git(ctx, fetch)
    or "T=$(command -v timeout >/dev/null 2>&1 && echo 'timeout 40'); " .. git(ctx, fetch, "$T ")
  local fmt = ctx.os == "Windows" and '"--format=%h|%cs|%s"' or "'--format=%h|%cs|%s'"
  return {
    { id = "local",  cmd = git(ctx, "rev-parse --short=7 " .. ref) },
    { id = "branch", cmd = git(ctx, "rev-parse --abbrev-ref HEAD") },
    { id = "fetch",  cmd = fetchCmd },
    -- se il commit locale non esiste più (repo riscritta) stampa "?"
    { id = "behind", cmd = git(ctx, "rev-list --count " .. ref .. "..FETCH_HEAD") .. " || echo ?" },
    { id = "latest", cmd = git(ctx, "log -1 " .. fmt .. " FETCH_HEAD") },
  }
end

-- Cosa scrivere per aggiornare a mano
function M.manualHint(ctx)
  if ctx and ctx.installer == "apk" then return "INSTALL THE NEW APK OVER THIS ONE (SEE docs/android.md)" end
  if not ctx or not ctx.repo then return "DOWNLOAD IT FROM " .. M.PAGE:upper() end
  if ctx.installer == "linux" then return "IN THE REPO: git pull, THEN tools/install-linux.sh" end
  if ctx.installer == "omarchy" then return "RUN IN A TERMINAL: omarchy plugin update " .. (ctx.plugin or M.PLUGIN_ID) end
  return "RUN IN THE REPO: git pull"
end

-- Il comando da incollare in un terminale, da solo (senza la frase
-- intorno). nil se non c'è: telefono, .exe scaricato, repo su un altro
-- ramo. Il gioco lo copia negli appunti, non lo lancia mai.
function M.command(ctx, status, info)
  if status == "auth" then return "gh auth login" end
  if status ~= "available" or not ctx or not ctx.repo or ctx.installer == "apk" then return nil end
  if info and info.branch and info.branch ~= M.BRANCH then return nil end
  if ctx.installer == "omarchy" then return "omarchy plugin update " .. (ctx.plugin or M.PLUGIN_ID) end
  if ctx.installer == "linux" then return "git pull --ff-only && tools/install-linux.sh" end
  return "git pull"
end

-- ---------------------------------------------------------
-- Il file VERSION (scritto da tools/install-linux.sh):
--   sha=<commit>
--   repo=<cartella della repo>
--   installer=linux
-- ---------------------------------------------------------
function M.parseVersionFile(text)
  local t = {}
  for line in (text or ""):gmatch("[^\r\n]+") do
    local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
    if k then t[k] = v end
  end
  return t
end

-- ---------------------------------------------------------
-- La repo è un plugin installato da Omarchy? Restituisce il suo id.
-- (~/.config/omarchy/plugins/<id>/game -> <id>)
function M.pluginId(repo)
  local path = (repo or ""):gsub("\\", "/"):gsub("/+$", ""):gsub("/%.%.$", "")
  return path:match("/omarchy/plugins/([%w._-]+)/game$") or path:match("/omarchy/plugins/([%w._-]+)$")
end

-- Da dove gira OmArcade? Restituisce il "contesto":
--   { os, repo, ref, installer, plugin }   (repo = nil se non c'è)
-- ---------------------------------------------------------
function M.detect()
  local ctx = { os = love.system.getOS() }
  -- Telefono: niente git e niente terminale. La versione nuova è un
  -- APK nuovo da installare sopra (docs/android.md). Il file BUILD lo
  -- scrive tools/build-android.sh dentro l'APK: sha=..., date=...
  if ctx.os == "Android" or ctx.os == "iOS" then
    ctx.installer = "apk"
    local build = love.filesystem.getInfo("BUILD") and love.filesystem.read("BUILD")
    if build then
      local v = M.parseVersionFile(build)
      ctx.ref, ctx.built = v.sha, v.date
    end
    return ctx
  end
  local version = love.filesystem.getInfo("VERSION") and love.filesystem.read("VERSION")
  if version then
    local v = M.parseVersionFile(version)
    ctx.repo, ctx.ref, ctx.installer = v.repo, v.sha, v.installer
  elseif not love.filesystem.isFused() then
    local source = love.filesystem.getSource()
    -- love game (cartella): la repo è la cartella sopra. Con un
    -- file .love, git dirà che non è una repo: va bene lo stesso.
    if source and source ~= "" and not source:match("%.love$") then
      ctx.repo = source:gsub("[/\\]+$", "") .. "/.."
      ctx.ref = "HEAD"
      ctx.plugin = M.pluginId(ctx.repo)
      if ctx.plugin then ctx.installer = "omarchy" end
    end
  end
  if ctx.repo == "" then ctx.repo = nil end
  -- Windows: cmd.exe non ha virgolette sicure per % & | < > ^ !; con
  -- questi caratteri nel percorso niente controllo (resta il link al sito)
  ctx.repo = M.safeRepo(ctx.repo, ctx.os)
  return ctx
end

-- ---------------------------------------------------------
-- Riconosce gli errori di git più comuni
-- ---------------------------------------------------------
local NET = { "could not resolve", "unable to access", "timed out", "network is unreachable",
  "failed to connect", "could not read from remote", "connection refused", "connection reset",
  "temporary failure", "no route to host", "ssl", "proxy" }
local AUTH = { "authentication failed", "could not read username", "permission denied",
  "terminal prompts disabled", "repository not found", "403" }

local function has(text, list)
  text = (text or ""):lower()
  for _, w in ipairs(list) do
    if text:find(w, 1, true) then return true end
  end
  return false
end

local function firstLine(text)
  for line in (text or ""):gmatch("[^\r\n]+") do
    line = line:gsub("^%s+", ""):gsub("%s+$", "")
    if line ~= "" then return line end
  end
  return ""
end

-- ---------------------------------------------------------
-- Dalle uscite dei comandi allo stato. results = { [id] = { ok, out } }
-- (gli id che mancano = comando non eseguito perché uno prima è fallito)
-- Restituisce status, info.
-- ---------------------------------------------------------
function M.interpret(kind, results, ctx)
  local info = {}
  local function get(id) return results[id] end

  -- kind == "check"
  local r = get("local")
  if not r or not r.ok then
    local out = (r and r.out or ""):lower()
    if out:find("not found", 1, true) or out:find("not recognized", 1, true) then
      return "nogit", info
    end
    return "norepo", info
  end
  info.localShort = firstLine(r.out)

  r = get("branch")
  if r and r.ok then info.branch = firstLine(r.out) end

  r = get("fetch")
  if not r or not r.ok then
    local out = r and r.out or ""
    info.message = firstLine(out)
    if has(out, AUTH) then return "auth", info end
    -- uscita vuota = timeout, oppure un errore di rete
    if out:match("^%s*$") or has(out, NET) then return "offline", info end
    return "error", info
  end

  r = get("behind")
  info.behind = r and tonumber(firstLine(r.out)) or nil

  r = get("latest")
  if r and r.ok then
    local h, d, s = firstLine(r.out):match("^([^|]*)|([^|]*)|(.*)$")
    info.latest, info.date, info.subject = h, d, s
  end

  if info.behind == 0 then return "uptodate", info end
  -- behind sconosciuto ("?"): il nostro commit non è su main. Se è
  -- proprio l'ultimo di main siamo a posto, altrimenti c'è altro.
  if info.behind == nil and info.latest and info.latest == info.localShort then
    return "uptodate", info
  end
  return "available", info
end

-- ---------------------------------------------------------
-- Parte del motore: thread e canale
-- ---------------------------------------------------------
local function start(kind, list)
  channel = love.thread.newChannel()
  job, steps, results = kind, list, {}
  thread = love.thread.newThread(M.threadSource)
  local args = { channel }
  for _, s in ipairs(list) do
    args[#args + 1] = s.cmd
  end
  thread:start(unpack(args))
end

function M.busy()
  return M.status == "checking"
end

-- Avvia il controllo (non blocca: il risultato arriva in M.poll)
function M.check(ctx)
  if M.busy() then return end
  M.ctx = ctx or M.ctx or M.detect()
  if M.ctx.installer == "apk" then
    M.status, M.info = "apk", {}
    return
  end
  if not M.ctx.repo then
    M.status, M.info = "norepo", {}
    return
  end
  M.status, M.info = "checking", {}
  start("check", M.checkSteps(M.ctx))
end

-- Da chiamare in update(): legge i messaggi del thread
function M.poll()
  if not channel then return end
  while true do
    local msg = channel:pop()
    if not msg then break end
    if msg.done then
      local status, info = M.interpret(job, results, M.ctx)
      M.status, M.info = status, info
      print(string.format("Update: %s %s", status, info.message or ""))
      channel, thread = nil, nil
      return
    end
    local step = steps[msg.step]
    if step then results[step.id] = { ok = msg.ok, out = msg.out } end
  end
  -- Il thread è andato in errore (non dovrebbe): lo diciamo
  local err = thread and thread:getError()
  if err then
    M.status, M.info = "error", { message = err }
    channel, thread = nil, nil
  end
end

-- Solo per screenshot e prove: finge uno stato senza usare la rete
function M.demo(status)
  M.ctx = { os = "Linux", repo = "/home/you/LUA", ref = "b922a19", installer = "linux" }
  M.status = status or "idle"
  M.info = { localShort = "b922a19", branch = "main" }
  if status == "plugin" then
    M.ctx = { os = "Linux", repo = "/home/you/.config/omarchy/plugins/" .. M.PLUGIN_ID, ref = "HEAD",
      installer = "omarchy", plugin = M.PLUGIN_ID }
    status = "available"
    M.status = status
  end
  if status == "apk" then
    M.ctx = { os = "Android", installer = "apk", ref = "b922a19", built = "2026-11-28" }
    M.info = {}
  end
  if status == "available" then
    M.info.latest, M.info.date, M.info.subject, M.info.behind = "4f1c2d9", "2026-11-28", "Snake", 3
  elseif status == "uptodate" then
    M.info.latest, M.info.date, M.info.subject, M.info.behind = "b922a19", "2026-11-28", "Merge pull request #14", 0
  elseif status == "error" then
    M.info.message = "fatal: unable to read FETCH_HEAD"
  end
end

return M
