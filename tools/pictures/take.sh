#!/bin/bash
# Takes the pictures of kirkus on its GitHub page and website: the desktop in dark and light mode, the
# launcher, Quick Settings, System Update, the lock screen, the live USB's start screen and the boot menu.
# They're real, except for what's on them: the files, networks, battery and snapshots are made up.
#
#     tools/pictures/take.sh ACCOUNT KIRKSHELL OUT [PART...]
#
# Run as root on a throwaway Arch Linux that kirkshell/ci.sh has been through; the Pictures workflow does all
# of it. ACCOUNT has the desktop set up; KIRKSHELL is Kirkshell's project, for its test session with the real
# Hyprland (tests/session). In OUT each picture is a .webp for the web and the whole screen as a .png.
# PART: dark, light, start-screen, boot-menu (all of them, unless given).
#
# The desktop's icons are Conflux by MoshiurRahmanAdib: name them wherever the pictures are shown.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
account=${1:?the account to take them in} kirkshell=${2:?the folder with the Kirkshell project} out=${3:?a folder}
shift 3
parts=("$@")
(( ${#parts[@]} )) || parts=(dark light start-screen boot-menu)
home=$(getent passwd "$account" | cut -d: -f6)

pacman -S --needed --noconfirm --noprogressbar gcc pkgconf python-dbusmock imagemagick libwebp cliphist \
  firefox konsole dolphin kdegraphics-thumbnailers kate gwenview okular discover fastfetch kdialog python-pyqt6 timeshift \
  openbox xorg-server-xvfb xorg-xsetroot breeze breeze-icons noto-fonts \
  grub mtools dosfstools qemu-system-x86 edk2-ovmf > /tmp/pictures-packages.log 2>&1 \
  || { cat /tmp/pictures-packages.log; exit 1; }
# (dates the American way, as most people's first look at kirkus will have them)
localedef -i en_US -f UTF-8 en_US.UTF-8

# This is a new version of kirkus, on a computer that has had it for a while
version=$(date +%y.%m.%d) day=$(sh /usr/local/bin/kirk-mirrorlist --read "$here/../../arch-date")
printf 'VERSION=%s\nARCH_DATE=%s\n' "$version" "$day" > /etc/kirk-release
/usr/local/bin/kirk-branding
usermod -c Kirk "$account"

t=$(mktemp -d /tmp/pictures.XXXX)
chmod 755 "$t"
jobs=()
trap 'kill "${jobs[@]}" 2>/dev/null || true; rm -rf -- "$t"' EXIT
mkdir -p "$out" "$t"/{bin,out,system/bin,system/run/kirkus,system/var/log/kirkus,github/"$version"}

# What System Update shows
before=$(date -d '7 days ago' +%y.%m.%d)
cat > "$t/system/bin/kirk-update" <<END
#!/bin/sh
printf '%s\n' VERSION=$version ARCH_DATE=$day SOURCE=$version AUTO=yes LAST_UPDATE=$(date -d '3 hours ago' +%s) \\
  PREVIOUS=$before SKIP= RESTART=no FS=btrfs REPO=goseahawk/kirkus ARCH_MODE=no
END
echo "[{\"tag_name\": \"$version\", \"body\": \"\", \"published_at\": \"$(date -u +%FT%TZ)\"}]" > "$t/github/releases.json"
echo "$day" > "$t/github/$version/arch-date"
# A screen with a brightness
cat > "$t/bin/brightnessctl" <<'END'
#!/bin/sh
case "$*" in *kbd*) ;; *backlight*) echo "panel,backlight,722,71%,1017" ;; esac
END
chmod 755 "$t"/bin/* "$t"/system/bin/*
cp "$here/computer.py" "$here/scenes.sh" "$t/"
chown -R "$account:" "$t"

as_account() {
  runuser -u "$account" -- env -i -C "$home" HOME="$home" USER="$account" LOGNAME="$account" SHELL=/bin/bash \
    LANG=en_US.UTF-8 PATH="$t/bin:/usr/local/bin:/usr/bin" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$t/laptop" \
    KIRK_TEST_ROOT="$t/system" KIRK_TEST_BIN="$t/system/bin" KIRK_TEST_GITHUB="$t/github" "$@"
}
desktop() {   # desktop MODE
  as_account LIKE="$home" SIZE=2880x1800 SCALE=2 NOSHELL=1 OUT="$t/out" PLUGINS=/usr/lib/kirkus/kirkshell/plugins \
    MODE="$1" PICTURES="${PICTURES:-}" bash "$kirkshell/tests/session/run.sh" "$t/scenes.sh"
}

# For a web page, like those of the desktop: with round corners and a thin edge
web() {       # web NAME PART_OF_IT (as WIDTHxHEIGHT+X+Y)
  magick "$t/out/$1.png" -crop "$2" +repage -resize '1600x1000!' -alpha set \
    \( -size 1600x1000 xc:none -fill white -draw "roundrectangle 0,0 1599,999 22,22" \) \
    -compose DstIn -composite -compose Over -fill none -stroke '#80808066' -strokewidth 2 \
    -draw "roundrectangle 1,1 1598,998 21,21" -strip -quality 88 -define webp:method=6 "$t/out/$1.webp"
}

for part in "${parts[@]}"; do
  echo "== $part"
  case $part in
    dark | light)
      if [[ ! -S $t/laptop ]]; then
        as_account dbus-daemon --session --nofork --address="unix:path=$t/laptop" > "$t/bus.log" 2>&1 & jobs+=($!)
        for _ in $(seq 50); do if [[ -S $t/laptop ]]; then break; fi; sleep 0.1; done
        as_account python3 "$t/computer.py" "unix:path=$t/laptop" > "$t/computer.log" 2>&1 & jobs+=($!)
        for _ in $(seq 100); do if grep -qs ready "$t/computer.log"; then break; fi; sleep 0.1; done
        grep -q ready "$t/computer.log" || { cat "$t/computer.log" >&2; exit 1; }
      fi
      desktop "$part" ;;
    start-screen) bash "$here/start-screen.sh" "$t/out"; web start-screen 1920x1200+480+190 ;;
    boot-menu) bash "$here/boot-menu.sh" "$t/out"; web boot-menu 960x600+240+290 ;;
    *) echo "There is no part $part." >&2; exit 2 ;;
  esac
  cp --no-preserve=ownership "$t"/out/* "$out/"
done
ls -l "$out"
