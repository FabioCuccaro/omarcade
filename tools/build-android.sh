#!/usr/bin/env bash
# =========================================================
# tools/build-android.sh – crea l'APK di OmArcade per Android
#
#   tools/build-android.sh                 -> APK con la TUA chiave se c'è
#                                             (tools/android-key.sh), se no "dev"
#   tools/build-android.sh --install       -> ... e lo installa col cavo (adb)
#   tools/build-android.sh dev             -> forza l'APK "dev" (firma di debug)
#   tools/build-android.sh release         -> forza l'APK con la TUA chiave
#
# Come funziona: LÖVE per Android è un'app vuota (il progetto ufficiale
# love-android, versione 11.5a) che all'avvio apre il file game.love che
# trova dentro di sé. Lo script:
#   1. scarica love-android (una volta, in build/love-android)
#   2. ci mette dentro game.love (la cartella game/ zippata + il file BUILD)
#   3. cambia nome, id del pacchetto, versione, orientamento e icona
#   4. compila con Gradle e (release) firma l'APK
# Il risultato finisce in build/: omarcade-dev.apk o omarcade-<versione>.apk
#
# Serve (Android Studio installa tutto):
#   * Android SDK con "Android SDK Platform 34" e "NDK (Side by side)
#     25.2.9519653" (Android Studio > Settings > Languages & Frameworks >
#     Android SDK > SDK Tools > Show Package Details)
#   * JDK 17 (anche 18-19, non oltre): love-android usa Gradle 8.1, che con
#     Java più nuovi si rompe ("Unsupported class file major version").
#     ATTENZIONE: il Java dentro Android Studio (cartella jbr) oggi è 21 o
#     più, quindi NON va bene. Su Omarchy/Arch: sudo pacman -S jdk17-openjdk
#   * git e zip
# Lo script li cerca da solo nei posti soliti; altrimenti:
#   ANDROID_HOME=~/Android/Sdk JAVA_HOME=/usr/lib/jvm/java-17-openjdk tools/build-android.sh
#
# Due APK, due app separate sul telefono (non si pestano i piedi):
#   dev      id io.github.fabiocuccaro.omarcade.dev, nome "OmArcade dev",
#            firmato con la chiave di debug di QUESTO computer
#            (~/.android/debug.keystore, la crea Android Studio)
#   release  id io.github.fabiocuccaro.omarcade, nome "OmArcade",
#            firmato con la tua chiave personale, la STESSA dei secret di
#            GitHub: APK del PC e APK di Actions si aggiornano a vicenda.
#            La crea tools/android-key.sh in ~/.config/omarcade/android/
#            e lo script la trova da solo. Oppure, a mano:
#              OMARCADE_KEYSTORE        file .jks (o .keystore)
#              OMARCADE_KEYSTORE_PASS   password del file
#              OMARCADE_KEY_ALIAS       nome della chiave (es. omarcade)
#              OMARCADE_KEY_PASS        password della chiave (spesso uguale)
#            Un APK si aggiorna sopra il vecchio SOLO se la chiave è la stessa:
#            tieni da parte il file della chiave (docs/android.md).
# =========================================================
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build"
LA="${LOVE_ANDROID_DIR:-$OUT/love-android}"
LA_TAG="11.5a"
# Il commit esatto del tag: se il tag su GitHub venisse spostato, ci fermiamo
# invece di compilare ed eseguire codice diverso.
LA_COMMIT="55feb38fa144f4734c26742389f279fb07d955c0"
NDK_VERSION="25.2.9519653"
APP_ID="io.github.fabiocuccaro.omarcade"

MODE=""
INSTALL=0
for a in "$@"; do
  case "$a" in
    dev|debug) MODE="dev" ;;
    release)   MODE="release" ;;
    --install) INSTALL=1 ;;
    -h|--help) sed -n '2,40p' "$0"; exit 0 ;;
    *) echo "Uso: tools/build-android.sh [dev|release] [--install]" >&2; exit 1 ;;
  esac
done

say() { printf '\033[1;33m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mERRORE:\033[0m %s\n' "$*" >&2; exit 1; }

# La chiave fatta da tools/android-key.sh (se non arriva già dalle variabili)
KEY_ENV="${OMARCADE_KEY_DIR:-$HOME/.config/omarcade/android}/key.env"
if [ -z "${OMARCADE_KEYSTORE:-}" ] && [ -f "$KEY_ENV" ] && [ "$MODE" != "dev" ]; then
  # shellcheck disable=SC1090
  set -a; . "$KEY_ENV"; set +a
