#!/bin/bash
# Checks a build of the Touchpad page: opens it with kcmshell6 against mock-kwin.py's touchpads and
# makes sure it's kirkus's page that loaded, that KDE's page found the touchpads, that the "Physical
# clicks" row asked about the first one, and that Qt reported no QML errors.
#
#     xvfb-run -a dbus-run-session -- touchpad-page/check.sh OUT_DIR [SCREENSHOT.png]
#
# OUT_DIR is the folder build.sh wrote. It runs on its own session bus (mock-kwin.py takes KWin's name
# there) and on a display, real or Xvfb; SCREENSHOT.png is taken with ImageMagick's import. Nothing is
# changed: the page's helper is a stand-in (KIRK_TEST_BIN) that runs the real one for "status" only.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out=$(cd "${1:?the folder build.sh wrote}" && pwd)
shot=${2:-}
helper=$here/../overlay/installed/usr/local/bin/kirk-touchpad-clicks-apply
[[ -f $out/plugins/plasma/kcms/systemsettings/kcm_touchpad.so ]] || { echo "No Touchpad page in $out" >&2; exit 1; }
[[ -n ${DISPLAY:-} ]] || { echo "No display: run it with xvfb-run" >&2; exit 1; }

t=$(mktemp -d)
cleanup() { kill "${mock:-}" 2>/dev/null || true; rm -rf "$t"; }
trap cleanup EXIT
mkdir "$t/bin"
cat > "$t/bin/kirk-touchpad-clicks-apply" <<EOF
#!/bin/sh
echo "\$*" >> "$t/helper.log"
[ "\$1" = status ] && exec sh "$helper" "\$@"
exit 1
EOF
chmod +x "$t/bin/kirk-touchpad-clicks-apply"

python3 "$here/mock-kwin.py" > "$t/kwin.log" 2>&1 &
mock=$!
for _ in $(seq 50); do grep -q '^mock KWin' "$t/kwin.log" && break; sleep 0.2; done
grep -q '^mock KWin' "$t/kwin.log" || { cat "$t/kwin.log" >&2; echo "mock-kwin.py didn't start" >&2; exit 1; }

set +e
# (Arch's Qt logs to the journal unless told otherwise)
KIRK_TEST_BIN=$t/bin QT_PLUGIN_PATH=$out/plugins QT_LOGGING_RULES='kcm_touchpad.debug=true' QT_FORCE_STDERR_LOGGING=1 \
  timeout 25 kcmshell6 kcm_touchpad > "$t/page.log" 2>&1 &
page=$!
sleep 15
if [[ -n $shot ]]; then import -window root "$shot" || echo "(no screenshot)"; fi
wait "$page"
rc=$?
set -e

fail() { cat "$t/page.log" >&2; echo "check.sh: $*" >&2; exit 1; }
(( rc == 124 )) || fail "kcmshell6 closed by itself, or crashed (exit $rc)"
grep -q 'Touchpad found: "event5"' "$t/page.log" || fail "the page found no touchpads"
grep -qx 'status 1452 627' "$t/helper.log" 2>/dev/null \
  || fail "the page didn't ask about the first touchpad: it's KDE's own page, or the row didn't load"
if grep -E 'is not a type|is not installed|Cannot assign to non-existent property|ReferenceError|TypeError|Error loading' "$t/page.log"; then
  fail "QML errors"
fi
echo "The Touchpad page loads, finds the touchpads and shows \"Physical clicks\"${shot:+ (screenshot: $shot)}"
