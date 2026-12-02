#!/bin/bash
# The Touchpad page workflow runs this as root in an Arch Linux container, from the project folder. It
# brings the container to Arch as it was on the day arch-date names, builds the Touchpad page for that
# day's plasma-desktop from KDE's source (checked against Arch's own checksum), checks it (check.sh) and
# puts it in overlay/installed/usr/lib/kirkus. If what's there was built from the same things, it stops
# early. See DEVELOPMENT.md, "Touchpad page".
#
#     touchpad-page/ci.sh [SCREENSHOT.png]
#
# Exit 0: built, or already up to date; 3: kirkus-clicks.patch doesn't fit this plasma-desktop; 4: Arch
# builds plasma-desktop from more than KDE's source; anything else: something failed.
set -euo pipefail
cd "$(dirname "$0")/.."
shot=${1:-}
dest=overlay/installed/usr/lib/kirkus
mirrorlist=overlay/installed/usr/local/bin/kirk-mirrorlist

day=$(sh "$mirrorlist" --read arch-date)
echo "== Arch Linux as it was on $day"
sh "$mirrorlist" "$day" > /etc/pacman.d/mirrorlist
pacman -Syuu --noconfirm --noprogressbar
pacman -S --needed --noconfirm --noprogressbar base-devel cmake extra-cmake-modules plasma-desktop kwin \
  kcmutils python-dbus python-gobject xorg-server-xvfb imagemagick

v() { pacman -Q "$1" | cut -d' ' -f2; }
full=$(v plasma-desktop)          # 6.8.3-1
ver=${full%-*}
ver=${ver#*:}                     # 6.8.3
sources=$(cat touchpad-page/{CMakeLists.txt,build.sh,kirkus-clicks.patch,kirkusclicks.h,kirkusclicks.cpp} | sha256sum | cut -c1-16)
# what the build depends on: Qt and KDE Frameworks only add to their libraries within a major version,
# so their minor versions are enough
key="plasma-desktop $full, Qt $(v qt6-base | cut -d. -f1,2), KDE Frameworks $(v kcmutils | cut -d. -f1,2), source $sources"
echo "== $key"
if [[ -s $dest/plugins/plasma/kcms/systemsettings/kcm_touchpad.so && $(sed -n 2p "$dest/touchpad-page.version" 2>/dev/null) == "$key" ]]; then
  echo "Already built from these; nothing to do."
  exit 0
fi

# Arch's recipe for this exact version names the source and its checksum
srcinfo=$(curl -fsSL --retry 3 "https://gitlab.archlinux.org/archlinux/packaging/packages/plasma-desktop/-/raw/${full//:/-}/.SRCINFO")
mapfile -t src < <(sed -n 's/^[[:space:]]*source = //p' <<<"$srcinfo")
mapfile -t sum < <(sed -n 's/^[[:space:]]*sha256sums = //p' <<<"$srcinfo")
if [[ ${#src[@]} -ne 2 || ${src[0]} != */plasma-desktop-"$ver".tar.xz || ${src[1]} != "${src[0]}.sig" || ! ${sum[0]:-} =~ ^[0-9a-f]{64}$ ]]; then
  echo "Arch builds plasma-desktop $full from more than KDE's source, so this build would differ from it:" >&2
  printf '  %s\n' "${src[@]}" >&2
  exit 4
fi

work=$(mktemp -d)
curl -fsSL --retry 3 -o "$work/plasma-desktop.tar.xz" "${src[0]}"
PLASMA_DESKTOP_TARBALL=$work/plasma-desktop.tar.xz PLASMA_DESKTOP_SHA256=${sum[0]} \
  touchpad-page/build.sh "$ver" "$work/out"

echo "== Checking it"
xvfb-run -a -s "-screen 0 1280x800x24" dbus-run-session -- touchpad-page/check.sh "$work/out" "$shot"

mkdir -p "$dest/plugins/plasma/kcms/systemsettings"
install -m644 "$work/out/plugins/plasma/kcms/systemsettings/kcm_touchpad.so" "$dest/plugins/plasma/kcms/systemsettings/"
printf '%s\n%s\n' "$ver" "$key" > "$dest/touchpad-page.version"
chown -R --reference=. "$dest"
echo "== Built the Touchpad page for plasma-desktop $full"
