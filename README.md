# kirkus

**kirkus is an operating system for Kirk, by Kirk.** It's a computer set up the way Kirk likes it: a
calm, good-looking desktop that installs in a few minutes, sets itself up and keeps itself
up to date. If you like it too, it's yours to use.

- **Easy to install.** A start screen and a guided installer that asks a few questions.
- **Your hardware is set up for you.** Wi-Fi, graphics and CPU drivers, and Mac-specific fixes, are
  detected and installed automatically.
- **Mistakes can be undone.** Go back to the version you had before with one click, or start your
  computer from a snapshot right from the boot menu.
- **Updates take care of themselves.** A new kirkus version comes out every week, with system
  software that others have already tried for a week. It installs by itself.

kirkus is built on Arch Linux, so nothing is hidden or locked down if you want to dig in. It's an
independent project, not affiliated with or endorsed by Arch Linux.

## What you need

- A **64-bit Intel or AMD PC**, or an **Intel Mac**. Apple Silicon Macs (M1 and later) aren't
  supported.
- At least **15 GB** of free disk space (30 GB or more is comfortable), and 4 GB of memory or more.
- A **USB stick** of 4 GB or more. Everything on it will be erased.
- An **internet connection** while installing.

## 1. Download kirkus and make a USB stick

1. Go to the **[kirkus website](https://goseahawk.github.io/kirkus/)** and click **Download**. (Or get
   the newest `kirkus-YY.MM.DD-x86_64.iso` from
   [Releases](https://github.com/goseahawk/kirkus/releases/latest), plus the `.sha256` file next to
   it.)
2. Optional, but a good idea: check that the download isn't damaged. In a terminal, in the folder you
   downloaded both files to, run `sha256sum -c kirkus-*.iso.sha256` (on a Mac:
   `shasum -a 256 -c kirkus-*.iso.sha256`). It should say `OK`.
3. Write the ISO to the USB stick with [balenaEtcher](https://etcher.balena.io/) (Windows, macOS or
   Linux): pick the ISO, pick the USB stick, click Flash.

## 2. Make room for kirkus

The installer can do this three ways. Decide which before you start, and **back up anything
important** first.

- **Use the whole disk.** The simplest. Everything on that disk is erased.
- **Keep Windows or macOS alongside it (dual boot).** First make some free space from the other
  system. kirkus installs into that free space and leaves the rest alone.
  - **Windows:** open Disk Management, right-click your main partition, choose Shrink Volume, and
    shrink it by at least 15 GB.
  - **macOS:** update macOS fully first (this also updates the Mac's firmware). Then in Disk Utility,
    choose your disk, click Partition and make the macOS part smaller.
- **Use a partition you've already made.** For people who like to set up their disk themselves. That
  partition is erased.

## 3. Install

1. **Start from the USB stick.**
   - **On a PC:** plug it in and turn the computer on while pressing its boot menu key. That's often
     F12, F11, F8 or Esc, and it's usually shown briefly at power-on. Choose the USB stick.
   - **On a Mac:** plug it in, turn the Mac on while holding **Option (⌥)**, and choose **EFI Boot**.
2. **A start screen opens.** Click **Connect to Wi-Fi**, choose "Activate a connection", pick your
   network and enter its password, then choose Back and Quit. (With a network cable plugged in,
   you're already connected.)
3. Click **Install kirkus**. The installer asks, one at a time:
   - **your keyboard**, picked from a list
   - **how to install:** 1 for the whole disk, 2 for free space beside another system, 3 for a
     partition (see step 2)
   - **which disk**, picked from a list that shows each disk's size and what's on it. (With 3, you
     pick the partition instead.)
   - **a name for the computer, your username and a password**
   - **your time zone** and **language setting**. It suggests both, so you can usually just press
     Enter. For the time zone you can also type a city, such as `London`.

   If an answer doesn't work, it tells you why and asks again. At the end it shows a summary, and
   nothing is changed until you type `yes`. Installing usually takes 10 to 30 minutes, depending on
   your internet connection.
4. When it says it's finished, click **Restart** at the bottom of the start screen and remove the USB
   stick.

If the start screen doesn't appear, you'll see text instructions instead: type `nmtui` to connect to
Wi-Fi, then `./install.sh` to install.

## 4. Starting kirkus

After a short black screen with the kirkus logo, you'll see the login screen. Log in with the
password you chose.

- **On a PC with another system:** if your computer starts the other system instead, open its boot
  menu (the same key as in step 3) and choose **kirkus**, or move kirkus to the top of the boot order
  in your computer's firmware settings.
- **On a Mac:** hold **Option (⌥)** when you turn it on to choose between macOS and kirkus (shown as
  "EFI Boot"). If it isn't listed, see "Troubleshooting".
- **The boot menu is hidden.** To see it (for example to start from a snapshot), tap **Esc** while
  the kirkus logo is on screen at power-on.

## 5. First steps

kirkus's desktop is called [Kirkshell](https://github.com/goseahawk/Kirkshell). Your apps are in the
launcher: click the bird on the panel, or tap the **Super** key (the Windows key, or ⌘ on a Mac), then
type a name. Most settings are in **Kirkshell Settings**.

- **Touchpad:** on a laptop you're asked once whether to keep tap to click. You can change it later in
  Kirkshell Settings → **Touchpad**.
- **Apps:** install apps from **Discover**, in the launcher.
- **Light or dark:** kirkus starts dark. Kirkshell Settings → **Appearance** has the light version, and
  the accent colour.
- **Firewall:** on from the start. It blocks other computers from connecting in, without getting in
  the way of anything you do. Change it in the **Firewall** app.
- **Your computer's details:** Kirkshell Settings → **About** shows the model, processor, memory,
  storage and which kirkus you have.
- **Mac webcam:** to use the FaceTime HD camera, open Konsole and run `facetimehd-setup` once.

## Updates

kirkus keeps itself up to date. Each version of kirkus comes with its own set of system software,
tried for a week before it reaches you, and new versions install by themselves; your Flatpak apps update once a
week. It waits until you're plugged in and not on a metered connection, and a notification tells you
when it's done and whether to restart.

Everything is in the **System Update** app:

- **Update right now:** click **Update Now** (or run `sudo kirk-update` in Konsole). `sudo pacman -Syu`
  on its own won't find anything new, because kirkus decides which system software you get.
- **Automatic updates:** update automatically, just get a notification, or neither.
- **Go back:** return to the version you had before, if an update caused a problem.
- **The newest software right away:** **Updates from** → **Change…**.
- **Just your apps:** the **Flatpak Update** app, or Discover → Updates.

See [UPDATING.md](UPDATING.md) for the details.

## Undoing a bad update

If something stops working after an update, open **System Update** and click **Go
Back to kirkus …**. Your computer gets the version it had before, with that version's system
software; your files and apps stay as they are. kirkus then waits for the next version before
updating by itself again.

With the default Btrfs filesystem, kirkus also keeps **snapshots** of the system: one right after
installing, daily and weekly ones, and one just before each update. They cover the system, not your
personal files in your home folder (you can add those in Timeshift → Settings → Users).

If your computer doesn't start properly after an update:

1. Restart, and tap **Esc** while the kirkus logo is on screen to show the boot menu.
2. Choose the **snapshots** entry, then the snapshot from just before the update, then a line that
   starts with **vmlinuz**. Your computer starts as it was then. Changes you make while it's running
   are temporary.
3. If everything works, open the **Timeshift** app, select that snapshot and click **Restore** to
   make it permanent. Then restart.

Snapshots are stored on the same disk, so they protect against a bad update, not a broken disk. Keep
real backups of your files.

## Troubleshooting

**My Mac doesn't show kirkus when I hold Option.** Start macOS Recovery (hold Cmd+R at power-on),
open Utilities → Terminal, and run:

    diskutil mount disk0s1
    bless --mount /Volumes/EFI --setBoot --nextonly --shortform --file /Volumes/EFI/EFI/BOOT/BOOTX64.EFI

Restart. That starts kirkus once. If it works, run the same commands without `--nextonly` to make
kirkus start by default. (Hold Option at power-on to choose macOS instead.)

**My touchpad's click is stuck or broken.** Tap to click instead. To stop a stuck click from getting
in the way, open Kirkshell Settings → **Touchpad**, choose the touchpad if there's more than one, and
set **Physical clicks** to **Ignore them**. It takes effect after you log out and back in.

**The desktop doesn't look or work right.** Log out and back in. If that doesn't help, run
`kirkshell check` in Konsole and [open an issue](https://github.com/goseahawk/kirkus/issues) with what
it shows. [Kirkshell's own guide](https://github.com/goseahawk/Kirkshell#readme) has more to try.

**The login screen is blank.** Press Ctrl+Alt+F2, log in with your username and password, and run
`sudo kirk-login-theme plain` and then `sudo systemctl restart sddm`. That switches to a plain login
screen.

**I want to see what's happening while it starts.** Press Esc while the kirkus logo is on screen.

**Wi-Fi doesn't work.** Run `kirk-detect --summary` in Konsole to see which Wi-Fi chip kirkus found.
Please [open an issue](https://github.com/goseahawk/kirkus/issues) with the result.

## Building the ISO yourself

Most people should just download the ISO from Releases. To build your own, for example with your
own changes:

- **On Arch:** `sudo ./build.sh` (it installs `archiso` if you don't have it).
- **On any other OS** (Fedora, Debian, macOS, Windows with WSL2): `./build-docker.sh`. It needs Docker
  or Podman on an x86_64 computer, and runs the whole Arch build in a throwaway container.

The ISO lands in `out/`, named for today's date (set `KIRK_VERSION=26.11.18` to choose
the version). Expect 30–60 minutes. See [DEVELOPMENT.md](DEVELOPMENT.md) for how kirkus is put
together.

## License

The code is under the MIT License (see `LICENSE`). The kirkus logo and the files in `branding/` are
**not** covered by it; they may not be reused without permission. Arch Linux is a trademark of its
respective owners.

The icons on the desktop are [Conflux](https://github.com/MoshiurRahmanAdib/Conflux-Icon-Theme) by
MoshiurRahmanAdib (GPL-3.0). They aren't part of kirkus: your computer downloads them from there.
