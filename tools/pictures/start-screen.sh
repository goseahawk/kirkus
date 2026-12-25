#!/bin/bash
# A picture of the live USB's start screen, as it opens there: Openbox and nothing else, on a pretend screen.
#
#     tools/pictures/start-screen.sh OUT         (as root, in the Arch Linux that take.sh runs in)
set -euo pipefail
project=$(cd "$(dirname "$0")/../.." && pwd)
out=${1:?a folder}
mkdir -p "$out"
t=$(mktemp -d)
jobs=()
trap 'kill "${jobs[@]}" 2>/dev/null || true; rm -rf -- "$t"' EXIT

cp -r --no-preserve=ownership "$project"/overlay/airootfs/usr/share/{kirkus,themes} /usr/share/
sed -n 's/^VERSION=//p' /etc/kirk-release > /etc/kirk-version
# (what NetworkManager's nmcli says once Wi-Fi is connected)
mkdir "$t/bin"
printf '#!/bin/sh\necho wifi:connected:Nest\n' > "$t/bin/nmcli"
chmod 755 "$t/bin/nmcli"

export DISPLAY=:97 PATH="$t/bin:$PATH" XDG_RUNTIME_DIR="$t" LANG=C.UTF-8
Xvfb "$DISPLAY" -screen 0 2880x1800x24 -nolisten tcp > "$t/x.log" 2>&1 & jobs+=($!)
for _ in $(seq 50); do if [[ -S /tmp/.X11-unix/X97 ]]; then break; fi; sleep 0.1; done
xsetroot -solid black -cursor_name left_ptr
openbox --config-file /usr/share/kirkus/live/openbox.xml > "$t/openbox.log" 2>&1 & jobs+=($!)
sleep 0.5
python3 /usr/share/kirkus/live/launcher.py > "$t/start.log" 2>&1 & jobs+=($!)
sleep 6
kill -0 "${jobs[-1]}" || { cat "$t/start.log" >&2; exit 1; }
import -window root "$out/start-screen.png"
