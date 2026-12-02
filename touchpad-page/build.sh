#!/bin/bash
# Builds kirkus's Touchpad settings page: KDE's own page from plasma-desktop, with "Physical clicks:
# Ignore" added (kirkus-clicks.patch, kirkusclicks.h and kirkusclicks.cpp). See DEVELOPMENT.md,
# "Touchpad page".
#
#     touchpad-page/build.sh VERSION OUT_DIR
#
# VERSION is the plasma-desktop version to build from (6.8.3). The source comes from download.kde.org,
# or from $PLASMA_DESKTOP_TARBALL; it's checked against $PLASMA_DESKTOP_SHA256 when that's set.
# Writes OUT_DIR/plugins/plasma/kcms/systemsettings/kcm_touchpad.so and OUT_DIR/touchpad-page.version
# (the plasma-desktop version). Needs a C++ compiler, cmake, extra-cmake-modules and the development
# files of Qt 6, KDE Frameworks 6 (CoreAddons, I18n, KCMUtils, WindowSystem) and KWin's D-Bus
# interfaces, all from the same Arch day as the computers it's for.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
ver=${1:?plasma-desktop version, e.g. 6.8.3}
out=${2:?output folder}
[[ $ver =~ ^6\.[0-9]+\.[0-9]+(\.[0-9]+)?$ ]] || { echo "Not a Plasma 6 version: $ver" >&2; exit 1; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

tarball=${PLASMA_DESKTOP_TARBALL:-}
if [[ -z $tarball ]]; then
  tarball=$work/plasma-desktop-$ver.tar.xz
  curl -fsSL --retry 3 -o "$tarball" "https://download.kde.org/stable/plasma/$ver/plasma-desktop-$ver.tar.xz"
fi
if [[ -n ${PLASMA_DESKTOP_SHA256:-} ]]; then
  echo "$PLASMA_DESKTOP_SHA256  $tarball" | sha256sum -c --quiet - || { echo "The source's checksum is wrong" >&2; exit 1; }
fi

src=$work/plasma-desktop-$ver
tar -xJf "$tarball" -C "$work" "plasma-desktop-$ver/kcms/touchpad" "plasma-desktop-$ver/kcms/libkwindevices"
if ! patch -d "$src" -p1 --forward --no-backup-if-mismatch < "$here/kirkus-clicks.patch"; then
  echo "kirkus-clicks.patch doesn't fit plasma-desktop $ver: update it (see DEVELOPMENT.md)" >&2
  exit 3
fi
cp "$here/kirkusclicks.h" "$here/kirkusclicks.cpp" "$src/kcms/touchpad/"

cmake -S "$here" -B "$work/build" -DPLASMA_DESKTOP_SOURCE="$src" -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF
cmake --build "$work/build" --target kcm_touchpad -j"$(nproc)"

so=$(find "$work/build" -name kcm_touchpad.so -print -quit)
[[ -n $so ]] || { echo "The build made no kcm_touchpad.so" >&2; exit 1; }
mkdir -p "$out/plugins/plasma/kcms/systemsettings"
install -m644 "$so" "$out/plugins/plasma/kcms/systemsettings/kcm_touchpad.so"
strip --strip-unneeded "$out/plugins/plasma/kcms/systemsettings/kcm_touchpad.so"
echo "$ver" > "$out/touchpad-page.version"
echo "Built the Touchpad page for plasma-desktop $ver"
