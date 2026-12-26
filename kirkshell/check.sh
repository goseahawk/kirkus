#!/bin/bash
# Checks that the Kirkshell installed here works with the Arch packages installed here:
#   - Hyprland accepts its configuration;
#   - the desktop opens the way an account gets it from the login screen (kirk-session, then
#     kirk-session-theme), shows Dolphin and Konsole, the launcher, every page of Kirkshell Settings (kirkus's
#     own too), the lock and the log out screen, and nothing in it crashed or failed to load;
#   - kirkus's updates show on the panel, in Quick Settings and on Updates, on a pretend computer that's updating,
#     has a new version, or has to restart (tools/pretend-updates.sh); so do its snapshots (one restored, none
#     without Btrfs), its firewall (on, off) and its saved Wi-Fi networks (with 5 GHz, without); kirk-system-update
#     opens Updates, and System Update's own window opens too;
#   - the login screens open: Kirkshell's, which looks like the lock screen, and kirkus's own.
# Hyprland itself needs a graphics card, which test machines don't have. sway and mock-hyprland.py stand in
# for it, so what Hyprland does (moving windows, title bars, gestures) isn't covered.
#
#     kirkshell/check.sh ACCOUNT [PICTURES]
#
# Run as root on a throwaway Arch Linux that has kirkus's files, the packages in kirkshell/packages, SDDM and
# sway (ci.sh makes one). ACCOUNT is an account to try it in; PICTURES is a folder for screenshots. Without the
# internet, KIRKSHELL_CONFLUX_REPO and KIRKSHELL_CONFLUX_COMMIT can name a stand-in for the icons it downloads.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
account=${1:?the account to try it in}
pictures=${2:-}
kirkshell=/usr/share/kirkshell
uid=$(id -u "$account") gid=$(id -g "$account")

t=$(mktemp -d)
chmod 711 "$t"
mkdir "$t/bin" "$t/run"
chmod 700 "$t/run"
cp "$here/mock-hyprland.py" "$t/"
cp /usr/bin/sway "$t/bin/"            # (a copy, without the special rights that a container refuses it)

icons=()
for v in "${!KIRKSHELL_CONFLUX_@}"; do icons+=("$v=${!v}"); done
as_account() {
  setpriv --reuid "$uid" --regid "$gid" --init-groups env -i HOME="$(getent passwd "$account" | cut -d: -f6)" \
    USER="$account" LOGNAME="$account" SHELL=/bin/bash LANG=C.UTF-8 XDG_RUNTIME_DIR="$t/run" \
    PATH="$t/bin:/usr/local/sbin:/usr/local/bin:/usr/bin" "${icons[@]}" "$@"
}
# Quickshell starts again by itself after a crash, and leaves a folder about it
crashes() { as_account sh -c 'ls ~/.cache/quickshell/crashes 2>/dev/null | wc -l'; }
old_crashes=$(crashes)
stop_all() {      # everything this started has its runtime folder in the environment
  local p
  for p in $(pgrep -u "$uid"); do
    if grep -qsxz "XDG_RUNTIME_DIR=$t/run" "/proc/$p/environ"; then kill "$p" 2>/dev/null || true; fi
  done
}
trap stop_all EXIT
fail() {
  local f
  for f in session mock shell; do [[ ! -s $t/$f.log ]] || { echo "--- $f.log"; tail -n 60 "$t/$f.log"; }; done >&2
  echo "kirkshell/check.sh: $*" >&2
  exit 1
}

# ------------------------------------------------------------------------------- Hyprland's own check
chown -R "$uid:$gid" "$t"
as_account Hyprland --verify-config --config "$kirkshell/hypr/hyprland.lua" > "$t/config.log" 2>&1 \
  || { cat "$t/config.log" >&2; fail "Hyprland doesn't accept Kirkshell's configuration"; }
echo "Hyprland accepts Kirkshell's configuration."

# What a part that failed to load leaves in a log
errors='is not a type|is not installed|Cannot assign|(Reference|Type|Syntax|Range)Error|Error loading|Failed to load'

