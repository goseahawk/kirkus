#!/bin/bash
# A pretend computer to try kirkus's updates on, in the state you name: System Update's window
# (kirk-system-update), or a whole desktop (Updates in Kirkshell Settings, and the panel) started with the same
# settings. Run it again for another state: the window and the panel follow. It has snapshots, a firewall and
# saved Wi-Fi networks too, for those pages of Settings: kirkus's own helpers (kirk-snapshots, kirk-firewall,
# kirk-wifi-band) run, with stand-ins for Timeshift (its list is FOLDER/snapshots), ufw (FOLDER/etc/ufw/ufw.conf),
# findmnt (FOLDER/fs, the file system: btrfs, or ext4 for none) and nmcli (FOLDER/wifi, the networks; FOLDER/bands,
# where the one in use is around; FOLDER/5ghz, whether the computer has that: yes or no). The Network page runs the
# nmcli on the PATH: put FOLDER/bin/nmcli there.
#
#     tools/pretend-updates.sh FOLDER [STATE]
#     env $(cat FOLDER/env) kirk-system-update
#
# STATE: ready (there's a new version; the usual one), current, skipped (it went back from the newest), arch
# (Arch mode, with news to read), starting, running, failed, restart (just updated), later (updated, not
# restarted yet), new (never updated, without Btrfs) or offline.
#
# FOLDER, without spaces in its name, stands in for / and for GitHub. What the window asks for is written to
# FOLDER/asked and doesn't happen, except for the automatic updates setting. With a file FOLDER/fail commands
# fail, and with FOLDER/cancel nobody gives the password.
set -eu
d=${1:?a folder to make it in} state=${2:-ready}
mkdir -p "$d"/{bin,etc,run/kirkus,var/lib/kirkus,var/log/kirkus,github}
d=$(cd "$d" && pwd)
ago() { date -d "$1 days ago" "${2:-+%y.%m.%d}"; }
day() { date -d "$1 days ago" +%F; }
now=$(date +%s)

# A version a week, and the system software of the week before
v0=$(ago 0) v1=$(ago 7) v2=$(ago 14) v3=$(ago 21)
declare -A set=([VERSION]=$v0 [ARCH_DATE]=$(day 7) [SOURCE]=$v0 [AUTO]=yes [LAST_UPDATE]=$((now - 9000)) [PREVIOUS]=$v1
                [SKIP]='' [RESTART]=no [FS]=btrfs [REPO]=goseahawk/kirkus [ARCH_MODE]=no)
case $state in
  ready | starting | running | failed) set[VERSION]=$v1 set[ARCH_DATE]=$(day 14) set[PREVIOUS]=$v2 ;;
  skipped) set[VERSION]=$v1 set[ARCH_DATE]=$(day 14) set[PREVIOUS]=$v2 set[SKIP]=$v0 ;;
  arch) set[ARCH_MODE]=yes ;;
  restart | later) set[RESTART]=yes ;;
  new) set[PREVIOUS]='' set[FS]=ext4 ;;
  current | offline) ;;
  *) echo "There is no state $state." >&2; exit 2 ;;
esac
for key in "${!set[@]}"; do echo "$key=${set[$key]}"; done > "$d/status"
# what the panel reads itself: the version, the settings, a new version, a restart to finish one
printf '%s\n' "VERSION=${set[VERSION]}" "ARCH_DATE=${set[ARCH_DATE]}" "SOURCE=${set[VERSION]}" > "$d/etc/kirk-release"
printf '%s\n' "AUTO_SYSTEM_UPDATE=${set[AUTO]}" "ARCH_MODE=${set[ARCH_MODE]}" > "$d/etc/kirk-update.conf"
rm -f "$d/var/lib/kirkus/newest" "$d/run/kirkus/restart-needed"
case $state in ready | starting | running | failed) echo "$v0" > "$d/var/lib/kirkus/newest" ;; esac
if [[ ${set[RESTART]} == yes ]]; then touch "$d/run/kirkus/restart-needed"; fi

