#!/usr/bin/env bash
# Updates an installed kirkus system to this version of the project, without reinstalling.
#
# Run it from the project folder on the installed system:
#     sudo ./apply-to-installed.sh
#
# kirk-update runs it for each new kirkus version (see UPDATING.md). The version it records is
# today's date, or set KIRK_VERSION=26.11.18 to choose it.
#
# It brings the Arch packages to the day this version names (arch-date), then installs the same files
# and settings as the installer: the desktop (Kirkshell), branding, boot splash, GRUB theme, login screen,
# updates, firewall and hardware support. When the grub package has changed, it puts the same version of
# GRUB on the EFI partition, in the place your computer already starts it from (kirk-grub-update), so the
# way your computer boots stays as it is. Safe to run again.
#
# KIRK_ALLOW_DOWNGRADE=yes also takes packages newer than that day back to it (kirk-update --goto,
# going back to an earlier version). KIRK_SNAPSHOT_TAKEN=yes skips the snapshot (kirk-update takes one).
set -euo pipefail
[[ $EUID -eq 0 ]] || exec sudo KIRK_VERSION="${KIRK_VERSION:-}" "$0" "$@"

VERSION=${KIRK_VERSION:-$(date +%y.%m.%d)}
[[ $VERSION =~ ^[0-9]{2}\.[0-9]{2}\.[0-9]{2}(\.[0-9]+)?$ ]] || { echo "Bad version '$VERSION': use YY.MM.DD or YY.MM.DD.N, e.g. 26.11.18 or 26.11.18.1"; exit 1; }
BRAND="kirkus $VERSION"
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=$HERE/overlay/installed
HW=$HERE/overlay/hardware
[[ -d $SRC && -d $HW ]] || { echo "Run this from inside the project folder."; exit 1; }

