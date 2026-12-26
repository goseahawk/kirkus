# Developing kirkus

How kirkus is put together, for anyone changing it or building their own ISO. If you just want to
install and use kirkus, see the [README](README.md).

## Project layout

| Path | What it is |
|---|---|
| `build.sh` | builds the ISO on Arch |
| `build-docker.sh` | builds the ISO on any other OS, in a container |
| `apply-to-installed.sh` | updates an existing install to the current project |
| `arch-date` | the day of Arch Linux packages this version of kirkus uses (see "The Arch date") |
| `arch-date-history` | every Arch date a release has used; computers far behind catch up through them (see "Long jumps") |
| `README.md`, `docs/`, `UPDATING.md` | the GitHub page and the guide, for users; their pictures are in `docs/pictures/` (see "The GitHub page and the website") |
| `DEVELOPMENT.md` | this file |
| `CLAUDE.md` | project notes that Claude Code reads automatically |
| `overlay/airootfs/` | files for the live USB: `install.sh`, `kirk-install-backend`, the start screen, live Wi-Fi detection |
| `overlay/installed/` | files copied into every installed system (incl. `kirk-detect`) |
| `overlay/hardware/broadcom-wl/` | added only when a chip needs the `wl` driver |
| `overlay/hardware/mac/` | added only on Intel Macs |
| `branding/` | the logo files (`build/`) and the tools that make every screen image from them (`tools/`) |
| `site/` | the website, published to GitHub Pages by `.github/workflows/website.yml` |
| `kirkshell/` | kirkus's own Kirkshell, its desktop (`source/`), and the scripts that take in Kirkshell's new versions, put it in `overlay/installed` and try it out (see "Kirkshell") |
| `.github/` | the Build ISO, Weekly release, Long jump test, Kirkshell, Pictures and Website workflows, and the weekly release's helper script |
| `tools/` | Intel Mac boot troubleshooting (a read-only diagnosis script and a repair script), the long jump test (`long-jump.sh`), a pretend computer for kirkus's pages in Kirkshell Settings (`pretend-updates.sh`), the test of `kirk-wifi-band` (`wifi-band-test.py`), and the pictures for the GitHub page and the website (`pictures/`) |

## Building the ISO

To build your own ISO, for example with your own changes:

- **On Arch:** `sudo ./build.sh` (it installs `archiso` if you don't have it).
- **On any other OS** (Fedora, Debian, macOS, Windows with WSL2): `./build-docker.sh`. It needs Docker
  or Podman on an x86_64 computer, and runs the whole Arch build in a throwaway container.

Either way the ISO lands in `out/`, named for today's date (set `KIRK_VERSION=26.11.18` to choose
the version). Expect 30–60 minutes.

## Applying changes to an installed system

Get the project onto the installed computer (`git clone https://github.com/goseahawk/kirkus.git`,
or `git pull` in an existing copy), then run from its folder:

    sudo ./apply-to-installed.sh

It takes a snapshot first (Btrfs), points pacman at the project's Arch date and brings every package
to it (see "The Arch date"), then installs the same files and settings as the installer (the desktop,
branding, boot splash, login screen, updates, hardware support) without reinstalling. When the
grub package has changed, it puts that GRUB on the EFI partition, where the computer already starts it
(see "GRUB on the EFI partition"), so the way the computer boots stays as it is. It's safe to run more
than once. The version it records is today's date; set `KIRK_VERSION=26.11.18` to
choose it. `KIRK_ALLOW_DOWNGRADE=yes` also takes packages newer than the Arch date back to it.

`sudo kirk-update --main` does the same with the newest commit on GitHub's main branch, without a
local copy. It records today's date as the version (never lower than what's installed) and the
commit in `/etc/kirk-release` as `SOURCE=main <commit>`; release updates record
`SOURCE=release <tag>`. Later releases still install once they're newer. `/etc/kirk-release` also
records `ARCH_DATE`.

## How updates work

A kirkus version is two things: kirkus's own files (this project) and the Arch Linux packages of one
day, named in `arch-date`. pacman on every kirkus computer points at the Arch Linux Archive's copy of
that day (`/etc/pacman.d/mirrorlist`, written by `kirk-mirrorlist`), so its packages only change when
it moves to another kirkus version. `pacman -Syu` alone finds nothing new, and `pacman -S` installs
from the same day, so it can't cause a partial upgrade.

- **`kirk-update`** does every update, as root: the newest kirkus version (downloaded from GitHub and
  applied with its own `apply-to-installed.sh`, which moves the packages to its day), then the
  Flatpak apps. `--goto VERSION` switches to any released version, packages included (`pacman -Syuu`
  when going back); `--main` installs the main branch; `--check`, `--newest` and `--status` only
  report. It takes a Timeshift snapshot first on Btrfs, blocks shutdown and sleep while pacman runs
  (`systemd-inhibit`), and runs one at a time (a lock in `/run/kirkus`). It writes:
  - `/run/kirkus/status`: progress as KEY=value lines, which Updates and the panel show
  - `/run/kirkus/update.log`: the output (also in the journal)
  - `/run/kirkus/restart-needed`, gone at the next start
  - `/var/log/kirkus/history`: a line per update (format in `kirk-update`). It's in `/var/log` so
    that restoring a snapshot doesn't rewind it; the installer writes the first line.

  Every pacman run in an update is tried three times (the archive can stall). After the first failure
  it renews Arch's signing keys from archlinux.org (`archlinux-keyring-wkd-sync`), which a computer
  that has been off for months can need. The update services allow 12 hours.
- **Far behind:** a computer whose packages are more than half a year older than the new version's day
  catches up in steps, through the days in `arch-date-history` (see "Long jumps").
- **Going back:** automatic updates never install a version the computer went back from, with
  `--goto` or by restoring a snapshot (the computer is then on an older version than the history's
  last line). They wait for the next version; `kirk-update --goto` installs it anyway.
  `pacman -Sy` never replaces a package list with an older one, so a change of day needs `-Syy`; without
  it, going back found nothing to do and left the packages where they were. For versions whose
  `apply-to-installed.sh` still says `-Sy` (up to 26.12.17), `kirk-update` makes the lists look old first.
- **Automatic updates:** `kirk-auto-update.timer` runs `kirk-auto-update --auto` 20 minutes after boot
  and every 6 hours; the pacman hook `zz-kirk-update.hook` runs it too (as `kirk-update.service`).
  `AUTO_SYSTEM_UPDATE` in `/etc/kirk-update.conf` decides: `yes` installs a new kirkus version once
  it's out and updates the apps once 7 days have passed since the last update, both only on mains
  power and not on a metered connection; `notify` only sends a notification, once per version; `no`
  does neither. The older `AUTO_UPDATE=no` counts as `notify`. Updates never overwrite that file.
  An automatic update that doesn't finish is tried again once a day (a newer version at once), and
  says so in one notification per version (`/var/lib/kirkus/failure-told`).
