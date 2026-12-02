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
sotto): se Android dice *"app non installata"* o *"in conflitto"*, la chiave è cambiata e
bisogna disinstallare prima (perdendo i record).

Nel gioco, **UPDATES** sul telefono non usa git: dice solo quale versione hai (commit e data
della build) e ricorda di installare l'APK nuovo.

## La chiave per firmare (una volta sola)

Android installa solo APK firmati, e aggiorna un'app solo con un APK firmato **dalla stessa
chiave**. La chiave è un file tuo: **non va mai nella repo**. GitHub la tiene nei *secret*.

1. Crea la chiave sul PC (keytool c'è in ogni JDK, per esempio
   `/usr/lib/jvm/java-17-openjdk/bin/keytool` dopo `sudo pacman -S jdk17-openjdk`):

   ```bash
   keytool -genkeypair -v -keystore ~/omarcade.jks -alias omarcade \
     -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=OmArcade"
   ```

   Ti chiede una password: scegline una e segnala nel tuo gestore di password.
   **Fai una copia di `~/omarcade.jks`** (chiavetta, gestore di password): se la perdi,
   il prossimo APK non si installa sopra il vecchio. Per il Play Store, un giorno, servirà
   proprio questa.

2. Mettila nei secret della repo: **Settings → Secrets and variables → Actions → New repository
   secret**, quattro volte:

   | Nome | Valore |
   |------|--------|
   | `ANDROID_KEYSTORE_BASE64` | l'uscita di `base64 -w0 ~/omarcade.jks` |
   | `ANDROID_KEYSTORE_PASSWORD` | la password del file |
   | `ANDROID_KEY_ALIAS` | `omarcade` |
   | `ANDROID_KEY_PASSWORD` | la password della chiave (con keytool di solito è la stessa) |

3. Rilancia **Actions → Android APK → Run workflow**: l'artifact ora si chiama
   `omarcade-android-release` e contiene `omarcade-<versione>-<commit>.apk`.

Senza secret il workflow funziona lo stesso, ma crea **OmArcade dev**: un'app separata
(id `...omarcade.dev`), firmata con una chiave di debug che GitHub tiene in cache. Va bene per
provare, ma se la cache scade (7 giorni senza build) la chiave cambia.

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
tools/build-android.sh                # build/omarcade-dev.apk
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

L'APK **dev** è un'app separata da quella "vera": puoi averle tutte e due sul telefono, con
record separati. Per un APK con la tua chiave anche dal PC:

```bash
OMARCADE_KEYSTORE=~/omarcade.jks OMARCADE_KEY_ALIAS=omarcade \
OMARCADE_KEYSTORE_PASS=... tools/build-android.sh release --install
```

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
| Reversi | Tocca un puntino: vedi il disco e quelli che girerebbe; tocca di nuovo per metterlo; **PAUSE** in alto |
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
love game --touch --size 540x1170                     # telefono dritto: disegno verticale
love game --frames 80 --open quatris --screen play --rotate 540x1170@30 --shot girato.png
love game --frames 140 --open solitaire --screen play --touch --size 1280x720 --hold 480,270@30-90 --shot tieni.png
```

Le coordinate di `--tap` e `--hold` sono quelle della tela (960x540 in orizzontale), non i
pixel della finestra.

## Cosa non è ancora provato

- **Su un telefono vero sono provati solo GRAPHICS > ORIENTATION e Solitaire**: il resto
  (build e logica) è verificato in CI e sul PC, ma tocchi, notch, suoni e velocità vanno
  guardati sul telefono.
- La rotazione vera (`fullUser`) è provata solo sul PC, cambiando la misura della finestra.
- Su un telefono piccolo, in orizzontale, le caselle di Minesweeper EXPERT (30x16) sono
  minuscole: in verticale (16x30) sono più grandi.
- Il gioco non si mette in pausa da solo se passi a un'altra app.