# ----------------------------------------------------------------------------------- the desktop itself
# A pretend computer for kirkus's updates: the desktop starts with it, with a new version ready
pretend=$t/pretend
"$here/../tools/pretend-updates.sh" "$pretend" ready > /dev/null
mapfile -t pretend_env < "$pretend/env"
ln -s "$pretend/bin/nmcli" "$t/bin/"        # (Network asks this for the saved networks)
# What kirkshell-start runs in place of Hyprland
cat > "$t/bin/start-hyprland" <<EOF
#!/bin/bash
if [[ \${1:-} != -- || \${2:-} != --config || ! -f \${3:-} ]]; then
  echo "kirkshell-start starts Hyprland in a way check.sh doesn't know: start-hyprland \$*"; exit 1
fi
export HYPRLAND_INSTANCE_SIGNATURE=check WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 \\
       WLR_RENDERER=pixman LIBGL_ALWAYS_SOFTWARE=1 QT_FORCE_STDERR_LOGGING=1
exec sway -c $t/sway.conf
EOF
cat > "$t/sway.conf" <<EOF
output * resolution 1440x900
default_border none
default_floating_border none
for_window [app_id=".*"] floating enable
for_window [class=".*"] floating enable
exec $t/bin/session
EOF
# The panel, as systemd starts it
panel=$(sed -n 's/^ExecStart=//p' /usr/lib/systemd/user/kirkshell-shell.service)
[[ -n $panel ]] || fail "no command in kirkshell-shell.service"
cat > "$t/bin/session" <<EOF
#!/bin/bash
export -p > $t/environment.new
dbus-update-activation-environment --all      # as kirkshell-session-start does
python3 $t/mock-hyprland.py > $t/mock.log 2>&1 &
until grep -qs ready $t/mock.log; do sleep 0.1; done
mv $t/environment.new $t/environment
while :; do
  $panel >> $t/shell.log 2>&1 &
  echo \$! > $t/run/panel
  wait \$!
  [[ -e $t/run/restart-panel ]] || break
  rm $t/run/restart-panel
done
EOF
# There's no systemd here either, only this: what kirk-session-theme asks it for
cat > "$t/bin/systemctl" <<EOF
#!/bin/bash
if [[ \$* != "--user try-restart kirkshell-shell.service" ]]; then exec /usr/bin/systemctl "\$@"; fi
touch $t/run/restart-panel
kill "\$(cat $t/run/panel)"
EOF
chmod 755 "$t"/bin/*
chown -R "$uid:$gid" "$t"

# (Someone has changed Konsole's desktop file: there's one in the home folder too, then)
second=.local/share/applications/org.kde.konsole.desktop
as_account sh -c 'cd; install -Dm644 "/usr/share/applications/${1##*/}" "$1"' x "$second"
as_account env "${pretend_env[@]}" dbus-run-session -- /usr/local/bin/kirk-session > "$t/session.log" 2>&1 < /dev/null &
session=$!
for _ in $(seq 240); do
  if grep -qs 'Configuration Loaded' "$t/shell.log" || ! kill -0 "$session" 2>/dev/null; then break; fi
  sleep 0.25
done
grep -qs 'Configuration Loaded' "$t/shell.log" || fail "the desktop didn't open"
sleep 5

in_session() { as_account bash -c '. "$1"; shift; cd; exec "$@"' x "$t/environment" "$@"; }
shell() {   # shell TARGET FUNCTION [ARGUMENT]: what the kirkshell command does
  in_session timeout 20 qs ipc -p "$kirkshell/quickshell" call "$@" || fail "the desktop doesn't answer: $*"
  (( $(crashes) == old_crashes )) || fail "the desktop has crashed, at this or just before it: $*"
}
picture() {
  [[ -n $pictures ]] || return 0
  in_session grim "$t/run/picture.png" && install -Dm644 "$t/run/picture.png" "$pictures/$1.png" || echo "(no picture of $1)"
}

# What starts with the desktop (/etc/xdg/autostart): the rest of what Kirkshell's installer does for an account
version=$(sed -n 's/^kirkus=//p' "$kirkshell/version")
[[ -n $version ]] || version=$(sed -n 's/^commit=//p' "$kirkshell/version")
for _ in 1 2; do
  in_session /usr/local/bin/kirk-session-theme > "$t/theme.log" 2>&1 || true
  has=$(in_session cat .local/state/kirkshell/kirkus-theme 2>/dev/null || true)
  if [[ $has == "$version" ]]; then break; fi