fi
if [ -z "$MODE" ]; then
  if [ -n "${OMARCADE_KEYSTORE:-}" ]; then MODE="release"; else MODE="dev"; fi
fi

# ---------------------------------------------------------
# 1) Strumenti: SDK, NDK, Java 17
# ---------------------------------------------------------
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
if [ -z "$SDK" ]; then
  for d in "$HOME/Android/Sdk" "$HOME/.android/sdk" "/opt/android-sdk"; do
    [ -d "$d" ] && SDK="$d" && break
  done
fi
[ -n "$SDK" ] && [ -d "$SDK" ] || die "Android SDK non trovato. Aprilo una volta in Android Studio, oppure: ANDROID_HOME=/percorso/Sdk $0"
export ANDROID_HOME="$SDK" ANDROID_SDK_ROOT="$SDK"

if [ ! -d "$SDK/ndk/$NDK_VERSION" ]; then
  SDKM="$(ls "$SDK"/cmdline-tools/*/bin/sdkmanager 2>/dev/null | head -n1 || true)"
  if [ -n "$SDKM" ]; then
    say "Installo NDK $NDK_VERSION e la piattaforma 34 (una volta sola)"
    yes | "$SDKM" --install "ndk;$NDK_VERSION" "platforms;android-34" "build-tools;34.0.0" >/dev/null
  else
    die "Manca l'NDK $NDK_VERSION. In Android Studio: Settings > Android SDK > SDK Tools > Show Package Details > NDK (Side by side) $NDK_VERSION"
  fi
fi

java_major() { "$1" -version 2>&1 | sed -n 's/.*version "\([0-9]*\).*/\1/p' | head -n1; }
# Gradle 8.1 (quello di love-android 11.5a) gira con Java 17, 18 o 19
java_ok() {
  [ -x "$1/bin/java" ] || return 1
  local v; v="$(java_major "$1/bin/java")"
  [ -n "$v" ] && [ "$v" -ge 17 ] && [ "$v" -le 19 ]
}
if [ -n "${JAVA_HOME:-}" ] && ! java_ok "$JAVA_HOME"; then
  say "JAVA_HOME=$JAVA_HOME è Java $(java_major "$JAVA_HOME/bin/java" 2>/dev/null || echo ?): troppo nuovo o vecchio per Gradle 8.1, cerco un Java 17"
  JAVA_HOME=""
