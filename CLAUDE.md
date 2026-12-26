# kirkus: notes for Claude

kirkus is a simple, easy-to-use Arch Linux distribution with the owner's own desktop, Kirkshell (Hyprland
and Quickshell, with KDE's apps), built with archiso. It
installs from a live USB (start screen + text installer), detects hardware (including Intel Macs),
and keeps itself updated. Public repo: github.com/goseahawk/kirkus. How it works inside is in
`DEVELOPMENT.md`; read that before changing anything.

## Working with the owner

- The owner usually wants each change committed and pushed to `main` when it's done, with a clear
  commit message. Commits use the owner's GitHub noreply address. Never put the owner's personal
  email address in the repo, commits or anything sent to an outside service.
- For appearance and branding changes (logo, colours, splash, login screen, wallpaper, themes), keep
  commit messages vague, e.g. "Update branding" or "Appearance tweaks". Don't describe the details.
- Keep replies short and plain: what changed, anything to watch out for, and what the owner needs to
  do (usually: publish a release, or run `sudo kirk-update --main` on the computer).
- For visual changes (logo, splash, login screen), render previews and offer a few options to choose
  from before applying.
- The owner's own computer is a 2015 MacBook Air (Broadcom `wl` Wi-Fi). It boots kirkus through
  `bless` from macOS Recovery. It has a copy of Kirkshell of its own too, which `kirk-session` prefers
  while that one is newer. That copy doesn't have kirkus's pages, so System Update opens its own window there.

## Docs

- `README.md`, `docs/` and `UPDATING.md` are for **users**: plain steps, no internals, no maintainer notes.
  Don't add lines about small internal features. They're laid out and worded like Kirkshell's page and guide
  (American spelling, short sentences), and the website (`site/`) like the README. What Kirkshell's guide
  already explains is linked, not repeated.
- Their pictures (`docs/pictures/`) come from the Pictures workflow, never from here: they have to show the
  real icons. Take them again when the look changes. DEVELOPMENT.md → "The GitHub page and the website".
- `DEVELOPMENT.md` is for maintainers: internals, the release process and the project layout.
- License stays the last section of the README, after "Building the ISO yourself".

## Rules that matter

- **Versions** are `YY.MM.DD`, or `YY.MM.DD.N` for later builds the same day. Release tags are the
  bare version (no `v`). `kirk-update` compares versions with `sort -V`.
- **Published releases go to every installed system automatically** (within hours, Arch date
  included). Test with `sudo kirk-update --main` on the owner's Mac, and a draft release or "Just
  build" in the Build ISO workflow for the ISO, first.
- **The Arch date** (`arch-date`) is the day of Arch packages a kirkus version uses; the ISO, the
  installer and every update follow it, and pacman on installed systems only sees that day. The
  **Weekly release** workflow moves it to a week ago every Thursday and publishes a release, unless
  Arch's news since the last date mentions a manual step, security, or packages being replaced or
  removed, or the long jump test fails (then it opens an issue and waits). Moving it by hand: read
  Arch's news first (kirkus computers no longer see it; manual steps go in `apply-to-installed.sh`), use
  yesterday or earlier, keep it within a week or two of Arch, and add it to `arch-date-history`.
  A bad date is taken back by publishing a newer version with an earlier date, with the weekly workflow disabled meanwhile, and deleted from
  `arch-date-history`. Package lists come only from the archive's copy of the day; packages come from
  Arch's mirrors first (a pacman `CacheServer`). Both addresses are only in `kirk-mirrorlist`.
- **Computers that haven't updated for months** must still update cleanly. `apply-to-installed.sh`
  catches up in steps of at most half a year through `arch-date-history`. Fixes for Arch's manual
  steps go in its `before_step` and stay there for good: make each one safe on any older kirkus
  computer and when it's already done, and decide by installed package versions, never by dates.
  Old computers update with their own old `kirk-update`, so keep its path working: the repository's
  address, bare-version tags, `apply-to-installed.sh` at the top of the release's tarball, and
  `KIRK_VERSION`, `KIRK_SNAPSHOT_TAKEN`, `KIRK_ALLOW_DOWNGRADE`. The Long jump test
  (`tools/long-jump.sh`) updates kirkus computers from 6 and 12 months back on Arch's real packages
  before every weekly release. DEVELOPMENT.md → "Long jumps".
