#!/usr/bin/env bash
# =========================================================
# tests/plugin/check.sh – la repo è un plugin di Omarchy valido?
# Ripete i controlli di "omarchy plugin validate" (bin/omarchy-plugin-validate
# nella repo di Omarchy, ramo quattro) più quelli del catalogo
# (plugins.omarchy.org: README, LICENSE, preview alla radice), così si
# provano anche fuori da Omarchy. Serve jq.
#   bash tests/plugin/check.sh
# Su Omarchy si può usare anche quello vero:  omarchy plugin validate "$PWD"
# =========================================================
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
M="$ROOT/manifest.json"
ok=1
fail() { echo "FAIL: $*"; ok=0; }

[ -f "$M" ] || { echo "FAIL: manca manifest.json"; exit 1; }
jq -e . "$M" >/dev/null 2>&1 || { echo "FAIL: manifest.json non è JSON"; exit 1; }
jq -e '.schemaVersion == 1' "$M" >/dev/null || fail "schemaVersion deve essere il numero 1"
for f in id name version author description license kinds entryPoints; do
  jq -e --arg f "$f" 'has($f)' "$M" >/dev/null || fail "manca il campo $f"
done
id="$(jq -r .id "$M")"
[[ $id =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ && $id != *..* ]] || fail "id non valido: $id"
[[ $id != omarchy.* ]] || fail "id nello spazio riservato omarchy.*"
[[ $id == "$(grep -o 'PLUGIN_ID = "[^"]*"' "$ROOT/game/core/update.lua" | cut -d'"' -f2)" ]] ||
  fail "l'id del manifest e M.PLUGIN_ID in game/core/update.lua sono diversi"
grep -q "moduleName: \"$id\"" "$ROOT/BarWidget.qml" || fail "moduleName in BarWidget.qml diverso dall'id"
jq -e '(.kinds | type) == "array" and (.kinds | length) > 0' "$M" >/dev/null || fail "kinds vuoto"
jq -e '(.kinds | index("bar-widget")) == null or (.entryPoints | has("barWidget"))' "$M" >/dev/null ||
  fail "kind bar-widget senza entryPoints.barWidget"
jq -e '.barWidget.defaultSection | IN("left","centerBegin","center","centerEnd","tray","right")' "$M" >/dev/null ||
  fail "barWidget.defaultSection non valido"
while IFS= read -r ep; do
  [[ $ep != /* && $ep != *..* ]] || fail "entry point non relativo: $ep"
  [ -f "$ROOT/$ep" ] || fail "entry point mancante: $ep"
done < <(jq -r '.entryPoints[]' "$M")
link="$(find "$ROOT" -name .git -prune -o -type l -print -quit)"
[ -z "$link" ] || fail "link simbolici non ammessi nel plugin: $link"
[ -x "$ROOT/bin/omarcade" ] || fail "bin/omarcade deve essere eseguibile"
[ -f "$ROOT/game/main.lua" ] || fail "manca game/main.lua"
# catalogo
[ -f "$ROOT/README.md" ] || fail "manca README.md"
[ -f "$ROOT/LICENSE" ] || fail "manca LICENSE"
preview=0
for ext in png jpg jpeg webp avif; do [ -f "$ROOT/preview.$ext" ] && preview=1; done
[ "$preview" = 1 ] || fail "manca preview.png alla radice"
grep -q "omarchy plugin add" "$ROOT/README.md" || fail "il README non dice come installare"
grep -q "omarchy plugin remove" "$ROOT/README.md" || fail "il README non dice come disinstallare"
v="$(jq -r .version "$M")"
[[ $v =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "version non è x.y.z: $v"

if [ "$ok" = 1 ]; then echo "PLUGIN OK ($id $v)"; else echo "PLUGIN FAILED"; exit 1; fi