done
if [[ $has == "$version" ]]; then
  echo "The account has Kirkshell's look (icons: $(in_session kreadconfig6 --file kdeglobals --group Icons --key Theme))."
elif in_session "$kirkshell/bin/kirkshell-icons" get > /dev/null 2>&1; then
  cat "$t/theme.log" >&2; fail "kirk-session-theme didn't finish"
else
  echo "WARNING: Kirkshell's icons couldn't be downloaded, so the account keeps kirkus's."
fi
for _ in $(seq 60); do      # (the panel starts again if the icons changed)
  if in_session qs ipc -p "$kirkshell/quickshell" call lock isLocked > /dev/null 2>&1; then break; fi
  sleep 0.5
done
sleep 3

in_session setsid konsole > "$t/konsole.log" 2>&1 &
in_session setsid dolphin > "$t/dolphin.log" 2>&1 &
for app in org.kde.konsole org.kde.dolphin; do
  for _ in $(seq 60); do
    if in_session hyprctl -j clients | grep -q "\"class\": \"$app\""; then app=; break; fi
    sleep 0.5
  done
  [[ -z $app ]] || { cat "$t/konsole.log" "$t/dolphin.log" >&2; fail "$app didn't open a window"; }
done
sleep 2
picture desktop
# (Something changes in the home folder: Quickshell gives Konsole, with its two files, a new entry then. The launcher
# froze as it opened with the old one: services/Apps.qml)
for change in touch rm; do in_session "$change" .local/share/check.sh; sleep 1; done
shell shell launcher
sleep 2
picture launcher
shell shell closePopups
in_session rm "$second"
mapfile -t pages < <(sed -n 's/^ *{ id: "\([a-z]*\)", group:.*/\1/p' "$kirkshell/quickshell/common/Ui.qml")
(( ${#pages[@]} > 9 )) || fail "couldn't read the list of Settings pages in Ui.qml"
mapfile -t -O "${#pages[@]}" pages < <(sed -n 's/^const stack = \[\(.*\)\];/\1/p' "$kirkshell/quickshell/kirkus/pages.js" | tr -d '" ' | tr , '\n')
[[ " ${pages[*]} " == *" updates "* ]] || fail "couldn't read the list of kirkus's pages in kirkus/pages.js"
for page in "${pages[@]}"; do
  shell settings open "$page"
  sleep 1.5
  picture "settings-$page"
done
shell settings close

# --------------------------------------------------------------------------------------- kirkus's updates
# The pretend computer in three states: the panel's icon and Quick Settings, and Updates (Settings closes in
# between: its backend.py reads the new state as it starts again)
asked() { [[ ! -e $pretend/asked ]] || { cat "$pretend/asked" >&2; fail "kirkus's updates asked for something by themselves"; }; }
for state in running restart ready; do
  "$here/../tools/pretend-updates.sh" "$pretend" "$state" > /dev/null
  chown -R "$uid:$gid" "$pretend"
  sleep 1
  shell shell toggle quick
  sleep 1.5
  picture "quick-settings-$state"
  shell shell closePopups
  wanted=(updates)
  if [[ $state == ready ]]; then wanted+=(versions history); fi
  for page in "${wanted[@]}"; do
    shell settings open "$page"
    sleep 2.5
    picture "settings-$page-$state"
  done
  shell settings close
  asked
done
# Snapshots and the firewall (as they are in the pictures above), and: a snapshot restored, which comes back as the
# computer restarts (the panel says so too); started from a snapshot in the boot menu; a computer without Btrfs; the
# firewall off
sed -n 2p "$pretend/snapshots" | cut -f1 > "$pretend/run/kirkus/restored"
chown "$uid:$gid" "$pretend/run/kirkus/restored"
sleep 1
shell shell toggle quick
sleep 1.5
picture quick-settings-restored
shell shell closePopups
shell settings open snapshots
sleep 2.5
picture settings-snapshots-restored
shell settings open updates
sleep 2
picture settings-updates-restored
rm -f "$pretend/run/kirkus/restored"
cmdline=$(<"$pretend/proc/cmdline")
snapshot=$(sed -n 5p "$pretend/snapshots" | cut -f1)
echo "rw rootflags=subvol=timeshift-btrfs/snapshots/$snapshot/@ quiet" > "$pretend/proc/cmdline"
echo overlay > "$pretend/fs"
shell settings open updates
sleep 2
picture settings-updates-booted
shell settings open snapshots
sleep 2
picture settings-snapshots-booted
echo "$cmdline" > "$pretend/proc/cmdline"
echo ext4 > "$pretend/fs"
shell settings open updates     # (the page asks again as it's shown)
sleep 1
shell settings open snapshots
sleep 2
picture settings-snapshots-nobtrfs
echo btrfs > "$pretend/fs"
sed -i 's/^ENABLED=.*/ENABLED=no/' "$pretend/etc/ufw/ufw.conf"
shell settings open firewall
sleep 1.5
picture settings-firewall-off
sed -i 's/^ENABLED=.*/ENABLED=yes/' "$pretend/etc/ufw/ufw.conf"
shell settings close
# Saved networks where Wi-Fi has no 5 GHz: without the switches for 2.4 GHz
echo no > "$pretend/5ghz"
shell settings open network
sleep 2
picture settings-network-no5ghz
echo yes > "$pretend/5ghz"
shell settings close
asked
# kirk-system-update opens Updates in Settings (not on a pretend computer: it opens the window there)
update_window() { in_session hyprctl -j clients | grep -q '"class": "kirkus-auto-update"'; }
in_session env -u KIRK_TEST_ROOT timeout 20 kirk-system-update history > "$t/update.log" 2>&1 || fail "kirk-system-update didn't answer"
sleep 2
in_session hyprctl -j clients | grep -q '"title": "Kirkshell Settings"' || fail "kirk-system-update didn't open Settings"
! update_window || fail "kirk-system-update opened System Update's own window, not Settings"
shell settings close
# System Update's own window, for where Kirkshell Settings can't show Updates
in_session kirk-system-update >> "$t/update.log" 2>&1 &
updates=$!
for _ in $(seq 60); do if update_window; then break; fi; sleep 0.5; done
sleep 2.5
picture system-update
in_session timeout 20 kirk-system-update versions >> "$t/update.log" 2>&1 || fail "System Update doesn't answer"
sleep 1.5
picture system-update-versions
if ! update_window || grep -E "$errors" "$t/update.log"; then
  cat "$t/update.log" >&2
  fail "System Update's own window didn't open as it should"
fi
asked
in_session qs kill -p /usr/share/kirkus/system-update > /dev/null
wait "$updates" || true
echo "kirkus's updates show on the panel, in Quick Settings and on Updates, and so do its snapshots, firewall and saved networks; System Update's own window opens."

# ------------------------------------------------------------------------- the lock and the log out screen
shell lock lock
sleep 2
[[ $(shell lock isLocked) == true ]] || fail "the lock screen didn't come up"
picture lock
shell lock unlock
shell session logout
sleep 2
picture log-out
kill -0 "$session" 2>/dev/null || fail "the desktop closed by itself"
(( $(crashes) == old_crashes )) || fail "the desktop has crashed"

if grep -E "$errors" "$t/shell.log"; then
  fail "parts of the desktop failed to load (see the lines above)"
fi
echo "The desktop opens, with Dolphin and Konsole, the launcher, ${#pages[@]} Settings pages, the lock and the log out screen."

# ---------------------------------------------------------------------------------- the login screens
# SDDM's program for them, as its --test-mode shows them: in a window, and logging in does nothing. (It has one
# built in, for when a login screen doesn't load.)
for look in /usr/share/sddm/themes/{kirkshell,kirkus}; do
  name=login-${look##*/}
  [[ -d $look ]] || continue
  in_session setsid sddm-greeter-qt6 --test-mode --theme "$look" > "$t/$name.log" 2>&1 &
  for _ in $(seq 60); do
    if grep -qs '^Adding view' "$t/$name.log"; then break; fi
    sleep 0.5
  done
  sleep 2
  picture "$name"
  pkill -u "$uid" -f "sddm-greeter-qt6 --test-mode --theme $look" || { cat "$t/$name.log" >&2; fail "the login screen $look closed by itself"; }
  if grep -E "$errors|embedded theme" "$t/$name.log" || ! grep -q '^Adding view' "$t/$name.log"; then
    cat "$t/$name.log" >&2
    fail "the login screen $look didn't load"
  fi
  echo "The login screen ${look##*/} opens."
done
