#!/bin/bash
# A pretend computer to try System Update (kirk-system-update) on, in the state you name:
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
mkdir -p "$d"/{bin,run/kirkus,var/log/kirkus,github}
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
chmod 755 "$d"/bin/*
printf '%s\n' "KIRK_TEST_ROOT=$d" "KIRK_TEST_BIN=$d/bin" "KIRK_TEST_GITHUB=$d/github" "KIRK_TEST_ARCHNEWS=$d/news.xml" \
  "KIRK_TEST_PKEXEC=$d/bin/pkexec" > "$d/env"