- **GRUB on the EFI partition** follows the grub package: `kirk-grub-update` (pacman hook and every
  update) writes one self-contained file (`grub-mkstandalone`) over this system's own GRUB, in place
  (`EFI/BOOT/BOOTX64.EFI` on the Mac, so `bless` keeps working), and nothing else on the EFI
  partition. Updates never run a plain `grub-install` (only the repair tool `tools/kirk-boot-fix.sh`
  does): restoring a snapshot could then mix GRUB versions and stop at `grub>`. Changing how the file
  is made: bump its `KIND`.
  DEVELOPMENT.md → "GRUB on the EFI partition".
- **Arch mode** (`ARCH_MODE=yes` in `/etc/kirk-update.conf`, `kirk-update --arch-mode on|off`, or System
  Update → Updates → Advanced Options) takes packages straight from Arch's mirrors. kirkus versions still apply
  their files, but in Arch mode nothing goes back (`--goto` is refused, `apply-to-installed.sh` never
  uses `-Syuu`), and automatic updates wait for new Arch news to be read. Every future
  `apply-to-installed.sh` must keep reading `ARCH_MODE`.
- **`kirk-update` does every update** (one at a time, progress in `/run/kirkus`, a line per update in
  `/var/log/kirkus/history`); other scripts don't run `pacman -Syu`. After going back, an older
  `kirk-update` reads what newer ones wrote, so only ever add to the history format and the
  `kirk-update --status` keys.
- `apply-to-installed.sh` copies the whole `overlay/installed` tree (files in its `KEEP` list, like
  `/etc/kirk-update.conf`, are only installed when missing). It has no migration code for kirkus's
  own old file names; keep it that way (Arch's manual steps are different: see above).
- New programs in the live ISO (`overlay/airootfs/usr/local/bin`) need an entry in `build.sh`'s
  `file_permissions`, or archiso makes them non-executable.
- **Kirkshell** is its own project (github.com/goseahawk/Kirkshell), for anyone on Arch. kirkus has its own
  version in `kirkshell/source`: Kirkshell with kirkus's changes (its CLAUDE.md is Kirkshell's, and holds there
  too), changed in the same commits as the rest of kirkus. Then run `kirkshell/update.sh`, which writes the copy
  in `overlay/installed` (everything under `usr/share/kirkshell`, and its other files): never edit that by hand.
  kirkus's own parts go in `quickshell/kirkus`. Changes to Kirkshell's own files stay few and small, each marked
  `kirkus:`, so that Kirkshell's new versions still merge in (`kirkshell/merge.sh`). The Kirkshell workflow does
  that every hour and in the Weekly release, when they pass the tests; on a clash it keeps what kirkus has and
  opens an issue. What would suit everyone on Arch goes into Kirkshell itself. The workflow also builds the
  parts for the day's Hyprland (`usr/lib/kirkus/kirkshell`); never commit a build made anywhere else. What Kirkshell's
  installer does for an account happens at login (`kirk-session`; `kirk-session-theme` runs the installer's
  own steps for the look). DEVELOPMENT.md → "Kirkshell".
- **From KDE Plasma:** `apply-to-installed.sh` still moves computers from before Kirkshell over, in two
  updates. Keep that for good: computers that have been off for months still need it. Never remove Plasma
  from a computer that has the mark `/var/lib/kirk-plasma-removed`: someone put it there by hand.
- App menu entries are `.desktop` files in `overlay/installed/usr/share/applications/`. To retire one, keep
  its file emptied (no name): updates never delete files. Discover's "Software Update" page is hidden in
  `/etc/xdg/kdeglobals`.

## GUI apps

The owner wants kirkus's own windows to look and work like Kirkshell's:

- Where they can be, they're pages of Kirkshell Settings, in kirkus's own Kirkshell (`quickshell/kirkus`:
  Updates, Snapshots, Firewall; DEVELOPMENT.md → "kirkus in Kirkshell Settings"), with root helpers run through
  pkexec (`kirk-snapshots`, `kirk-firewall`, one polkit action per command). A window of their own is QML that
  Quickshell runs, with `common`, `settings` and `kirkus` as links to Kirkshell's folders, like System Update's
  (`overlay/installed/usr/share/kirkus/system-update`, with a Python program behind its pages). No colours,
  fonts or controls of their own where Kirkshell has one: `Theme`, `KButton`, `SwitchRow`, `ChoiceRow`, `Card`,
  `Note`, `LineIcon`...
