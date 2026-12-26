#!/bin/bash
# headphone-test.sh: finds out whether Wi-Fi makes Bluetooth headphones cut out, and saves a log.
#
# Plays a song through the headphones in three rounds: Wi-Fi off, Wi-Fi on 2.4 GHz and Wi-Fi on
# 5 GHz (both with a download running, since a busy Wi-Fi is what clashes with Bluetooth). The
# person presses "It Cut Out" each time the sound drops. At the end it shows what the counts mean
# and saves ~/headphone-test-DATE.txt with the counts, the hardware and the system's logs.
#
# Run it as yourself, not with sudo:   bash headphone-test.sh
# The Wi-Fi band is only changed for this test (nmcli --temporary) and put back at the end.
#
# For testing with pretend commands: HEADPHONE_TEST_ROUND_SECONDS (length of a round, overrides the
# question), HEADPHONE_TEST_OUT (log file), HEADPHONE_TEST_URL (the download).

set -u

TITLE="Headphone Test"
URL=${HEADPHONE_TEST_URL:-https://geo.mirror.pkgbuild.com/iso/latest/archlinux-x86_64.iso}
STAMP=$(date +%Y-%m-%d-%H%M)
OUT=${HEADPHONE_TEST_OUT:-$HOME/headphone-test-$STAMP.txt}
WORK=$(mktemp -d)
START=$(date '+%Y-%m-%d %H:%M:%S')

PLAYER_PID=""; TRAFFIC_PID=""; DIALOG_PID=""; WIFI_RADIO_BEFORE=""; WIFI_CON=""; WIFI_DEV=""; WIFI_BAND_BEFORE=""; WIFI_WAS_ON=""

if [ "$(id -u)" = 0 ]; then
  echo "Run this as yourself, without sudo: bash $0" >&2
  exit 1
fi
for c in kdialog nmcli pw-play journalctl; do
  if ! command -v "$c" >/dev/null 2>&1; then
    echo "This test needs '$c', which isn't installed." >&2
    exit 1
  fi
done

say()  { kdialog --title "$TITLE" --msgbox "$1" >/dev/null 2>&1; }
ask()  { kdialog --title "$TITLE" --yes-label "$2" --no-label "$3" --yesno "$1" >/dev/null 2>&1; }
mark() { logger -t headphone-test "$1" 2>/dev/null; echo "$(date '+%H:%M:%S')  $1" >> "$WORK/timeline"; }

stop_loop() {    # stop_loop PID: stops a background loop and what it's running right now
  [ -n "$1" ] || return 0
  local kids; kids=$(pgrep -P "$1" 2>/dev/null)
  kill "$1" $kids 2>/dev/null
  wait "$1" 2>/dev/null
}
stop_player()  { stop_loop "$PLAYER_PID"; PLAYER_PID=""; }
stop_traffic() { stop_loop "$TRAFFIC_PID"; TRAFFIC_PID=""; }

restore_wifi() {
  [ -n "$WIFI_WAS_ON" ] || return 0
  [ "$WIFI_RADIO_BEFORE" = enabled ] || { nmcli radio wifi off >/dev/null 2>&1; WIFI_WAS_ON=""; return 0; }
  nmcli radio wifi on >/dev/null 2>&1
  if [ -n "$WIFI_CON" ]; then
    nmcli connection modify --temporary "$WIFI_CON" 802-11-wireless.band "$WIFI_BAND_BEFORE" >/dev/null 2>&1
    nmcli --wait 30 connection up "$WIFI_CON" >/dev/null 2>&1
  fi
  WIFI_WAS_ON=""
}

finish() {
  [ -n "$DIALOG_PID" ] && kill "$DIALOG_PID" 2>/dev/null
  stop_traffic; stop_player; restore_wifi
  rm -rf "$WORK"
}
trap finish EXIT
trap 'exit 1' INT TERM HUP

# --- Headphones ---------------------------------------------------------------------------------

headphones() {   # name of the connected Bluetooth audio device, if any
  bluetoothctl devices Connected 2>/dev/null | sed -n 's/^Device [0-9A-F:]* //p' | head -1
}
while [ -z "$(headphones)" ]; do
  ask "Turn on your headphones and connect them to this computer first.

Then press Try Again." "Try Again" "Quit" || exit 0
done
PHONES=$(headphones)

if command -v pactl >/dev/null 2>&1 && ! pactl get-default-sink 2>/dev/null | grep -q '^bluez'; then
  ask "Your headphones ($PHONES) are connected, but the sound is going somewhere else.

Click the speaker in the panel and choose your headphones, then press Continue." "Continue" "Quit" || exit 0
fi

ask "This test finds out whether Wi-Fi makes your headphones ($PHONES) cut out.

It plays a song three times: with Wi-Fi off, on 2.4 GHz, and on 5 GHz. Each time the sound drops, press It Cut Out.

While Wi-Fi is on, it also downloads a big file to keep Wi-Fi busy (about 1 GB for every 5 minutes). Your Wi-Fi is put back as it was at the end.

Put your headphones on and stay near the computer." "Start" "Quit" || exit 0

# --- The song -----------------------------------------------------------------------------------

make_tone() {    # a calm two-note sound, for anyone without a music file at hand
  python3 - "$1" <<'EOF'
import math, struct, sys, wave
rate = 44100
notes = [440.0, 554.37, 659.25, 554.37]
with wave.open(sys.argv[1], "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(rate)
    frames = bytearray()
    for f in notes * 4:
        n = int(rate * 0.75)
        for i in range(n):
            env = min(1.0, i / 2000, (n - i) / 2000)
            v = int(6000 * env * math.sin(2 * math.pi * f * i / rate))
            frames += struct.pack("<hh", v, v)
    w.writeframes(bytes(frames))
EOF
}

SONG=""
if ask "Do you want to use one of your own songs, or a simple test sound?

A song you like is nicer. A test sound makes cutouts easy to hear." "Choose a Song…" "Test Sound"; then
  SONG=$(kdialog --title "$TITLE" --getopenfilename "$HOME/Music" "Music (*.mp3 *.flac *.ogg *.opus *.wav)" 2>/dev/null)
fi
if [ -z "$SONG" ]; then
  SONG="$WORK/test-sound.wav"
  make_tone "$SONG" || { say "Couldn't make the test sound."; exit 1; }
fi
timeout 2 pw-play "$SONG" >/dev/null 2>&1
rc=$?
if [ $rc -ne 0 ] && [ $rc -ne 124 ]; then
  say "That file can't be played. Run the test again and choose an MP3, FLAC, OGG or WAV file, or the test sound."
  exit 1
fi

if [ -n "${HEADPHONE_TEST_ROUND_SECONDS:-}" ]; then
  ROUND=$HEADPHONE_TEST_ROUND_SECONDS
else
  pick=$(kdialog --title "$TITLE" --combobox "How long should each round be?

Longer is better if your headphones only cut out now and then." \
    "5 minutes" "10 minutes" --default "5 minutes" 2>/dev/null) || exit 0
  case $pick in 10*) ROUND=600 ;; *) ROUND=300 ;; esac
fi

# --- Wi-Fi --------------------------------------------------------------------------------------

WIFI_DEV=$(nmcli -t -f DEVICE,TYPE device 2>/dev/null | awk -F: '$2=="wifi"{print $1; exit}')
WIFI_RADIO_BEFORE=$(nmcli radio wifi 2>/dev/null)
if [ "$WIFI_RADIO_BEFORE" = enabled ]; then
  WIFI_CON=$(nmcli -t -f NAME,TYPE connection show --active 2>/dev/null | awk -F: '$2=="802-11-wireless"{print $1; exit}')
fi
if [ -n "$WIFI_CON" ]; then
  WIFI_BAND_BEFORE=$(nmcli -g 802-11-wireless.band connection show "$WIFI_CON" 2>/dev/null)
fi
WIFI_WAS_ON=yes

current_mhz() {  # frequency of the network this computer is on, e.g. 2437
  nmcli -t -f IN-USE,FREQ device wifi list --rescan no 2>/dev/null | sed -n 's/^\*:\([0-9]*\).*/\1/p' | head -1
}
band_of() { case $1 in 2*) echo "2.4 GHz" ;; 5*|6*) echo "5 GHz" ;; *) echo "unknown" ;; esac; }

