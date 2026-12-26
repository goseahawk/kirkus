#!/bin/bash
# Checks that the Kirkshell installed here works with the Arch packages installed here:
#   - Hyprland accepts its configuration;
#   - the desktop opens the way an account gets it from the login screen (kirk-session, then
#     kirk-session-theme), shows Dolphin and Konsole, the launcher, every page of Kirkshell Settings, the
#     lock and the log out screen, and nothing in it failed to load;
#   - System Update opens, kirkus's own window made of Kirkshell's parts;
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

as_account dbus-run-session -- /usr/local/bin/kirk-session > "$t/session.log" 2>&1 < /dev/null &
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
shell shell launcher
sleep 2
picture launcher
shell shell closePopups
mapfile -t pages < <(sed -n 's/^ *{ id: "\([a-z]*\)", group:.*/\1/p' "$kirkshell/quickshell/common/Ui.qml")
(( ${#pages[@]} > 9 )) || fail "couldn't read the list of Settings pages in Ui.qml"
for page in "${pages[@]}"; do
  shell settings open "$page"
  sleep 1.5
  picture "settings-$page"
done
shell settings close

# ---------------------------------------------------------------------------------------- System Update
# On two pretend computers: one that's updating, and one with a new version, with each of its pages
update_window() { in_session hyprctl -j clients | grep -q '"class": "kirkus-auto-update"'; }
for state in running ready; do
  "$here/../tools/pretend-updates.sh" "$t/$state" "$state"
  chown -R "$uid:$gid" "$t/$state"
  mapfile -t pretend < "$t/$state/env"
  in_session env "${pretend[@]}" kirk-system-update > "$t/update.log" 2>&1 &
  updates=$!
  for _ in $(seq 60); do if update_window; then break; fi; sleep 0.5; done
  sleep 2
  wanted=(updates)
  if [[ $state == ready ]]; then wanted+=(versions history); fi
  for page in "${wanted[@]}"; do
    # (it's open: this shows the page)
    in_session timeout 20 kirk-system-update "$page" >> "$t/update.log" 2>&1 || fail "System Update doesn't answer"
    sleep 1.5
    picture "system-update-$state-$page"
  done
  if ! update_window || grep -E "$errors" "$t/update.log" || [[ -e $t/$state/asked ]]; then
    cat "$t/update.log" >&2
    fail "System Update didn't open as it should ($state)"
  fi
  in_session qs kill -p /usr/share/kirkus/system-update > /dev/null
  wait "$updates" || true
done
echo "System Update opens, with its pages."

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