fi
if [ -z "${JAVA_HOME:-}" ]; then
  for d in /usr/lib/jvm/java-17-openjdk /usr/lib/jvm/java-17-openjdk-* /usr/lib/jvm/temurin-17* \
           /usr/lib/jvm/java-1[89]-openjdk* "$HOME"/.sdkman/candidates/java/17* \
           "$HOME"/.jdks/*17* /opt/android-studio/jbr "$HOME/android-studio/jbr"; do
    if java_ok "$d"; then JAVA_HOME="$d"; break; fi
  done
fi
if [ -z "${JAVA_HOME:-}" ]; then
  die "Serve Java 17 (Gradle 8.1 non funziona con Java 20 o più, nemmeno quello di Android Studio).
  Su Omarchy/Arch:  sudo pacman -S jdk17-openjdk
  poi rilancia:     tools/build-android.sh   (lo trova da solo in /usr/lib/jvm/java-17-openjdk)
  Non serve cambiare il Java di sistema (archlinux-java): lo script usa il 17 solo per questa build."
fi
say "Java: $JAVA_HOME (versione $(java_major "$JAVA_HOME/bin/java"))"
export JAVA_HOME
command -v zip >/dev/null || die "Manca zip (sudo pacman -S zip)"

BT="$(ls -d "$SDK"/build-tools/* 2>/dev/null | sort -V | tail -n1 || true)"

if [ "$MODE" = "release" ]; then
  : "${OMARCADE_KEYSTORE:?Per release serve OMARCADE_KEYSTORE (vedi docs/android.md)}"
  : "${OMARCADE_KEYSTORE_PASS:?Serve OMARCADE_KEYSTORE_PASS}"
  : "${OMARCADE_KEY_ALIAS:?Serve OMARCADE_KEY_ALIAS}"
  OMARCADE_KEY_PASS="${OMARCADE_KEY_PASS:-$OMARCADE_KEYSTORE_PASS}"
  [ -f "$OMARCADE_KEYSTORE" ] || die "Non trovo la chiave $OMARCADE_KEYSTORE"
  [ -n "$BT" ] || die "Mancano i build-tools dell'SDK (servono apksigner e zipalign)"
fi

# ---------------------------------------------------------
# 2) love-android 11.5a (con i sottomoduli: SDL, LuaJIT, OpenAL...)
# ---------------------------------------------------------
mkdir -p "$OUT"
if [ ! -f "$LA/gradlew" ]; then
  say "Scarico love-android $LA_TAG (una volta sola, ~300 MB)"
  rm -rf "$LA"
  git clone --quiet --depth 1 --branch "$LA_TAG" --recurse-submodules --shallow-submodules \
    https://github.com/love2d/love-android.git "$LA"
  git -C "$LA" checkout --quiet --detach "$LA_COMMIT"
fi
[ "$(git -C "$LA" rev-parse HEAD)" = "$LA_COMMIT" ] ||
  die "love-android in $LA non è il commit $LA_COMMIT del tag $LA_TAG: cancella $LA e riprova"
# Ogni volta si riparte dai file originali del commit fissato, anche se la
# cartella arriva da una build vecchia (o, prima, da una cache): i file
# tracciati tornano come nel commit, quelli in più spariscono.
git -C "$LA" reset --quiet --hard "$LA_COMMIT"
git -C "$LA" clean --quiet -ffd
# I sottomoduli (SDL, LuaJIT, OpenAL...): ognuno al commit che il commit
# fissato registra (gitlink), con i file ricreati da git. Poi si controlla:
# se un sottomodulo è su un altro commit o ha file cambiati/in più, ci si ferma
# invece di compilare codice che nessuno ha verificato.
git -C "$LA" submodule sync --quiet --recursive
git -C "$LA" submodule update --quiet --init --recursive --force --checkout
git -C "$LA" submodule foreach --quiet --recursive 'git reset --quiet --hard HEAD && git clean --quiet -ffdx'
verify_submodules() {
  local bad
  # "-" = non inizializzato, "+" = commit diverso dal gitlink, "U" = conflitto
  bad="$(git -C "$LA" submodule status --recursive | grep -v '^ ' || true)"
  [ -z "$bad" ] || die "sottomoduli di love-android non al commit fissato:
$bad
cancella $LA e riprova"
  # file cambiati o in più dentro un sottomodulo ("-dirty")
  git -C "$LA" diff --quiet --ignore-submodules=none "$LA_COMMIT" -- $(git -C "$LA" config -f .gitmodules --get-regexp '\.path$' | cut -d' ' -f2) ||
    die "un sottomodulo di love-android ha file modificati: cancella $LA e riprova"
  git -C "$LA" submodule foreach --quiet --recursive '[ -z "$(git status --porcelain --untracked-files=all --ignored)" ]' ||
    die "un sottomodulo di love-android ha file in più: cancella $LA e riprova"
}
verify_submodules
say "love-android verificato: $LA_COMMIT e sottomoduli ai commit registrati"

# ---------------------------------------------------------
# 3) Versione: quella di manifest.json + il commit
#    versionCode (Android rifiuta un APK con un numero PIÙ BASSO di quello
#    installato) = minuti dal 2024-01-01 alla data del commit. Così cresce
#    sempre, ed è lo stesso numero su GitHub (main o PR) e sul PC per lo
#    stesso commit. Prima era il numero di commit (~300): il nuovo è molto
#    più grande, quindi va bene anche sopra i vecchi APK.
# ---------------------------------------------------------
VERSION="$(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' "$ROOT/manifest.json" | head -n1)"
SHA="$(git -C "$ROOT" rev-parse --short=7 HEAD 2>/dev/null || echo unknown)"
CT="$(git -C "$ROOT" log -1 --format=%ct HEAD 2>/dev/null || date +%s)"
CODE=$(( (CT - 1704067200) / 60 ))
# Modifiche non ancora nel commit: il numero di adesso, per aggiornare sopra
if [ -n "$(git -C "$ROOT" status --porcelain -- game 2>/dev/null)" ]; then
  NOW=$(( ($(date +%s) - 1704067200) / 60 ))
  if [ "$NOW" -gt "$CODE" ]; then CODE=$NOW; fi
fi
DATE="$(date -u +%Y-%m-%d)"
if [ -n "$(git -C "$ROOT" status --porcelain -- game 2>/dev/null)" ]; then SHA="$SHA+"; fi

if [ "$MODE" = "release" ]; then
  ID="$APP_ID"; NAME="OmArcade"; FILE="omarcade-$VERSION-$SHA.apk"
else
  ID="$APP_ID.dev"; NAME="OmArcade dev"; FILE="omarcade-dev.apk"
fi

# ---------------------------------------------------------
# 4) game.love: la cartella game/ zippata, più il file BUILD
#    (lo legge la schermata UPDATES: "YOU HAVE <sha>, BUILT <data>")
# ---------------------------------------------------------
say "Impacchetto game/ (versione $VERSION, commit $SHA)"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp -r "$ROOT/game/." "$STAGE/"
rm -f "$STAGE/VERSION"   # (quello lo scrive solo l'installer di Linux)
printf 'sha=%s\ndate=%s\nversion=%s\n' "$SHA" "$DATE" "$VERSION" > "$STAGE/BUILD"
(cd "$STAGE" && zip -9 -r -X -q "$LA/app/src/embed/assets/game.love" .)

# ---------------------------------------------------------
# 5) Nome, id, versione, orientamento, icona
# ---------------------------------------------------------
P="$LA/gradle.properties"
sed -i \
  -e "s|^app.name_byte_array=.*|app.name=$NAME|" \
  -e "s|^#\?app.name=.*|app.name=$NAME|" \
  -e "s|^app.application_id=.*|app.application_id=$ID|" \
  -e "s|^app.orientation=.*|app.orientation=fullUser|" \
  -e "s|^app.version_code=.*|app.version_code=$CODE|" \
  -e "s|^app.version_name=.*|app.version_name=$VERSION-$SHA|" \
  "$P"
# app.name deve comparire una volta sola
awk '!(/^app.name=/ && seen++)' "$P" > "$P.tmp" && mv "$P.tmp" "$P"
cp -r "$ROOT/android/res/." "$LA/app/src/main/res/"

# ---------------------------------------------------------
# 6) Compila
# ---------------------------------------------------------
say "Compilo ($MODE): la prima volta ci vuole qualche minuto"
if [ "$MODE" = "release" ]; then TASK=assembleEmbedNoRecordRelease; else TASK=assembleEmbedNoRecordDebug; fi
# Si compila solo il commit fissato (lo stesso di LA_COMMIT, scritto per esteso:
# il controllo di sicurezza del catalogo di Omarchy vuole lo SHA letterale).
git -C "$LA" checkout --quiet --detach 55feb38fa144f4734c26742389f279fb07d955c0
# di nuovo subito prima di Gradle: i sottomoduli sono ancora quelli verificati
verify_submodules
(cd "$LA" && ./gradlew --quiet --console=plain "$TASK")

if [ "$MODE" = "release" ]; then
  APK_IN="$(ls "$LA"/app/build/outputs/apk/embedNoRecord/release/*.apk | head -n1)"
  say "Firmo con la tua chiave ($OMARCADE_KEY_ALIAS)"
  "$BT/zipalign" -f -p 4 "$APK_IN" "$OUT/aligned.apk"
  "$BT/apksigner" sign --ks "$OMARCADE_KEYSTORE" --ks-key-alias "$OMARCADE_KEY_ALIAS" \
    --ks-pass env:OMARCADE_KEYSTORE_PASS --key-pass env:OMARCADE_KEY_PASS \
    --out "$OUT/$FILE" "$OUT/aligned.apk"
  rm -f "$OUT/aligned.apk" "$OUT/$FILE.idsig"
else
  APK_IN="$(ls "$LA"/app/build/outputs/apk/embedNoRecord/debug/*.apk | head -n1)"
  cp "$APK_IN" "$OUT/$FILE"
fi
say "Fatto: $OUT/$FILE  ($NAME, $ID, versione $VERSION-$SHA, codice $CODE)"

# ---------------------------------------------------------
# 7) Installa sul telefono collegato col cavo (debug USB attivo)
# ---------------------------------------------------------
if [ "$INSTALL" = 1 ]; then
  ADB="$SDK/platform-tools/adb"
  [ -x "$ADB" ] || ADB="$(command -v adb || true)"
  [ -n "$ADB" ] || die "adb non trovato (Android Studio > SDK Tools > Android SDK Platform-Tools)"
  say "Installo sul telefono"
  "$ADB" install -r "$OUT/$FILE"
  "$ADB" shell monkey -p "$ID" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1 || true
fi
