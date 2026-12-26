# shellcheck shell=bash
# shellcheck disable=SC2154,SC2034  # ("here" and "place" come from Kirkshell's scripts, SCENES goes to them)
# The pictures of kirkus's desktop, on the GitHub page and the website: a script for the test session in
# Kirkshell's project (tests/session/run.sh), which is the real Hyprland. take.sh runs it, once for dark mode
# and once for light (MODE=light).
#
# Kirkshell's own pictures.sh sets the desk up first: the colors, made-up files and photos, the clock, and the
# commands used here ("place", "focus", "picture").

mode=${MODE:-dark}
if [[ $mode == light ]]; then scenes=light-mode; else scenes=${PICTURES:-desktop launcher quick-settings system-update}; fi
SCENES=" "                       # (none of Kirkshell's own pictures)
# shellcheck source=/dev/null
source "$here/tests/session/pictures.sh"

# The panel and the launcher as they are on a new kirkus (the desktop starts again to read that)
echo '{ "settingsVersion": 3, "clockFormat": "12h" }' > ~/.config/kirkshell/settings.json
qs kill -p "$here/quickshell" > /dev/null
sleep 1
app qs -p "$here/quickshell"
wait_for 20 answers
# fastfetch with kirkus's bird
sed -i 's|"source": "arch", |"type": "file", "source": "/usr/share/kirkus/fastfetch-logo.txt", |
        s|"format": "{name}"|"format": "{pretty-name}"|' ~/fastfetch.jsonc
# Dolphin without the disks of the computer the pictures are taken on
app env QT_QPA_PLATFORM=offscreen dolphin
places=~/.local/share/user-places.xbel
wait_for 15 grep -qs GroupState-Devices "$places" || echo "No list of places from Dolphin" >&2
kill $!; wait $! 2>/dev/null
sed -i 's|<GroupState-Devices-IsHidden>false<|<GroupState-Devices-IsHidden>true<|' "$places"

# Updates in Kirkshell Settings by itself, over the wallpaper
if [[ " $scenes " == *" system-update "* ]]; then
  ipc settings open updates
  place "kirkshell settings" 310 143 820 556
  sleep 3
  focus "kirkshell settings"
  picture system-update 1040x650+200+78
  ipc settings close
  sleep 1
fi
# The rest without a new version waiting, which the panel and Quick Settings would show (take.sh's pretend computer)
if [[ -n ${KIRK_TEST_ROOT:-} ]]; then : > "$KIRK_TEST_ROOT/var/lib/kirkus/newest"; fi

app dolphin --new-window ~/Pictures
place dolphin 64 92 812 506
if [[ $mode == light ]]; then
  app kate ~/Documents/"Trip notes.md"
  place kate 628 372 752 420
  sleep 8                        # (Dolphin's pictures)
  focus kate
else
  (cd ~ && app konsole)
  place konsole 742 402 616 390
  sleep 8
  focus konsole
fi

for scene in $scenes; do
  case $scene in
    desktop | light-mode) picture "$scene" ;;
    launcher)
      ipc shell launcher; sleep 2
      picture launcher 1200x750+0+150
      ipc shell closePopups; sleep 0.8 ;;
    quick-settings)
      pactl set-sink-volume speakers 62%
      ipc shell toggle quick; sleep 2
      picture quick-settings 864x540+576+360
      ipc shell closePopups; sleep 0.8 ;;
    system-update) ;;            # (taken above)
    *) echo "There is no picture $scene." >&2 ;;
  esac
done
