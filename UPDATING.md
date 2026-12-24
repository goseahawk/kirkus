# Keeping kirkus up to date

**You don't have to do anything.** kirkus keeps itself up to date: new versions of kirkus install by
themselves, and your apps from Discover update once a week. A notification tells you when it's done,
and whether you need to restart.

Everything about updates is in one place: the **System Update** app.

## If your kirkus still has KDE Plasma

kirkus's desktop is now [Kirkshell](https://github.com/goseahawk/Kirkshell). If your computer had KDE
Plasma, it moves over by itself, in two updates:

1. **The first** adds Kirkshell. It starts the next time you log in. Your files, apps and passwords stay
   as they are. If something doesn't work for you yet, log out and pick **Plasma** at the bottom left of
   the login screen.
2. **A later one,** once you're using Kirkshell, removes Plasma. (Not if you have a Plasma Vault, because
   only Plasma can open it. Move your files out of the vault first.)

Going back to an earlier version of kirkus doesn't bring Plasma back. Starting from a snapshot from before
the update does (see "If an update breaks something").

## How kirkus updates

Each version of kirkus comes with its own set of system software: the Linux kernel, Firefox, drivers and the
rest (Arch Linux's packages as they were on one day). Its desktop, Kirkshell, updates along with it. Your
computer only gets new system software when a new version of kirkus comes out. A new version comes out every
week, a week behind Arch Linux, so Arch's own users have tried it first. System Update shows which version
you have and what's in the next one.

- kirkus waits until you're **plugged in** and **not on a metered connection** (like a phone
  hotspot), so it won't drain your battery or your data. If you're offline, it tries again later. If
  an update doesn't finish, it tells you once and tries again the next day.
- With the default Btrfs filesystem, it takes a **snapshot** first, so you can go back if something
  goes wrong (see "If an update breaks something").
- Your computer won't switch off or go to sleep while system software is being installed.
- If your computer hasn't been updated for months, the next update catches up in steps, so it takes
  longer and downloads more. Leave it plugged in. If it's interrupted, it carries on from where it got
  to next time.

## Updating right now

Open **System Update** and click **Update Now**. It updates kirkus, the system
software and your apps from Discover. You can keep working, or close the window: the update carries
on, and a notification tells you when it's done.

- If it asks you to **restart** when it finishes, click **Restart Now**.
- It can pause for a minute on a step called `dkms`. That's a Wi-Fi driver being rebuilt for the new
  system version. Let it finish.
- **What's New** shows what changed in the new version. **Update history** (under the version)
  lists every update so far.

In Konsole, `sudo kirk-update` does the same. `sudo pacman -Syu` on its own won't find anything new,
because kirkus decides which system software your computer uses (except in Arch mode, below).

**Just your apps:** the **Flatpak Update** app (or Discover → **Updates**), then click
**Update All**.

## Automatic updates

In System Update, choose one, then click **Apply**:

- **Update automatically (recommended):** new versions of kirkus install once they're out, and your
  apps update once a week.
- **Just tell me when an update is ready:** you get a notification, and you install it from System
  Update when it suits you.
- **Don't check for updates:** nothing happens by itself. Open System Update now and then and click
  **Update Now**.

## Arch mode

kirkus normally gives you Arch Linux's packages a week after Arch, as kirkus versions. If you'd rather
have every update as soon as Arch publishes it, switch to **Arch mode**: in System Update, next to
**Updates from**, click **Change…**, choose **Arch mode**, click **OK**, then **Apply**.

In Arch mode:

- **Update Now** gets the newest software Arch has published.
- Read [Arch's news](https://archlinux.org/news/) before updating: now and then an update needs a
  manual step. System Update shows any news posted since your last update, and automatic updates wait
  until you've updated by hand.
- New versions of kirkus still bring kirkus's own improvements.
- Going back to an earlier kirkus version isn't available, but snapshots are.

To leave Arch mode, choose **kirkus versions** the same way. Your computer keeps the newer software it
has, and kirkus versions take over again as they catch up.

## If an update breaks something

**Go back to the version you had before** (not in Arch mode). Open System Update and click **Go
Back to kirkus …**, then restart when it's done. Your files, settings and apps from Discover stay as
they are. kirkus then won't install the version you went back from by itself; it waits for the next
one. To pick another version, click **Other Versions…**.

**If your computer doesn't start properly,** start it from a snapshot instead (with the default
Btrfs filesystem):

1. Restart, and tap **Esc** while the kirkus logo is on screen to show the boot menu.
2. Choose the **snapshots** entry, then the snapshot from just before the update, then a line that
   starts with **vmlinuz**. Your computer starts as it was then. Changes you make while it's running
   are temporary.
3. If everything works, open the **Timeshift** app (or **Snapshots…** in System Update), select that
   snapshot and click **Restore** to make it permanent. Then restart.

kirkus notices when you've gone back this way too, and waits for the next version.

## Which version do I have?

System Update shows it at the top, for example *kirkus 26.12.05*, with the date of its system
software. So does Kirkshell Settings → **About**. Versions are the date they were made, so a
higher number is newer.

## Commands, for the curious

| Command | What it does |
|---|---|
| `sudo kirk-update` | update now: kirkus, the system software and your apps |
| `kirk-update --check` | is there a newer version of kirkus? |
| `sudo kirk-update --goto 26.11.28` | switch to that version of kirkus, system software included |
| `sudo kirk-update --main` | install the very newest kirkus changes, even ones not released yet |
| `sudo kirk-update --arch-mode on` / `off` | Arch mode on or off, the same as in System Update |
| `kirk-auto-update status` | the automatic update setting, and when you last updated |
| `sudo kirk-auto-update on` / `notify` / `off` | the same as the choice in System Update |
| `journalctl -u kirk-update-now -u kirk-auto-update` | what the updates did |