- Have `kirkshell/check.sh` open each page and window, in each state, so that a new Kirkshell that breaks one
  doesn't come in. Kirkshell's `tests/words-test.sh` and `tests/lineicons-test.sh` look at them too.
- As in Kirkshell Settings: choices take effect at once (no Apply), a question first where something is hard
  to undo, one button in the accent color at most, title case for buttons, page names and window titles, and
  everything else written like a sentence. Plain words, American spelling, "…" on buttons that ask something
  first.
- Simple choices and messages from scripts: kdialog and `kirk-notify`.
- Try it in light and dark, in a small window, and in every state, and show screenshots.
- The live USB's start screen (`overlay/airootfs/usr/share/kirkus/live/launcher.py`) is the exception. It's
  PyQt6 in KDE's style: there's no desktop on the live USB, and KDE's platform theme would add about 290 MiB
  to the ISO. So it sets what that would itself: Breeze, the palette from `/etc/xdg/kdeglobals` (a copy of the
  installed one), Breeze Dark icons recoloured to the scheme, Noto Sans. It renders pixel-identical
  to KDE's own theming; keep it that way. Openbox there has a matching theme
  (`overlay/airootfs/usr/share/themes/kirkus`). Test it on Arch's real packages too: Arch mirrors
  can be reachable here, and an Arch bootstrap chroot with Openbox and Xvfb is the live USB's setup.

## Branding

- kirkus's colours are Kirkshell's default ones: dark, with a purple accent. Palette: Ink `#16171b`, Bone
  `#f3efe6`, purple `#9b6ef3` (`#8852f1` behind white words, `#b294f7` for words on Ink). Amber `#f2a93b`, the
  accent until December 2026, is only for warnings and the terminal's yellow. If Kirkshell's defaults change,
  kirkus's change with them. DEVELOPMENT.md → "Colours, icons and fonts".
- The mark is a vulture (the bird) with a purple head. The logo files are in `branding/build/`:
  `logo.svg` (lockup on light), `logo-dark.svg` (on dark), `logo-one-color.svg`, `icon.svg` (app
  icon: the bird on a purple rounded square), `mark.svg` (one-colour bird), `mark-color.svg` and
  `mark-dark.svg` (the bird cut out of the two lockups). The wordmark is DM Sans Bold, always
  lowercase; DM Sans is bundled in `overlay/installed/usr/share/fonts/kirkus/`.
- `branding/tools/make-screens.py` builds every screen image, the wallpaper and the app icon from
  those files (including the live USB's `wordmark.svg`); `make-fastfetch-logo.py` does the rest.
  Rerun them after any logo change, copy the three files in `site/`, and run the Kirkshell workflow once
  it's on main (with the version kirkus has: its login screen has a copy of the bird).
- How the desktop looks is Kirkshell's (its defaults are kirkus's: dark, a purple accent, Google Sans).
  kirkus brings the colour schemes, icons (Breeze with the bird as KDE's start icon) and wallpaper, all
  called kirkus, with kirkus Light as the twin. DEVELOPMENT.md → "Colours, icons and fonts".
- Kirkshell's icons are Conflux, by MoshiurRahmanAdib (GPL-3.0). Each account downloads them from their
  author's page: never put them in this repo, and name their author wherever they're mentioned.
- The colour schemes, `/etc/xdg/kdeglobals` and Konsole's profile come from
  `branding/tools/make-color-schemes.py`.
- The wallpaper is "Quiet": flat Ink with a large bird one shade lighter (flat Graphite `#2e2f34`,
  a step lighter than Ink, for the light look), as the package `/usr/share/wallpapers/kirkus`. No
  gradients (the owner found the old one cheap; they band on real screens), and no Bone one: the owner found
  it hurt their eyes behind light windows. In light mode Kirkshell shows a sand-coloured copy, a shade darker
  than Bone, which it makes itself by changing exactly the picture's two greys: don't change those.
- SVG icons must suit Qt's strict SVG reader: self-closing elements, nothing nested oddly, no filters. A
  file Qt rejects shows nothing at all.
- Every screen is Ink and centres its image at `x = W/2`, `y = H/2 - 50`, with even image sizes:
  GRUB background = the bird; boot splash (Plymouth) = the word "kirkus", fading in; kirkus's own login screen
  (SDDM) = the bird at 30% opacity. The login screen in use is Kirkshell's, like its lock screen.
- GRUB's snapshot list is a page of its own, `snapshots.txt` (monospaced, so grub-btrfs's columns
  line up), which kirk-grub-update's GRUB switches to. Keep it in step with `theme.txt`.

