# Catalogo dei plugin di Omarchy

[← Wiki](README.md)

**Stato: approvato e listato il 4/12/2026.** OmArcade è nel catalogo:
[la sua pagina su plugins.omarchy.org](https://plugins.omarchy.org/plugin.html?id=io.github.fabiocuccaro.omarcade)
(id `io.github.fabiocuccaro.omarcade`, categoria Other, tag *games*). I dettagli sono in
[Pubblicato](#pubblicato-4122026), in fondo.

Cosa serviva per pubblicare OmArcade su [plugins.omarchy.org](https://plugins.omarchy.org/)
(categoria/tag *games*). Ricerca del 28/11/2026. **Letto** = scritto nelle fonti;
**dedotto** = conclusione nostra, da verificare.

## Cos'è il catalogo

- **Letto.** È un "community registry" di plugin per la shell di Omarchy (Quattro, basata
  su Quickshell/QML). Il codice e il registro stanno in
  [omacom/omarchy-plugin-marketplace](https://github.com/omacom/omarchy-plugin-marketplace)
  (pubblica, MIT); il sito lo cura HANCORE.
- **Letto.** Un plugin si installa con `omarchy plugin add <url-git> --enable`: Omarchy fa
  `git clone` in `~/.config/omarchy/plugins/<id>/`, controlla `manifest.json`
  (`omarchy plugin validate`) e lo abilita. `omarchy plugin update <id>` fa `git fetch` +
  avanti veloce e rivalida; `omarchy plugin remove <id>` lo toglie.
  Fonte: `bin/omarchy-plugin-add`, `bin/omarchy-plugin-update`,
  `bin/omarchy-plugin-validate` nella repo [omacom/omarchy](https://github.com/omacom/omarchy)
  (ramo `quattro`).
- **Letto.** `omarchy plugin add` non esegue codice del plugin (lo dice anche il README di
  Monitor Manager, già nel catalogo).

## Requisiti per entrare

Fonti: [SUBMISSION.md](https://github.com/omacom/omarchy-plugin-marketplace/blob/main/SUBMISSION.md),
[publish.html](https://plugins.omarchy.org/publish.html),
[develop.html](https://plugins.omarchy.org/develop.html),
[SECURITY.md](https://github.com/omacom/omarchy-plugin-marketplace/blob/main/SECURITY.md).

| Requisito | Letto | OmArcade |
|-----------|-------|----------|
| Repo GitHub **pubblica**, un plugin per repo | sì | ✅ `FabioCuccaro/omarcade`, pubblica |
| `manifest.json` alla radice | sì | ✅ |
| Campi: `schemaVersion` (=1), `id`, `name`, `version`, `author`, `description`, `kinds`, `entryPoints` | sì | ✅ |
| `id` unico, fuori da `omarchy.*`, meglio `io.github.<utente>.<nome>` | sì | ✅ `io.github.fabiocuccaro.omarcade` |
| Un file QML per ogni `kind` (`bar-widget` → `entryPoints.barWidget`) | sì (validate) | ✅ `BarWidget.qml` |
| Niente link simbolici nella cartella | sì (validate) | ✅ (controllato da `tests/plugin/check.sh`) |
| README alla radice con installazione **e** rimozione | sì | ✅ |
| File di licenza alla radice | sì (nessuna licenza imposta; gli esempi usano MIT) | ✅ MIT, confermata |
| Dipendenze esterne documentate | sì | ✅ LÖVE 11.5 nel README, come passo manuale (`sudo pacman -S love`) |
| Anteprima `preview.png/jpg/webp/avif` alla radice (facoltativa, max 50 MB / 40 MP) | sì | ✅ `preview.png` 2576x1456, i quattro temi (vedi [L'anteprima](#lanteprima-quattro-temi-in-una-sola-immagine)) |
| Una categoria + da 1 a 3 tag | sì | ✅ categoria **Other**, tag **games** (nel registro) |

**Come si invia (letto).** Non con una PR: si apre una issue con il modulo
[Submit plugin](https://github.com/omacom/omarchy-plugin-marketplace/issues/new?template=submit-plugin.yml)
(URL della repo, categoria, tag), oppure `gh issue create` con il titolo `[Plugin]: ...` come
spiega SUBMISSION.md. Poi parte una validazione automatica e un "Automated Security
Baseline"; un maintainer deve mettere l'etichetta `approved-and-verified`. Per le versioni
nuove c'è il modulo "Plugin verification". È lo stesso percorso fatto per Monitor Manager
(nel registro: `io.github.fabiocuccaro.monitor-manager`, baseline `passed`).

## I giochi già nel catalogo

**Letto** (dal `registry.json` del catalogo): ci sono già giochi con tag `games`, tutti
plugin della barra (`bar-widget`), per esempio
[omarchy-my-tetris](https://github.com/Ycaro-Oleg/omarchy-my-tetris) (icona nella barra che
apre un gioco esterno in un terminale, baseline `passed`),
[omarchy-snake](https://github.com/Sebasgl23/omarchy-snake) (gioco tutto in QML) e
[Quattrolitaire](https://github.com/28allday/Quattrolitaire) (in QML, con un `install.sh`:
baseline `review-required` per la capacità `installer`, poi approvato).

**Dedotto.** Il catalogo è fatto per plugin QML della shell; un'app LÖVE non è un tipo di
plugin. Il modo accettato (come Tetris) è un plugin `bar-widget` che **lancia** il gioco:
per questo OmArcade ha `BarWidget.qml` (icona) + `bin/omarcade` (avvia `love game/`).

## Il controllo di sicurezza

**Letto** (SECURITY.md). Lo scanner guarda i file di codice (anche `.lua`, `.sh`, `.qml`, i
file senza estensione in `bin/`, e i file con `install`/`setup` nel nome; salta `docs/` e
`tests/`). Alcune cose sono "capacità" che chiedono una revisione a mano (non sono errori):
`installer` (file con install/setup nel nome), `privilege` (`sudo`/`pkexec`),
`package-manager` (es. `pacman -S`), `remote-build` (`git clone/fetch/pull` della propria
repo seguito da esecuzione).

**Dedotto, non provato.** OmArcade probabilmente uscirà `review-required`, non `passed`:
`tools/install-linux.sh` ha "install" nel nome, usa `sudo pacman -S love` (chiedendo
prima) e fa `git pull`; anche il "CHECK FOR UPDATES" del gioco usa `git fetch`. Non sono
errori bloccanti, ma servirà che un maintainer approvi a mano (come Quattrolitaire).
Non ho fatto girare lo scanner del catalogo sulla nostra repo. Se si vuole puntare a
`passed`, una strada è togliere `sudo pacman` dallo script (dire solo di installare
`love`) e valutare cosa fare dell'aggiornamento via git: decisione di Fabio.

**Confermato (4/12/2026).** La baseline non è mai uscita `passed`: ha segnalato le capacità
`privilege`, `package-manager`, `remote-build` e `installer`, e il maintainer ha approvato a
mano (verifica `maintainer-reviewed`), come per Quattrolitaire. Vedi [Pubblicato](#pubblicato-4122026).

## La submission (29/11/2026)

Issue [#16212](https://github.com/omacom/omarchy-plugin-marketplace/issues/16212). Il
controllo di sicurezza sul commit `340d0c4` ha dato **review-required** (non bloccante),
con un finding `remote-git-execution-unpinned`: `tools/build-android.sh` compilava
love-android preso con `--branch` e `tools/install-linux.sh --update` faceva `git pull`
dal remote della copia locale prima di rilanciarsi. Correzione: build-android fa il
checkout detached del commit esatto prima di compilare, e `--update` scarica sempre da
`https://github.com/FabioCuccaro/omarcade.git main`. Restano le capacità `remote-build`,
`privilege`, `package-manager`, `installer`, da far accettare al maintainer. Dopo ogni
correzione si modifica la issue esistente (non se ne apre un'altra) e il bot ricontrolla.

### Seconda review (1/12/2026, commit `edc742f`)

Il maintainer (HANCORE) ha segnalato un problema **high-severity supply-chain**: l'updater
del gioco faceva `git fetch` di `main` (che cambia) e poi, su Linux, eseguiva lo
`tools/install-linux.sh` appena scaricato (`git pull --ff-only ... main` + `exec bash`); dalla
repo faceva `git pull` e basta. Codice remoto eseguito senza commit fisso né hash
verificato. Ha chiesto di fissare e verificare il contenuto, **oppure** di togliere
l'esecuzione automatica e usare il flusso ufficiale `omarchy plugin update`. Ha anche notato
che LÖVE 11.5 va installato a mano.

Scelta: togliere ogni esecuzione automatica (la strada più semplice da verificare).

- `game/core/update.lua`: niente più `apply`/`applySteps`/`canApply`/`restart`. Restano solo
  i comandi del controllo (`rev-parse`, `fetch`, `rev-list`, `log`), che non cambiano i file
  e non eseguono codice scaricato. `tests/update` controlla che nessun comando del
  controllo contenga `pull`, `merge`, `reset`, `checkout`, `bash`, `omarchy` o lo script.
- `game/launcher/updates.lua`: niente pulsanti UPDATE e RESTART; con una versione nuova
  mostra il comando da scrivere (per il plugin: `omarchy plugin update <id>`).
- `tools/install-linux.sh --update` (e `omarcade --update`): stampa i passi, non fa più
  `git pull` né `exec` dello script nuovo.
- Android e Windows: già niente aggiornamento dal gioco (APK nuovo / download a mano).
- README e `docs/installazione.md`: LÖVE 11.5 come dipendenza manuale, con il comando.

Restano `sudo pacman -S love` (chiesto prima, solo se l'utente lancia lo script a mano) e
`tools/build-android.sh` (strumento di sviluppo, love-android fissato al commit `55feb38`).

## Verifica contro publish.html (2/12/2026, versione 0.3.0)

Controllo punto per punto della pagina [publish.html](https://plugins.omarchy.org/publish.html) (prompt per agenti, passi 03 e 04, tabella del manifest, baseline di sicurezza).

| Regola | OmArcade |
|--------|----------|
| `schemaVersion` 1, `id` namespaced fuori da `omarchy.*` | ✅ `io.github.fabiocuccaro.omarcade` |
| `name`, `version` (≤ 64 caratteri), `author`, `description`, `license` SPDX | ✅ `0.3.0`, `MIT` |
| `kinds` e un `entryPoints` relativo per ogni kind | ✅ `bar-widget` → `BarWidget.qml` |
| `barWidget` con `displayName`, `category`, `allowMultiple`, `defaultSection` valido | ✅ `defaultSection: "right"` (valori ammessi: left, centerBegin, center, centerEnd, tray, right) |
| README con installazione, uso, dipendenze, rimozione | ✅ sezioni Requirements, Install, Controls; rimozione con `omarchy plugin remove` e `omarcade --uninstall` |
| `LICENSE` alla radice, nessun link simbolico | ✅ (anche `tests/plugin/check.sh` in CI) |
| Anteprima alla radice | ✅ `preview.png` |
| Barre verticali e orizzontali | ✅ l'icona è un `BarIconButton`, che cambia da sola misure tra barra orizzontale e verticale |
| Barre trasparenti | ✅ l'icona è disegnata con `button.foreground`, cioè `bar.barForeground` della shell, non con colori fissi |
| Niente `curl`/`wget` in pipe a una shell | ✅ |
| Niente `cargo install --git` o git remoto eseguito senza commit fisso | ✅ l'updater fa solo `git fetch`; `tools/build-android.sh` fissa love-android al commit `55feb38` |
| Niente regole sudoers `NOPASSWD` con wildcard | ✅ nessuna regola sudoers |
| Niente file PID in `/tmp` per controlli con privilegi | ✅ nessun file in `/tmp` |
| `omarchy plugin validate` | ✅ passa (script `bin/omarchy-plugin-validate` del ramo `quattro`) |
| `qmllint` stretto | ✅ 0 avvisi con qmllint 6.12.1 e `--max-warnings 0` (dopo il ritocco di `BarWidget.qml`: `pragma ComponentBehavior: Bound`, `required property int index`, niente `parent.*` dentro il Repeater) |

Nota su qmllint: il comando della pagina (`qmllint -I "$OMARCHY_PATH/shell"`) non trova `import qs.Ui`, perché `qs` è il nome che Quickshell dà alla cartella `shell/`. Per una prova vera serve una cartella con un link `qs` → `$OMARCHY_PATH/shell`, come fa il test `qmllint-test.sh` di Omarchy:

```sh
d=$(mktemp -d) && ln -s "$OMARCHY_PATH/shell" "$d/qs"
/usr/lib/qt6/bin/qmllint -I "$d" --max-warnings 0 ~/.config/omarchy/plugins/io.github.fabiocuccaro.omarcade/BarWidget.qml
```

Capacità che la baseline segnala comunque (non errori, già spiegate al maintainer): `installer` e `package-manager`/`privilege` per `tools/install-linux.sh` (chiede prima di `sudo pacman -S --needed love`), `remote-build` per `tools/build-android.sh` (strumento di sviluppo, commit fisso).

## Cosa restava (azioni di Fabio)

Repo rinominata e pubblica, licenza MIT confermata, issue [#16212](https://github.com/omacom/omarchy-plugin-marketplace/issues/16212) aperta: fatto.

1. Prova su Omarchy reale: non serve più per la pubblicazione, ma va rifatta a
   ogni versione nuova: `omarchy plugin update io.github.fabiocuccaro.omarcade` (o `omarchy plugin add https://github.com/FabioCuccaro/omarcade.git --enable`), poi `omarchy plugin validate ~/.config/omarchy/plugins/io.github.fabiocuccaro.omarcade`, qmllint come sopra, `omarchy-shell shell rescanPlugins && omarchy plugin list --json`. Clic sull'icona in una barra orizzontale e in una verticale, con barra trasparente; UPDATES.
2. ~~Aggiornare il testo della issue #16212 e far ricontrollare l'ultimo commit di `main`~~:
   fatto, la issue è chiusa con l'approvazione (vedi sotto).

## Rinominare la repo (passo manuale)

1. GitHub → repo `LUA` → **Settings** → **General** → *Repository name*: `omarcade` → Rename.
   GitHub reindirizza il vecchio indirizzo (web, `git clone`, `git fetch`, `git pull`)
   finché non crei un'altra repo chiamata `LUA`.
2. Nella copia locale (es. `~/LUA`):

   ```sh
   git -C ~/LUA remote set-url origin https://github.com/FabioCuccaro/omarcade.git
   git -C ~/LUA remote -v
   ```

   (Non è obbligatorio grazie al redirect, ma è più pulito. Rinominare la cartella `~/LUA`
   non serve; se lo fai, rilancia `tools/install-linux.sh` dalla cartella nuova, perché il
   comando `omarcade` ricorda il percorso della repo.)
3. "CHECK FOR UPDATES" usa `git fetch origin main` con il remote della copia locale, quindi
   funziona con il vecchio nome (redirect) e con il nuovo. L'unico testo con l'indirizzo è
   `M.PAGE` in `game/core/update.lua` (mostrato solo per i `.love`/`.exe` senza repo), già
   impostato a `github.com/FabioCuccaro/omarcade`.

### Review del 3/12/2026 (commit `8250897`, Medium)

HANCORE: la build Android verificava il commit fissato di love-android ma poi poteva
compilare dai sottomoduli già presenti (anche ripristinati dalla cache di CI) senza
verificarli. Correzione: `tools/build-android.sh` riporta love-android al commit fissato
(`reset --hard` + `clean`), ricrea i sottomoduli ai commit registrati dal gitlink
(`submodule update --init --recursive --force` + `reset --hard` + `clean -ffdx`) e poi li
verifica (`submodule status` senza `+`/`-`/`U`, nessun file modificato o in più), di nuovo
subito prima di Gradle; se qualcosa non torna si ferma. In `.github/workflows/android.yml`
la cartella `build/love-android` non è più in cache (resta solo la cache di Gradle).

## Pubblicato (4/12/2026)

HANCORE ha rivisto la correzione Android sul commit `236fe27` e ha chiuso la issue
[#16212](https://github.com/omacom/omarchy-plugin-marketplace/issues/16212) il 4/12/2026 con
le etichette `listed`, `approved-and-verified`, `validated`, `security-review-required` e
`manual-setup`. Il bot ha scritto: *Published and verified OmArcade*, metodo di verifica
`maintainer-reviewed`, che *vale solo per lo snapshot esatto e non è un audit di sicurezza*.

**Letto** (voce di `FabioCuccaro/omarcade` nel `registry.json` e nel `catalog.json` del sito):

| Campo | Valore |
|-------|--------|
| Pagina | [plugins.omarchy.org/plugin.html?id=io.github.fabiocuccaro.omarcade](https://plugins.omarchy.org/plugin.html?id=io.github.fabiocuccaro.omarcade) (il link del bot, su `omarchyplugins.com`, rimanda qui) |
| Categoria, tag | Other, *games* |
| Snapshot verificato | commit `236fe27` del ramo `main`, versione `0.6.0` |
| Baseline automatica | `needs-fixes` con `remote-git-execution-unpinned` e le capacità `privilege`, `package-manager`, `remote-build`, `installer`; superata dalla revisione a mano del maintainer |
| Installazione | `manual`: la pagina mostra lo stato **Manual setup** e nessun comando da copiare, con la nota "segui le istruzioni di installazione della repo" (perché LÖVE va installato a mano) |

Quindi il README alla radice resta la guida per installare: prima LÖVE 11.5, poi
`omarchy plugin add https://github.com/FabioCuccaro/omarcade.git --enable`, che prende il
`main` attuale, non lo snapshot verificato.

**Nomi uguali.** Nel catalogo ci sono altri due plugin che si chiamano OmArcade
(`ridgetopai.omarcade` di RidgetopAi e `io.github.iampoul.omarcade` di iampoul): il nostro
si riconosce dall'id `io.github.fabiocuccaro.omarcade` e dall'autore.

**Versioni nuove.** Lo snapshot verificato resta `0.6.0` finché non si chiede una nuova
verifica con il modulo "Plugin verification" del catalogo (vedi sopra, *Come si invia*).

**Seguiti non bloccanti** chiesti dal maintainer nell'ultima review, tutti fatti dopo
l'approvazione (arrivano nel catalogo con la prossima verifica):

- **Low**, `game/assets/fonts/LICENSE-JetBrainsMono.txt`: i font JetBrains Mono 2.304 sono
  sotto SIL OFL 1.1, il file conteneva invece il testo Apache 2.0. Fatto: ora c'è il testo
  `OFL.txt` ufficiale della release 2.304.
- **Medium**, `game/core/update_thread.lua` e `game/core/migrate.lua`: un limite di byte per
  l'output dei comandi del controllo aggiornamenti e per i file copiati dalla migrazione.
  Fatto: l'output di ogni comando si legge a pezzi e oltre 64 KB il passo fallisce; la
  migrazione copia file fino a 4 MB l'uno e 16 MB in tutto (prima i più piccoli), gli altri
  restano nella cartella vecchia e lo dice il log.
- **Low**, `tools/install-linux.sh`: accettare solo i modi della finestra previsti prima di
  scriverli nel lanciatore generato. Fatto: passano solo `auto`, `--fullscreen` e
  `--windowed` (o niente); un valore diverso si ignora con un avviso.
- **Medium**, `tools/build.sh`: verificare `rcedit` (scaricato o in cache) con un hash fisso
  prima di eseguirlo. Fatto: la copia in `build/` si usa solo se il suo sha256 è quello di
  `rcedit-x64.exe` v2.0.0 fissato nello script; se no si scarica di nuovo e, se l'hash
  ancora non torna (o manca `sha256sum`), si fa l'exe senza icona.

## L'anteprima: quattro temi in una sola immagine

**Letto** (SUBMISSION.md): il catalogo accetta **una sola** immagine, `preview.*` alla
radice; non c'è una galleria. Per mostrare più temi, `preview.png` è quindi una griglia 2x2:
LIGHT (launcher), DARK (Invaders), PAPER (Chess Puzzles), TABLE (FreeCell).

**Dedotto.** Una `preview.png` nuova dovrebbe comparire nel catalogo solo dopo una nuova
verifica (modulo "Plugin verification", opzione *Verify and publish a newer upstream commit*),
perché la pagina resta legata allo snapshot verificato.

Per rifarla: scegli il tema in GRAPHICS > THEME, fai i quattro scatti e uniscili in una
griglia con 16 px di spazio (sfondo `#1C1C1C`).

```sh
love game --size 1280x720 --frames 90 --shot light.png   # la griglia dei giochi
love game --size 1280x720 --open invaders --demo --frames 700 --shot dark.png
love game --size 1280x720 --open chesspuzzles --screen play --frames 60 --shot paper.png
love game --size 1280x720 --open freecell --demo --frames 400 --shot table.png
```
