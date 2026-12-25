# Keeping kirkus up to date

[kirkus](README.md) · [Install](docs/install.md) · [Using it](docs/using.md) · **Updates** · [Help](docs/help.md)

**You don't have to do anything.** New versions of kirkus install by themselves, and so do updates of your apps.
A notification tells you when an update is done, and whether to restart.

![System Update, saying that a new version of kirkus is ready, with a button to update now](docs/pictures/system-update.webp)

Everything about updates is in the **System Update** app:

- [Update right now](#update-right-now)
- [Automatic updates](#automatic-updates)
- [What's in a new version](#whats-in-a-new-version)
- [Go back to an earlier version](#go-back-to-an-earlier-version)
- [If your computer doesn't start properly](#if-your-computer-doesnt-start-properly)
- [Arch mode](#arch-mode)
- [If your kirkus still has KDE Plasma](#if-your-kirkus-still-has-kde-plasma)
- [Commands](#commands)

## Update right now

Open **System Update** and click **Update Now**. It updates kirkus, the system software and your apps from
Discover. You can keep working, or close the window: the update carries on.

- If it asks you to restart when it's done, click **Restart Now**.
- It can stay on a step called `dkms` for a minute. That's a Wi-Fi driver being made ready for the new system.
- To update only your apps, open **Flatpak Update** from the launcher.

In Konsole, `sudo kirk-update` does the same as Update Now. `sudo pacman -Syu` finds nothing new, because each
version of kirkus chooses its system software (except in [Arch mode](#arch-mode)).

## Automatic updates

In System Update, next to **Automatic updates**, choose one:

- **On:** new versions of kirkus install once they're out, and your apps update once a week. This is how kirkus
  comes.
- **Just tell me:** a notification says when there's a new version, and you install it when it suits you.
- **Off:** nothing happens by itself. Look in System Update now and then.

kirkus waits until your computer is **plugged in** and **not on a metered connection**, such as a phone's
hotspot. If you're offline, or an update doesn't finish, it tries again later. Your computer doesn't turn off or
go to sleep while system software is being installed.

If your computer hasn't been updated for months, the next update takes longer and downloads more. Leave it
plugged in. If it's interrupted, it carries on from there the next time.

## What's in a new version

A new version comes out every week. It's kirkus together with its own set of system software: Linux itself,
Firefox, drivers and the rest, from Arch Linux as it was a week before, so that others have tried it first. The
desktop, [Kirkshell](https://github.com/goseahawk/Kirkshell), updates along with it.

**What's New** in System Update says what changed. **Versions** has the notes of earlier ones too, and
**History** has every update your computer got. Versions are named after the day they were made: kirkus 26.12.24
is from December 24, 2026. Yours is at the top left of System Update, and in Kirkshell Settings > **About**.

## Go back to an earlier version

If something stopped working after an update, open System Update > **Versions** and click **Go Back…**. Your
computer gets the version it had before, with the system software that came with it. Your files, settings and
apps from Discover stay as they are. Restart when it's done.

kirkus doesn't install the version you came from again by itself. It waits for the next one.

For another version, click it in the list below, then **Switch to This Version…**.

## If your computer doesn't start properly

Start it from a snapshot from before the update. (kirkus takes them unless you chose ext4 when you installed
it.)

![The boot menu's list of snapshots, with dates and descriptions](docs/pictures/boot-menu.webp)

1. Restart, and tap **Esc** while the kirkus logo is on the screen. That opens the boot menu.
2. Choose **kirkus snapshots**, then the snapshot from just before the update, then a line that
   starts with **vmlinuz**. Your computer starts as it was then. What you change now is gone after a restart.
3. If everything works, open the **Timeshift** app, choose that snapshot and click **Restore** to keep it. Then
   restart.

kirkus notices this too, and waits for the next version.

## Arch mode

kirkus gives you Arch Linux's software a week after Arch does. If you'd rather have it right away, open
**Advanced Options** in System Update and turn on **Arch mode**. Then:

- **Update Now** gets the newest software Arch has published.
- Now and then an update needs you to do something by hand. [Arch's news](https://archlinux.org/news/) says so.
  System Update tells you when there's news since your last update; read it first. Automatic updates wait until
  you've updated yourself.
- New versions of kirkus still bring what's new in kirkus.
- You can't go back to an earlier version of kirkus, but snapshots work as before.

When you turn it off, your computer keeps the newer software it has, and kirkus's versions take over again as
they catch up.

## If your kirkus still has KDE Plasma

kirkus's desktop is now [Kirkshell](https://github.com/goseahawk/Kirkshell). A computer that had KDE Plasma
moves over by itself, in two updates:

1. **The first** adds Kirkshell, which starts the next time you log in. Your files, apps and passwords stay as
   they are. If something doesn't work for you yet, log out and choose **Plasma** at the bottom left of the
   login screen.
2. **A later one,** once you use Kirkshell, removes Plasma. (Not if you have a Plasma Vault, because only Plasma
   can open it. Move your files out of the vault first.)

Going back to an earlier version of kirkus doesn't bring Plasma back. Starting from a snapshot from before the
update does.

## Commands

All of this works in Konsole too.

| Command | Does |
| --- | --- |
| `sudo kirk-update` | Update now: kirkus, the system software and your apps |
| `kirk-update --check` | Look for a newer version of kirkus |
| `sudo kirk-update --goto 26.12.24` | Switch to that version, with its system software |
| `sudo kirk-update --main` | Get the newest changes to kirkus, also those that aren't in a version yet |
| `sudo kirk-update --arch-mode on` (or `off`) | Turn Arch mode on or off |
| `kirk-auto-update status` | Show how automatic updates are set, and when the last update was |
| `sudo kirk-auto-update on` (or `notify`, `off`) | Set automatic updates |
| `journalctl -u kirk-update-now -u kirk-auto-update` | Show what the updates did |