# Copy a tree onto /, file by file, owned by root. Programs get 755, everything else 644. Directories
# that already exist keep their permissions. Files listed in KEEP are only installed if missing, so your
# own settings in them survive updates (the last two: which login screen there is). Kirkshell's folder isn't
# copied here: see place_kirkshell.
KEEP=(etc/kirk-update.conf etc/sddm.conf.d/00-kirkus.conf etc/sddm.conf.d/zz-kirkshell-theme.conf)
copy_tree() {
  local from=$1 rel mode k skip
  while IFS= read -r -d '' rel; do
    rel=${rel#./}
    skip=no
    for k in "${KEEP[@]}"; do [[ $rel == "$k" && -e /$rel ]] && skip=yes; done
    [[ $skip == yes ]] && continue
    if [[ -L $from/$rel ]]; then      # (System Update's links to Kirkshell's parts)
      mkdir -p "$(dirname "/$rel")"
      ln -sfnT "$(readlink "$from/$rel")" "/$rel"
      continue
    fi
    case $rel in
      usr/local/bin/*|usr/local/lib/*|usr/lib/systemd/system-sleep/*|etc/grub.d/*) mode=755 ;;
      etc/NetworkManager/dispatcher.d/*) mode=755 ;;
      *) mode=644 ;;
    esac
    install -D -o root -g root -m "$mode" "$from/$rel" "/$rel"
  done < <(cd "$from" && find . -path ./usr/share/kirkshell -prune -o \( -type f -o -type l \) -print0)
}

# Kirkshell's folder is swapped in whole. A desktop that's running watches the files it started with, and
# would start using new ones halfway through a copy; this way it keeps its own until the next login. They're
# removed when the computer starts (usr/lib/tmpfiles.d/kirkshell.conf).
place_kirkshell() {
  local to=/usr/share/kirkshell new=/usr/share/.kirkshell-new
  if diff -rq "$SRC/usr/share/kirkshell" "$to" >/dev/null 2>&1; then return; fi
  rm -rf "$new"
  cp -r "$SRC/usr/share/kirkshell" "$new"
  chown -R root:root "$new"
  chmod -R u=rwX,go=rX "$new"
  if [[ -e $to ]]; then mv -T "$to" "/usr/share/.kirkshell-old-$(date +%s)"; fi
  mv -T "$new" "$to"
}

# ---------------------------------------------------------------------------------------- hardware
eval "$(sh "$SRC"/usr/local/bin/kirk-detect)"
echo "This computer: $(sh "$SRC"/usr/local/bin/kirk-detect --summary)"

# --------------------------------------------------------------------------------------- snapshot
# On Btrfs, a snapshot before anything changes, so this can be undone from the boot menu.
if [[ ${KIRK_SNAPSHOT_TAKEN:-no} != yes && $(findmnt -no FSTYPE /) == btrfs && -f /etc/timeshift/timeshift.json ]] \
   && command -v timeshift >/dev/null; then
  if timeshift --create --comments "Before kirkus $VERSION" --tags D --scripted >/dev/null 2>&1; then
    echo "Timeshift snapshot taken."
    touch /var/lib/kirk-last-presnapshot    # so the pacman hook doesn't take another
  else
    echo "(snapshot skipped)"
  fi
fi

# ---------------------------------------------------------------------------------------- packages
# This version uses the Arch Linux packages of one day (arch-date). Point pacman there, then bring the
# whole system to that day, adding anything kirkus needs that's missing. In Arch mode (System Update),
# pacman points at Arch's mirrors instead, for the newest packages, and never goes back.
#
# A computer that has been off for a long time catches up in steps: when its packages are more than
# STEP_DAYS older than the day it's going to, it moves through days that earlier kirkus versions used
# (arch-date-history), at most STEP_DAYS apart, so that no jump is bigger than what's tested before
# every release (.github/workflows/long-jump.yml).
STEP_DAYS=183
ARCH_DATE=$(sh "$SRC/usr/local/bin/kirk-mirrorlist" --read "$HERE/arch-date")
ARCH_MODE=$(sed -n 's/^ARCH_MODE=//p' /etc/kirk-update.conf 2>/dev/null | tail -1 || true)
if [[ $ARCH_MODE == yes ]]; then
  echo "== packages: Arch mode, the newest from Arch Linux =="
  KIRK_ALLOW_DOWNGRADE=no
else
  echo "== packages: Arch Linux as of $ARCH_DATE =="
fi
# The desktop: Kirkshell's packages (from kirkus's copy of it), and what kirkus adds
mapfile -t DESKTOP < <(sed 's/[<>=].*//' "$SRC/usr/share/kirkshell/packages")
DESKTOP+=(sddm plasma-firewall plasma-systemmonitor kimageformats kio-fuse qqc2-desktop-style
          noto-fonts-emoji xorg-xhost)
# (sof-firmware and alsa-firmware: what some sound cards need, newer laptops' above all)
PKGS=("${DESKTOP[@]}" linux-firmware sof-firmware alsa-firmware fastfetch discover flatpak xf86-input-libinput
      plymouth bolt power-profiles-daemon zram-generator ufw python)
case $KIRK_CPU in
  intel) PKGS+=(intel-ucode thermald) ;;
  amd)   PKGS+=(amd-ucode) ;;
esac
[[ $KIRK_GPU_INTEL == yes ]] && PKGS+=(vulkan-intel intel-media-driver)
[[ $KIRK_GPU_AMD == yes ]] && PKGS+=(vulkan-radeon)
[[ $KIRK_BROADCOM_WL == yes ]] && PKGS+=(broadcom-wl-dkms)
# Only the missing ones: "pacman -S" on an installed package would take it back to that day on its own.
MISSING=()
for p in "${PKGS[@]}"; do pacman -Qq "$p" >/dev/null 2>&1 || MISSING+=("$p"); done

set_release_key() {   # KEY VALUE in /etc/kirk-release, read by kirk-branding and kirk-update
  touch /etc/kirk-release
  if grep -q "^$1=" /etc/kirk-release; then sed -i "s|^$1=.*|$1=$2|" /etc/kirk-release
  else echo "$1=$2" >> /etc/kirk-release; fi
}
days_between() { echo $(( ($(date -ud "$2" +%s) - $(date -ud "$1" +%s)) / 86400 )); }