- **Arch mode** (`ARCH_MODE=yes` in `/etc/kirk-update.conf`) gets packages straight from Arch's
  mirrors (`kirk-mirrorlist --arch`) instead of a kirkus version's day. `kirk-update --arch-mode
  on|off` switches (under the update lock): it sets the key, rewrites the mirrorlist, refreshes
  pacman's lists and adds an `arch-on` or `arch-off` line to the history, which doesn't count as an
  update. In Arch mode, every update rewrites the mirrorlist for the mode first and then upgrades
  from Arch; new kirkus versions still apply their files, and their `apply-to-installed.sh` reads
  `ARCH_MODE` itself (Arch's mirrors, never `-Syuu`) while still recording the version's
  `ARCH_DATE`. `--goto` is refused, and automatic updates wait when Arch has posted news since the
  last update (one notification per news date, `/var/lib/kirkus/news-told`). Leaving Arch mode
  points pacman back at the current version's day and keeps the newer packages until a kirkus
  version passes them; `kirk-update --goto <that version>` matches its packages exactly. History
  lines in Arch mode have `arch` as their day.
- **Updates**, in Kirkshell Settings, is where all of it is (see "kirkus in Kirkshell Settings"). Notifications
  come from `kirk-notify`, which sends to everyone who is logged in.
- Going back can bring an earlier Firefox, which would then refuse the profile ("You've launched an
  older version of Firefox"). `/etc/xdg/plasma-workspace/env/kirkus-firefox.sh` sets
  `MOZ_ALLOW_DOWNGRADE=1` at login, as Fedora does for its rollbacks. (That folder is Plasma's, but
  Kirkshell reads it too.)

## The Arch date

`arch-date` names the day of Arch Linux packages this version of kirkus uses. The ISO is built from
that day (`build.sh` points the profile's pacman.conf at it and stops reflector replacing the live
system's mirrorlist), the installer installs from it, and `apply-to-installed.sh` moves installed
computers to it.

### Weekly releases

The **Weekly release** workflow moves the date by itself. Every Thursday it sets `arch-date` to a week
ago, takes Kirkshell's newest version, commits both to main, builds the ISO and publishes a release
(through Build ISO), so kirkus computers stay a week or two behind Arch: Arch's own users find a bad
update first. The release notes (What's New on Updates) list the notable version changes: Linux,
Hyprland, Firefox and so on.

- It never moves the date backwards, so a week after a manual release with a newer date, it skips.
- Before it moves the date, the **Long jump test** updates kirkus computers from half a year and a
  year back to the new day (see "Long jumps"). If that fails, it opens an issue and waits. Fix what
  broke, then run the workflow by hand. **Release even if the long jump test fails** is only for when
  the test itself is at fault (an Arch server down, say).
- Then the **Kirkshell** workflow tries the desktop on the new day's packages (see "Kirkshell"). If it
  doesn't work there, with its newest version or the one kirkus has, that opens an issue and the
  release waits. Fix it in Kirkshell, then run the workflow by hand.
- Each date it releases is added to `arch-date-history`.
- It waits, and opens an issue, when Arch has posted news since the last date that mentions a manual
  step, security, or packages being replaced, removed, renamed or split (`ATTENTION` in the helper). Read
  the news, make any change kirkus computers need in `apply-to-installed.sh`, then run the workflow by hand
  (Actions → Weekly release → Run workflow) with **Release despite Arch news** ticked.
- To hold back a bad week, disable it: Actions → Weekly release → ⋯ → Disable workflow. Enable it again
  later. The helper (`.github/scripts/weekly-release.py`) reads Arch's news feed and the archive's
  package lists.

### Moving the date by hand

1. Read [Arch's news](https://archlinux.org/news/) since the current date. kirkus computers no longer
   see it, so any manual step it asks for is kirkus's job now: do it in `apply-to-installed.sh`, or
   stay on an earlier day.
2. Change the date in `arch-date` to yesterday or earlier, add it to the end of `arch-date-history`,
   and push to main. That starts the Kirkshell workflow. Wait for it: if it fails, the desktop doesn't
   work on that day's packages.
3. Try it on a kirkus computer: `sudo kirk-update --main`. Use it for a day or two. Run Actions → Long
   jump test too.
4. Publish a release (the Build ISO workflow). Computers with automatic updates install it within a
   few hours, once they're plugged in.

Keep the date recent, a week or two behind Arch at most: kirkus computers only get security fixes
when it moves, and an old day's keyring can hold packagers' keys that have expired since, which pacman
refuses. If a published date turns out bad, publish a newer version with an earlier date: computers
then take their packages back to it. Disable the weekly release first, or it moves on again. Delete the
bad date from `arch-date-history` too, so no computer catches up through it.

The package lists come from `archive.archlinux.org`, the Arch Linux Archive: one server run by Arch,
not their mirror network, and it slows right down under a whole install's worth of downloads. So the
packages themselves come from Arch's own mirrors first (`geo.mirror.pkgbuild.com`, as a pacman
`CacheServer`, which is never used for package lists), and from the archive only when a mirror no
longer has that version. Both addresses are only in `kirk-mirrorlist`.

### Long jumps

A kirkus computer can sit unused for months and then update in one go. Three things make that work:

- **Catching up in steps.** `apply-to-installed.sh` never moves the packages more than half a year at
  once (`STEP_DAYS`). From the computer's day (`ARCH_DATE` in `/etc/kirk-release`) it goes to the latest
  day in `arch-date-history` within half a year, and so on, then to the new day. Each step points
  pacman at its day, installs the newest keyring first, removes packages Arch has dropped that nothing
  will need any more (`drop_gone_deps`, only ones Arch packaged), downloads everything, does the
  one-time fixes Arch's news asked for (`before_step`) and upgrades. Each step but the last records its
  day, so an update that stops part way carries on from there. In Arch mode the last step is Arch's
  mirrors.
- **One-time fixes stay.** A fix for a manual step in Arch's news stays in `before_step` for good:
  computers that skipped that week still need it, in the step that crosses it. Make it safe on any
  older kirkus computer and when it's already done, and decide by what's installed (package versions),
  never by dates. The linux-firmware split of June 2025 is the model. The end of gcc-libs (Arch's news of
  24 December 2026) needs one around the upgrade itself, `leave_gcc_libs`, and `kirk-update` has it too:
  something you built may still need gcc-libs when Arch no longer has it, and pacman could refuse the whole
  update over that.
- **Old computers update with their own old `kirk-update`.** It downloads the newest release
  (`github.com/goseahawk/kirkus/archive/refs/tags/<tag>.tar.gz`, tags as bare versions) and runs its
  `apply-to-installed.sh` with `KIRK_VERSION`, `KIRK_SNAPSHOT_TAKEN` and `KIRK_ALLOW_DOWNGRADE`. Keep all
  of that working: the repository's address, the tag names, `apply-to-installed.sh` at the top of the
  project, and those variables.

**The long jump test** (`tools/long-jump.sh`, run by `.github/workflows/long-jump.yml`) checks this on
Arch's real packages. In a chroot it sets up a kirkus computer as it was on an old day: Arch's bootstrap
from then, what that release's installer installs, from that day, Arch's signing keys as they were that
day, and the release that used that day. Then it wakes the computer up today, updates it as
`kirk-update` does, and checks the result: every package at the new day, none missing or without what it
needs, the boot image and the Broadcom driver built for the new kernel, SDDM and `kirk-update` able to
start, and the desktop and System Update opening (`kirkshell/check.sh`). A computer from Plasma's time then updates once
more, which takes Plasma away, and is checked again (see "From KDE Plasma"). Last, the computer goes back to
the packages of the day before in `arch-date-history`, and is checked too. The Weekly release runs it on
the new day from half a year and a year back (the latest day in `arch-date-history` on or before each;
until kirkus is that old, its first day).

- Run it by hand from Actions → Long jump test → Run workflow, optionally from any day. A day no kirkus
  computer had works too: it's then plain Arch with kirkus's packages. The run's summary lists the
  checks, and the full log is kept with the run.
- Or on any Linux computer with 25 GB to spare: `sudo tools/long-jump.sh /var/tmp/jump 2026-06-04`
  (add a release tag to start from that release). The old computer stays in that folder, so running it
  again only repeats the update.
- It can't boot anything: GRUB, the boot splash and logging in aren't covered.
- When it fails, look for the first error in the log. Usually Arch changed something that needs a
  manual step (the fix goes in `before_step`), or a package has gone that `drop_gone_deps` can't remove.

## kirkus in Kirkshell Settings

kirkus's own Kirkshell (see "Kirkshell") has kirkus's pages in Settings: **Updates**, with **Versions** and
**History** below it, **Snapshots** and **Firewall**. The panel's status button and Quick Settings show when a
new version is ready, while an update runs (with its progress), and when the computer needs a restart. **About**
has kirkus's version and its Arch date. They're in `kirkshell/source/quickshell/kirkus` (`qs.kirkus`):

- `pages.js` adds the pages to Settings' list and its search (and the launcher's), `SettingsPages.qml` to its
  window. A page can name the one it belongs to (`back`): Versions and History have a link back to Updates
  above their title.
- `Kirkus.qml` reads and watches what all of them show: `/etc/kirk-release`, `/run/kirkus` (`kirk-update`'s
  status, a restart needed, a snapshot restored) and `/var/lib/kirkus/newest` (the version
  `kirk-auto-update` found, in either automatic mode; it goes when that version is installed, or automatic
  updates are turned off). Nothing runs on a clock. The folders have to be there to be watched:
  `tmpfiles.d/kirkus.conf`.
- `kirk-system-update [updates | versions | history | snapshots | firewall]` opens Settings at that page
  (`qs ipc call kirkus open PAGE`, `KirkusShell.qml`).

The rest of Kirkshell only has small changes for them, each marked `kirkus:` (see "Kirkshell").

### System Update

The pages for updates were System Update's, a window of its own, and they still work there:
`kirk-system-update` opens it (`/usr/share/kirkus/system-update`) where kirkus's Kirkshell isn't running, with
a copy of your own, say. `kirkus`, `common` and `settings` there are links to Kirkshell's folders, so it's the
same pages and parts. `kirkshell/check.sh` opens it too.

- **The pages** only show things.
- **`backend.py`** does the rest, as the user. It reads `kirk-update --status`, `/run/kirkus` and the history,
  asks GitHub's API for the releases, raw.githubusercontent.com for each one's `arch-date` and, in Arch mode,
  archlinux.org for the news, and tells the pages what to show as lines of JSON. They send back what's
  clicked. Both are explained at the top of the file (and `Computer.qml`).

What they show:

- **Updates:** a card with the current state (checking, up to date, a new version, running with progress and
  its output, finished, didn't finish, skipped because the computer went back from it), automatic updates,
  Arch's news since the last update, and Arch mode, behind the Advanced Options button.
- **Versions:** going back to the version before (from the history, if it names an Arch day), snapshots
  (Timeshift, on Btrfs), and every version with its notes. Switching isn't offered in Arch mode.
- **History:** this computer's updates.

Changes take effect at once, like Kirkshell's, and go through pkexec, which asks for the password:
`org.kirkus.update` for `kirk-update --start [--goto VERSION]` and `--arch-mode`, `org.kirkus.auto-update` for
`kirk-auto-update on|notify|off`. `--start` starts `kirk-update-now.service` or
`kirk-update-goto@VERSION.service`, so closing the window never stops an update.

- If neither can open, `kirk-auto-update-settings` does: the setting alone, with kdialog.
- What's New shows each release's notes up to the line `<!-- end of notes -->`, which the Build ISO
  workflow puts above the install instructions.
- `tools/pretend-updates.sh` makes pretend computers to try the pages on, in any state, with snapshots and a
  firewall too.

### Snapshots and Firewall

- **Snapshots** runs `kirk-snapshots` with pkexec (`org.kirkus.snapshots`: listing them asks for no password,
  the rest for an administrator's): `list`, `take`, `delete NAME`, `restore NAME`, and
  `schedule daily|weekly|off`, which sets Timeshift's settings as the installer does (every day: the daily and
  the weekly ones). It reads `timeshift --list`.
- A restored snapshot only comes back at the next start (Timeshift, on Btrfs). Until then
  `/run/kirkus/restored` names it, the panel asks for a restart, `kirk-update` refuses and automatic updates
  wait: an update would go into the system that is about to be put aside.
- Started from a snapshot in the boot menu (grub-btrfs names it on the kernel's command line), the page offers
  to restore that one, and doesn't delete it. Nothing updates then either: the update would go into the
  snapshot, not into the system that starts next. **Open Timeshift** has the rest: snapshots of home folders,
  the files in a snapshot.
- **Firewall** reads `/etc/ufw/ufw.conf`, and turns ufw on or off with `kirk-firewall on|off`
  (`org.kirkus.firewall`); the first time, that's `kirk-firewall-setup`. **Edit Rules…** opens KDE's firewall
  settings (plasma-firewall), which have no entry in the launcher any more.

## The installer

### The start screen

On the live USB, logging in on the first console starts X with `kirk-live-gui`: Openbox, with its
kirkus theme (title bars like KDE's Breeze, `usr/share/themes/kirkus`), and the start screen,
`/usr/share/kirkus/live/launcher.py`. It's a PyQt6 app in KDE's style: two Breeze
buttons (Connect to Wi-Fi, Install kirkus), each opening an xterm, the network status from `nmcli`,
and Restart / Shut Down / Text Console. While the installer is running, those three ask first, and so do
the close button and Alt+F4 on its window: Openbox (`openbox.xml`) sends the start screen a signal instead of
closing it.
"Text Console" ends the X session and shows the text instructions (`welcome`; `gui` restarts it). Everything
works from the keyboard too (Tab and Enter), for computers whose touchpad doesn't work yet.

`kirk-live-gui` starts the start screen when Openbox says it's ready. A window that opens while Openbox is still
starting can stay hidden, behind a black screen, until a key is pressed. The screen stays on
(`xorg.conf.d/10-kirkus-stay-on.conf`): by itself, X turns it off after ten minutes, in the middle of an
install. With more than one monitor, everything is on the main one, which `kirk-live-gui` picks if X hasn't: the
first, but not a laptop's own with its lid closed.

The live USB has no desktop, so the start screen sets what KDE's platform theme would: the Breeze
style, the palette from `/etc/xdg/kdeglobals` (`build.sh` copies the installed system's), Breeze Dark
icons recoloured to the scheme as KDE does, Noto Sans, and a display scale from the main monitor's height
(100% at 900 pixels, up to 200%). In a test beside Plasma 6 it rendered pixel-identical to KDE's own
theming. Its window is an X "desktop" window, so Openbox keeps it under the terminal windows. It needs
`python-pyqt6`, `qt6-svg`, `breeze` and `breeze-icons` (about 85 MiB of ISO); `build.sh` leaves out
the wallpapers that come with `breeze`.

### Hardware detection

`kirk-detect` decides what to install, both on the live USB and in the installed system:

| Detected | What gets installed |
|---|---|
| Broadcom **BCM4331, BCM4352 or BCM4360** Wi-Fi (on any computer) | Broadcom's `wl` driver, with the open-source drivers that would grab the chip blocked. Other Broadcom chips, e.g. the BCM4350 in later MacBooks, keep Linux's built-in drivers, which `wl` would break. |
| An **Intel Mac** | Mac support: the instant-wake-from-suspend fix, the Apple keyboard Fn setting, a FaceTime HD webcam helper, and a bootloader setup that never writes to the Mac's firmware settings (see below) |
| Intel / AMD **CPU** | `intel-ucode` + `thermald`, or `amd-ucode` |
| Intel / AMD **graphics** | `vulkan-intel` + `intel-media-driver`, or `vulkan-radeon` |

Run `kirk-detect --summary` to see what it finds. To override it, set `KIRK_IS_MAC=yes|no` or
`KIRK_BROADCOM_WL=yes|no` before running `./install.sh`. The results are recorded in
`/etc/kirk-release`.

### The questions

`install.sh` asks the questions and checks each answer straight away (asking again rather than
quitting), then hands everything to `kirk-install-backend` as `KIRK_*` environment variables.

- **Keyboard:** a short list of common layouts, or any XKB layout code. It's applied to the live
  session at once (`setxkbmap`, `loadkeys`), so the password is typed in the same layout it will be
  used with. The backend writes it to `vconsole.conf` (`KIRK_KEYMAP`) and
  `/etc/X11/xorg.conf.d/00-keyboard.conf` (`KIRK_XKB_LAYOUT`), which SDDM uses. `kirk-keyboard-default`
  writes the same layout to `/etc/xdg/kxkbrc`, where Kirkshell finds it.
- **Disks** are listed with `lsblk`, leaving out the USB stick kirkus is running from
  (`/run/archiso/bootmnt`). Free-space installs check there's room before going on.
- **Time zone:** suggested from `https://ipapi.co/timezone` (5-second timeout, UTC if it fails).
  Typing a city finds the matching zone.
