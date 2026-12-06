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

echo "== the installer only installs what is missing"
mkdir -p "$TMP/fake" "$TMP/deps"
printf 'ID=arch\n' > "$TMP/os-release"
# a pretend pacman: everything is installed (hyprland through a package that provides it) except cava and playerctl
cat > "$TMP/fake/pacman" <<'FAKE'
#!/usr/bin/env bash
case "$1" in
    -T)  case "$2" in cava|playerctl) exit 127 ;; esac ;;
    -Qqo) echo hyprland-git ;;
esac
exit 0
FAKE
for t in bash env id cat sed grep sort head dirname mktemp rm printf; do ln -s "$(command -v "$t")" "$TMP/fake/$t" 2>/dev/null; done
printf '#!/usr/bin/env bash\n' > "$TMP/fake/Hyprland"; printf '#!/usr/bin/env bash\n"$@"\n' > "$TMP/fake/sudo"
chmod +x "$TMP/fake/pacman" "$TMP/fake/Hyprland" "$TMP/fake/sudo"
deps() { env -i HOME="$TMP/deps" PATH="$TMP/fake" QS_OS_RELEASE="$TMP/os-release" bash "$ROOT/install.sh" --dry-run --yes --no-copy "$@" 2>&1; }
OUT="$(deps)"
grep -q 'required and missing: playerctl$' <<<"$OUT" || bad "installer: wrong list of required packages"
grep -q 'pacman -S --needed --noconfirm playerctl$' <<<"$OUT" || bad "installer: installs more than the missing required package"
grep -q 'hyprland-git (from the AUR' <<<"$OUT" || bad "installer: a Hyprland from the AUR is not recognised"
grep -qF '\__, /____/' <<<"$OUT" || bad "installer: no banner"
grep -q 'pacman -S --needed --noconfirm playerctl cava$' <<<"$(deps --optional --no-fetch)" || bad "installer: --optional"

echo "== the installer's laptop switch"
for want in 1 0; do
    flag=--laptop; [ "$want" = 0 ] && flag=--no-laptop
    env -i HOME="$TMP/lap" PATH="$PATH" SHELL=/bin/false QS_TARGET="$TMP/lapout$want" \
        bash "$ROOT/install.sh" --local --no-aula "$flag" --no-deps --no-fetch --no-start --yes > "$TMP/laptop.log" 2>&1
    grep -qx "laptop=$want" "$TMP/lap/.config/qs-shell/config" 2>/dev/null || { bad "install.sh $flag"; tail -20 "$TMP/laptop.log"; }
done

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