# What kirk-update says while it works
progress() { printf '%s\n' "TARGET=$v0" "STARTED=$((now - 100))" "$@" > "$d/run/kirkus/status"; }
rm -f "$d/run/kirkus/status"
{
  echo "== Downloading kirkus $v0 =="
  for n in {1..73}; do echo "($n/212) checking package integrity"; done
  echo "(74/212) upgrading qt6-declarative"
} > "$d/run/kirkus/update.log"
doing="TITLE=Updating to kirkus $v0"
case $state in
  starting) progress STATE=starting "STARTED=$now" ;;
  running) progress STATE=running ACTION=update "$doing" "STEP=Installing the system software" STEP_NO=3 STEPS=5 PID=1 ;;
  failed) progress STATE=failed ACTION=update "$doing" "FINISHED=$now" \
            "RESULT=Couldn't download the system software. Check the connection, then try again." ;;
  restart) progress STATE=done ACTION=update "$doing" "FINISHED=$now" \
             "RESULT=kirkus $v0 is installed. Restart your computer to finish." ;;
esac

rm -f "$d/var/log/kirkus/history"
past() { printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(($(ago "$1" +%s) - 9000))" "${@:2}" >> "$d/var/log/kirkus/history"; }
if [[ $state != new ]]; then
  past 21 install '' "$v3" "$(day 28)" ok
  past 14 update "$v3" "$v2" "$(day 21)" ok
  past 8 update "$v2" "$v1" "$(day 14)" failed
  past 7 update "$v2" "$v1" "$(day 14)" ok
  if [[ ${set[VERSION]} == "$v0" ]]; then past 0 update "$v1" "$v0" "$(day 7)" ok; fi
fi

# GitHub's versions, and Arch's news
rm -f "$d/github/releases.json"
if [[ $state != offline ]]; then
  release() {   # release VERSION DAYS_AGO NOTES
    mkdir -p "$d/github/$1"
    day "$(($2 + 7))" > "$d/github/$1/arch-date"
    printf '{"tag_name": "%s", "published_at": "%s", "body": "%s"}' "$1" "$(day "$2")T16:00:00Z" "$3"
  }
  {
    echo '['
    release "$v0" 0 "Newer system software, a week behind Arch Linux.\n\n- **Linux** 7.3.9 (was 7.3.7)\n- Firefox 162.0.1 (was 161.0.1)\n\nSee [Arch Linux](https://archlinux.org/)."
    echo ,; release "$v1" 7 "- A faster start on Macs."
    echo ,; release "$v2" 14 ""
    echo ,; release "$v3" 21 "The first version."
    echo ']'
  } > "$d/github/releases.json"
fi
news() { echo "<item><title>$1</title><link>https://archlinux.org/news/</link><pubDate>$(date -R -d "$2")</pubDate></item>"; }
echo "<rss><channel>$(news "A package needs a step by hand" now)$(news "Something else" "1 hour ago")</channel></rss>" \
  > "$d/news.xml"

# The commands behind the window
cat > "$d/bin/kirk-update" <<END
#!/bin/sh
if [ "\$1" = --status ]; then exec cat $d/status; fi
echo "kirk-update \$*" >> $d/asked
[ ! -e $d/fail ] || { echo "It didn't work."; exit 1; }
END
cat > "$d/bin/kirk-auto-update" <<END
#!/bin/sh
echo "kirk-auto-update \$*" >> $d/asked
[ ! -e $d/fail ] || { echo "It didn't work."; exit 1; }
case \$1 in on) auto=yes ;; notify) auto=notify ;; off) auto=no ;; esac
sed "s/^AUTO=.*/AUTO=\$auto/" $d/status > $d/status.new && mv $d/status.new $d/status
END
cat > "$d/bin/pkexec" <<END
#!/bin/sh
[ ! -e $d/cancel ] || exit 126
exec "\$@"
END
# ------------------------------------------------------------------------------- snapshots and the firewall
here=$(cd "$(dirname "$0")/.." && pwd)
cp "$here"/overlay/installed/usr/local/bin/{kirk-snapshots,kirk-firewall} "$d/bin/"
echo "${set[FS]}" > "$d/fs"
mkdir -p "$d/etc/timeshift" "$d/etc/ufw"
printf '%s\n' '{' '  "btrfs_mode" : "true",' '  "schedule_weekly" : "true",' '  "schedule_daily" : "true",' \
  '  "count_weekly" : "3",' '  "count_daily" : "5"' '}' > "$d/etc/timeshift/timeshift.json"
