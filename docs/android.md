# Android

[← Wiki](README.md)

OmArcade gira anche sul telefono, come **APK per uso personale**: lo scarichi da GitHub
(o lo compili sul tuo PC) e lo installi a mano. Niente Play Store per ora.

| | |
|---|---|
| Nome dell'app | **OmArcade** (e **OmArcade dev** per le prove, vedi sotto) |
| Id del pacchetto | `io.github.fabiocuccaro.omarcade` (lo stesso dominio del plugin di Omarchy) |
| Motore | [love-android](https://github.com/love2d/love-android) 11.5a = LÖVE 11.5 |
| Android minimo | 4.1 (in pratica: qualunque telefono degli ultimi 10 anni) |
| Orientamento | gira in tutti i versi (rispetta il blocco rotazione del telefono); in verticale: tutto (launcher, giochi, UPDATES, GRAPHICS); GRAPHICS > ORIENTATION lo blocca |
| Salvataggi | nella cartella privata dell'app: restano quando aggiorni, spariscono se disinstalli |

## Scaricare l'APK da GitHub

1. Sulla repo apri **Actions → Android APK**. Gira da solo a ogni modifica del gioco su `main`
   e su ogni pull request che tocca il gioco (la repo è pubblica, quindi i minuti di Actions
   sono gratis); per farlo partire a mano: **Run workflow**. Per provare l'APK di una PR:
   nella PR apri il check **Android APK**, poi *Summary* → **Artifacts**.
   Le PR che arrivano da un **fork** non vedono i secret: creano solo **OmArcade dev**, mai
   l'APK firmato con la tua chiave.
2. Apri l'ultimo run verde e scendi fino ad **Artifacts**: scarica `omarcade-android-release`
   (o `-dev`). È uno zip: dentro c'è l'APK.
3. Porta l'APK sul telefono (cavo, cloud, mail a te stesso...), oppure apri la pagina del run
   direttamente dal telefono, con GitHub già collegato nel browser.

Gli artifact restano 30 giorni. La repo è pubblica: chiunque abbia un account GitHub può
scaricare l'APK dalla pagina del run (la chiave invece resta nei secret, non si vede).

## Installarlo sul telefono

1. Apri il file APK dal telefono (app **File** o la notifica del download).
2. La prima volta Android dice che l'app (browser o File) **non può installare app sconosciute**:
   tocca **Impostazioni** e attiva **Consenti da questa fonte**, poi torna indietro.
   (A mano: Impostazioni → App → Accesso speciale → *Installa app sconosciute*.)
3. **Installa**. Se compare Play Protect ("app sconosciuta"), scegli **Installa comunque**:
   è normale per un APK che non viene dal Play Store.
4. L'icona di OmArcade è nel cassetto delle app.

**Aggiornare**: installa l'APK nuovo sopra quello vecchio, con lo stesso procedimento. Record e
impostazioni restano. Funziona solo se i due APK sono firmati con **la stessa chiave** (vedi
sotto): se Android dice *"app non installata"* o *"in conflitto"*, la chiave è cambiata.
Succede con gli APK **dev** (chiave di debug che cambia): passa alla chiave fissa, vedi
[Passare alla chiave fissa](#passare-alla-chiave-fissa-unultima-disinstallazione).

Nel gioco, **UPDATES** sul telefono non usa git: dice solo quale versione hai (commit e data
della build) e ricorda di installare l'APK nuovo.

## La chiave per firmare (una volta sola)

Android installa solo APK firmati, e aggiorna un'app solo con un APK firmato **dalla stessa
chiave** e con un *versionCode* uguale o più alto. Se l'aggiornamento fallisce e devi
disinstallare, quasi sempre è la chiave: per questo serve **una** chiave tua, la stessa su
GitHub e sul PC. È un file tuo: **non va mai nella repo** (che è pubblica); GitHub la tiene
nei *secret*, che nessuno vede.

Sul PC, dalla cartella della repo (serve un JDK, per esempio `sudo pacman -S jdk17-openjdk`):

```bash
tools/android-key.sh
```

Lo script, una volta sola:

1. crea la chiave in `~/.config/omarcade/android/omarcade.jks` con una password lunga a caso,
   salvata accanto in `key.env` (leggibili solo da te). Se la chiave c'è già non la rifà;
2. se `gh` è installato e collegato (`gh auth login`), carica da solo i 4 secret sulla repo.
   Altrimenti stampa i valori da incollare in **Settings → Secrets and variables → Actions →
   New repository secret**:

   | Nome | Valore |
   |------|--------|
   | `ANDROID_KEYSTORE_BASE64` | la chiave in base64 (lo script la scrive in un file `.txt`, da cancellare dopo) |
   | `ANDROID_KEYSTORE_PASSWORD` | la password |
   | `ANDROID_KEY_ALIAS` | `omarcade` |
   | `ANDROID_KEY_PASSWORD` | la stessa password |

3. **Fai una copia** della cartella `~/.config/omarcade/android/` (gestore di password,
   chiavetta): se la perdi, il prossimo APK non si installa sopra il vecchio. Per il Play Store,
   un giorno, servirà proprio questa.

Poi **Actions → Android APK → Run workflow**: l'artifact ora si chiama
`omarcade-android-release` e contiene `omarcade-<versione>-<commit>.apk`. Da qui in poi ogni
build (main, PR della repo, PC) ha la stessa firma.

Il *versionCode* è il numero di minuti dal 2024 alla data del commit: cresce sempre, ed è lo
stesso per lo stesso commit su GitHub e sul PC. Quindi un APK più nuovo va sempre sopra; uno
**più vecchio** (per esempio l'APK di una PR aperta prima dell'ultimo merge, dopo aver messo
quello di main) Android lo rifiuta: prendi quello più recente.

Senza secret il workflow funziona lo stesso, ma crea **OmArcade dev**: un'app separata
(id `...omarcade.dev`), firmata con una chiave di debug che GitHub tiene in cache. Non è
stabile: la cache scade (7 giorni senza build), una PR può averne una sua, e l'APK dev fatto
sul PC ha un'altra chiave ancora. Va bene solo per provare.

### Passare alla chiave fissa: un'ultima disinstallazione

L'app che hai adesso (**OmArcade dev**) è firmata con una chiave di debug: nessun APK nuovo
può "adottarla". Il passaggio si fa una volta sola:

1. crea la chiave e i secret (sopra), lancia il workflow, scarica `omarcade-android-release`;
2. installa **OmArcade** (senza "dev"): è un'app diversa, convive con la vecchia;
3. quando ti va bene, disinstalla **OmArcade dev**. I suoi record e le impostazioni (tema,
   orientamento, volume) stanno nella cartella privata di quell'app e **si perdono**: Android
   non lascia copiarli in un'altra app senza root. Annota i record che ti interessano.

Da lì in poi: aggiorni sempre sopra, e record e impostazioni restano.

## Compilarlo sul PC con Android Studio

Utile per provare subito, col telefono attaccato al cavo o nell'emulatore.

Una volta sola, in Android Studio: **Settings → Languages & Frameworks → Android SDK**

- scheda *SDK Platforms*: **Android 14 (API 34)**;
- scheda *SDK Tools*, con *Show Package Details*: **NDK (Side by side) 25.2.9519653**,
  **Android SDK Build-Tools 34**, **Android SDK Platform-Tools**.

E serve **Java 17**: love-android usa Gradle 8.1, che con Java 20 o più si rompe subito
(*Unsupported class file major version*). Il Java dentro Android Studio (`jbr`) oggi è più
nuovo, quindi non va bene. Su Omarchy:

```bash
sudo pacman -S jdk17-openjdk     # finisce in /usr/lib/jvm/java-17-openjdk
```

Non serve cambiarlo come Java di sistema (`archlinux-java`): lo script lo trova e lo usa solo
per la build.

Poi dalla cartella della repo:

```bash
tools/build-android.sh                # con la chiave di tools/android-key.sh: build/omarcade-<versione>-<commit>.apk
                                      # senza chiave: build/omarcade-dev.apk
tools/build-android.sh --install      # ... e lo installa sul telefono collegato (adb)
```

La prima volta scarica love-android (~300 MB, in `build/love-android`) e compila LÖVE in C++:
ci vogliono una decina di minuti; dopo è molto più veloce. Lo script trova da solo l'SDK
(`~/Android/Sdk`) e il Java 17; se non li trova:
`ANDROID_HOME=~/Android/Sdk JAVA_HOME=/usr/lib/jvm/java-17-openjdk tools/build-android.sh`.

Per `--install` sul telefono: Impostazioni → Info sul telefono → tocca 7 volte *Numero build*
(sblocca le Opzioni sviluppatore) → Opzioni sviluppatore → **Debug USB**. Attacca il cavo e
accetta la richiesta sul telefono. Con l'**emulatore** (Android Studio → Device Manager →
un telefono con API 34) basta avviarlo prima: adb lo vede come un telefono.

Se hai fatto `tools/android-key.sh`, lo script trova la chiave da solo e crea **OmArcade**
con la stessa firma degli APK di GitHub: puoi installare uno sopra l'altro, nei due sensi.
`tools/build-android.sh dev` forza l'APK **dev**: un'app separata da quella "vera" (puoi averle
tutte e due sul telefono, con record separati), firmata con la chiave di debug di questo PC.

## Come si gioca col dito

Su Android un tocco arriva al gioco anche come clic del mouse, quindi tutto quello che si fa
col mouse si fa col dito. In più:

Due regole valgono ovunque, per non far partire niente per sbaglio:

- **tocca per scegliere, tocca di nuovo per confermare**: nel launcher e nei menu il primo tocco
  seleziona la cartuccia o la riga (si illumina d'arancio), il secondo la apre. Col mouse basta
  un clic, come prima;
- **indietro a metà partita non butta via la partita**: nei giochi con la pausa (Pong, Snake,
  Quatris, Checkers, Connect 4, Simon, Reversi, Breakout, Solitaire, Flap, Codebreaker, Chess Puzzles) il primo *indietro* mette in pausa, il secondo torna al menu
  (in pausa c'è anche la pillola **MENU** in alto);
  negli altri (Tic Tac Toe, Minesweeper, 2048) compare *BACK AGAIN TO LEAVE* e serve un
  secondo *indietro* entro 2 secondi.

| Dove | Gesto |
|------|-------|
| Ovunque | **Indietro** di Android = `Esc`: partita → menu → categoria → categorie → esci |
| Ovunque | Tocca la manopola **VOL**: metà sinistra abbassa, destra alza |
| Launcher | Tocca una categoria o un gioco per sceglierlo, di nuovo per aprirlo; trascina per cambiare pagina; **< BACK** in basso torna alle categorie |
| Menu | Tocca una riga per sceglierla, di nuovo per confermare; Tic Tac Toe, Checkers, Connect 4 e Reversi: tocca le pillole del livello; Simon e Breakout quelle della velocità |
| Pong | Trascina: la racchetta segue il dito. In 2P ognuno usa la sua metà dello schermo (due dita insieme). **PAUSE** in alto |
| Tic Tac Toe | Tocca la casella |
| Minesweeper | Tocco = apri, **tocco lungo** = bandierina (la casella si riempie d'arancio, poi vibra) |
| 2048 | Swipe nelle quattro direzioni; **UNDO** in alto |
| Snake | Swipe per girare (anche più svolte senza staccare il dito); **PAUSE** in alto |
| Quatris | Trascina = sposta, tocco = ruota, colpo verso il basso = cade, riquadro HOLD; **PAUSE** in alto |
| Connect 4 | Tocca la colonna; **PAUSE** in alto |
| Simon | Tocca i pad; **PAUSE** in alto. In FREE: tocco al centro = PLAY / STOP, pillola **CLEAR** |
| Checkers | Tocca la pedina, poi il puntino; tocca altrove per annullare; **PAUSE** in alto |
| Chess | Tocca il pezzo e poi un puntino, oppure trascinalo; pulsanti **UNDO**, **VIEW**, **DRAW**, **RESIGN** (gli ultimi due chiedono un secondo tocco). La vista **TURN** gira la scacchiera a ogni mossa, **FACING** capovolge i pezzi del Nero per chi sta di fronte |
| Reversi | Tocca un puntino: vedi il disco e quelli che girerebbe; tocca di nuovo per metterlo; **PAUSE** in alto |
| Mill | Tocca un punto per posare; tocca una tua pedina e poi il punto acceso per muoverla; dopo un mulino tocca la pedina con l'anello arancio da togliere; **PAUSE** in alto |
| Breakout | Trascina (anche sotto il campo): la racchetta segue il dito; alza il dito per lanciare la palla; **PAUSE** in alto |
| Flap | Tocca ovunque nel display per battere le ali; **PAUSE** in alto |
| Codebreaker | Tocca i tasti 1-6 sotto la griglia, **DEL** e **OK**; tocca un posto della riga per sceglierlo (di nuovo per svuotarlo) |
| Chess Puzzles | Tocca un tuo pezzo (si solleva, compaiono i puntini), poi la casella; **HINT**, **SOLUTION**, **RETRY**, **NEXT** a destra (in verticale sotto la scacchiera) |
| Solitaire | Solo in orizzontale (il telefono si gira di lato da solo). Trascina le carte, oppure tocca la carta e poi la pila; **doppio tocco** = la manda nel posto migliore, **tocco lungo** = in fondazione (la carta si riempie d'arancio, poi vibra); tocco sul mazzo = pesca; **UNDO**, **HINT** e **PAUSE** in alto. Senza mosse: tocca il riquadro *NO MORE MOVES* per una nuova mano |
| Fine partita | Un tocco = nuova partita |

Sul telefono (o appena tocchi uno schermo touch del PC) la legenda in basso a destra mostra i
gesti al posto dei tasti.

## Come è fatto

- `game/core/platform.lua` sa se siamo su un telefono (`Platform.mobile`) e se si gioca col
  dito (`Platform.touch`).
- `game/conf.lua`: sul telefono schermo intero e finestra "ridimensionabile", che per SDL
  vuol dire "può girare" (`fullUser`: segue il telefono, ma rispetta il blocco rotazione).
  `tools/build-android.sh` mette lo stesso orientamento nel manifest.
- **Verticale**: se lo schermo è più alto che largo, le schermate che hanno il disegno
  verticale (campo `portrait = true` nello stato) usano una tela 540x960
  (`core/layout.lua`); le altre restano sulla tela 960x540, rimpicciolita. Girando il
  telefono a metà partita arriva `love.resize` e la tela cambia forma senza perdere nulla.
  Per ora hanno il verticale il launcher (una colonna, le pagine scorrono in su) e Quatris
  (menu, partita e la pausa comune RESUME / RESTART / MENU di `core/pause.lua`), poi
  Tic Tac Toe, 2048, Dama, Connect 4, Simon, Reversi e Breakout: `core/arrange.lua` mette la griglia in alto e le
  colonne sotto, e i menu si spostano come un blocco (`Arrange.pushFrame`). Snake e
  Minesweeper EXPERT hanno il campo più largo che alto: in verticale si **disegna girato**
  (Snake 20x30, EXPERT 16x30) e si girano anche frecce e swipe; logica e record restano
  gli stessi, quindi si può ruotare il telefono a metà partita. Anche Pong si **gira**: la
  fisica resta "da sinistra a destra", il disegno è ruotato (P1 in basso, CPU o P2 in alto);
  in 2P col telefono sul tavolo ognuno usa la sua metà. Il campo prende tutto il display alto,
  e se giri il telefono a metà scambio palla e racchette restano allo stesso punto.
  UPDATES e GRAPHICS in verticale usano tutta la larghezza: righe alte da toccare, valore a
  destra, spiegazione della riga scelta sotto la lista. GRAPHICS ha la riga **ORIENTATION**
  (solo col dito): AUTO segue il telefono, PORTRAIT e LANDSCAPE lo bloccano in quel verso
  cambiando la finestra da "ridimensionabile" a fissa (`core/display.lua`); LANDSCAPE non usa
  mai la tela verticale. **Provato su un telefono Android vero: funziona.**
- **Solo orizzontale**: Solitaire non ha un disegno verticale. I suoi stati hanno il campo
  `landscape = true`: a ogni cambio di schermata `main.lua` chiama
  `Display.applyOrientation("landscape")`, che blocca il telefono in orizzontale come fa
  LANDSCAPE; tornando al launcher torna la scelta di GRAPHICS > ORIENTATION. Sul PC non cambia nulla.
  **Provato su un telefono Android vero: funziona.**
- **Interfaccia grande** (0.16.0): sul telefono la tela ha forme sue (`phone`, `table`, `tallphone` in
  `core/layout.lua`), senza fondo: niente manopole né legenda, pillole alte 34, BACK nella barra in alto,
  volume in GRAPHICS e PAUSE > OPTIONS. In orizzontale tutto si vede un quarto più grande. I menu
  sono pulsanti grandi (`core/phonemenu.lua`) e nel launcher basta un tocco. In orizzontale Words e
  Codebreaker hanno i tasti grandi a destra. Sul PC (`Platform.mobile` falso) non cambia nulla.
- **Tutto lo schermo alle carte**: le partite di Solitaire e FreeCell hanno `table = true`. Sul
  telefono la tela prende la forma `table` (`core/layout.lua`): niente manopole né legenda,
  margini stretti, pillole più alte. Il volume è in PAUSE > OPTIONS, i gesti in PAUSE > RULES.
  Solitaire sceglie da solo la disposizione con le carte più grandi: su uno schermo largo mazzo e
  scarti vanno a sinistra e le fondazioni a destra, così le colonne hanno tutta l'altezza.
- `core/screen.lua` centra la tela nella **zona sicura** (`love.window.getSafeArea`): niente
  sotto il notch o i bordi curvi; il grigio arriva comunque fino al bordo.
- Nitidezza: su Android LÖVE disegna sempre ai pixel veri dello schermo (`highdpi`), il gioco
  non usa una tela fissa ingrandita e i font si ricreano alla dimensione vera (`core/fonts.lua`),
  quindi testi e linee restano netti a ogni densità.
- `android/res/`: icona (normale e "adattiva" per Android 8+) e colore di sfondo dell'icona.
- `tools/build-android.sh` fa tutto il lavoro; `.github/workflows/android.yml` lo chiama su GitHub.

Provare la versione "da telefono" sul PC:

```bash
love game --touch --size 1600x720 --safe 90,0,40,0   # legenda touch, finto notch a sinistra
love game --frames 150 --open mines --screen play --hold 637,225@20-100 --shot hold.png
love game --phone --size 2400x1080 --safe 130,0,0,0   # come --touch, ma con la tela vera del telefono
love game --touch --size 540x1170                     # telefono dritto: disegno verticale
love game --frames 80 --open quatris --screen play --rotate 540x1170@30 --shot girato.png
love game --frames 140 --open solitaire --screen play --touch --size 1280x720 --hold 480,270@30-90 --shot tieni.png
```

Le coordinate di `--tap` e `--hold` sono quelle della tela (960x540 in orizzontale; con `--phone` 896x414
nelle partite, 960x540 nei menu), non i
pixel della finestra.

## Cosa non è ancora provato

- **Su un telefono vero sono provati solo GRAPHICS > ORIENTATION e Solitaire**: il resto
  (build e logica) è verificato in CI e sul PC, ma tocchi, notch, suoni e velocità vanno
  guardati sul telefono.
- La rotazione vera (`fullUser`) è provata solo sul PC, cambiando la misura della finestra.
- Su un telefono piccolo, in orizzontale, le caselle di Minesweeper EXPERT (30x16) sono
  minuscole: in verticale (16x30) sono più grandi.
- Il gioco non si mette in pausa da solo se passi a un'altra app.
