#!/bin/bash
# Long jump test: does a kirkus computer that hasn't been updated since OLD_DAY update cleanly to this
# version of kirkus?
#
#     sudo tools/long-jump.sh WORK OLD_DAY [OLD_VERSION]
#
# In the folder WORK it sets up a computer as it was on OLD_DAY: Arch's bootstrap from that month,
# kirkus's packages from that day (the installer's list, with the Intel Mac and Btrfs extras), Arch's
# signing keys as they were that day, and, given OLD_VERSION (a release tag), that kirkus release applied
# the way kirk-update applied it. Then the computer "wakes up" today and updates to this folder's version
# as kirk-update does it: this apply-to-installed.sh, with arch-date and arch-date-history as they are
# here. Last, it checks the result: every package at this version's day, no broken dependencies, the
# desktop's programs start, the boot image and the Broadcom Wi-Fi driver are built for the new kernel.
#
# The Long jump test workflow runs it before every weekly release (.github/workflows/long-jump.yml).
# It needs root, about 25 GB in WORK and Arch's servers. Behind an HTTPS proxy that re-signs traffic,
# set KIRK_TEST_CA to its certificate. The computer as it was is kept in WORK/old, and each update runs
# on a copy of it (WORK/root, an overlay), so running this again with the same OLD_DAY only repeats
# the update. Delete WORK to start over.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Run it as root (sudo)."; exit 2; }
(( $# >= 2 )) || { sed -n '2,20p' "$0"; exit 2; }
WORK=$(realpath -m "$1") OLD=$2 OLD_VERSION=${3:-}
REPO=$(cd "$(dirname "$0")/.." && pwd)
MIRRORLIST=$REPO/overlay/installed/usr/local/bin/kirk-mirrorlist
NEW=$(sh "$MIRRORLIST" --read "$REPO/arch-date")
NEW_VERSION=$(date -u +%y.%m.%d)
[[ $OLD =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ && $(date -ud "$OLD" +%F) == "$OLD" ]] || { echo "Not a day: $OLD"; exit 2; }
[[ $OLD < $NEW ]] || { echo "$OLD isn't before this version's day ($NEW)."; exit 2; }
[[ $WORK/ != "$REPO"/* ]] || { echo "WORK can't be inside the project folder."; exit 2; }
for c in curl tar zstd git findmnt chroot; do
  command -v "$c" >/dev/null || { echo "This needs $c."; exit 2; }
done
START=$(date +%s)
mkdir -p "$WORK"
R=$WORK/old     # the computer as it was; the update runs on an overlay of it in $WORK/root

say() { echo; echo "=== $(date -u +%T) $*"; }
retry() {   # the Arch Linux Archive can stall in a big download
  local i
  for i in 1 2 3 4 5; do
    "$@" && return 0
    echo "--- that didn't work (try $i of 5); trying again in 30 seconds"
    sleep 30
  done
  return 1
}

# ------------------------------------------------------------------------------- the test computer
# The test computer's /proc, /sys and /dev, made fresh as arch-chroot makes them. Not bind mounts of
# this computer's own: on a computer whose mounts are shared (systemd's default), unmounting those
# could unmount this computer's own as well, or fail as busy.
mounts() {
  mountpoint -q "$R/proc" || mount -t proc -o nosuid,noexec,nodev proc "$R/proc"
  mountpoint -q "$R/sys" || mount -t sysfs -o nosuid,noexec,nodev,ro sys "$R/sys"
  mountpoint -q "$R/dev" || mount -t devtmpfs -o mode=0755,nosuid udev "$R/dev"
  mkdir -p "$R/dev/pts" "$R/dev/shm"
  mountpoint -q "$R/dev/pts" || mount -t devpts -o mode=0620,gid=5,nosuid,noexec devpts "$R/dev/pts"
  mountpoint -q "$R/dev/shm" || mount -t tmpfs -o mode=1777,nosuid,nodev shm "$R/dev/shm"
  mountpoint -q "$R/run" || mount -t tmpfs -o mode=0755,nosuid,nodev run "$R/run"
  mountpoint -q "$R/tmp" || mount -t tmpfs -o mode=1777,strictatime,nodev,nosuid tmp "$R/tmp"
  cp -L /etc/resolv.conf "$R/etc/resolv.conf"
}
unmount() {
  local r p sig m
  for r in "$WORK/root" "$WORK/old"; do
    [[ -d $r/proc ]] || continue
    # gpg-agent and dirmngr keep running after pacman-key, and a check may leave something behind:
    # stop everything still running in there, so the folder can be unmounted
    for sig in TERM KILL; do
      for p in /proc/[0-9]*; do
        if [[ $(readlink "$p/root" 2>/dev/null) == "$r" ]]; then kill -s "$sig" "${p#/proc/}" 2>/dev/null || true; fi
      done
      sleep 1
    done
    for m in tmp run dev/shm dev/pts dev sys proc; do
      if mountpoint -q "$r/$m"; then umount "$r/$m" || umount -l "$r/$m" || true; fi
    done
  done
  if mountpoint -q "$WORK/root"; then umount "$WORK/root" || echo "Couldn't unmount $WORK/root."; fi
}
# Tidying up never changes the result
trap 'rc=$?; unmount || true; exit $rc' EXIT
# Delete folders, but never anything mounted in them: the test computer has this machine's devices in /dev.
remove() {
  local d
  for d; do
    if findmnt -rn -o TARGET | grep -q "^$d\(/\|\$\)"; then
      echo "Something is still mounted in $d, so it wasn't deleted."; exit 1
    fi
    rm -rf --one-file-system "$d"
  done
}
# In the test computer, as kirk-update's service would run it (plus a proxy, if there is one here).
# Nothing runs there, so systemctl only changes files (enable, disable) and skips the rest (start,
# daemon-reload), as it does in any chroot. LIMIT=SECONDS stops the command after that long.
inside() {
  local -a stop=()
  if [[ -n ${LIMIT:-} ]]; then stop=(timeout -k 30 "$LIMIT"); fi
  "${stop[@]}" chroot "$R" /usr/bin/env -i HOME=/root TERM=dumb LANG=C.UTF-8 SYSTEMD_OFFLINE=1 \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/bin \
    ${HTTPS_PROXY:+HTTPS_PROXY=$HTTPS_PROXY https_proxy=$HTTPS_PROXY http_proxy=$HTTPS_PROXY} \
    ${NO_PROXY:+NO_PROXY=$NO_PROXY no_proxy=$NO_PROXY} "$@"
}

if [[ $(cat "$WORK/old-day" 2>/dev/null) != "$OLD" ]]; then
  say "Setting up a kirkus computer as it was on $OLD"
  unmount
  remove "$R" "$WORK/old-day"
  mkdir -p "$R"
  # Arch's bootstrap from that month (or the month before, if Arch skipped one)
  got=no
  for back in 0 1 2; do
    m=$(date -ud "$(date -ud "$OLD" +%Y-%m-01) -$back month" +%Y.%m.01)
    for ext in tar.zst tar.gz; do
      url=https://archive.archlinux.org/iso/$m/archlinux-bootstrap-$m-x86_64.$ext
      if retry curl -fsSL -o "$WORK/bootstrap.$ext" "$url"; then got=$ext; break 2; fi
    done
  done
  [[ $got != no ]] || { echo "No Arch bootstrap for $OLD in the archive."; exit 1; }
  echo "Arch's bootstrap from $m"
  tar -xpf "$WORK/bootstrap.$got" -C "$R" --strip-components=1 --numeric-owner
  rm -f "$WORK/bootstrap.$got"
  if [[ -n ${KIRK_TEST_CA:-} ]]; then
    install -Dm644 "$KIRK_TEST_CA" "$R/etc/ca-certificates/trust-source/anchors/kirk-test-ca.crt"
  fi
  sed -i 's/^CheckSpace/#CheckSpace/' "$R/etc/pacman.conf"     # / isn't a mount point in here
  sh "$MIRRORLIST" "$OLD" > "$R/etc/pacman.d/mirrorlist"
  mounts
  if [[ -n ${KIRK_TEST_CA:-} ]]; then inside update-ca-trust; fi
  # Arch's keys as they were that day: gpg believes it's that day while the keyring is set up and the
  # packages are checked. (Keys made today would be "from the future" once the clock goes back.)
  mkdir -p "$R/etc/pacman.d/gnupg"
  echo "faked-system-time ${OLD//-/}T120000" > "$R/etc/pacman.d/gnupg/gpg.conf"
  if [[ -n ${HTTPS_PROXY:-} ]]; then echo honor-http-proxy > "$R/etc/pacman.d/gnupg/dirmngr.conf"; fi
  inside pacman-key --init
  inside pacman-key --populate archlinux

  # kirkus's packages: the installer's own list, and what its archinstall setup adds (the KDE Plasma
  # profile, PipeWire, all the open-source graphics drivers), with the extras for an Intel Mac with
  # Broadcom Wi-Fi on Btrfs
  mapfile -t EXTRA < <(sed -n '/^EXTRA_PKGS=(/,/^)/p' "$REPO/overlay/airootfs/usr/local/bin/kirk-install-backend" \
                        | sed '1d;$d; s/#.*//' | tr -s ' \t' '\n' | sed '/^$/d')
  (( ${#EXTRA[@]} > 10 )) || { echo "Couldn't read the installer's package list."; exit 1; }
  PKGS=(base linux linux-firmware "${EXTRA[@]}"
        plasma-meta konsole kate dolphin ark plasma-workspace sddm
        gwenview okular spectacle kde-gtk-config breeze-gtk sddm-kcm xdg-desktop-portal-kde xdg-user-dirs
        pipewire pipewire-alsa pipewire-jack pipewire-pulse gst-plugin-pipewire libpulse wireplumber
        xf86-video-amdgpu xf86-video-ati xf86-video-nouveau vulkan-radeon vulkan-nouveau libva-intel-driver
        intel-ucode thermald vulkan-intel intel-media-driver broadcom-wl-dkms
        btrfs-progs timeshift grub-btrfs inotify-tools)
  say "Installing ${#PKGS[@]} packages from $OLD"
  retry inside pacman -Syu --noconfirm --needed "${PKGS[@]}"
  inside systemctl enable sddm NetworkManager >/dev/null 2>&1 || true

  if [[ -n $OLD_VERSION ]]; then
    say "Installing kirkus $OLD_VERSION on it"
    rm -rf "$R/root/kirkus-old"; mkdir -p "$R/root/kirkus-old"
    git -C "$REPO" archive "$OLD_VERSION" | tar -x -C "$R/root/kirkus-old"
    retry inside env KIRK_VERSION="$OLD_VERSION" KIRK_SNAPSHOT_TAKEN=yes bash /root/kirkus-old/apply-to-installed.sh
  else
    printf 'ARCH_DATE=%s\n' "$OLD" > "$R/etc/kirk-release"
  fi
  echo "$OLD" > "$WORK/old-day"
else
  say "Using the computer from $OLD already in $WORK/old"
fi
unmount

# A copy to update, leaving the old computer as it was
remove "$WORK/upper" "$WORK/work"
mkdir -p "$WORK/upper" "$WORK/work" "$WORK/root"
mount -t overlay overlay -o "lowerdir=$WORK/old,upperdir=$WORK/upper,workdir=$WORK/work" "$WORK/root"
R=$WORK/root
mounts

# ------------------------------------------------------------------------------------- the update
# Now it's today: the keys are judged by today's clock, as on a computer that was switched off.
sed -i '/^faked-system-time/d' "$R/etc/pacman.d/gnupg/gpg.conf"
inside gpgconf --homedir /etc/pacman.d/gnupg --kill all >/dev/null 2>&1 || true
rm -rf "$R/root/kirkus-new"; mkdir -p "$R/root/kirkus-new"
tar -C "$REPO" --exclude=./.git -cf - . | tar -C "$R/root/kirkus-new" -xf -
touch "$R/root/update-started"
say "Updating to this version (Arch packages from $NEW), as kirk-update does"
set +e
inside env KIRK_VERSION="$NEW_VERSION" KIRK_SNAPSHOT_TAKEN=yes bash /root/kirkus-new/apply-to-installed.sh 2>&1 \
  | tee "$WORK/update.log"
rc=${PIPESTATUS[0]}
set -e

# -------------------------------------------------------------------------------------- the checks
say "Checking the result"
failed=0
check() {   # check DESCRIPTION COMMAND...  (a command in the test computer gets 5 minutes)
  local what=$1; shift
  if LIMIT=300 "$@" >"$WORK/check.out" 2>&1; then echo "ok      $what"
  else echo "FAILED  $what"; sed 's/^/          /' "$WORK/check.out" | tail -n 15; failed=$((failed + 1)); fi
}
release_key() { sed -n "s/^$1=//p" "$R/etc/kirk-release" 2>/dev/null | tail -1; }
kernel=$(inside pacman -Q linux | awk '{print $2}' | sed 's/\.arch/-arch/')
check "apply-to-installed.sh finished" test "$rc" = 0
check "kirkus $NEW_VERSION is recorded" test "$(release_key VERSION)" = "$NEW_VERSION"
check "the packages are from $NEW" test "$(release_key ARCH_DATE)" = "$NEW"
check "nothing is left to update" bash -c "[[ -z \$(chroot '$R' pacman -Qqu) ]]"
check "no package is missing what it needs" inside pacman -Dk
check "the boot image was rebuilt" test "$R/boot/initramfs-linux.img" -nt "$R/root/update-started"
check "the Wi-Fi driver is built for linux $kernel" bash -c "ls '$R/usr/lib/modules/$kernel'/updates/dkms/wl.ko*"
check "Plasma starts" inside env QT_QPA_PLATFORM=offscreen plasmashell --version
check "KWin starts" inside kwin_wayland --version
check "System Settings starts" inside env QT_QPA_PLATFORM=offscreen systemsettings --version
check "kirkus's windows can start (PyQt6)" inside python3 -c 'from PyQt6 import QtWidgets'
# (sddm has no --version: it would start the login screen)
check "the login screen has everything it needs" \
  inside bash -c '! ldd /usr/bin/sddm /usr/bin/sddm-greeter-qt6 /usr/lib/sddm/sddm-helper | grep -F "not found"'
check "GRUB is there" inside grub-install --version
check "kirk-update runs" inside kirk-update --status

mins=$(( ($(date +%s) - START) / 60 ))
steps=$(grep -o 'Catching up in [0-9]* steps: .*' "$WORK/update.log" | head -1 || true)
{
  echo "### Long jump from $OLD${OLD_VERSION:+ (kirkus $OLD_VERSION)} to $NEW"
  echo
  if (( failed == 0 )); then echo "Updated cleanly. ${steps:-One step.} ($mins minutes)"
  else echo "**$failed check(s) failed.** ${steps:-One step.} The log has the details."; fi
} > "$WORK/summary.md"
cat "$WORK/summary.md"
(( failed == 0 ))
