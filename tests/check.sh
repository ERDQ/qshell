#!/usr/bin/env bash
# Static checks, also run by GitHub Actions. Changes nothing outside a temporary folder (the installer runs with a throw-away HOME).
#   bash tests/check.sh
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT
FAIL=0
bad() { echo "FAIL: $*"; FAIL=1; }

echo "== shell scripts"
for f in "$ROOT"/install.sh "$ROOT"/scripts/*.sh "$ROOT"/tests/*.sh; do bash -n "$f" || bad "syntax: ${f#"$ROOT"/}"; done

QMLFORMAT="$(command -v qmlformat || command -v qmlformat6 || echo /usr/lib/qt6/bin/qmlformat)"
qml_syntax() {             # qml_syntax <dir>
    local f
    [ -x "$QMLFORMAT" ] || { bad "qmlformat not found (qt6-declarative)"; return; }
    while IFS= read -r -d '' f; do
        "$QMLFORMAT" "$f" >/dev/null 2>"$TMP/qml.err" || { bad "QML syntax: ${f#"$1"/}"; head -5 "$TMP/qml.err"; }
    done < <(find "$1" -name '*.qml' -print0)
}
echo "== QML syntax"
qml_syntax "$ROOT"

echo "== translations"
python3 -I "$ROOT/tests/translations.py" || FAIL=1

echo "== service members"
python3 -I "$ROOT/tests/services.py" || FAIL=1

echo "== screensaver shader"
QSB="$(command -v qsb || command -v qsb6 || echo /usr/lib/qt6/bin/qsb)"
if [ -x "$QSB" ]; then
    ( cd "$ROOT/shaders" && "$QSB" --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$TMP/gradtext.frag.qsb" gradtext.frag ) || bad "gradtext.frag does not compile"
else
    echo "qsb not found: skipped"
fi

echo "== the build without the Aula keyboard"
mkdir -p "$TMP/home"
if env -i HOME="$TMP/home" PATH="$PATH" SHELL=/bin/false QS_TARGET="$TMP/out" \
       bash "$ROOT/install.sh" --local --no-aula --no-deps --no-fetch --no-start --yes > "$TMP/install.log" 2>&1 \
   && [ -f "$TMP/out/shell.qml" ]; then
    qml_syntax "$TMP/out"
else
    bad "installing without the keyboard parts"; tail -20 "$TMP/install.log"
fi

[ "$FAIL" = 0 ] && echo "ALL CHECKS PASSED"
exit "$FAIL"