## Testing

There's no way to try kirkus on real hardware from here, so:

- Syntax-check every script (`bash -n`, `sh -n`, `python3 -m py_compile`) and validate XML/JSON.
- Test scripts against mocks of the commands they call (pacman, nmcli, gdbus, curl, kdialog), with
  paths redirected to a temporary folder, covering each case.
- Say clearly what has only been tested that way.
- The desktop: `kirkshell/check.sh ACCOUNT PICTURES` opens it in an Arch chroot, on Arch's real packages,
  and takes pictures of it; look at them. sway stands in for Hyprland there (no graphics card here), so
  moving windows, title bars and gestures aren't tested: say so. `tools/long-jump.sh` leaves such a
  chroot in its WORK folder. `KIRK_TEST_CONTAINER=yes kirkshell/ci.sh OUT` does everything the
  Kirkshell workflow does but the merge, on a bare Arch chroot made for it. Both download the icons;
  `KIRKSHELL_CONFLUX_REPO` and `KIRKSHELL_CONFLUX_COMMIT` can name a made-up set instead.
- One window or scene on the real Hyprland, title bars included: Kirkshell's project has a test session with a
  pretend graphics card, `tests/session/run.sh SCRIPT` (not as root; `tools/pictures` uses it).
- The whole way from the login screen on real Hyprland: QEMU as for boot changes below, with
  `-device virtio-vga`, 4 CPUs and `-cpu Nehalem` (software graphics; a minute or so from the login to the
  panel, and windows take 20 seconds). QEMU gets newer processors' vector instructions wrong: with `-cpu max`,
  Hyprland and windows crash or stay empty, which has nothing to do with kirkus. Blur and animations off in
  `~/.config/kirkshell/hyprland.lua` make it quicker. A touchpad can be made with uinput.
- kirkus's pages and System Update's window: `tools/pretend-updates.sh FOLDER STATE` makes a pretend computer
  and GitHub in that state, with snapshots and a firewall, which the `KIRK_TEST_*` variables in `FOLDER/env`
  point Kirkshell and the window at. `backend.py` runs by itself too: it reads and writes lines
  of JSON. `kirk-update` and `kirk-auto-update` take `KIRK_TEST_ROOT` and `KIRK_TEST_BIN` the same way.
- `kirk-wifi-band` (Wi-Fi to 5 GHz while Bluetooth headphones are connected): `tools/wifi-band-test.py` has every
  case, with stand-ins. They can't show what NetworkManager really does with it; QEMU as for boot changes below
  can, with `mac80211_hwsim` (`channels=2`, or a scan finds nothing while it's connected), two hostapd access
  points of one name in a network namespace, and a Bluetooth adapter of your own on `/dev/vhci`.
- Update changes: `sudo tools/long-jump.sh WORK OLD_DAY` runs here too (about 25 GB; set `KIRK_TEST_CA`
  to the proxy's certificate). Mock tests of the package steps can't show what Arch's real packages do.
- Boot changes: QEMU with OVMF works, without KVM (a minute or two per boot). pacstrap a small Btrfs
  system into a disk image from an Arch chroot (offset loop devices: this kernel shows no loop
  partitions and can't mount FAT, so do EFI-partition work inside the VM and read it with mtools).
  Boot it first with `-kernel`/`-initrd`, then through the firmware. A oneshot service writing to
  `/dev/ttyS0` reports each boot (mask `serial-getty@ttyS0`, which takes the port over); the QEMU
  monitor's `screendump` and `sendkey` drive the menus. `kirk-grub-update` takes `KIRK_TEST_ROOT`.

Not yet confirmed on real hardware: Kirkshell as kirkus ships it (`kirk-session`, `kirk-session-theme`, the
ready-made parts, its login screen, moving over from Plasma), kirkus's pages in its settings (with Timeshift,
ufw and polkit as they really are), tap to click and the first-login touchpad question, "Physical clicks:
Ignore", `kirk-wifi-band` and its switch in Network (with the Mac's `wl` above all), the update system (the
Arch date, `kirk-update`, System Update, going back, catching up in steps), the self-contained GRUB from
`kirk-grub-update` (booted in QEMU with OVMF only, not on a Mac), and the live USB's start screen on more than one
monitor.
