#!/bin/bash
# The Kirkshell workflow (.github/workflows/kirkshell.yml) runs this as root in a fresh Arch Linux
# container, from the project folder. It
#   1. brings the container to Arch as it was on the day arch-date names;
#   2. puts kirkus's Kirkshell (kirkshell/source) in overlay/installed (update.sh);
#   3. runs Kirkshell's own tests, then opens the desktop as kirkus sets it up (check.sh);
#   4. makes the parts that fit one version of Hyprland only, window title bars and older apps' tray icons,
#      so that people's computers don't have to: overlay/installed/usr/lib/kirkus/kirkshell.
#
#     kirkshell/ci.sh OUT
#
# OUT is a folder for pictures of the desktop. If this fails, kirkus's Kirkshell doesn't work on that day's
# packages. To try it with Kirkshell's newest changes, run kirkshell/merge.sh first. DEVELOPMENT.md, "Kirkshell".
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:?a folder for the pictures}
[[ -e /.dockerenv || ${KIRK_TEST_CONTAINER:-} == yes ]] \
  || { echo "This changes the whole system it runs on: run it in a container." >&2; exit 1; }
share=overlay/installed/usr/share/kirkshell
built=overlay/installed/usr/lib/kirkus/kirkshell
mirrorlist=overlay/installed/usr/local/bin/kirk-mirrorlist
installer=overlay/airootfs/usr/local/bin/kirk-install-backend
mkdir -p "$out"
trap 'chown -R --reference=. overlay "$out"' EXIT      # (they'd be root's otherwise)

day=$(sh "$mirrorlist" --read arch-date)
echo "== Arch Linux as it was on $day"
sh "$mirrorlist" "$day" > /etc/pacman.d/mirrorlist
pacman -Syuu --noconfirm --noprogressbar
pacman -S --needed --noconfirm --noprogressbar git

echo "== kirkus's Kirkshell"
useradd -m check
home=/home/check
check() { runuser -u check -- env -C "$home" HOME="$home" LANG=C.UTF-8 "$@"; }
kirkshell/update.sh
# (a copy of its project for the account that tries it: its tests, and tools/pictures' test session)
cp -r kirkshell/source "$home/kirkshell"
chown -R check: "$home/kirkshell"
mapfile -t packages < <(sed 's/[<>=].*//' "$share/packages")
# (lua, qt6-declarative: for its tests; sway, xorg-xwayland, python, sddm: for check.sh)
pacman -S --needed --noconfirm --noprogressbar "${packages[@]}" lua qt6-declarative sway xorg-xwayland python sddm

echo "== Everything the installer installs"
# Does Arch have all of it on that day, and does it go together?
eval "$(sed -n '/^EXTRA_PKGS=(/,/^)/p' "$installer")"
pacman -Sp --print-format '%n %v' "${EXTRA_PKGS[@]}" "${packages[@]}" > "$out/packages.txt"
echo "yes: ${#EXTRA_PKGS[@]} packages and Kirkshell's, $(wc -l < "$out/packages.txt") to download with what they need"

echo "== Kirkshell's own tests"
passed=0
for t in "$home"/kirkshell/tests/*-test.*; do
  echo "-- ${t##*/}"
  case $t in
    *.lua) check env -C "$home/kirkshell" lua "$t" ;;
    *.sh) check env -C "$home/kirkshell" bash "$t" ;;
    *.qml) check env -C "$home/kirkshell" QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen \
             timeout 120 /usr/lib/qt6/bin/qml "$t" ;;
    *) echo "Don't know how to run ${t##*/}"; exit 1 ;;
  esac
  passed=$((passed + 1))
done
(( passed )) || { echo "Kirkshell has no tests any more?"; exit 1; }

echo "== The desktop, as kirkus sets it up"
# (the files in place as the installer and apply-to-installed.sh put them there)
cp -r --no-preserve=ownership overlay/installed/. /
chmod 755 /usr/local/bin/* /usr/local/lib/kirkshell/*
kirkshell/check.sh check "$out/pictures"

echo "== Window title bars and older apps' tray icons"
# (the ones made last time stay if they still fit: kirk-session has handed them to the account)
check /usr/share/kirkshell/bin/kirkshell-titlebars build
check /usr/share/kirkshell/bin/kirkshell-xembed-tray build
state=$home/.local/state/kirkshell
source_id=$(sed -n 's/^source //p' "$state/plugins/minimize.version")
rm -rf "$built"
mkdir -p "$built/plugins" "$built/xembed-tray"
install -m644 "$state"/plugins/{hyprbars.so,hyprbars.version,"minimize-$source_id.so",minimize.version} "$built/plugins/"
install -m644 "$state/xembed-tray/version" "$built/xembed-tray/"
install -m755 "$state/xembed-tray/kirkshell-xembed-tray" "$built/xembed-tray/"
# the title bars are one of Hyprland's own plugins (BSD license)
license=$home/.cache/kirkshell/hyprland-plugins/LICENSE
if [[ -f $license ]]; then install -Dm644 "$license" overlay/installed/usr/share/licenses/hyprland-plugins/LICENSE; fi

echo "== kirkus's Kirkshell $(sed -n 's/^kirkus=//p' "$share/version") (Kirkshell's changes up to $(sed -n 's/^commit=\(.......\).*/\1/p' "$share/version")) works with Arch's packages from $day (Hyprland $(head -1 "$built/plugins/hyprbars.version"))"
