# Using kirkus

[kirkus](../README.md) · [Install](install.md) · **Using it** · [Updates](../UPDATING.md) · [Help](help.md)

- [First steps](#first-steps)
- [Apps](#apps)
- [The look](#the-look)
- [Touchpad and webcam](#touchpad-and-webcam)
- [Snapshots](#snapshots)
- [Firewall](#firewall)
- [Keyboard shortcuts](#keyboard-shortcuts)

## First steps

![The launcher: a search box, favorite apps and recent files](pictures/launcher.webp)

Your apps are in the launcher. Click the bird on the panel, or tap the **Meta** key (the Windows key, or
Command on a Mac), and type what you're looking for.

Settings are in **Kirkshell Settings**: your screens, sound, network, printers, colors, touchpad, accounts and
the rest, and kirkus's [updates](../UPDATING.md), snapshots and firewall.

The desktop is called [Kirkshell](https://github.com/goseahawk/Kirkshell). Its own guide says more about
[the panel, windows and gestures](https://github.com/goseahawk/Kirkshell/blob/HEAD/docs/using.md) and
[every page of the settings](https://github.com/goseahawk/Kirkshell/blob/HEAD/docs/settings.md).

## Apps

These come with kirkus, among others:

| App | For |
| --- | --- |
| Firefox | the web |
| Dolphin | your files |
| Kate | writing and changing text |
| Gwenview, Okular | photos, documents |
| Konsole | the terminal |
| Discover | getting more apps |
| System Monitor | what your computer is busy with |

Get more in **Discover**. Its apps come from [Flathub](https://flathub.org), and update once a week by
themselves; **Flatpak Update**, in the launcher, updates them right away.

Arch Linux's packages work too: `sudo pacman -S` and a name, in Konsole. They update along with kirkus.

## The look

![The desktop in light mode, with blue folders and buttons](pictures/light-mode.webp)

kirkus starts out dark, with a purple accent color. Light mode, other colors, the wallpaper, icons and fonts are
in Kirkshell Settings > **Appearance**. Dark mode is in Quick Settings too: click the button next to the clock.

## Touchpad and webcam

- **Tap to click:** on a laptop, kirkus asks once whether you want it. You can change it in Kirkshell
  Settings > **Touchpad**.
- **A Mac's webcam:** to use the FaceTime HD camera, open Konsole and run `facetimehd-setup` once.

## Snapshots

![The boot menu's list of snapshots, with dates and descriptions](pictures/boot-menu.webp)

A snapshot is your system as it was at one moment. Unless you chose ext4 when you installed kirkus, it takes one
every day, every week and before every update, and clears away old ones. If something breaks, you can
[start your computer from one](../UPDATING.md#if-your-computer-doesnt-start-properly), and put it back.

- They're in Kirkshell Settings > **Snapshots**. Take one there before you change something that could go
  wrong, or put the system back as it was: click a snapshot, then **Restore…**, and restart.
- They cover the system, not the files in your home folder. (To add those, click **Open Timeshift…** at the
  bottom of **Snapshots**, then **Settings** > **Users**.)
- They're on the same disk, so they help after a bad update, not with a broken disk. Keep a real backup of
  your files somewhere else.

## Firewall

It's on from the start: other computers can't connect to yours, and everything you do yourself works as usual.
To turn it off, or to let other computers connect to an app such as a game, open Kirkshell Settings >
**Firewall**.

## Keyboard shortcuts

The [most useful ones](../README.md#keyboard-shortcuts) are on kirkus's page, and
[all of them](https://github.com/goseahawk/Kirkshell/blob/HEAD/docs/using.md#keyboard-shortcuts) in Kirkshell's
guide.