use_band() {     # use_band bg|a: puts the Wi-Fi on that band, prints the frequency it got
  nmcli radio wifi on >/dev/null 2>&1
  nmcli connection modify --temporary "$WIFI_CON" 802-11-wireless.band "$1" >/dev/null 2>&1 || return 1
  nmcli --wait 45 connection up "$WIFI_CON" >/dev/null 2>&1 || return 1
  sleep 3
  current_mhz
}

start_traffic() {
  ( while :; do curl -s -o /dev/null --limit-rate 3M --max-time 600 "$URL" || sleep 5; done ) &
  TRAFFIC_PID=$!
}

start_player() {
  ( while :; do pw-play "$SONG" >/dev/null 2>&1 || sleep 1; done ) &
  PLAYER_PID=$!
}

# --- Rounds -------------------------------------------------------------------------------------

declare -A COUNT NOTE
run_round() {    # run_round LETTER DESCRIPTION
  local letter=$1 what=$2 n=0 end left mins rc
  mark "Round $letter start: $what"
  start_player
  end=$(( $(date +%s) + ROUND ))
  while :; do
    left=$(( end - $(date +%s) ))
    [ "$left" -gt 0 ] || break
    mins=$(( (left + 59) / 60 ))
    # In the background, so that closing the terminal stops the test (and puts Wi-Fi back) at once
    timeout "$left" kdialog --title "$TITLE: Round $letter of 3" \
      --yes-label "It Cut Out" --no-label "Stop Round" \
      --yesno "Round $letter: $what

Listen, and press It Cut Out every time the sound drops or stutters.

Cutouts so far: $n
About $mins minute(s) left. This window closes by itself when the round is done." >/dev/null 2>&1 &
    DIALOG_PID=$!
    wait "$DIALOG_PID"
    rc=$?
    DIALOG_PID=""
    case $rc in
      0) n=$((n + 1)); mark "Round $letter: cutout ($n)" ;;
      124) break ;;
      *) if ask "Stop this round now? It counts as done with $n cutout(s)." "Stop Round" "Keep Going"; then
           NOTE[$letter]="stopped early"; break
         fi ;;
    esac
  done
  stop_player
  COUNT[$letter]=$n
  mark "Round $letter end: $n cutout(s)"
}