# The day this computer's packages are from: its kirkus version's day; in Arch mode, or before kirkus
# chose its packages, the day of its last full upgrade.
packages_day() {
  local d=""
  [[ $ARCH_MODE == yes ]] || d=$(sed -n 's/^ARCH_DATE=//p' /etc/kirk-release 2>/dev/null | head -1 || true)
  [[ $d =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] \
    || d=$(grep -a 'starting full system upgrade' /var/log/pacman.log 2>/dev/null | tail -1 \
             | grep -oE '^\[[0-9]{4}-[0-9]{2}-[0-9]{2}' | tr -d '[' || true)
  echo "$d"
}

# steps FROM TO: the days to move through, oldest first, ending with TO. From each day, the latest
# day in arch-date-history that's at most STEP_DAYS on (or, if there's none, the next one after).
steps() {
  local from=$1 to=$2 d best
  local -a known=()
  [[ -f $HERE/arch-date-history ]] && mapfile -t known < <(grep -Ex '[0-9]{4}-[0-9]{2}-[0-9]{2}' "$HERE/arch-date-history" | sort -u)
  while [[ $from =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] && (( $(days_between "$from" "$to") > STEP_DAYS )); do
    best=""
    for d in "${known[@]}"; do
      [[ $d > $from && $d < $to ]] || continue
      if (( $(days_between "$from" "$d") <= STEP_DAYS )); then best=$d
      else [[ -z $best ]] && best=$d; break; fi
    done
    [[ -n $best ]] || break
    echo "$best"
    from=$best
  done
  echo "$to"
}

# pacman, tried up to three times: the Arch Linux Archive can stall during a big download (pacman
# keeps what it got), and on a computer that has been off for months some of Arch's signing keys can
# have expired since. Arch's own archlinux-keyring-wkd-sync renews them from archlinux.org.
KEYS_RENEWED=no
pacman_tries() {
  local try
  for try in 1 2 3; do
    pacman "$@" && return 0
    (( try < 3 )) || break
    if [[ $KEYS_RENEWED == no ]] && command -v archlinux-keyring-wkd-sync >/dev/null; then
      echo "Renewing Arch Linux's signing keys from archlinux.org, then trying again..."
      archlinux-keyring-wkd-sync >/dev/null 2>&1 || true   # a few keys can't be renewed; that's fine
      KEYS_RENEWED=yes
    else
      echo "Trying again in a minute..."
      sleep 60
    fi
  done
  return 1
}

# Packages Arch has dropped, that were only installed for other Arch packages: removed before upgrading
# when everything that needs them is being upgraded too (or nothing does), since Arch's newer versions
# don't need them. Kept, they'd block newer versions of the libraries they were built against ("installing
# icu breaks dependency required by freerdp2"). Anything you installed yourself, or built (the AUR), and
# anything still needed by something not being upgraded, is left alone.
drop_gone_deps() {
  local -a gone=()
  local -A newer=() cand=() req=()
  local name who r changed
  mapfile -t gone < <(pacman -Qdmq 2>/dev/null)
  (( ${#gone[@]} )) || return 0
  while read -r name; do newer[$name]=1; done < <(pacman -Qqu 2>/dev/null)
  while IFS=$'\t' read -r name who r; do
    if [[ $who == *@archlinux.org* ]]; then cand[$name]=1; req[$name]=$r; fi
  done < <(LC_ALL=C pacman -Qi "${gone[@]}" | awk '
    /^Name / { name = $3 }
    /^Packager / { sub(/^Packager *: */, ""); who[name] = $0 }
    /^[A-Za-z]/ { inreq = ($1 == "Required" && $2 == "By"); if (inreq) { sub(/^Required By *: */, ""); req[name] = $0 }; next }
    inreq { req[name] = req[name] " " $0 }
    END { for (n in who) print n "\t" who[n] "\t" req[n] }')
  changed=yes
  while [[ $changed == yes ]]; do
    changed=no
    for name in "${!cand[@]}"; do
      for r in ${req[$name]:-}; do
        [[ $r == None || -n ${newer[$r]:-} || -n ${cand[$r]:-} ]] && continue
        unset "cand[$name]"; changed=yes; break
      done
    done
  done
  (( ${#cand[@]} )) || return 0
  echo "Removing packages Arch no longer has, which nothing will need: ${!cand[*]}"
  pacman -Rdd --noconfirm "${!cand[@]}"
}

# Package files downloaded on the way to a later day and no longer installed: removed after each step
# of a catch-up, so a computer that's far behind doesn't fill its disk. Files that were there before
# are left alone.
CACHE_DIR=/var/cache/pacman/pkg
CACHE_BEFORE=$(mktemp)
ls -1 "$CACHE_DIR" > "$CACHE_BEFORE" 2>/dev/null || true
tidy_cache() {
  local f file base rel ver name
  local -A have=()
  while read -r name ver; do have[$name]=$ver; done < <(pacman -Q)
  for f in "$CACHE_DIR"/*.pkg.tar.*; do
    file=${f##*/}
    [[ -f $f && $file != *.sig && $file != *.part ]] || continue
    grep -qxF "$file" "$CACHE_BEFORE" && continue
    base=${file%.pkg.tar.*}; base=${base%-*}          # name-ver-rel (arch removed)
    rel=${base##*-}; base=${base%-*}
    ver=${base##*-}; name=${base%-*}
    [[ ${have[$name]:-} == "$ver-$rel" ]] && continue
    rm -f "$f" "$f.sig"
  done
  return 0
}

# Manual steps from Arch's news (archlinux.org/news), done in each step that needs them: the step's
# packages are downloaded by then, so nothing is left half done if the internet goes. Like every
# one-time fix in this script, they stay here for good, and each must be safe on any kirkus computer,
# however old, and when run again: check the installed version, not the day. A fix can name packages
# for the step to install (STEP_ADD).
STEP_ADD=()
before_step() {   # before_step DAY: the day this step goes to (today's, in Arch mode)
  local have new
  # 2025-06-21: linux-firmware was split into a package per vendor, whose files clash with the old
  # package's. Remove the old one, then install the new one.
  have=$(pacman -Q linux-firmware 2>/dev/null | awk '{print $2}' || true)
  new=$(LC_ALL=C pacman -Si linux-firmware 2>/dev/null | awk '/^Version/ {print $3; exit}' || true)
  if [[ -n $have && -n $new ]] \
     && (( $(vercmp "$have" 20250613.12fe085f-5) < 0 && $(vercmp "$new" 20250613.12fe085f-5) >= 0 )); then
    pacman -Rdd --noconfirm linux-firmware
    STEP_ADD+=(linux-firmware)
  fi
  return 0
}

# 2026-12-24: gcc-libs is only a list of the libraries it was split into, and goes with Arch's next gcc.
# Nothing from Arch needs it any more, so drop_gone_deps removes it then. But something you built (the AUR)
# may still need it, and if the new gcc replaces it, pacman refuses the whole update. So once Arch no longer
# has it, pacman leaves it as it is. (kirk-update does the same.)
LEAVE=()
leave_gcc_libs() {
  LEAVE=()
  if pacman -Qq gcc-libs >/dev/null 2>&1 && ! pacman -Si gcc-libs >/dev/null 2>&1; then
    LEAVE=(--ignore gcc-libs)
  fi
}

ML=/etc/pacman.d/mirrorlist
PREV_ML=$(mktemp)
cp "$ML" "$PREV_ML" 2>/dev/null || true
UPGRADE=-Su
if [[ ${KIRK_ALLOW_DOWNGRADE:-no} == yes ]]; then UPGRADE=-Suu; fi   # going back: take newer ones back too
pkgs_ok=yes
mapfile -t STEPS < <(steps "$(packages_day)" "$ARCH_DATE")
if (( ${#STEPS[@]} == 0 )); then STEPS=("$ARCH_DATE"); fi
n=${#STEPS[@]}
if (( n > 1 )); then
  echo "This computer's packages are from $(packages_day). Catching up in $n steps: ${STEPS[*]}"
fi
for i in "${!STEPS[@]}"; do
  day=${STEPS[i]} last=no
  if (( i == n - 1 )); then last=yes; fi
  if [[ $last == yes && $ARCH_MODE == yes ]]; then day=--arch; fi
  if (( n > 1 )); then
    if [[ $day == --arch ]]; then echo "== step $((i + 1)) of $n: the newest from Arch Linux =="
    else echo "== step $((i + 1)) of $n: Arch Linux as of $day =="; fi
  fi
  # one snapshot before the whole update: keep the pacman hook from taking more along the way
  if [[ -n $(find /var/lib/kirk-last-presnapshot -mmin -120 2>/dev/null) ]]; then
    touch /var/lib/kirk-last-presnapshot
  fi
  # (-yy: with one y, pacman keeps the lists it has when that day's are older, and nothing goes back)
  sh "$SRC/usr/local/bin/kirk-mirrorlist" "$day" > "$ML.kirkus-new" && mv "$ML.kirkus-new" "$ML" \
    && pacman_tries -Syy --noconfirm || { pkgs_ok=no; break; }
  # the keyring first, so packages signed with newer keys install
  if pacman -Qqu archlinux-keyring >/dev/null 2>&1; then
    pacman_tries -S --noconfirm archlinux-keyring || { pkgs_ok=no; break; }
  fi
  drop_gone_deps || { pkgs_ok=no; break; }
  leave_gcc_libs
  # everything this step installs, downloaded before anything is changed
  up=-Su targets=()
  if [[ $last == yes ]]; then up=$UPGRADE targets=("${MISSING[@]}"); fi
  pacman_tries "${up}w" --noconfirm "${LEAVE[@]}" "${targets[@]}" || { pkgs_ok=no; break; }
  STEP_ADD=()
  before_step "${day/#--arch/$(date -u +%F)}"
  pacman_tries "$up" --noconfirm "${LEAVE[@]}" "${targets[@]}" "${STEP_ADD[@]}" || { pkgs_ok=no; break; }
  if [[ $last == no ]]; then
    # This computer is now on that day. If a later step fails, it stays there and goes on from it.
    [[ $ARCH_MODE == yes ]] || set_release_key ARCH_DATE "$day"
    cp "$ML" "$PREV_ML"
  fi
  if (( n > 1 )); then tidy_cache; fi
done
rm -f "$CACHE_BEFORE"
if [[ $pkgs_ok != yes ]]; then
  echo "Updating the packages failed. Putting the previous package source back; nothing else was changed."
  [[ -s $PREV_ML ]] && cp "$PREV_ML" "$ML"
  pacman -Syy --noconfirm >/dev/null 2>&1 || true
  rm -f "$PREV_ML"
  exit 1
fi
rm -f "$PREV_ML"

# ------------------------------------------------------------------------------------------- files
echo "== kirkus files =="
# Theme folders belong to kirkus entirely, and Kirkshell's parts come only with kirkus: replace them, so
# files a newer version dropped go too.
rm -rf /usr/share/plymouth/themes/kirkus /boot/grub/themes/kirkus /usr/share/sddm/themes/kirkus \
       /usr/share/icons/kirkus /usr/share/icons/kirkus-light /usr/share/wallpapers/kirkus \
       /usr/share/kirkus /usr/lib/kirkus/kirkshell /usr/lib/systemd/user/kirkshell-*
if [[ -d $SRC/usr/share/sddm/themes/kirkshell && -d /usr/share/sddm/themes/kirkshell ]]; then
  # (all but your own changes to it)
  find /usr/share/sddm/themes/kirkshell -mindepth 1 ! -name theme.conf.user -delete || true
fi
copy_tree "$SRC"
place_kirkshell
[[ $KIRK_BROADCOM_WL == yes ]] && copy_tree "$HW"/broadcom-wl
[[ $KIRK_IS_MAC == yes ]] && copy_tree "$HW"/mac
systemctl daemon-reload
# kirkus's folders that the desktop watches (usr/lib/tmpfiles.d/kirkus.conf), there from now on and not only
# after a restart: what appears in a folder that wasn't there as the desktop started goes unseen
systemd-tmpfiles --create kirkus.conf >/dev/null 2>&1 || true

# version and hardware, read by kirk-branding and kirk-update
set_release_key VERSION "$VERSION"
set_release_key ARCH_DATE "$ARCH_DATE"
set_release_key HW_MAC "$KIRK_IS_MAC"
set_release_key HW_BROADCOM_WL "$KIRK_BROADCOM_WL"
/usr/local/bin/kirk-branding

# ---------------------------------------------------------------------------------------- services
systemctl enable power-profiles-daemon.service || true
if [[ $KIRK_CPU == intel ]]; then systemctl enable thermald.service || true; fi
if [[ $KIRK_IS_MAC == yes ]]; then systemctl enable --now mac-fix-wakeup.service || true; fi
# firewall: turned on once (see kirk-firewall-setup); after that it's left as you set it
systemctl enable --now kirk-firewall-setup.service || true
# grub-btrfsd picks up its Timeshift settings on restart
systemctl try-restart grub-btrfsd.service 2>/dev/null || true
# automatic updates, unless you've turned them off ("notify" needs the timer too: it looks for new versions)
if grep -q '^AUTO_SYSTEM_UPDATE=no\>' /etc/kirk-update.conf 2>/dev/null; then
  systemctl disable --now kirk-auto-update.timer 2>/dev/null || true
else
  systemctl enable --now kirk-auto-update.timer || true
fi

# ----------------------------------------------------------------------------------- desktop & apps
echo "== desktop =="
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo \
  || echo "Could not add Flathub (offline?). Run this again later to add it."
/usr/local/bin/kirk-install-fonts || true
/usr/local/bin/kirk-keyboard-default || true
for d in hicolor kirkus kirkus-light; do gtk-update-icon-cache -q -t -f /usr/share/icons/$d 2>/dev/null || true; done

# ----------------------------------------------------------------------------- from Plasma to Kirkshell
# kirkus's desktop was KDE Plasma until December 2026. A computer from then gets Kirkshell beside it, as
# the one the login screen picks. Once Kirkshell is in use, an update takes Plasma away. Each of the two
# happens once and leaves a mark (the installer leaves both), so what you pick or install after that stays.
CHOSEN=/var/lib/kirk-kirkshell-default
GONE=/var/lib/kirk-plasma-removed

pick_kirkshell() {
  local session=/usr/local/share/wayland-sessions/kirkshell.desktop state=/var/lib/sddm/state.conf f
  # what the login screen starts with: the session used last
  [[ -e $state ]] || install -o sddm -g sddm -m 644 /dev/null "$state" || return
  if grep -q '^Session=' "$state"; then sed -i "s|^Session=.*|Session=$session|" "$state"
  elif grep -qx '\[Last\]' "$state"; then sed -i "/^\[Last\]$/a Session=$session" "$state"
  else printf '[Last]\nSession=%s\n' "$session" >> "$state"; fi
  # logging in automatically
  for f in /etc/sddm.conf /etc/sddm.conf.d/*.conf; do
    [[ -f $f ]] || continue
    sed -i -E '/^\[Autologin\]/,/^\[/s/^Session=plasma.*/Session=kirkshell.desktop/' "$f"
  done
}

# Is Kirkshell somebody's desktop right now, and Plasma nobody's?
kirkshell_in_use() {
  local p
  if pgrep -x 'plasmashell|ksmserver|startplasma-way|startplasma-x11' >/dev/null; then return 1; fi
  for p in $(pgrep -ix hyprland); do
    if grep -qsz '^KIRKSHELL_DIR=' "/proc/$p/environ"; then return 0; fi
  done
  return 1
}

take_plasma_away() {
  local p
  local -a keep out=()
  local -A have=()
  while read -r p; do have[$p]=yes; done < <(pacman -Qq)
  # In Arch's "plasma" group, but not part of Plasma itself: these work on their own, and stay.
  local -A stay=([bluedevil]=1 [breeze]=1 [breeze-cursors]=1 [breeze-gtk]=1 [discover]=1 [kde-cli-tools]=1
                 [kde-gtk-config]=1 [kwallet-pam]=1 [plasma-firewall]=1 [plasma-systemmonitor]=1)
  while read -r p; do
    if [[ -n ${have[$p]:-} && -z ${stay[$p]:-} ]]; then out+=("$p"); fi
  done < <({ pacman -Qqg plasma; printf '%s\n' plasma-meta plasma-desktop plasma-workspace kwin systemsettings; } 2>/dev/null | sort -u)
  (( ${#out[@]} )) || return 0
  # What was only installed for Plasma goes with it. Not what Kirkshell and kirkus use, spell checking in
  # other apps, nor what an internet connection needs:
  mapfile -t keep < "$SRC/usr/share/kirkshell/packages-kept"
  keep+=("${PKGS[@]}" "${!stay[@]}" hunspell)
  if grep -qsE '^type=(gsm|cdma)' /etc/NetworkManager/system-connections/*; then
    keep+=(modemmanager mobile-broadband-provider-info usb_modeswitch)
  fi
  if grep -qs '^type=pppoe' /etc/NetworkManager/system-connections/*; then keep+=(ppp); fi
  mapfile -t keep < <(for p in "${keep[@]}"; do if [[ -n ${have[$p]:-} ]]; then echo "$p"; fi; done | sort -u)
  pacman -D --asexplicit "${keep[@]}" >/dev/null && pacman -Rsu --noconfirm "${out[@]}"
}

if [[ ! -e $CHOSEN ]]; then
  if pick_kirkshell; then
    echo "Kirkshell is the desktop from the next login on."
    touch "$CHOSEN"
  else
    echo "WARNING: couldn't make Kirkshell the login screen's choice. Pick it there, at the bottom left."
  fi
fi
# (not while going back to an earlier version: then something didn't work, and Plasma may be of use)
if [[ ! -e $GONE && ${KIRK_ALLOW_DOWNGRADE:-no} != yes ]] && kirkshell_in_use; then
  if grep -qsF '[EncryptedDevices]' /home/*/.config/plasmavaultrc; then
    echo "KDE Plasma stays: an account has a Plasma Vault, and only Plasma can open it. Once its files are"
    echo "somewhere else and the vault is deleted, the next update removes Plasma."
  else
    echo "Removing KDE Plasma, which Kirkshell has replaced:"
    if take_plasma_away; then
      touch "$GONE"
    else
      echo "WARNING: Plasma couldn't be removed. Kirkshell works all the same; the next update tries again."
    fi
  fi
fi
# kirkus's look for Plasma: there for as long as Plasma is
if pacman -Qq plasma-workspace >/dev/null 2>&1; then
  if [[ -d /usr/share/plasma/look-and-feel/org.kirkus.splash ]]; then
    cat >> /etc/xdg/kdeglobals <<'EOK'

# kirkus: KDE Plasma's, for as long as this computer has it (apply-to-installed.sh)
[KDE]
DefaultDarkLookAndFeel=org.kirkus.splash
DefaultLightLookAndFeel=org.kirkus.light
LookAndFeelPackage=org.kirkus.splash

[KDE Control Module Restrictions][$i]
kcm_updates=false
EOK
  fi
else
  rm -rf /usr/share/plasma/look-and-feel/org.kirkus.splash /usr/share/plasma/look-and-feel/org.kirkus.light \
         /usr/share/plasma/desktoptheme/kirkus /usr/lib/kirkus/plugins /usr/lib/kirkus/touchpad-page.version
fi

# ------------------------------------------------------------------------------------- boot splash
echo "== boot splash =="
# Rebuilding the boot image on a system that boots fine today (the snapshot at the top covers it):
# keep a copy of mkinitcpio.conf, and put it back automatically if the rebuild fails.
SPLASH_OK=no
cp /etc/mkinitcpio.conf /etc/mkinitcpio.conf.kirkus-backup
sed -i -E '/^HOOKS=/{/[( ]plymouth[ )]/!s/([( ])(udev|systemd)([ )])/\1\2 plymouth\3/}' /etc/mkinitcpio.conf
if ! grep -qE '^HOOKS=.*[( ]plymouth[ )]' /etc/mkinitcpio.conf; then
  echo "WARNING: couldn't find udev or systemd in HOOKS, so the boot splash was not enabled."
  cp /etc/mkinitcpio.conf.kirkus-backup /etc/mkinitcpio.conf
else
  plymouth-set-default-theme kirkus
  if mkinitcpio -P; then
    SPLASH_OK=yes
  else
    echo "WARNING: rebuilding the boot image failed. Restoring the previous setup..."
    cp /etc/mkinitcpio.conf.kirkus-backup /etc/mkinitcpio.conf
    mkinitcpio -P && echo "Restored. Your system boots exactly as before." \
      || echo "!! Restore also failed. Do NOT restart; paste this output to get help."
  fi
fi

# -------------------------------------------------------------------------------------------- GRUB
echo "== GRUB menu =="
# Set KEY=VALUE in a defaults file: replace the first (possibly commented-out) line, else append.
set_var() {
  local key=$1 val=$2 f=$3
  if grep -qE "^#?[[:space:]]*$key=" "$f"; then
    sed -i -E "0,/^#?[[:space:]]*$key=/s|^#?[[:space:]]*$key=.*|$key=$val|" "$f"
  else
    echo "$key=$val" >> "$f"
  fi
}
G=/etc/default/grub
set_var GRUB_DISTRIBUTOR "\"$BRAND\"" $G
set_var GRUB_TIMEOUT 2 $G
set_var GRUB_TIMEOUT_STYLE hidden $G
set_var GRUB_THEME '"/boot/grub/themes/kirkus/theme.txt"' $G
set_var GRUB_TERMINAL_OUTPUT gfxterm $G
set_var GRUB_GFXMODE auto $G
set_var GRUB_GFXPAYLOAD_LINUX keep $G      # no flicker between GRUB and the boot splash
set_var GRUB_DISABLE_BOOTNEXT true $G      # no "(EFI BootNext)" entries for the firmware's boot options
if [[ $SPLASH_OK == yes ]]; then
  sed -i -E '/^GRUB_CMDLINE_LINUX_DEFAULT=/{/splash/!s/"$/ splash"/}' $G
fi
if [[ -f /etc/default/grub-btrfs/config ]]; then
  set_var GRUB_BTRFS_SUBMENUNAME "\"$BRAND snapshots\"" /etc/default/grub-btrfs/config
  set_var GRUB_BTRFS_TITLE_FORMAT '("date" "description")' /etc/default/grub-btrfs/config
fi
/usr/local/bin/kirk-grub-theme-font || true
# grub-mkconfig only replaces grub.cfg if the new one passes its syntax check, so a failure here
# leaves your current, working boot menu in place.
grub-mkconfig -o /boot/grub/grub.cfg \
  || echo "WARNING: grub-mkconfig failed; your existing boot menu was left as it was and still works."
# GRUB itself, on the EFI partition: the same version as the grub package, so it can read the menu
# grub-mkconfig writes. pacman's hook does this when grub changes; this catches computers whose GRUB
# is older than the hook.
/usr/local/bin/kirk-grub-update \
  || echo "WARNING: GRUB on the EFI partition couldn't be updated; it was left as it was."

echo
echo "kirkus $VERSION is installed. Restart to see everything."
