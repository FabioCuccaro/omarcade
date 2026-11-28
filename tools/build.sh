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

make_win() {
  local lovedir="${1:-}"
  if [ ! -f "$lovedir/love.exe" ]; then
    echo "Uso: tools/build.sh win <cartella con love.exe> (LÖVE 11.5 win64)" >&2
    exit 1
  fi
  make_love
  local dist="$OUT/omarcade-win64"
  rm -rf "$dist" && mkdir -p "$dist"
  cat "$lovedir/love.exe" "$OUT/omarcade.love" > "$dist/omarcade.exe"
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