# Round A: Wi-Fi off
say "Round A: Wi-Fi off.

Wi-Fi turns off now, and the song starts. Press OK when you're ready."
nmcli radio wifi off >/dev/null 2>&1
run_round A "Wi-Fi off"

# Rounds B and C need a Wi-Fi network
if [ -z "$WIFI_CON" ]; then
  NOTE[B]="skipped: not on Wi-Fi"; NOTE[C]="skipped: not on Wi-Fi"
  say "You weren't on Wi-Fi when the test started, so rounds B and C are skipped."
else
  for r in B C; do
    if [ $r = B ]; then want=bg; label="2.4 GHz"; else want=a; label="5 GHz"; fi
    say "Round $r: Wi-Fi on $label, busy.

Wi-Fi turns back on now (this can take half a minute), and a download starts."
    mhz=$(use_band $want)
    got=$(band_of "$mhz")
    if [ "$got" != "$label" ]; then
      if [ -n "$mhz" ]; then NOTE[$r]="skipped: your network didn't connect on $label (got $mhz MHz)"
      else NOTE[$r]="skipped: your network didn't connect on $label"; fi
      mark "Round $r ${NOTE[$r]}"
      say "Your network didn't connect on $label, so round $r is skipped. (Many routers only offer one of the two bands, or give them different names.)"
      continue
    fi
    NOTE[$r]="on $WIFI_CON, $mhz MHz"
    start_traffic
    run_round $r "Wi-Fi on $label ($mhz MHz), with a download running"
    stop_traffic
  done
fi
restore_wifi

# --- What it means ------------------------------------------------------------------------------

a=${COUNT[A]:-}; b=${COUNT[B]:-}; c=${COUNT[C]:-}
bad() { [ -n "$1" ] && [ "$1" -gt 0 ]; }
fine() { [ -n "$1" ] && [ "$1" -eq 0 ]; }

if bad "$a"; then
  VERDICT="Your headphones cut out even with Wi-Fi off, so Wi-Fi isn't the cause (or not the only one). The log will show what Bluetooth was doing at each cutout."