snap() { printf '%s\t%s\t%s\n' "$(date -d "$1 days ago $2" +%Y-%m-%d_%H-%M-%S)" "$3" "${4:-}"; }
{
  snap 23 14:02:11 O "Fresh install"
  snap 21 05:38:01 D "Before kirkus $v3"
  snap 14 05:38:02 "D W" "Before kirkus $v2"
  snap 9 19:47:30 D "pacman: before package changes"
  snap 7 05:38:01 "D W" "Before kirkus $v1"
  snap 2 09:15:44 O "Taken by you"
  snap 1 08:00:05 D
} > "$d/snapshots"
rm -f "$d/run/kirkus/restored"
mkdir -p "$d/proc"
echo "BOOT_IMAGE=/@/boot/vmlinuz-linux root=UUID=0b2f rw rootflags=subvol=@ quiet splash" > "$d/proc/cmdline"
printf '%s\n' "ENABLED=yes" "LOGLEVEL=low" > "$d/etc/ufw/ufw.conf"
touch "$d/var/lib/kirk-firewall-setup"
cat > "$d/bin/timeshift" <<'TIMESHIFT'
#!/bin/bash
# A stand-in for Timeshift's command line, on FOLDER/snapshots (NAME <tab> TAGS <tab> COMMENT, oldest first)
d=$(cd "${0%/*}/.." && pwd)
list=$d/snapshots
[[ ! -e $d/fail ]] || { echo "E: It didn't work."; exit 1; }
what="" comments="" snapshot="" tags=O
while (( $# )); do
  case $1 in
    --list | --create | --delete | --restore) what=${1#--} ;;
    --comments) comments=$2; shift ;;
    --snapshot) snapshot=$2; shift ;;
    --tags) tags=$2; shift ;;
  esac
  shift
