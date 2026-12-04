#!/usr/bin/env bash
# =========================================================
# tools/build.sh – impacchetta OMARCADE
#
#   tools/build.sh love                 -> build/omarcade.love
#   tools/build.sh win  <cartella-love> -> build/omarcade-win64.zip
#
# Cos'è un .love: è semplicemente uno ZIP della cartella game
# (con main.lua alla radice). Chi ha LÖVE installato lo avvia con
#   love omarcade.love
#
# Windows: si "fonde" love.exe con il .love (copy /b love.exe+omarcade.love)
# e si mettono accanto le DLL di LÖVE. Serve la cartella di LÖVE 11.5
# per Windows 64 bit (love-11.5-win64.zip da https://love2d.org).
#
# Icona: prima di fondere, a love.exe si cambia l'icona con il logo
# di OmArcade (tools/omarcade.ico) usando rcedit, così anche la barra
# di Windows mostra il nostro logo e non il cuore di LÖVE.
# rcedit si cerca così: variabile RCEDIT, poi rcedit / rcedit-x64.exe
# nel PATH, poi build/rcedit-x64.exe; se manca lo si scarica da GitHub
# (electron/rcedit). La copia in build/ (scaricata o in cache) si usa
# solo se il suo sha256 è quello fissato in RCEDIT_SHA256.
# Da Linux/macOS serve wine per farlo girare.
# Senza rcedit l'exe funziona lo stesso, solo con l'icona di LÖVE.
# Lo script funziona da Linux, macOS o Git Bash su Windows.
# =========================================================
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build"
mkdir -p "$OUT"

make_love() {
  rm -f "$OUT/omarcade.love"
  # -9 massima compressione, -r ricorsivo, -X niente metadati del sistema
  (cd "$ROOT/game" && zip -9 -r -X -q "$OUT/omarcade.love" .)
  echo "Creato $OUT/omarcade.love"
}

RCEDIT_URL="https://github.com/electron/rcedit/releases/download/v2.0.0/rcedit-x64.exe"
# sha256 di rcedit-x64.exe v2.0.0 (dalla release ufficiale): la copia
# scaricata o in cache in build/ si usa solo se l'hash è questo.
RCEDIT_SHA256="3e7801db1a5edbec91b49a24a094aad776cb4515488ea5a4ca2289c400eade2a"

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1
  elif command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

# 0 se il file ha l'hash fissato (senza strumenti per l'hash: no)
rcedit_ok() {
  [ -f "$1" ] && [ "$(sha256_of "$1")" = "$RCEDIT_SHA256" ]
}

# Stampa il comando per lanciare rcedit (vuoto se non si può)
find_rcedit() {
  local exe="${RCEDIT:-}"
  if [ -z "$exe" ]; then
    exe="$(command -v rcedit || command -v rcedit-x64.exe || true)"
  fi
  if [ -z "$exe" ]; then
    exe="$OUT/rcedit-x64.exe"
    if [ -f "$exe" ] && ! rcedit_ok "$exe"; then
      echo "ATTENZIONE: $exe non ha l'hash atteso, lo scarico di nuovo" >&2
      rm -f "$exe"
    fi
    if [ ! -f "$exe" ]; then
      echo "Scarico rcedit da $RCEDIT_URL" >&2
      curl -fsSL -o "$exe.tmp" "$RCEDIT_URL" 2>/dev/null || { rm -f "$exe.tmp"; return 0; }
      if ! rcedit_ok "$exe.tmp"; then
        echo "ATTENZIONE: rcedit scaricato con un hash diverso da quello atteso (o manca sha256sum): non lo uso" >&2
        rm -f "$exe.tmp"
        return 0
      fi
      mv "$exe.tmp" "$exe"
    fi
  fi
  case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*) echo "$exe" ;;
    *) if [ "${exe##*.}" = "exe" ]; then
         if command -v wine >/dev/null 2>&1; then echo "wine $exe"; fi
       else
         echo "$exe"
       fi ;;
  esac
}

# Copia love.exe e ci mette dentro l'icona di OmArcade (se si può)
love_with_icon() {
  local src="$1" dst="$2" rc
  cp "$src" "$dst"
  rc="$(find_rcedit || true)"
  if [ -z "$rc" ]; then
    echo "ATTENZIONE: rcedit non disponibile, omarcade.exe avrà l'icona di LÖVE" >&2
    return 0
  fi
  if $rc "$dst" --set-icon "$ROOT/tools/omarcade.ico"; then
    echo "Icona di OmArcade messa nell'exe"
  else
    echo "ATTENZIONE: rcedit non è riuscito, omarcade.exe avrà l'icona di LÖVE" >&2
    cp "$src" "$dst"
  fi
}

make_win() {
  local lovedir="${1:-}"
  if [ ! -f "$lovedir/love.exe" ]; then
    echo "Uso: tools/build.sh win <cartella con love.exe> (LÖVE 11.5 win64)" >&2
    exit 1
  fi
  make_love
  local dist="$OUT/omarcade-win64"
  rm -rf "$dist" && mkdir -p "$dist"
  # l'icona va messa PRIMA di attaccare il .love: rcedit riscrive l'exe
  # e butterebbe via quello che c'è in coda
  love_with_icon "$lovedir/love.exe" "$OUT/love-icon.exe"
  cat "$OUT/love-icon.exe" "$OUT/omarcade.love" > "$dist/omarcade.exe"
  rm -f "$OUT/love-icon.exe"
  cp "$lovedir"/*.dll "$dist/"
  cp "$lovedir/license.txt" "$dist/license-love.txt" 2>/dev/null || true
  cp "$ROOT/game/assets/fonts/LICENSE-JetBrainsMono.txt" "$dist/"
  rm -f "$OUT/omarcade-win64.zip"
  (cd "$OUT" && zip -9 -r -q omarcade-win64.zip omarcade-win64)
  echo "Creato $OUT/omarcade-win64.zip (dentro: omarcade.exe + DLL)"
}

case "${1:-love}" in
  love) make_love ;;
  win)  make_win "${2:-}" ;;
  *)    echo "Uso: tools/build.sh love | win <cartella-love>" >&2; exit 1 ;;
esac
