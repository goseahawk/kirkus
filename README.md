<h1 align="center">kirkus</h1>

<p align="center">
  An operating system for Kirk, by Kirk.<br>
  It sets itself up on your computer, and keeps itself up to date.
</p>

<p align="center">
  <a href="#install"><b>Install</b></a> &nbsp;·&nbsp;
  <a href="#what-you-get"><b>What you get</b></a> &nbsp;·&nbsp;
  <a href="docs/using.md"><b>Using it</b></a> &nbsp;·&nbsp;
  <a href="UPDATING.md"><b>Updates</b></a> &nbsp;·&nbsp;
  <a href="docs/help.md"><b>Help</b></a>
</p>

<p align="center">
  <img src="docs/pictures/desktop.webp" alt="kirkus's desktop in dark mode: a file manager with photos and a terminal over a dark wallpaper with a big bird, and the panel at the bottom">
</p>

kirkus is a computer set up the way Kirk likes it. If you like it too, it's yours to use. Its desktop is
[Kirkshell](https://github.com/goseahawk/Kirkshell), with KDE's apps. Underneath is Arch Linux, so nothing is
hidden or locked down if you want to dig in. kirkus is a project of its own, not affiliated with or endorsed
by Arch Linux.

## What you get

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/pictures/start-screen.webp" alt="The start screen on the USB stick, with two buttons: Connect to Wi-Fi and Install kirkus"><br>
      <b>Easy to install.</b> Start from a USB stick, connect to Wi-Fi, and answer a few questions.
    </td>
    <td width="50%" valign="top">
      <img src="docs/pictures/system-update.webp" alt="System Update, saying that a new version of kirkus is ready, with a button to update now"><br>
      <b>Updates that take care of themselves.</b> A new version every week, with software that others have tried first.
    </td>
  </tr>
  <tr></tr>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/pictures/boot-menu.webp" alt="The boot menu's list of snapshots, with dates and descriptions"><br>
      <b>A way back.</b> If an update breaks something, go back to the version before, or start from a snapshot.
    </td>
    <td width="50%" valign="top">
      <img src="docs/pictures/launcher.webp" alt="The launcher: a search box, favorite apps and recent files"><br>
      <b>A launcher that starts with search.</b> Find apps, files and settings, do sums, or open a web address.
    </td>
  </tr>
  <tr></tr>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/pictures/quick-settings.webp" alt="Quick Settings: buttons for Wi-Fi, Bluetooth, Do Not Disturb and Dark Mode, and sliders for volume and brightness"><br>
      <b>Quick Settings.</b> Wi-Fi, Bluetooth, sound, brightness and dark mode, one click away.
    </td>
    <td width="50%" valign="top">
      <img src="docs/pictures/light-mode.webp" alt="kirkus's desktop in light mode, with blue folders and buttons"><br>
      <b>Light or dark, in the color you like.</b> Your apps, folders and window buttons follow.
    </td>
  </tr>
</table>

- **Your hardware is set up for you.** Drivers for your Wi-Fi, graphics and processor, and fixes for Intel
  Macs, are found and installed along with kirkus.
- **It fits beside Windows or macOS.** Give it the whole disk, or only the space you've made free.
- **Everyday apps are there:** Firefox, a file manager, a text editor, and apps for photos and documents.
  Discover has thousands more.
- **Snapshots of your system** are taken every day, every week and before every update, without filling
  your disk.
- **A desktop with everything in its place.** Windows float and snap, the panel has your apps and the clock,
  and one app has all the settings. [Kirkshell's page](https://github.com/goseahawk/Kirkshell#readme) shows
  the rest.
- **A firewall is on from the start.** It keeps other computers out, without getting in the way of anything
  you do.

## Install

You need a 64-bit Intel or AMD PC, or an Intel Mac, with 4 GB of memory and 15 GB of free disk space (30 GB is
comfortable). You also need an internet connection, and a USB stick of 4 GB or more.

1. **[Download kirkus](https://goseahawk.github.io/kirkus/)** and write it to the USB stick with
   [balenaEtcher](https://etcher.balena.io/). That erases what's on the stick.
2. **Start your computer from the stick.** On a PC, press the key for its boot menu while it turns on (often
   F12, F11, F8 or Esc). On a Mac, hold **Option (⌥)** and choose **EFI Boot**.
3. **Click Connect to Wi-Fi, then Install kirkus,** and answer the questions. Nothing on your disk changes
   until you've seen a summary and typed `yes`. Then it takes 10 to 30 minutes.

Back up anything important first. The [install guide](docs/install.md) goes through every step, and says how to
make room beside Windows or macOS.

## Keyboard shortcuts

Meta is the Windows key (the Command key on a Mac).

| Shortcut | Does |
| --- | --- |
| Meta | Application launcher |
| Meta+E, Ctrl+Alt+T | File manager, terminal |
| Alt+Tab | Switch windows |
| Meta+W | See all windows side by side |
| Meta+arrow keys | Snap the window to a half or a quarter of the screen |
| Meta+Q | Close the window |
| Meta+V | Clipboard history |
| Meta+L | Lock the screen |
| Print | Screenshot of an area |

[All the shortcuts](https://github.com/goseahawk/Kirkshell/blob/HEAD/docs/using.md#keyboard-shortcuts) are in
Kirkshell's guide.

## Guide

- [Installing kirkus](docs/install.md): the USB stick, making room, every question, and starting kirkus on a
  PC or a Mac
- [Using kirkus](docs/using.md): your first steps, apps, the look, the touchpad and snapshots
- [Updates](UPDATING.md): how they work, going back to an earlier version, and Arch mode
- [If something goes wrong](docs/help.md): what to do, and how to report it

## Tested

Before a new version comes out, a test system opens its desktop on the new software, and brings a kirkus that
hasn't been updated for a year up to date. What can't be tried that way is the computer itself: its Wi-Fi,
graphics, touchpad, and going to sleep. Please [report](https://github.com/goseahawk/kirkus/issues) what
doesn't work on yours.

## Credits

**The icons of apps, files and folders are
[Conflux](https://github.com/MoshiurRahmanAdib/Conflux-Icon-Theme), by
[MoshiurRahmanAdib](https://github.com/MoshiurRahmanAdib)**, under the
[GNU GPL 3.0](https://github.com/MoshiurRahmanAdib/Conflux-Icon-Theme/blob/main/LICENSE). They aren't part of
kirkus: your computer downloads them from their author's page. Kirkshell changes a few things in its copy,
which its author has no part in, and [says which](https://github.com/goseahawk/Kirkshell#credits).

kirkus is also made of:

- [Arch Linux](https://archlinux.org): the system and its software. The installer uses
  [archinstall](https://github.com/archlinux/archinstall), and the USB stick is made with
  [archiso](https://gitlab.archlinux.org/archlinux/archiso).
- [Kirkshell](https://github.com/goseahawk/Kirkshell): the desktop, built on
  [Hyprland](https://hypr.land) and [Quickshell](https://quickshell.org), with line icons from
  [Lucide](https://lucide.dev).
- [KDE](https://kde.org): the apps, and the Breeze icons in them.
- [Timeshift](https://github.com/linuxmint/timeshift) and
  [grub-btrfs](https://github.com/Antynea/grub-btrfs): the snapshots, and starting from one.
- [Google Sans](https://fonts.google.com/specimen/Google+Sans) and
  [DM Sans](https://fonts.google.com/specimen/DM+Sans), under the SIL Open Font License: the fonts.

## Building the ISO yourself

Most people should just [download it](https://goseahawk.github.io/kirkus/). To build your own, for example with
your own changes:

- **On Arch:** `sudo ./build.sh` (it installs `archiso` if you don't have it).
- **On anything else** (another Linux, macOS, or Windows with WSL2): `./build-docker.sh`. It needs Docker or
  Podman on a 64-bit Intel or AMD computer.

The ISO lands in `out/`, named after today's date, in 30 to 60 minutes.
[DEVELOPMENT.md](DEVELOPMENT.md) says how kirkus is put together.

## License

kirkus's code is under the [MIT License](LICENSE): you may use it, change it and share it. These aren't part
of that:

- The kirkus bird and logo, also on the wallpaper and in the pictures above, and the files in `branding/`.
  They may not be reused without permission.
- The software, icons and fonts that kirkus installs, each under its own license (see [Credits](#credits)).

Arch Linux is a trademark of its owners.
