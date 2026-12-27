-- =========================================================
-- tests/update – prova automatica di "CHECK FOR UPDATES"
-- 1) Le parti pure di core/update.lua: file VERSION, virgolette,
--    lettura delle risposte di git (aggiornato, offline, login...).
-- 2) Una prova vera con git, senza internet: crea in una cartella
--    temporanea una repo "GitHub" finta (bare) e una copia locale,
--    poi controlla (senza mai cambiare i file) usando il thread vero.
--    (Solo su Linux/macOS: servono git e una shell sh.)
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/update
package.path = "./game/?.lua;" .. package.path
local Update = require("core.update")

local ok = true
local function check(cond, msg)
  if not cond then ok = false; print("FAIL: " .. msg) end
end

-- ---------------------------------------------------------
-- 1) Parti pure
-- ---------------------------------------------------------
local function unit()
  -- un "sha" strano nel file VERSION non entra nei comandi della shell
  check(Update.safeRef("b922a19") == "b922a19" and Update.safeRef("HEAD") == "HEAD", "safeRef: sha e HEAD passano")
  check(Update.safeRef("x; rm -rf ~") == "HEAD" and Update.safeRef(nil) == "HEAD" and Update.safeRef("$(id)") == "HEAD", "safeRef: il resto diventa HEAD")
  check(Update.safeRepo([[C:\Games\omarcade]], "Windows") == [[C:\Games\omarcade]], "safeRepo: percorso normale")
  check(Update.safeRepo([[C:\a&calc\omarcade]], "Windows") == nil and Update.safeRepo("C:\\100%\\x", "Windows") == nil, "safeRepo: & e % su Windows no")
  check(Update.safeRepo("/home/me/a&b", "Linux") == "/home/me/a&b", "safeRepo: su Linux le virgolette bastano")
  for _, st in ipairs(Update.checkSteps({ os = "Linux", repo = "/tmp/r", ref = "abc; touch /tmp/x" })) do
    check(not st.cmd:find("touch", 1, true), "checkSteps non contiene il ref non valido")
  end
  local v = Update.parseVersionFile("sha=abc123\nrepo=/home/me/My Games/LUA\r\ninstaller=linux\n")
  check(v.sha == "abc123" and v.repo == "/home/me/My Games/LUA" and v.installer == "linux",
    "file VERSION letto male")

  check(Update.quote("/a b/it's", "Linux") == [['/a b/it'\''s']], "virgolette sh sbagliate")
  check(Update.quote([[C:\My Games\LUA]], "Windows") == [["C:\My Games\LUA"]], "virgolette Windows sbagliate")

  -- Telefono: niente git, si aggiorna installando un APK nuovo
  local apk = { os = "Android", installer = "apk", ref = "abc1234" }
  Update.check(apk)
  check(Update.status == "apk", "su Android il controllo deve dire 'apk', non usare git")
  check(Update.manualHint(apk):find("APK", 1, true), "su Android il suggerimento deve parlare dell'APK")
  Update.status, Update.info, Update.ctx = "idle", {}, nil

  local ctx = { os = "Linux", repo = "/r", ref = "HEAD" }
  local steps = Update.checkSteps(ctx)
  check(#steps == 5 and steps[3].id == "fetch", "passi del controllo sbagliati")
  check(steps[3].cmd:find("fetch --quiet --no-tags origin main", 1, true), "fetch senza origin main")
  check(steps[3].cmd:find("GIT_TERMINAL_PROMPT=0", 1, true), "git potrebbe chiedere la password")
  local inst = { os = "Linux", repo = "/r", ref = "abc", installer = "linux" }
  -- SICUREZZA: il gioco controlla soltanto. Nessun comando che cambia
  -- i file o esegue codice scaricato (pull, merge, reset, script...).
  check(Update.apply == nil and Update.applySteps == nil and Update.canApply == nil,
    "il gioco non deve più poter installare aggiornamenti da solo")
  for _, c in ipairs({ ctx, inst, { os = "Windows", repo = "C:/r", ref = "HEAD" },
      { os = "Linux", repo = "/p", ref = "HEAD", installer = "omarchy", plugin = "x" } }) do
    for _, st in ipairs(Update.checkSteps(c)) do
      for _, bad in ipairs({ " pull", " merge", " reset", " checkout", "install-linux", "omarchy", "bash " }) do
        check(not st.cmd:find(bad, 1, true), "comando vietato nel controllo: " .. bad .. " in " .. st.cmd)
      end
    end
  end

  local function ok_(out) return { ok = true, out = out } end
  local function ko(out) return { ok = false, out = out } end
  local base = { ["local"] = ok_("b922a19\n"), branch = ok_("main\n") }
  local function with(t)
    local r = {}
    for k, x in pairs(base) do r[k] = x end
    for k, x in pairs(t) do r[k] = x end
    return r
  end

  local s, info = Update.interpret("check", with({ fetch = ok_(""), behind = ok_("0\n"),
    latest = ok_("b922a19|2026-11-28|Merge\n") }), ctx)
  check(s == "uptodate", "0 commit nuovi = aggiornato (" .. s .. ")")

  s, info = Update.interpret("check", with({ fetch = ok_(""), behind = ok_("3\n"),
    latest = ok_("4f1c2d9|2026-11-28|Snake | new game\n") }), ctx)
  check(s == "available" and info.behind == 3, "3 commit nuovi = aggiornamento")
  check(info.latest == "4f1c2d9" and info.date == "2026-11-28" and info.subject == "Snake | new game",
    "ultimo commit letto male")
  info.branch = "feature"

  s = Update.interpret("check", with({ fetch = ok_(""), behind = ok_("?\n"),
    latest = ok_("b922a19|2026-11-28|x\n") }), ctx)
  check(s == "uptodate", "commit sconosciuto ma uguale all'ultimo = aggiornato")
  s = Update.interpret("check", with({ fetch = ok_(""), behind = ok_("?\n"),
    latest = ok_("1111111|2026-11-28|x\n") }), ctx)
  check(s == "available", "commit sconosciuto e diverso = aggiornamento")

  s = Update.interpret("check", with({ fetch = ko("fatal: unable to access 'https://github.com/x/': Could not resolve host: github.com\n") }), ctx)
  check(s == "offline", "senza rete = offline (" .. s .. ")")
  s = Update.interpret("check", with({ fetch = ko("") }), ctx)
  check(s == "offline", "timeout = offline")
  s = Update.interpret("check", with({ fetch = ko("fatal: could not read Username for 'https://github.com': terminal prompts disabled\n") }), ctx)
  check(s == "auth", "senza login = auth (" .. s .. ")")
  s = Update.interpret("check", { ["local"] = ko("sh: 1: git: not found\n") }, ctx)
  check(s == "nogit", "senza git = nogit")
  s = Update.interpret("check", { ["local"] = ko("fatal: not a git repository\n") }, ctx)
  check(s == "norepo", "non è una repo = norepo")

  check(Update.manualHint(inst):find("git pull", 1, true), "suggerimento per l'installato")

  -- Installato come plugin di Omarchy: la repo è la cartella del plugin
  local id = "io.github.fabiocuccaro.omarcade"
  check(Update.pluginId("/home/me/.config/omarchy/plugins/" .. id .. "/game/..") == id, "id del plugin da game/..")
  check(Update.pluginId("/home/me/.config/omarchy/plugins/" .. id) == id, "id del plugin dalla cartella")
  check(Update.pluginId("/home/me/LUA/game/..") == nil, "una repo normale non è un plugin")
  local plug = { os = "Linux", repo = "/p", ref = "HEAD", installer = "omarchy", plugin = id }
  check(Update.manualHint(plug):find("omarchy plugin update " .. id, 1, true), "suggerimento per il plugin")
  -- Il comando da copiare: solo il comando, e solo quando c'è
  check(Update.command(plug, "available", {}) == "omarchy plugin update " .. id, "comando del plugin")
  check(Update.command({ repo = "/r" }, "available", { branch = "main" }) == "git pull", "comando dalla repo")
  check(Update.command({ repo = "/r", installer = "linux" }, "available", {}) == "git pull --ff-only && tools/install-linux.sh", "comando dell'installato")
  check(Update.command(plug, "auth") == "gh auth login", "comando per il login")
  check(Update.command(plug, "uptodate", {}) == nil and Update.command({}, "available", {}) == nil
    and Update.command({ repo = "/r" }, "available", { branch = "prova" }) == nil
    and Update.command({ installer = "apk" }, "apk", {}) == nil, "nessun comando da copiare")
  check(Update.manualHint({}):find("GITHUB", 1, true), "suggerimento senza repo")
end

-- ---------------------------------------------------------
-- 2) Prova vera con git (in un thread, come nel gioco)
-- ---------------------------------------------------------
local function sh(cmd)
  local p = io.popen("(" .. cmd .. ") 2>&1")
  local out = p:read("*a"); p:close()
  return out
end

local ENV = "GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t "
local function commit(dir, name)
  sh("cd '" .. dir .. "' && echo " .. name .. " > " .. name .. ".txt && git add . && "
    .. ENV .. "git commit -q -m " .. name .. " && git push -q origin HEAD:main")
end

-- Aspetta (un frame alla volta) che il thread finisca
local function wait()
  local t = 0
  while Update.busy() do
    coroutine.yield()
    t = t + 1
    if t > 60 * 30 then check(false, "il thread non finisce"); return end
  end
end

local function integration()
  if love.system.getOS() == "Windows" or not sh("git --version"):find("git version") then
    print("SKIP: prova con git (serve git e sh)")
    return
  end
  local T = sh("mktemp -d"):gsub("%s+$", "")
  local origin, repo, other = T .. "/origin.git", T .. "/my repo", T .. "/other"
  sh("git init -q --bare -b main '" .. origin .. "' && git clone -q '" .. origin .. "' '" .. repo .. "'")
  commit(repo, "first")
  sh("git clone -q '" .. origin .. "' '" .. other .. "'")
  local fd = love.filesystem.newFileData(sh("cat game/core/update_thread.lua"), "update_thread.lua")
  Update.threadSource = fd

  local ctx = { os = love.system.getOS(), repo = repo, ref = "HEAD" }
  Update.check(ctx); check(Update.status == "checking", "il controllo non parte"); wait()
  check(Update.status == "uptodate", "copia appena clonata: aggiornata (" .. Update.status .. " "
    .. tostring(Update.info.message) .. ")")

  commit(other, "second")
  commit(other, "third")
  Update.check(ctx); wait()
  check(Update.status == "available" and Update.info.behind == 2, "2 commit nuovi (" .. Update.status .. ")")
  check(Update.info.subject == "third", "ultimo commit: third")
  -- il controllo non tocca i file: third.txt arriva solo col pull dell'utente
  check(sh("test -e '" .. repo .. "/third.txt' && echo YES || echo NO"):find("NO"), "il controllo ha cambiato i file!")
  sh("git -C '" .. repo .. "' pull -q --ff-only origin main")
  Update.check(ctx); wait()
  check(Update.status == "uptodate", "dopo il pull a mano: aggiornata")

  -- Su un altro ramo: si vede l'aggiornamento ma non si installa da soli
  sh("cd '" .. repo .. "' && git checkout -q -b feature")
  commit(other, "fourth")
  Update.check(ctx); wait()
  check(Update.status == "available", "su feature: si vede l'aggiornamento")
  sh("cd '" .. repo .. "' && git checkout -q main")

  -- Copia installata (file VERSION con lo sha): conta dallo sha, non da HEAD
  local sha = sh("git -C '" .. repo .. "' rev-parse HEAD~1"):gsub("%s+$", "")
  Update.check({ os = ctx.os, repo = repo, ref = sha, installer = "linux" }); wait()
  check(Update.status == "available" and Update.info.behind == 2, "installata: 2 indietro (" .. Update.status .. ")")

  -- Niente rete: indirizzo che non risponde
  sh("git -C '" .. repo .. "' remote set-url origin https://127.0.0.1:9/none.git")
  Update.check(ctx); wait()
  check(Update.status == "offline", "senza rete = offline (" .. Update.status .. " "
    .. tostring(Update.info.message) .. ")")

  -- Non è una repo
  Update.check({ os = ctx.os, repo = T, ref = "HEAD" }); wait()
  check(Update.status == "norepo", "cartella qualsiasi = norepo (" .. Update.status .. ")")

  sh("rm -rf '" .. T .. "'")
end

local job

-- Il thread legge al massimo MAX_OUT byte: un comando che stampa troppo
-- fallisce, con un'uscita corta. Gira davvero il thread, anche su Windows.
local function budget()
  local big = love.system.getOS() == "Windows"
    and [[powershell -NoProfile -Command "'x' * 200000"]]
    or "head -c 200000 /dev/zero | tr '\\0' x"
  local small = "echo hello"
  local ch = love.thread.newChannel()
  local th = love.thread.newThread(love.filesystem.newFileData(
    assert(io.open("game/core/update_thread.lua", "rb")):read("*a"), "update_thread.lua"))
  th:start(ch, small, big)
  local got, t0 = {}, love.timer.getTime()
  while love.timer.getTime() - t0 < 30 do
    local msg = ch:demand(1)
    if msg then
      if msg.done then break end
      got[msg.step] = msg
    end
  end
  check(got[1] and got[1].ok and got[1].out:find("hello"), "comando corto: ok")
  check(got[2] and not got[2].ok, "uscita oltre il tetto: deve fallire")
  check(got[2] and #got[2].out < 2048 and got[2].out:find("output too long", 1, true),
    "uscita oltre il tetto: deve restare corta")
end

function love.load()
  unit()
  budget()
  job = coroutine.create(integration)
end

function love.update()
  Update.poll()
  local alive, err = coroutine.resume(job)
  if not alive then check(false, tostring(err)) end
  if coroutine.status(job) == "dead" then
    print(ok and "UPDATE OK" or "UPDATE FAIL")
    love.event.quit(ok and 0 or 1)
  end
end