- **Language setting:** suggested from the keyboard, checked against `/usr/share/i18n/SUPPORTED`.
- **Filesystem:** Btrfs, unless you say otherwise. `KIRK_FS` set beforehand becomes what it suggests.

### How the install works

`kirk-install-backend` does all of it, in seven steps that it names as it goes: the partitions, formatting
and mounting, the packages, kirkus's files and hardware support, your account and the services, GRUB, and
finishing up.

The packages are `EXTRA_PKGS` in `kirk-install-backend`, plus the ones Kirkshell needs
(`/usr/share/kirkshell/packages`). `pacstrap`, Arch's own tool for it, installs them in one go. With this many
downloads one can fail, so it gets three tries, and keeps what it already has. The Kirkshell workflow checks
that Arch has every one of them on the Arch date.

To check the packages, pacman needs Arch's keys. The live system makes them (`pacman-init.service`) once it has
set the clock over the internet, which never happens on a network that blocks time servers. The installer waits
half a minute for that, then has them made anyway.

**Why not archinstall?** Until December 2026, archinstall (Arch's own installer) had the first go at the
packages, and `pacstrap` was there for when it failed. It couldn't do the partitions (it can't make one in the
free space beside another system and use that system's EFI partition) nor GRUB
([#2054](https://github.com/archlinux/archinstall/issues/2054)), so all it did was call `pacstrap` and write a
few settings. The format of its configuration changes between versions: 4.5 (September 2026) refused kirkus's
and stopped at once, and from then on `pacstrap` did every install. It also waits, without a time limit, for
the clock to be set over the internet. What only archinstall brought is in `EXTRA_PKGS` now: the sound firmware
that `linux-firmware` leaves out, and PipeWire in place of JACK.

## Booting

**On a PC**, GRUB is installed the normal way, with a firmware boot entry called kirkus.

**On an Intel Mac:** GRUB goes only at `EFI/BOOT/BOOTX64.EFI`, the path the Option-key startup manager
lists as "EFI Boot". The installer never writes boot entries to a Mac's firmware with `efibootmgr`,
which has been reported to damage Mac firmware, and never touches macOS's boot files. Hold Option at
startup to choose. If the startup manager doesn't list Linux, make it the default from macOS
Recovery (Cmd+R → Utilities → Terminal):

    diskutil mount disk0s1
    bless --mount /Volumes/EFI --setBoot --nextonly --shortform --file /Volumes/EFI/EFI/BOOT/BOOTX64.EFI

`--nextonly` tries it for one boot; run it again without `--nextonly` to keep it. `tools/` has a
read-only diagnosis script and a repair script for this situation.

### The hidden GRUB menu

GRUB waits 2 seconds with the menu hidden, then boots. **Tap Esc** during that moment to show it (for
the fallback entry or the snapshots submenu). Use Esc rather than F4: on many laptop keyboards the
F-keys are media keys unless you hold Fn.

Those 2 seconds already show the boot splash, so the boot looks like one continuous screen. GRUB can't
do that on its own (its hidden countdown never draws a background), so `/etc/grub.d/06_kirk_splash`
draws the image and runs its own Esc-interruptible wait. If that script is removed or GRUB can't run
it, you get GRUB's normal hidden wait.

When the menu does show, it uses the splash as its background with the entries underneath. Theme files
are in `/boot/grub/themes/kirkus/`. `kirk-grub-theme-font` builds its font from DM Sans,
falling back to Noto Sans or GRUB's built-in font.

The snapshots entry opens a page of its own, `snapshots.txt`: the same screen with a wider list in a
monospaced font (Noto Sans Mono, also built by `kirk-grub-theme-font`), because grub-btrfs pads its
columns with spaces and they only line up that way. Each snapshot shows its date and description
(`GRUB_BTRFS_TITLE_FORMAT`; one without a comment shows N/A). GRUB can't give one submenu its own
theme by itself, so the small menu inside kirk-grub-update's GRUB does it: the entry reads
`grub-btrfs.cfg` from GRUB's own folder, and kirkus's version there sets `theme` to `snapshots.txt`
(only when the kirkus theme is in use and the file is there), then reads the real list from the disk.
Esc puts the main menu's theme back by itself. GRUB as the installer writes it (until the first
update) shows the list in the main theme. The scrollbar images are `scrollbar_*.png`, from
`make-screens.py`.

`GRUB_DISABLE_BOOTNEXT=true` leaves out the entries GRUB 2.16 adds for each of the firmware's boot
options ("… (EFI BootNext)"): they pushed the snapshots entry out of view, and the computer's own
boot menu does the same job.

To change it, edit `GRUB_TIMEOUT` / `GRUB_TIMEOUT_STYLE` in `/etc/default/grub` (`menu` shows it every
time), then `sudo grub-mkconfig -o /boot/grub/grub.cfg`. Don't set the timeout to 0: the menu can
become unreachable.

### GRUB on the EFI partition

`grub-mkconfig` writes the boot menu for the installed grub package, and an older GRUB may not read a
newer menu, so GRUB on the EFI partition has to follow the package. `kirk-grub-update` does that: a
pacman hook (`kirk-grub.hook`) runs it whenever grub is installed, upgraded or taken back, and every
kirkus update runs it too.

- It writes one self-contained file (`grub-mkstandalone`, about 2.5 MB) with GRUB's modules inside
  and a small menu that finds this system's file system by its ID and reads `/boot/grub/grub.cfg`
  (and grub-btrfs's snapshot menu, on its own page: see above) from there. Nothing else comes from
  the disk. A plain `grub-install` would load modules from `/boot/grub/x86_64-efi`, so restoring a
  snapshot from before a GRUB update would mix two versions, which stops at a `grub>` prompt.
- It replaces GRUB where this system's GRUB already is: `EFI/kirkus/grubx64.efi` and
  `EFI/BOOT/BOOTX64.EFI`, each only if it's a GRUB that starts this system (it names this file system,
  or this partition of its own disk, as `grub-install` writes it). Windows' boot loader, rEFInd and
  other systems' GRUBs are left alone, and firmware boot entries aren't touched. On a Mac that's
  `EFI/BOOT/BOOTX64.EFI`, so "EFI Boot" and a `bless` setup keep working.
- The new file is written next to the old one, then moved over it. Nothing happens when the computer
  didn't start with UEFI or `/boot/grub` is on encryption, RAID or LVM.
- The first time, it replaces the installer's GRUB whatever its version. After that it writes when
  the grub package or the kind of file changes: `/var/lib/kirkus/grub-efi` records both, so changing
  how the file is made (bump `KIND`) reaches every computer with the next update. `sudo
  kirk-grub-update --check` says what it would do; `--force` writes it anyway.
- If a computer doesn't start afterwards, `tools/kirk-boot-fix.sh` from the live USB puts back a plain
  `grub-install`.

## Versions and releases

Each build is versioned by its date as **YY.MM.DD**, e.g. **kirkus 26.11.18**. More builds on the
same day add a number: **26.11.18.1**, **26.11.18.2** and so on. The version
appears in the ISO's boot menu and filename (`kirkus-26.11.18-x86_64.iso`), the live USB's
welcome message, Kirkshell Settings → About, fastfetch, the login banner and the GRUB menu.

- `build.sh` uses the date you build the ISO, and the installer passes it on in `/etc/kirk-release`.
  `apply-to-installed.sh` uses the date you run it. Override either with `KIRK_VERSION=26.11.18`.
- **Publishing a release:** tag it with the version exactly, e.g. `26.11.18` or `26.11.18.1` (no `v`
  in front), and publish it on GitHub (the Build ISO workflow does both). Installed systems with
  automatic updates install the newest published release within a few hours, Arch date included.
  Drafts and pre-releases aren't picked up, so you can test one first.
- **Release notes** are what people see under What's New on Updates, so write them for users.
  The workflow adds the Arch date and the install instructions below them.
- os-release gets `NAME="kirkus"`, `PRETTY_NAME="kirkus 26.11.18"`, `VERSION` and
  `VERSION_ID`. pacman resets os-release whenever the `filesystem` package updates, so a hook
  rebuilds it from `/etc/kirk-release`.

## The GitHub page and the website

Both are laid out like [Kirkshell's page](https://github.com/goseahawk/Kirkshell#readme), and in its words: what
kirkus is, pictures of it, installing it in three steps, and then the guide. They're for users, so internals
belong in this file.

- **The GitHub page** is `README.md`. The guide behind it is `docs/install.md`, `docs/using.md`,
  `docs/help.md` and `UPDATING.md` (System Update's Help opens that one). What's in Kirkshell's own guide
  is linked, not written again.
- **The website** is `site/`, at https://goseahawk.github.io/kirkus/: plain HTML and CSS in Kirkshell's default
  colours, with the DM Sans font (SIL Open Font License, `site/fonts/OFL.txt`) bundled, so nothing loads from
  other sites. `icon.svg`, `logo.svg` and `mark.svg` are copies of `icon.svg`, `logo-dark.svg` and
  `mark-dark.svg` in `branding/build`. `download.js` asks GitHub's API for the latest release and points the
  button at its ISO, with the version, size and date; if that fails, the button links to the latest release
  page. So publishing a release updates the website by itself.
- Any change to `site/` or the pictures on main is published by the **Website** workflow. One-time setup:
  Settings → Pages → Source: **GitHub Actions**.

**The pictures** in `docs/pictures/` are on both (`site/pictures` is a link to them). Take them again when the
look changes: Actions → **Pictures** → Run workflow, on the branch with the change. It sets the desktop up as
the Kirkshell workflow does, and takes them with `tools/pictures/take.sh`: the desktop on the real Hyprland (in
Kirkshell's test session, which has a pretend graphics card), the live USB's start screen, and the boot menu in
QEMU. They're real, except for what's on them: the files, networks, battery and snapshots are made up. Download
**pictures** from the run's page, look at them, and put the `.webp` files in `docs/pictures/`. They show the
Conflux icons, so their author is named on both pages; keep that.

## Btrfs layout and snapshots

Subvolumes: `@` (/), `@home` (/home), `@log`, `@cache` (pacman cache). Timeshift is pre-configured in
Btrfs mode with daily and weekly snapshots of `@`. Your `/home` is **not** included by default; change
that in Timeshift → Settings → Users (Kirkshell Settings → Snapshots → Open Timeshift).

- A baseline "Fresh install" snapshot is made on first boot.
- A snapshot is taken before every kirkus update and going back (`kirk-update`), and before upgrades
  of the kernel, systemd, GRUB, mesa, the desktop and the Wi-Fi driver made any other way (at most one every
  2 hours). They're tagged daily, so Timeshift keeps the newest 5.
- `grub-btrfs` adds a snapshots submenu to GRUB. Boot any snapshot to test it, then restore it for real in
  Kirkshell Settings → Snapshots. (Timeshift's snapshots are writable: what the system changes meanwhile stays
  in the snapshot. `@home` is the usual one.)
- Kirkshell Settings → Snapshots (see "Snapshots and Firewall"), `sudo timeshift --list`,
  `sudo timeshift --create`, or Timeshift's own window.
- Snapshots live on the same disk, so they protect against a bad update, not a dead disk. Keep real
  backups of /home.
- ext4 skips all of this; choose it in the installer.

## Kirkshell

kirkus's desktop is [Kirkshell](https://github.com/goseahawk/Kirkshell): Hyprland with a panel, launcher
and settings of its own, and KDE's apps (Dolphin, Konsole, Discover). It's a project of its own, for anyone on
Arch. kirkus has its own version of it, with kirkus's pages in its settings and kirkus's updates on its panel
(see "kirkus in Kirkshell Settings"), and carries it in `overlay/installed`, so each kirkus version has the
Kirkshell that was tried with its Arch packages, and going back takes both back.

**kirkus's own Kirkshell** is in `kirkshell/source`: Kirkshell's repository, with kirkus's changes made in the
same commits as the rest of kirkus. `kirkshell/upstream` names the version of Kirkshell it has taken in last.

- **To change it,** edit `kirkshell/source`, run `kirkshell/update.sh`, try it and commit both. kirkus's own
  parts go in `quickshell/kirkus`. Changes to Kirkshell's own files are few and small, each marked `kirkus:`,
  next to lines that seldom change: where Kirkshell changes the same lines, the two clash. What would suit
  everyone on Arch goes into Kirkshell itself, and comes back from there.
- **Kirkshell's new versions** come in with `kirkshell/merge.sh [REF]`: a git merge of what changed in
  Kirkshell since `upstream`, with kirkus's changes kept (`git subtree`, squashed, so Kirkshell's history stays
  out of kirkus's). Where they clash, git stops and names the files: keep both changes and commit.
- **`kirkshell/update.sh`** puts it where every account finds it: itself in `/usr/share/kirkshell`, its
  services in `/usr/lib/systemd/user`, its login screen where SDDM looks, and its administrator helper, app
  menu, portal settings and menu entry in the system's own folders. (Kirkshell's own installer sets it up in one
  account's home folder.) Beside them it notes the version, the packages Kirkshell needs (`packages`) and those
  it only uses (`packages-kept`), for the installer and the updates, and the steps of Kirkshell's own installer
  (`installer-steps.sh`), for `kirk-session` and `kirk-session-theme`. Don't edit those files in
  `overlay/installed`: change `kirkshell/source`, then run it. When Kirkshell's installer does something the
  script doesn't know (a file for the system, a font, a new step for an account), it stops and says where to
  look. What Kirkshell only uses from its own folder comes along by itself. After a change to the bird, run it
  again: Kirkshell's login screen has a copy of it.

**The Kirkshell workflow** (`.github/workflows/kirkshell.yml`) does all of that on GitHub, in an Arch container
brought to `arch-date` (`kirkshell/ci.sh`). It merges Kirkshell's newest version (from its default branch), runs
Kirkshell's own tests, and opens the desktop as a new account gets it (`kirkshell/check.sh`): Dolphin and
Konsole, the launcher, every page of Kirkshell Settings, kirkus's in each state, the panel and Quick Settings
while an update is ready, running or waiting for a restart, System Update's own window, the lock, login and log
out screens. Hyprland needs a graphics card, so sway and `mock-hyprland.py` stand in for it. The pictures are
kept with the run; have a look at them. If everything passes, it commits that to main.

- If Kirkshell's newest version clashes with kirkus's changes, or doesn't pass, kirkus keeps the one it has,
  and an issue says why (it's closed when a later one goes in). That version is tried again once a day, a newer
  one within the hour. To take it in anyway, run `kirkshell/merge.sh` here, put right what clashes or doesn't
  pass, run `update.sh` and commit. If the one kirkus has doesn't pass either, the run fails and the weekly
  release waits. That's to be expected now and then: a new Hyprland can need a change in Kirkshell.
- It looks every hour whether Kirkshell has changed since the version kirkus's has taken in, so a release
  published by hand, and `kirk-update --main`, are hardly ever behind; in every weekly release, with the new
  Arch date; when `arch-date` or `kirkshell/` change on main, with kirkus's Kirkshell as it is; and by hand
  (Actions → Kirkshell → Run workflow), to have Kirkshell's newest changes in main right away. Publishing a
  release is a step of its own.
- What Hyprland does itself (moving windows, title bars, gestures) isn't covered. Try that on a real
  computer, or, slowly, on an installed disk image in QEMU (`-device virtio-vga -cpu Nehalem`; software
  graphics are enough for Hyprland, but not with QEMU's newer processors, on which windows crash).

**Ready-made parts.** Window title bars, apps' own title bar buttons and older apps' tray icons need small
programs that only work with the exact Hyprland they were built for. Kirkshell builds them on each
computer: a minute or two, and the first time it needs internet. The workflow builds them for the Arch
date's Hyprland, into `/usr/lib/kirkus/kirkshell`, and `kirk-session` hands them to the account. Where they
don't fit, in Arch mode say, Kirkshell builds its own as usual. Only commit the workflow's builds.

**Logging in.** The login screen's **Kirkshell** entry is in `/usr/local/share/wayland-sessions`, which SDDM
reads before `/usr/share` (Hyprland's own entries are hidden there). It starts `kirk-session`, which does
what Kirkshell's installer would do for an account (its starting colours, a file for your own Hyprland
settings), hands over the ready-made parts, and starts `kirkshell-start`. Where the installer changes settings
an account already has, it runs the installer's own function (`installer_step`), before any app is open. The
output is in `~/.local/share/sddm/wayland-session.log`.

What needs the internet or a while comes with the desktop, once for each version of Kirkshell:
`kirk-session-theme` (`/etc/xdg/autostart`) runs the installer's own steps for the look, so what Kirkshell adds
there later reaches every account with an update of kirkus. For now that's its icons. If they change, the
panel restarts, but not while the screen is locked. Offline, it tries again at the next login. kirkus's
installer has all of this done beforehand for the account it makes (`kirk-session --prepare`).

**A copy of your own.** An account can also have Kirkshell from its own installer, in
`~/.local/share/kirkshell`, to try a change or a newer version. `kirk-session` uses that one for as long as
it's newer than the version of Kirkshell kirkus's has taken in, or has changes of yours; `kirkshell uninstall`
removes it. It doesn't have kirkus's pages: `kirk-system-update` opens System Update's own window then. In the
Kirkshell that comes with kirkus, `kirkshell update` only says that updates come with kirkus
(`kirkshell/install.sh`).

**Updates** swap `/usr/share/kirkshell` for the new one in one go, so a desktop that's running keeps its files
until the next login. The old folder goes at the next start (`tmpfiles.d/kirkshell.conf`).

### From KDE Plasma

Until December 2026 (26.12.17), kirkus's desktop was KDE Plasma. `apply-to-installed.sh` moves a computer
from then over in two updates:

1. The first installs Kirkshell beside Plasma and has the login screen start it, automatic login included.
   Plasma can still be picked there. At an account's first login, `kirk-new-desktop` says what changed.
2. The first update that runs while Kirkshell is in use removes Plasma: everything in Arch's `plasma` group
   and what was only installed for it, except the parts that work on their own (`take_plasma_away` has the
   list). Not while going back to an earlier version, and not while an account has a Plasma Vault, which
   only Plasma can open.

Each leaves a mark (`/var/lib/kirk-kirkshell-default`, `/var/lib/kirk-plasma-removed`), so a login screen
choice or a Plasma of your own after that stays. The installer leaves both. Someone who already uses
Kirkshell from its own installer has both done by the same update.

- Going back to 26.12.17 or earlier (`--goto`) brings back that day's packages, but not Plasma. Restoring a
  snapshot does.
- kirkus's Plasma themes and its Touchpad page stay for as long as Plasma does, then go. The old login
  scripts for Plasma stay on old computers, unused: updates don't delete single files.
- The long jump test covers both updates.

## About This Computer

The **About This Computer** entry in the app menu opens Kirkshell Settings → About: the computer's name,
processor, memory and disk, and the kirkus, Linux, Hyprland and Quickshell versions. The kirkus version there
comes from os-release (`PRETTY_NAME`), which `kirk-branding` writes. `fastfetch` shows more, from its own
settings in `/etc/xdg/fastfetch`.

## Boot splash

A Plymouth theme, `kirkus`, shows the word "kirkus" fading in on black while the system
starts. Files: `/usr/share/plymouth/themes/kirkus/`.

- **See boot messages:** press Esc while the splash is up.
- **Change it:** edit `kirkus.script`, then `sudo plymouth-set-default-theme -R kirkus`.
- **Turn it off:** remove `splash` (and `quiet`, for full messages) from `GRUB_CMDLINE_LINUX_DEFAULT` in
  `/etc/default/grub`, then `sudo grub-mkconfig -o /boot/grub/grub.cfg`.
- If the theme fails to load, Plymouth falls back to text; it never stops the boot.

## Login screen

There are two themes for SDDM:

- **Kirkshell's** (`kirkshell`) is the one in use: it looks like the lock screen, with the wallpaper, picture and
  accent colour of the account that's logging in. `kirkshell/update.sh` makes it, with kirkus's bird
  (Kirkshell's own installer puts it together on each computer).
- **kirkus's own** (`kirkus`) is there for when the first is turned off, or isn't there yet. It continues the
  boot splash: the logo in the same place, the password field under it, the date and time at the top, and the
  session plus Sleep / Restart / Shut Down along the bottom.

`/etc/sddm.conf.d/00-kirkus.conf` names kirkus's own, and `zz-kirkshell-theme.conf`, which SDDM reads last, puts
Kirkshell's over it. Kirkshell Settings → Appearance → **Match the lock screen** writes that second file, and so
does `kirk-login-theme`. Updates leave both files as they are.

- **Preview without logging out:** `kirk-login-preview`, or `kirk-login-preview kirkus` for the other one.
- **Switch:** `sudo kirk-login-theme kirkus` for kirkus's own, `sudo kirk-login-theme plain` for SDDM's plain
  one, and `sudo kirk-login-theme` for Kirkshell's again. On a computer that had Plasma, it also updates the
  file System Settings wrote, so the two always agree.
- **If the login screen is ever blank:** press Ctrl+Alt+F2, log in, run `sudo kirk-login-theme plain`,
  then `sudo systemctl restart sddm`.

The lock screen (Super+L) belongs to Kirkshell, not SDDM, so it's unaffected.

## Colours, icons and fonts

Kirkshell's default colours are kirkus's: dark, with a purple accent. They're on everything: the logo, the boot
menu, the login screen, the live USB, the desktop and the website.

| Colour | | For |
|---|---|---|
| Ink | `#16171b` | backgrounds; words in light mode |
| Bone | `#f3efe6` | words; backgrounds in light mode |
| Purple | `#9b6ef3` | the accent: the bird's head, the app icon, what's selected or switched on |
| Deeper purple | `#8852f1` | behind white words, on buttons |
| Lighter purple | `#b294f7` | words in the accent colour, on Ink |
| Amber | `#f2a93b` | warnings, and the terminal's yellow |

Kirkshell keeps its look where Plasma kept it (`kdeglobals`), and hands it on to Qt, KDE and GTK apps. A new
account is dark, and Kirkshell Settings → Appearance has the light twin and the rest. kirkus brings the files
for it:

| Part | Dark (the default) | Light | Where |
|---|---|---|---|
| Colours | **kirkus** (`KirkusDark.colors`): Ink backgrounds, Bone text | **kirkus Light** (`KirkusLight.colors`): Bone backgrounds, Ink text | `/usr/share/color-schemes/` |
| Icons | **kirkus**: Breeze Dark, with the bird as the start icon | **kirkus Light**: Breeze, with the bird | `/usr/share/icons/kirkus*/` |
| Wallpaper | **kirkus**, Ink picture | **kirkus**, Graphite picture | `/usr/share/wallpapers/kirkus/` |

- **Colours and fonts:** `branding/tools/make-color-schemes.py` writes both schemes, the defaults in
  `/etc/xdg/kdeglobals` (with the fonts, Google Sans and Hack), and Konsole's **kirkus** profile and colour
  scheme (`/usr/share/konsole/`, made the default by `/etc/xdg/konsolerc`; anyone who picks another
  profile keeps theirs). The purple in them is what Kirkshell makes of its accent colour, so apps look the same
  before and after Kirkshell sets one; `kirk-session` does that once, for accounts that never picked an accent
  colour. The live USB's start screen reads the same scheme from its copy of `kdeglobals`.
- **Fonts:** Google Sans, and DM Sans (also as a variable font, for the lock screen's clock), are bundled in
  `/usr/share/fonts/kirkus/`, with their licences in `/usr/share/licenses/kirkus-fonts/`.
- **Icons:** Kirkshell's are [Conflux](https://github.com/MoshiurRahmanAdib/Conflux-Icon-Theme) by
  MoshiurRahmanAdib (GPL-3.0), with folders in the accent colour. Each account downloads them from their
  author's page (`kirk-session-theme`, see "Kirkshell"). They're in neither Kirkshell's repository nor this
  one; keep it that way. kirkus's own two icon themes are what an account has until then, or offline. They
  contain only KDE's start icons (`start-here-kde` and friends), redrawn as the bird; everything else comes
  from Breeze Dark or Breeze. `make-screens.py` makes them.
- **Wallpaper ("Quiet"):** flat Ink with a large bird one shade lighter. It's a wallpaper package like KDE's
  own, with `contents/images_dark/` (Ink) and, for light mode, `contents/images/`: flat Graphite (`#2e2f34`, a
  step lighter than Ink), also with the bird one shade lighter (`#3b3c40`). Newer versions of Kirkshell show
  light mode a sand-coloured copy of that one, which they make by changing exactly these two greys: change them
  only together with Kirkshell.
  `/usr/share/backgrounds/kirkus.svg` is the Ink picture, kept for older accounts that point at it.
  No gradients: on 8-bit screens they show rings.
- **Konsole** only follows the desktop's colours without Plasma if its settings don't hold an empty
  colour scheme, which its first start writes down. `/etc/xdg/konsolerc` keeps it from doing that for
  new accounts, and `kirk-session` removes it from older ones.

## Touchpad clicks

Kirkshell Settings → Touchpad has **Physical clicks: Ignore** for each touchpad: for a click that's stuck or
broken. It asks for an administrator password, and takes effect at the next login. The page is
Kirkshell's; the setting is kirkus's and belongs to libinput. `kirk-touchpad-clicks-apply` (run as root
through the polkit action `org.kirkus.touchpad-clicks`) adds a section for each ignored touchpad to
`/etc/libinput/local-overrides.quirks`, matched by its vendor and product numbers, that drops its button
events. Anything else in that file is kept. Libinput reads it when the desktop starts, and for the login
screen. The script's comment lists its commands (`status`, `list`, `set`), which Kirkshell relies on. An
earlier kirkus ignored every touchpad's clicks in one section: the first change replaces it with a
section per touchpad.

## Wi-Fi and Bluetooth sound

Bluetooth is on 2.4 GHz. In many computers, Macs above all, it shares a chip or antennas with Wi-Fi, and while
Wi-Fi is on 2.4 GHz too, headphones miss some of the sound. `kirk-wifi-band` keeps the two apart:

- **By itself:** while Bluetooth headphones or a speaker are connected, it moves Wi-Fi from 2.4 to 5 GHz, if the
  network it's on is in reach there with a signal of at least 50%. It doesn't wait for the sound to cut out,
  which nothing tells it. `kirk-wifi-band@.service` runs it (as root) when a Bluetooth device connects (udev's
  `90-kirk-wifi-band.rules`) and when Wi-Fi does (NetworkManager's `dispatcher.d/90-kirk-wifi-band`).
- **The switch:** 2.4 GHz on or off for a saved network, in Kirkshell Settings → Network (`WifiBands.qml`, in
  kirkus's part of Kirkshell). Off is NetworkManager's band "5 GHz (A)", which leaves out 6 GHz as well. It's only
  there if the computer's Wi-Fi has 5 GHz.

Moving means joining the network again, so Wi-Fi is gone for a few seconds. The saved network stays as it is: the
band is set in memory (`nmcli connection modify --temporary`), and only until it has joined. Out of reach of
5 GHz, NetworkManager joins it on 2.4 GHz again by itself, after 20 seconds or so. Nothing tells when 5 GHz is
back, so from then on `kirk-wifi-band.timer` has it look every five minutes, as long as the headphones are
connected.

If 5 GHz can't be joined, it goes back to 2.4 GHz at once. The top of the script says what it leaves alone (a band
somebody chose, a VPN, 5 GHz that didn't work…).
`journalctl -t kirk-wifi-band` has what it did and why, and `/run/kirkus/wifi-band` when. The first time, it says
so in a notification. `sudo touch /etc/kirk-wifi-band.off` turns it off, but not the switch.

`tools/wifi-band-test.py` tries every case with stand-ins for NetworkManager and BlueZ.

## Other defaults

- zram swap with zstd, capped at 4 GB
- PipeWire audio
- A firewall (ufw): incoming connections blocked, outgoing allowed, KDE Connect (ports 1714–1764)
  let through. `kirk-firewall-setup.service` turns it on once, at the first start after installing or
  after the update that added it, and leaves `/var/lib/kirk-firewall-setup` so it never overrides
  you afterwards. The **Firewall** app switches it on or off (`plasma-firewall`, KDE's page for it, in a
  window of its own).
- `power-profiles-daemon`, for the power mode in Kirkshell Settings
- Discover with Flatpak and Flathub set up, for installing and updating apps
- Chrome, Chromium, Brave, Edge, Vivaldi and ungoogled-chromium from Flathub can install web apps:
  `/var/lib/flatpak/overrides/<app id>` lets them write menu entries and icons
  (`~/.local/share/applications`, `~/.local/share/icons`, as home paths: the `xdg-data/` form clashes
  with the browser's own links and it then won't start), which Flathub doesn't allow by default.
  It means the browser can add launchers to the app menu, as it can when not installed as a Flatpak.
