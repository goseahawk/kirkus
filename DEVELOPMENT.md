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
| `UPDATING.md` | how to keep an installed system up to date |
| `DEVELOPMENT.md` | this file |
| `CLAUDE.md` | project notes that Claude Code reads automatically |
| `overlay/airootfs/` | files for the live USB: `install.sh`, `kirk-install-backend`, the start screen, live Wi-Fi detection |
| `overlay/installed/` | files copied into every installed system (incl. `kirk-detect`) |
| `overlay/hardware/broadcom-wl/` | added only when a chip needs the `wl` driver |
| `overlay/hardware/mac/` | added only on Intel Macs |
| `branding/` | the logo files (`build/`) and the tools that make every screen image from them (`tools/`) |
| `site/` | the download website, published to GitHub Pages by `.github/workflows/website.yml` |
| `touchpad-page/` | System Settings' Touchpad page as kirkus ships it: KDE's page with "Physical clicks: Ignore" (see "Touchpad page") |
| `.github/` | the Build ISO, Weekly release, Long jump test, Touchpad page and Website workflows, and the weekly release's helper script |
| `tools/` | Intel Mac boot troubleshooting (a read-only diagnosis script and a repair script), and the long jump test (`long-jump.sh`) |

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
to it (see "The Arch date"), then installs the same files and settings as the installer (branding,
splash screens, login screen, About page, updates, hardware support) without reinstalling. When the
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
  - `/run/kirkus/status`: progress as KEY=value lines, which System Update shows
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
- **System Update** is the window for all of it (see below). Notifications come from `kirk-notify`,
  which sends to every logged-in Plasma session.
