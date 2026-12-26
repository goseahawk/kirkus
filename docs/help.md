# If something goes wrong

[kirkus](../README.md) · [Install](install.md) · [Using it](using.md) · [Updates](../UPDATING.md) · **Help**

- [Starting and logging in](#starting-and-logging-in)
- [Wi-Fi and touchpad](#wi-fi-and-touchpad)
- [The desktop](#the-desktop)
- [Updates](#updates)
- [Report a problem](#report-a-problem)

## Starting and logging in

**My Mac doesn't show kirkus when I hold Option.** Start macOS Recovery: hold Command+R while the Mac turns on.
Open **Utilities** > **Terminal**, and run these two:

```bash
diskutil mount disk0s1
```

```bash
bless --mount /Volumes/EFI --setBoot --nextonly --shortform --file /Volumes/EFI/EFI/BOOT/BOOTX64.EFI
```

Restart, and kirkus starts this once. If that works, do the same again without `--nextonly`, and the Mac starts
kirkus from then on. (For macOS, hold Option while it turns on.)

**My PC starts the other system.** Open its boot menu (the key you used for the USB stick) and choose
**kirkus**. To make that permanent, move kirkus to the top of the boot order in the computer's firmware
settings.

**The login screen is blank, or I can't log in on it.** Press Ctrl+Alt+F2, log in with your username and
password, and run these. They switch to a plain login screen:

```bash
sudo kirk-login-theme plain
```

```bash
sudo systemctl restart sddm
```

**It doesn't start properly after an update.** Start it from a
[snapshot](../UPDATING.md#if-your-computer-doesnt-start-properly).

**I want to see what it does while it starts.** Press Esc while the word kirkus is on the screen.

## Wi-Fi and touchpad

**Wi-Fi doesn't work.** Run `kirk-detect --summary` in Konsole to see which Wi-Fi chip kirkus found, and
[report it](#report-a-problem).

**My Bluetooth headphones cut out.** Wi-Fi on 2.4 GHz is often why. While headphones or a speaker are connected,
kirkus moves Wi-Fi to 5 GHz by itself, if your network has that under the same name. To keep a network off 2.4 GHz
all the time, open Kirkshell Settings > **Network**, and under **Saved networks** turn off **2.4 GHz** next to it.
5 GHz doesn't reach as far: if Wi-Fi then stops working in some rooms, turn it back on.

**My touchpad's click is stuck or broken.** Tap to click instead. So that a stuck click doesn't get in the way,
open Kirkshell Settings > **Touchpad** and set **Physical clicks** to **Ignore them**. (With more than one
touchpad, choose it first.) It takes effect the next time you log in.

## The desktop

**Something doesn't look or work right.** Log out and in again. If that doesn't help, run `kirkshell check` in
Konsole and read what it says. Kirkshell's [help page](https://github.com/goseahawk/Kirkshell/blob/HEAD/docs/help.md)
has answers for the panel, windows, icons, sleep, printers and more. (Where it says `kirkshell update`, use
**Updates** in Kirkshell Settings: on kirkus they come together.)

## Updates

**Something stopped working after an update.**
[Go back to the version before](../UPDATING.md#go-back-to-an-earlier-version).

**An update didn't finish.** Check your connection, then click **Try Again** on **Updates**. Otherwise kirkus
tries again by itself. **Show Details** has the update's output.

**kirkus doesn't update by itself.** It waits until the computer is plugged in and not on a metered connection,
such as a phone's hotspot. **Update Now** on **Updates** doesn't wait.

**`sudo pacman -Syu` finds nothing new.** That's how it should be:
[each version of kirkus chooses its system software](../UPDATING.md#update-right-now).

## Report a problem

Please report what isn't on this page, or doesn't help, on kirkus's
[Issues page](https://github.com/goseahawk/kirkus/issues). What helps:

- What you did, what you expected, and what happened instead. A screenshot, if it's something you can see
  (press Print).
- Your computer and its versions: **Copy Details** in Kirkshell Settings > **About**.
- For an update: what `journalctl -u kirk-update-now -u kirk-auto-update` shows in Konsole.