elif fine "$a" && bad "$b" && fine "$c"; then
  VERDICT="Wi-Fi on 2.4 GHz makes your headphones cut out, and 5 GHz doesn't. Keeping this computer on 5 GHz should fix it."
elif fine "$a" && bad "$b" && bad "$c"; then
  VERDICT="Wi-Fi makes your headphones cut out on both bands. Bluetooth and Wi-Fi share one chip in this Mac, so a lighter Bluetooth sound setting is the next thing to try."
elif fine "$a" && bad "$b" && [ -z "$c" ]; then
  VERDICT="Wi-Fi on 2.4 GHz makes your headphones cut out. The 5 GHz round couldn't run, so it's not yet clear whether 5 GHz would fix it."
elif fine "$a" && fine "$b" && bad "$c"; then
  VERDICT="Your headphones cut out on 5 GHz but not on 2.4 GHz or with Wi-Fi off. That's unusual; the log should explain it."
elif fine "$a" && ! bad "$b" && ! bad "$c"; then
  VERDICT="No cutouts this time. If it happens again later, run the test again then, or note the time it happened."
else
  VERDICT="The test didn't finish enough rounds to tell."
fi

row() {   # row LETTER WHAT
  if [ -n "${COUNT[$1]:-}" ]; then
    printf '  Round %s  %-22s %s cutout(s)%s\n' "$1" "$2" "${COUNT[$1]}" "${NOTE[$1]:+  (${NOTE[$1]})}"
  else
    printf '  Round %s  %-22s %s\n' "$1" "$2" "${NOTE[$1]:-not run}"
  fi
}
SUMMARY=$(row A "Wi-Fi off"; row B "Wi-Fi on 2.4 GHz"; row C "Wi-Fi on 5 GHz")

# --- The log ------------------------------------------------------------------------------------

section() { printf '\n===== %s =====\n' "$1"; }
{
  echo "Headphone test, $START to $(date '+%H:%M:%S')"
  echo "Headphones: $PHONES"
  echo "Round length: $((ROUND / 60)) minute(s); song: $(basename "$SONG")"
  echo
  echo "$SUMMARY"
  echo
  echo "$VERDICT"

  section "Timeline"
  cat "$WORK/timeline" 2>/dev/null

  section "Computer"
  cat /sys/class/dmi/id/product_name 2>/dev/null
  uname -r
  cat /etc/kirk-release 2>/dev/null || grep PRETTY_NAME /etc/os-release
  cat /etc/kirk-update.conf 2>/dev/null | grep -i arch_mode

  section "Wi-Fi and Bluetooth chips"
  lspci -nnk 2>/dev/null | grep -A3 -i -E 'network|wireless'
  lsusb 2>/dev/null | grep -i -E 'bluetooth|broadcom|apple'
  rfkill list 2>/dev/null
  grep -H . /sys/module/btusb/parameters/enable_autosuspend 2>/dev/null

  section "Wi-Fi now"
  nmcli -f IN-USE,SSID,CHAN,FREQ,SIGNAL,RATE device wifi list --rescan no 2>/dev/null | head -15

  section "Headphones"
  for mac in $(bluetoothctl devices Connected 2>/dev/null | awk '{print $2}'); do
    bluetoothctl info "$mac" 2>/dev/null
  done
  if command -v pactl >/dev/null 2>&1; then
    pactl list cards 2>/dev/null | awk '/^Card #/{p=0} /bluez/{p=1} p' |
      grep -E 'Name:|Active Profile|api.bluez5|device.description|a2dp|codec' | head -60
  fi

  section "System log during the test"
  journalctl --no-pager -o short-precise --since "$START" 2>&1 |
    grep -v -E 'kdialog|kf\.|qt\.qpa' | tail -n 4000

  section "Your session's log during the test"
  journalctl --user --no-pager -o short-precise --since "$START" 2>&1 |
    grep -v -E 'kdialog|kf\.|qt\.qpa' | tail -n 2000
} > "$OUT" 2>&1

if ask "Done. Here's what happened:

$SUMMARY

$VERDICT

The log is saved as $(basename "$OUT") in your home folder. Send it to Claude." "Show Log" "Close"; then
  xdg-open "$OUT" >/dev/null 2>&1 &
  sleep 1
fi
exit 0