done
has() { cut -f1 "$list" | grep -qxF -- "$1" || { echo "E: Could not find snapshot: $1"; exit 1; }; }
add() { printf '%s\t%s\t%s\n' "$(date +%Y-%m-%d_%H-%M-%S)" "$1" "$2" >> "$list"; }
case $what in
  list)
    echo "Mounted '/dev/vda2' at '/run/timeshift/4242/backup'"
    printf '%s\n' "Device : /dev/vda2" "Mode   : BTRFS" "Status : OK"
    if ! grep -q . "$list"; then echo "No snapshots found"; exit 1; fi    # (as Timeshift does)
    printf '%s snapshots, 40.2 GB free\n\n' "$(grep -c . "$list")"
    # as Timeshift prints it: each column as wide as its widest, then two spaces
    awk -F '\t' '
      { n++; r[n, 1] = n - 1; r[n, 2] = ">"; r[n, 3] = $1; r[n, 4] = $2; r[n, 5] = $3 }
      END {
        split("Num||Name|Tags|Description", h, "|")
        for (c = 1; c <= 5; c++) { w[c] = length(h[c]); for (i = 1; i <= n; i++) if (length(r[i, c]) > w[c]) w[c] = length(r[i, c]) }
        for (c = 1; c <= 5; c++) printf("%-" w[c] "s  ", h[c]); print ""
        line = ""; for (i = 0; i < 78; i++) line = line "-"; print line
        for (i = 1; i <= n; i++) { for (c = 1; c <= 5; c++) printf("%-" w[c] "s  ", r[i, c]); print "" }
      }' "$list" ;;
  create) sleep 1; add "$tags" "$comments"; echo "Snapshot saved successfully" ;;
  delete) has "$snapshot"; sleep 1; grep -vF -- "$snapshot"$'\t' "$list" > "$list.new"; mv -f "$list.new" "$list" ;;
  restore)
    has "$snapshot"; sleep 1
    add O "Before restoring '${snapshot%_*} $(tr - : <<< "${snapshot#*_}")'"
    echo "Snapshot will become active after system is rebooted." ;;
esac
TIMESHIFT
cat > "$d/bin/findmnt" <<'END'
#!/bin/sh
# (only "findmnt -no FSTYPE /": FOLDER/fs)
exec cat "$(cd "${0%/*}/.." && pwd)/fs"
END
cat > "$d/bin/ufw" <<'END'
#!/bin/bash
# A stand-in for ufw: on and off, in FOLDER/etc/ufw/ufw.conf
d=$(cd "${0%/*}/.." && pwd)
[[ ! -e $d/fail ]] || { echo "ERROR: It didn't work."; exit 1; }
case "$*" in disable) v=no ;; "--force enable") v=yes ;; *) exit 0 ;; esac
sleep 1
sed -i "s/^ENABLED=.*/ENABLED=$v/" "$d/etc/ufw/ufw.conf"
END
cat > "$d/bin/kirk-firewall-setup" <<'END'
#!/bin/sh
d=$(cd "${0%/*}/.." && pwd)
sed -i 's/^ENABLED=.*/ENABLED=yes/' "$d/etc/ufw/ufw.conf" && touch "$d/var/lib/kirk-firewall-setup"
END
# -------------------------------------------------------------------------------------- saved Wi-Fi networks
cp "$here/overlay/installed/usr/local/bin/kirk-wifi-band" "$d/bin/"
wifi() { printf '%s\t%s\t%s\t%s\t%s\n' "$1$1$1$1$1$1$1$1-0000-4000-8000-000000000000" "${@:2}"; }
{ wifi 1 Nest yes yes; wifi 2 Café yes no; wifi 3 Office yes no a; wifi 4 "Guest network upstairs" no no; } > "$d/wifi"
printf '%s\n' 2437 5180 > "$d/bands"
echo yes > "$d/5ghz"
cat > "$d/bin/nmcli" <<'END'
#!/bin/bash
# A stand-in for nmcli, on FOLDER/wifi (UUID <tab> NAME <tab> JOIN AUTOMATICALLY <tab> IN USE <tab> BAND, "a" for only
# 5 GHz) and FOLDER/bands (MHz, a line for each access point of the network in use)
d=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)
list=$d/wifi
each() { awk -F '\t' "$1" "$list"; }
change() {      # change UUID WHAT: an awk statement for that network's line
  awk -F '\t' -v OFS='\t' -v id="$1" "\$1 == id { $2 } { print }" "$list" > "$list.new" && mv -f "$list.new" "$list"
}
case "$*" in
  *"NAME,UUID,TYPE,AUTOCONNECT,ACTIVE connection show") each '{ print $2 ":" $1 ":802-11-wireless:" $3 ":" $4 }' ;;
  *"-f connection.uuid,802-11-wireless.band "*)
    each '{ print "connection.uuid:" $1 "\n802-11-wireless.band:" $5 "\n" }' ;;
  *"WIFI-PROPERTIES.5GHZ device show") printf '%s\n' GENERAL.TYPE:wifi "WIFI-PROPERTIES.5GHZ:$(<"$d/5ghz")" ;;
  *"device show")
    printf '%s\n' GENERAL.DEVICE:wlan0 GENERAL.TYPE:wifi "GENERAL.STATE:100 (connected)" \
      "GENERAL.CONNECTION:$(each '$4 == "yes" { print $2 }')" IP4.ADDRESS[1]:192.168.1.20/24 IP4.GATEWAY:192.168.1.1 ;;
  *"device status") each '$4 == "yes" { print "wlan0:wifi:connected:" $1 }' ;;
  *"device wifi list "*) awk '{ print (NR == 1 ? "*" : " ") ":4E657374:" $1 " MHz:80:/ap/" $1 ":WPA2" }' "$d/bands" ;;
  *"connection modify "* | *"connection delete "* | *"connection up "*)
    sleep 1
    [[ ! -e $d/fail ]] || { echo "Error: It didn't work." >&2; exit 1; }
    case "$*" in
      *" connection.autoconnect "*) change "$3" "\$3 = \"$5\"" ;;
      *" 802-11-wireless.band "*) change "$4" "\$5 = \"$6\"" ;;
      *"connection delete "*) change "$3" next ;;
    esac ;;
esac
END
printf '%s\n' '#!/bin/sh' '# (when an access point was last seen: just now)' 'echo i 4000000000' > "$d/bin/busctl"
printf '%s\n' '#!/bin/sh' 'exit 0' > "$d/bin/systemctl"
chmod 755 "$d"/bin/*
printf '%s\n' "KIRK_TEST_ROOT=$d" "KIRK_TEST_BIN=$d/bin" "KIRK_TEST_GITHUB=$d/github" "KIRK_TEST_ARCHNEWS=$d/news.xml" \
  "KIRK_TEST_PKEXEC=$d/bin/pkexec" > "$d/env"