- Going back can bring an earlier Firefox, which would then refuse the profile ("You've launched an
  older version of Firefox"). `/etc/xdg/plasma-workspace/env/kirkus-firefox.sh` sets
  `MOZ_ALLOW_DOWNGRADE=1` at login, as Fedora does for its rollbacks.

## The Arch date

`arch-date` names the day of Arch Linux packages this version of kirkus uses. The ISO is built from
that day (`build.sh` points the profile's pacman.conf at it and stops reflector replacing the live
system's mirrorlist), the installer installs from it, and `apply-to-installed.sh` moves installed
computers to it.

### Weekly releases

The **Weekly release** workflow moves the date by itself. Every Thursday it sets `arch-date` to a week
ago, commits it to main, builds the ISO and publishes a release (through Build ISO), so kirkus
computers stay a week or two behind Arch: Arch's own users find a bad update first. The release notes
(What's New in System Update) list the notable version changes: Linux, Plasma, Firefox and so on.

- It never moves the date backwards, so a week after a manual release with a newer date, it skips.
- Before it moves the date, the **Long jump test** updates kirkus computers from half a year and a
  year back to the new day (see "Long jumps"). If that fails, it opens an issue and waits. Fix what
  broke, then run the workflow by hand. **Release even if the long jump test fails** is only for when
  the test itself is at fault (an Arch server down, say).
- Each date it releases is added to `arch-date-history`.
- It waits, and opens an issue, when Arch has posted news since the last date that mentions a manual
  step or security. Read the news, make any change kirkus computers need in `apply-to-installed.sh`,
  then run the workflow by hand (Actions → Weekly release → Run workflow) with **Release despite Arch
  news** ticked.
- To hold back a bad week, disable it: Actions → Weekly release → ⋯ → Disable workflow. Enable it again
  later. The helper (`.github/scripts/weekly-release.py`) reads Arch's news feed and the archive's
  package lists.

### Moving the date by hand

1. Read [Arch's news](https://archlinux.org/news/) since the current date. kirkus computers no longer
   see it, so any manual step it asks for is kirkus's job now: do it in `apply-to-installed.sh`, or
   stay on an earlier day.
2. Change the date in `arch-date` to yesterday or earlier, add it to the end of `arch-date-history`,
   and push to main.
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
  never by dates. The linux-firmware split of June 2025 is the model.
- **Old computers update with their own old `kirk-update`.** It downloads the newest release
  (`github.com/goseahawk/kirkus/archive/refs/tags/<tag>.tar.gz`, tags as bare versions) and runs its
  `apply-to-installed.sh` with `KIRK_VERSION`, `KIRK_SNAPSHOT_TAKEN` and `KIRK_ALLOW_DOWNGRADE`. Keep all
  of that working: the repository's address, the tag names, `apply-to-installed.sh` at the top of the
  project, and those variables.

**The long jump test** (`tools/long-jump.sh`, run by `.github/workflows/long-jump.yml`) checks this on
Arch's real packages. In a chroot it sets up a kirkus computer as it was on an old day: Arch's bootstrap
from then, the installer's packages from that day, Arch's signing keys as they were that day, and the
release that used that day. Then it wakes the computer up today, updates it as `kirk-update` does, and
checks the result: every package at the new day, none missing a dependency, the boot image and the
Broadcom driver built for the new kernel, and Plasma, KWin, System Settings, PyQt6, SDDM and
`kirk-update` able to start. The Weekly release runs it on the new day from half a year and a year back
(the latest day in `arch-date-history` on or before each; until kirkus is that old, its first day).

- Run it by hand from Actions → Long jump test → Run workflow, optionally from any day. A day no kirkus
  computer had works too: it's then plain Arch with kirkus's packages. The run's summary lists the
  checks, and the full log is kept with the run.
- Or on any Linux computer with 25 GB to spare: `sudo tools/long-jump.sh /var/tmp/jump 2026-06-04`
  (add a release tag to start from that release). The old computer stays in that folder, so running it
  again only repeats the update.
- It can't boot anything: GRUB, the boot splash and the desktop itself aren't covered.
- When it fails, look for the first error in the log. Usually Arch changed something that needs a
  manual step (the fix goes in `before_step`), or a package has gone that `drop_gone_deps` can't remove.

## System Update

`kirk-system-update` (PyQt6) is System Settings → System Update (`kirkus-auto-update.desktop`). It
shows the version, its Arch date and when it was last updated; a card with the current state
(checking, up to date, a new version with What's New, running with progress, finished, didn't finish,
skipped because the computer went back from it); the automatic update setting; Go Back (to the version
before, from the history, if it names an Arch day), Other Versions and Snapshots (Timeshift, on
Btrfs); and the update history.

- It runs as the user. It reads `kirk-update --status`, `/run/kirkus` and the history, and asks
  GitHub's API for the releases and raw.githubusercontent.com for each one's `arch-date`.
- Changes go through pkexec: `org.kirkus.update` for `kirk-update --start [--goto VERSION]`, which
  starts `kirk-update-now.service` or `kirk-update-goto@VERSION.service`, so closing the window never
  stops an update; `org.kirkus.auto-update` for `kirk-auto-update on|notify|off`.
- **Updates from** shows the source; **Change…** opens the Update Source dialog (kirkus versions or Arch
  mode), applied like the other setting. In Arch mode the window shows Arch's news since the last update
  (from archlinux.org's feed) and doesn't offer Go Back or Other Versions.
- It looks and behaves like KDE's own settings windows: the setting changes on Apply, with Help,
  Defaults, Reset, OK, Apply and Cancel along the bottom, and asks before closing with an unapplied
  change. See "GUI apps" in CLAUDE.md.
- Without PyQt6 it opens `kirk-auto-update-settings`, the setting alone, with kdialog.
- What's New shows each release's notes up to the line `<!-- end of notes -->`, which the Build ISO
  workflow puts above the install instructions.

## The installer

### The start screen

On the live USB, logging in on the first console starts X with `kirk-live-gui`: Openbox, with its
kirkus theme (title bars like KDE's Breeze, `usr/share/themes/kirkus`), and the start screen,
`/usr/share/kirkus/live/launcher.py`. It's a PyQt6 app that looks like KDE made it: two Breeze
buttons (Connect to Wi-Fi, Install kirkus), each opening an xterm, the network status from `nmcli`,
and Restart / Shut Down / Text Console. While the installer's window is open, those three ask first.
"Text Console" ends the X session and shows the text instructions (`welcome`; `gui` restarts it).

The live USB has no Plasma, so the start screen sets what Plasma's platform theme would: the Breeze
style, the palette from `/etc/xdg/kdeglobals` (`build.sh` copies the installed system's), Breeze Dark
icons recoloured to the scheme as KDE does, Noto Sans, and a display scale from the screen height
(100% at 900 pixels, up to 200%). In a Plasma 6 test it rendered pixel-identical to KDE's own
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
  `/etc/X11/xorg.conf.d/00-keyboard.conf` (`KIRK_XKB_LAYOUT`), which SDDM and Plasma use.
- **Disks** are listed with `lsblk`, leaving out the USB stick kirkus is running from
  (`/run/archiso/bootmnt`). Free-space installs check there's room before going on.
- **Time zone:** suggested from `https://ipapi.co/timezone` (5-second timeout, UTC if it fails).
  Typing a city finds the matching zone.
- **Language setting:** suggested from the keyboard, checked against `/usr/share/i18n/SUPPORTED`.
- **Filesystem and install method** are behind "advanced options". `KIRK_FS` and `KIRK_ENGINE` set
  beforehand become their defaults.

### How the install is split up

This project does as little of the installing itself as it can:

| Stage | Who does it | Why |
|---|---|---|
| Partitioning, btrfs subvolumes, mounting | this project | archinstall can't carve a partition out of free space beside another system while reusing its EFI partition |
| Base system, KDE Plasma, locale, mirrors, fstab | **archinstall** | Arch's own maintained installer |
| Bootloader | this project | archinstall's pre-mounted mode has an open bug where `grub-install` fails ([#2054](https://github.com/archlinux/archinstall/issues/2054)); the documented workaround is to run `grub-install` yourself |
| Hardware support, Timeshift, branding, your user account | this project | |

The config given to archinstall uses only `pre_mounted_config`, whose two keys have stayed stable
across releases, rather than its manual-partitioning schema, which changes between versions. If
archinstall fails, the installer falls back to plain `pacstrap` automatically; `KIRK_ENGINE=pacstrap`
forces that. Both produce the same system. archinstall is given a throwaway root password because
it insists on one; your account is created afterwards and root is locked.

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
welcome message, System Settings → About this System, fastfetch, the login banner and the GRUB menu.

- `build.sh` uses the date you build the ISO, and the installer passes it on in `/etc/kirk-release`.
  `apply-to-installed.sh` uses the date you run it. Override either with `KIRK_VERSION=26.11.18`.
- **Publishing a release:** tag it with the version exactly, e.g. `26.11.18` or `26.11.18.1` (no `v`
  in front), and publish it on GitHub (the Build ISO workflow does both). Installed systems with
  automatic updates install the newest published release within a few hours, Arch date included.
  Drafts and pre-releases aren't picked up, so you can test one first.
- **Release notes** are what people see under What's New in System Update, so write them for users.
  The workflow adds the Arch date and the install instructions below them.
- os-release gets `NAME="kirkus"`, `PRETTY_NAME="kirkus 26.11.18"`, `VERSION` and
  `VERSION_ID`. pacman resets os-release whenever the `filesystem` package updates, so a hook
  rebuilds it from `/etc/kirk-release`.

## The website

`site/` is the download website, at https://goseahawk.github.io/kirkus/. It's plain HTML and CSS,
with the DM Sans font (SIL Open Font License, `site/fonts/OFL.txt`) bundled so nothing loads from
other sites. `download.js` asks GitHub's API for the latest release and points the button at its
ISO, with the version, size and date; if that fails, the button links to the latest release page.
So publishing a release updates the website by itself.

Any change to `site/` on main is published by the **Website** workflow. One-time setup: Settings →
Pages → Source: **GitHub Actions**.

## Btrfs layout and snapshots

Subvolumes: `@` (/), `@home` (/home), `@log`, `@cache` (pacman cache). Timeshift is pre-configured in
Btrfs mode with daily and weekly snapshots of `@`. Your `/home` is **not** included by default; change
that in Timeshift → Settings → Users.

- A baseline "Fresh install" snapshot is made on first boot.
- A snapshot is taken before every kirkus update and going back (`kirk-update`), and before upgrades
  of the kernel, systemd, GRUB, mesa, Plasma and the Wi-Fi driver made any other way (at most one every
  2 hours). They're tagged daily, so Timeshift keeps the newest 5.
- `grub-btrfs` adds a snapshots submenu to GRUB. Boot any snapshot read-only to test it, then restore
  it for real from Timeshift.
- `sudo timeshift --list`, `sudo timeshift --create`, or the Timeshift app.
- Snapshots live on the same disk, so they protect against a bad update, not a dead disk. Keep real
  backups of /home.
- ext4 skips all of this; choose it in the installer.

## About This Computer

System Settings → **About this System** shows the logo and name with the usual CPU, memory,
graphics and Plasma details, plus four extra lines:

| Line | Source |
|---|---|
| Model | maker and model from the firmware, with friendly names for some Macs (e.g. `MacBookAir7,2` → "MacBook Air (13-inch, Early 2015 or 2017)") |
| Battery | health as % of design capacity, plus charge cycles when the firmware reports them |
| Storage | free / total on `/`, and whether it's Btrfs with snapshots |
| Installed | the install date from `/etc/kirk-release` |

The **About This Computer** entry in the app menu opens it directly. It's wired up by `LOGO=kirkus-logo`
in os-release and `/etc/xdg/kcm-about-distrorc`, which lists the `kirk-about-*` scripts.
KInfoCenter **refuses to open** if one of those scripts prints anything other than exactly two lines,
so keep that rule when editing them.

## Boot splash

A Plymouth theme, `kirkus`, shows the word "kirkus" fading in on black while the system
starts. Files: `/usr/share/plymouth/themes/kirkus/`.

- **See boot messages:** press Esc while the splash is up.
- **Change it:** edit `kirkus.script`, then `sudo plymouth-set-default-theme -R kirkus`.
- **Turn it off:** remove `splash` (and `quiet`, for full messages) from `GRUB_CMDLINE_LINUX_DEFAULT` in
  `/etc/default/grub`, then `sudo grub-mkconfig -o /boot/grub/grub.cfg`.
- If the theme fails to load, Plymouth falls back to text; it never stops the boot.

## Login screen

An SDDM theme, `kirkus`, continues the boot splash: the logo in the same place, the password field
under it, the date and time at the top, and the session plus Sleep / Restart / Shut Down along the
bottom. A wrong password shakes the field; Caps Lock gets a warning.

- **Preview without logging out:** `kirk-login-preview`.
- **Switch theme:** `sudo kirk-login-theme breeze`, and back with `sudo kirk-login-theme`. This also
  updates System Settings' own config, so the two always agree.
- **If the login screen is ever blank:** press Ctrl+Alt+F2, log in, run `sudo kirk-login-theme breeze`,
  then `sudo systemctl restart sddm`.

The lock screen (Super+L) belongs to Plasma, not SDDM, so it's unaffected.

## Desktop theme

The theme is called **kirkus** everywhere System Settings → Colors & Themes shows one, with a light
twin:

| Part | kirkus (the default) | kirkus Light | Where |
|---|---|---|---|
| Global Theme | **kirkus** (`org.kirkus.splash`, named so because it began as the splash alone) | **kirkus Light** (`org.kirkus.light`) | `/usr/share/plasma/look-and-feel/` |
| Colors | **kirkus** (`KirkusDark.colors`): Ink backgrounds, Bone text | **kirkus Light** (`KirkusLight.colors`): Bone backgrounds, Ink text | `/usr/share/color-schemes/` |
| Plasma Style | **kirkus** | **kirkus** | `/usr/share/plasma/desktoptheme/kirkus/` |
| Icons | **kirkus**: Breeze Dark, with the bird as the start icon | **kirkus Light**: Breeze, with the bird | `/usr/share/icons/kirkus*/` |
| Wallpaper | **kirkus**, Ink picture | **kirkus**, Graphite picture | `/usr/share/wallpapers/kirkus/` |
| Splash Screen | **kirkus** | **kirkus** | the `org.kirkus.splash` package |

Both use Marigold for selections and focus (with Ink text on it), and KDE's Breeze window borders and
application style, which take their colours from the scheme. Each Global Theme's `contents/defaults`
lists what "Apply" sets. `/etc/xdg/kdeglobals` and `/etc/xdg/plasmarc` make kirkus everyone's
default, and make kirkus Light and kirkus the pair that **Switch to Dark Mode at Night** uses (KDE's
default is Breeze). A new account is fully kirkus from its first frame, with no scripts involved.

- **No panel layout of our own.** New accounts get KDE's own default panel, which always matches the
  installed Plasma. With a copy of it in the kirkus Global Theme, new accounts on Arch's newer Plasma
  got no panel at all.
- **Colours:** `branding/tools/make-color-schemes.py` writes both schemes, the defaults in
  `/etc/xdg/kdeglobals` and `/etc/xdg/plasmarc`, and Konsole's **kirkus** profile and colour scheme
  (`/usr/share/konsole/`, made the default by `/etc/xdg/konsolerc`; anyone who picks another profile
  keeps theirs).
- **Plasma Style:** like KDE's Breeze Dark style, it has no pictures of its own: Plasma draws the
  panel and pop-ups with Breeze's shapes, in the current scheme's colours. Its `plasmarc` names the
  kirkus wallpaper as its default.
- **Icons:** the two icon themes contain only KDE's start icons (`start-here-kde` and friends: KDE's
  logo, a "K" that looked like the old kirkus mark), redrawn as the bird; everything else comes
  from Breeze Dark or Breeze. That's how the Application Launcher shows the bird with no setting at
  all. The bird's body is drawn in the theme's text colour (KDE recolours SVG parts marked
  `ColorScheme-Text`), so it's Bone on a dark panel and Ink on a light one. `FollowsColorScheme=true`
  in their `index.theme` is what lets Breeze's icons take the Marigold accent, as Breeze's own do.
  `make-screens.py` makes them.
- **Wallpaper ("Quiet"):** flat Ink with a large bird one shade lighter; on kirkus Light, flat
  Graphite (`#2e2f34`, a step lighter than Ink) with the bird one shade lighter too. A light
  wallpaper behind light windows made the whole screen glare. It's a wallpaper package like KDE's
  own, with `contents/images_dark/` (Ink) and `contents/images/` (Graphite), and Plasma picks the
  one that matches the colour scheme (an account shows a changed picture at its next login). The
  Global Themes name it (`Image=kirkus`), so it's also the lock screen's wallpaper.
  `/usr/share/backgrounds/kirkus.svg` is the Ink picture, kept for older accounts that point at it.
  No gradients: on 8-bit screens they show rings.

Existing accounts are brought over once each, at login, by three autostart scripts. Each leaves a
file in `~/.config` so it never runs again:

| Script | Does | Leaves alone |
|---|---|---|
| `kirk-set-theme` | puts the account on the kirkus theme (never panels or widgets) | accounts on any scheme other than KDE's Breeze ones or kirkus (`kirk-theme-4-done`) |
| `kirk-set-wallpaper` | switches desktops showing the older kirkus file or KDE's "Next" to the kirkus wallpaper | any other wallpaper (`kirk-wallpaper-2-done`) |
| `kirk-set-launcher-icon` | puts the bird on the Application Launcher | an icon someone picked (`kirk-launcher-icon-2-done`) |

`kirk-set-theme` runs KDE's Global Theme tool (`plasma-apply-lookandfeel`), then checks each setting
and writes whatever is still wrong into the account's config itself, and tells everything running
to reload. It only leaves its file once the colours really are kirkus, so a failed attempt is
retried at the next login. KDE's apply tools can't be trusted alone: when they think a theme is
already set (and `/etc/xdg` makes them think so) they change nothing and still report success. That's
how an earlier version left accounts that had KDE's Breeze colours saved without a scheme name
stuck on Breeze. It logs to the journal: `journalctl -t kirkus-theme`.

Plasma 6 records a Global Theme's choices in `~/.config/kdedefaults/`, which a Plasma login reads
before `/etc/xdg` (startplasma puts it first in `XDG_CONFIG_DIRS`). `kreadconfig6` always includes
the system-wide default, so `kirk-set-theme` reads the account's own files to see what it chose.

**`kirk-theme-check`** (no sudo) prints an account's theme settings next to kirkus's, whether Plasma
can see the kirkus themes, which login steps have run, and the recent `kirkus-theme` log. Ask for
its output when someone's desktop doesn't look like kirkus.

**Previews.** Each Global Theme's `contents/previews/fullscreenpreview.jpg` (1920×1080) and
`preview.png` (600×337) are real screenshots of a fresh kirkus account in that theme, with Dolphin
at Home and Konsole showing `fastfetch`, so the preview is exactly what you get. Retake them if the
look changes. The login screen and splash previews are drawn by `make-screens.py` from the same
images and numbers the real screens use.

## Startup splash (after login)

The Plasma splash, `org.kirkus.splash`, uses the same logo in the same place. When you log in, the
password field disappears and the logo stays until the desktop appears. It's the default for every
account via `/etc/xdg/ksplashrc`; change it in System Settings → Colors & Themes → Splash Screen. The same
package is the kirkus Global Theme (see "Desktop theme").

## Touchpad page

System Settings → Mouse & Touchpad → Touchpad is KDE's own page with one row added, **Physical
clicks: Ignore**, for each touchpad: for a click that's stuck or broken. Ticking it turns tap to click
on for that touchpad and keeps it on (tapping is then the only click). Apply asks for an administrator
password, and the change takes effect at the next login.

- **The setting** belongs to libinput. `kirk-touchpad-clicks-apply` (run as root through the polkit
  action `org.kirkus.touchpad-clicks`) adds a section for each ignored touchpad to
  `/etc/libinput/local-overrides.quirks`, matched by the vendor and product numbers KWin reports, that
  drops its button events. Anything else in that file is kept. Libinput reads it when the compositor
  starts: at login, and for the login screen. The script's comment lists its commands (`status`,
  `list`, `set`). An earlier kirkus ignored every touchpad's clicks in one section, from a separate
  "Touchpad Clicks" entry (now retired: its files stay, emptied, and `kirk-touchpad-clicks` just opens
  the page). The page shows that old section as ticked for every touchpad; the first Apply that
  changes a click setting replaces it with a section per touchpad.
- **The page** can't be extended from outside: its QML is compiled into KDE's plugin. So kirkus ships
  its own build of `kcm_touchpad.so`, from KDE's plasma-desktop source with
  `touchpad-page/kirkus-clicks.patch` and `kirkusclicks.{h,cpp}`, in
  `/usr/lib/kirkus/plugins/plasma/kcms/systemsettings/`. At login,
  `/etc/xdg/plasma-workspace/env/kirkus-touchpad-page.sh` puts `/usr/lib/kirkus/plugins` first in
  `QT_PLUGIN_PATH`, but only when line 1 of `/usr/lib/kirkus/touchpad-page.version` is the installed
  plasma-desktop's version. Otherwise (in Arch mode after a Plasma update, say) System Settings shows
  KDE's page as it comes, without the row; ignored clicks stay ignored.
- **The build.** The **Touchpad page** workflow (`.github/workflows/touchpad-page.yml`) runs
  `touchpad-page/ci.sh` in an Arch container brought to `arch-date`. It takes that day's plasma-desktop
  version, downloads KDE's source and checks it against the checksum in Arch's own recipe (`.SRCINFO`
  at that version's tag on gitlab.archlinux.org; it stops if Arch ever builds plasma-desktop with
  patches), builds with `touchpad-page/build.sh`, checks the result with `touchpad-page/check.sh`, and
  commits the plugin and `touchpad-page.version`. Line 2 of that file says what it was built from
  (plasma-desktop, Qt and KDE Frameworks versions, the source's checksum); while that's unchanged,
  nothing is rebuilt. The Weekly release runs it before building the release, and it runs when
  `arch-date` or `touchpad-page/` change on main. If it fails it opens an issue, and the release goes
  ahead with the page as it was.
- **When the patch stops fitting** a new plasma-desktop (the issue says so): unpack the new source
  (`download.kde.org/stable/plasma/<version>/plasma-desktop-<version>.tar.xz`), copy `kcms/touchpad`
  to `a/kcms/touchpad` and `b/kcms/touchpad`, make the patch's changes in `b/` by hand (the row at the
  top of the right-click section of `ui/main.qml`, Tap to click's `enabled` and `checked`, and the
  small additions to `kcm.h`, `kcm.cpp` and `CMakeLists.txt`), then `diff -ruN a b`, without the
  timestamps, is the new patch. Push it; the workflow builds it.
- **Trying it** without a touchpad: `touchpad-page/mock-kwin.py` stands in for KWin's input devices
  (two touchpads and a mouse) on a session bus of its own, and `check.sh` opens the page against it
  with `kcmshell6`. To look at the page, build it with `build.sh` on a Plasma 6 system with the
  development files, then under one `dbus-run-session` run `mock-kwin.py` and
  `QT_PLUGIN_PATH=<out>/plugins systemsettings kcm_touchpad`. `KIRK_TEST_BIN` points the page at a
  stand-in helper, and a fake `pkexec` on `PATH` lets Apply run.

## Windows XP desktop (win4wine)

`kirk-win4wine`, run in Konsole as yourself, sets up [win4wine](https://github.com/mikuta0407/win4wine)
(not made by kirkus, LGPL) as a desktop of its own that people choose on the login screen, next to
Plasma: Windows XP's real taskbar, Start menu and folder windows, taken from the user's own XP ISO, on
a patched Wine, with the Linux apps in its Start menu. It can also set up ReactOS's shell (downloaded,
no ISO needed) or Windows 7's (from the user's ISO), and afterwards change their look and text size,
update win4wine, repair it or remove it; it asks what to do. Nothing of it is installed until someone
runs it.

- **What it does:** it clones win4wine into `~/win4wine` at `WIN4WINE_COMMIT` (the commit tested with
  kirkus; the menu's Update moves to the newest) and runs its `scripts/setup.sh --shell xp|reactos|win7
  --no-greeter`. That keeps SDDM and adds `/usr/share/xsessions/*-shell.desktop`, an X11 session, which
  the login screen's session label then cycles to. The rest is setup.sh's own work: Arch packages with
  `pacman -S --needed` (never `-Syu`, so the Arch date holds), Wine built from source in
  `~/win4wine/.local`, CUPS with a PDF printer, cursors in `/usr/share/icons/win4wine-*`, and for XP a
  helper for its User Accounts (`/usr/local/libexec/win4wine-account` and a polkit action).
- **While it works:** it waits for a running `kirk-update` (its lock) or pacman, keeps sudo's ticket
  fresh and the computer awake (`systemd-inhibit`), and a setup that stops part way carries on the next
  time. `~/.config/kirk-win4wine.conf` notes that, and where the ISOs are. It refuses to run as root or
  while a win4wine session of the user is running.
- **After updates:** when an update replaces a library its Wine was built with (a new soname), the menu
  says so and Repair builds Wine again. It reads that from `ldd` and from the `SONAME_` list in Wine's
  `config.h` (a name without a version number there is configure's stand-in for a library it didn't
  find). Updates never change `~/win4wine`.
- **Space and time:** a first setup with ReactOS on Arch's packages of 2026-12-01 took 17 minutes on 4
  cloud processors (15 of them building Wine), 2.5 GB in `~/win4wine` and 2.5 GB of Arch packages. It
  asks for 10 GB free (XP's and Windows 7's ISO files take room while they're taken out), and says
  "about an hour" for 4 processors.
- **Moving `WIN4WINE_COMMIT`:** in an Arch bootstrap chroot at the current `arch-date` with SDDM and a
  user, run `kirk-win4wine` as that user and set up ReactOS on the new commit; start
  `/usr/local/bin/reactos-shell-session` on Xvfb under `dbus-run-session` and look at it (Start menu, a
  Linux app); then try the menu's Change the look, Repair, and Remove followed by Repair. SDDM's
  greeter lists Wayland sessions only when `/dev/dri` exists, so Plasma is missing from its test mode
  in a container.

## Other defaults

- zram swap with zstd, capped at 4 GB
- PipeWire audio
- A firewall (ufw): incoming connections blocked, outgoing allowed, KDE Connect (ports 1714–1764)
  let through. `kirk-firewall-setup.service` turns it on once, at the first start after installing or
  after the update that added it, and leaves `/var/lib/kirk-firewall-setup` so it never overrides
  you afterwards. Switch it on or off in System Settings → Firewall (`plasma-firewall`).
- `power-profiles-daemon`, which integrates with Plasma's battery controls
- Discover with Flatpak and Flathub set up, for installing and updating apps
- Chrome, Chromium, Brave, Edge, Vivaldi and ungoogled-chromium from Flathub can install web apps:
  `/var/lib/flatpak/overrides/<app id>` lets them write menu entries and icons
  (`~/.local/share/applications`, `~/.local/share/icons`, as home paths: the `xdg-data/` form clashes
  with the browser's own links and it then won't start), which Flathub doesn't allow by default.
  It means the browser can add launchers to the app menu, as it can when not installed as a Flatpak.
