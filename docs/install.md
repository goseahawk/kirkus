# Installing kirkus

[kirkus](../README.md) · **Install** · [Using it](using.md) · [Updates](../UPDATING.md) · [Help](help.md)

- [What you need](#what-you-need)
- [Make a USB stick](#make-a-usb-stick)
- [Make room for kirkus](#make-room-for-kirkus)
- [Install](#install)
- [Start kirkus](#start-kirkus)

## What you need

- A **64-bit Intel or AMD PC**, or an **Intel Mac**. Macs with Apple silicon (M1 and later) don't work with
  kirkus.
- **4 GB of memory** or more, and at least **15 GB of free disk space** (30 GB is comfortable).
- A **USB stick** of 4 GB or more. Everything on it is erased.
- An **internet connection** while installing.

## Make a USB stick

1. Go to the **[kirkus website](https://goseahawk.github.io/kirkus/)** and click **Download**. You get one big
   file that ends in `.iso`.
2. Write it to the USB stick with [balenaEtcher](https://etcher.balena.io/), for Windows, macOS and Linux:
   choose the file, choose the stick, and click **Flash**. (Copying the file to the stick doesn't work.)

To check that the download isn't damaged, also get the small `.sha256` file from
[Releases](https://github.com/goseahawk/kirkus/releases/latest). In a terminal, in the folder with both files,
run `sha256sum -c kirkus-*.iso.sha256` (on a Mac, `shasum -a 256 -c kirkus-*.iso.sha256`). It should say `OK`.

## Make room for kirkus

Decide which of these you want before you start, and **back up anything important** first.

- **The whole disk.** The simplest. Everything on that disk is erased.
- **Beside Windows or macOS.** Make some space free from there first. kirkus goes into that space, and leaves
  the rest alone.
  - **In Windows:** open Disk Management, right-click your main partition, choose **Shrink Volume**, and
    shrink it by 15000 MB (15 GB) or more.
  - **In macOS:** update macOS first (that updates the Mac's own firmware too). Then open Disk Utility, choose
    your disk, click **Partition**, and make the macOS part smaller, by 15 GB or more. If that makes a new
    partition instead of free space, that's fine too: when you install, choose 3, and then that partition.
- **A partition you've made yourself,** if you like to divide your disk your own way. That partition is erased.

## Install

![The start screen on the USB stick, with two buttons: Connect to Wi-Fi and Install kirkus](pictures/start-screen.webp)

1. **Start your computer from the USB stick.**
   - **A PC:** plug the stick in, and press the key for the boot menu while the computer turns on. It's often
     F12, F11, F8 or Esc, and usually shown for a moment. Choose the USB stick.
   - **A Mac:** plug the stick in, turn the Mac on while you hold **Option (⌥)**, and choose **EFI Boot**.
2. **Click Connect to Wi-Fi.** Choose "Activate a connection", pick your network and type its password. Then
   choose Back, and Quit. (With a network cable, you're connected already.)
3. **Click Install kirkus.** It asks for these, one at a time:
   - your **keyboard**, from a list
   - **where to install:** 1 for the whole disk, 2 for free space beside another system, 3 for a partition
     you've made
   - **which disk** (or partition), from a list with the size of each and what's on it
   - a **name** for the computer, your **username** and a **password**
   - your **time zone** and **language**. It suggests both, so you can usually just press Enter. For the time
     zone you can also type a city, such as `London`.
   - whether to change the **filesystem**. Most people don't need to: just press Enter, and kirkus can take
     [snapshots](using.md#snapshots).

   If an answer doesn't work, it says why and asks again. At the end it shows a summary. **Nothing changes on
   your disk until you type `yes`.** Then it takes 10 to 30 minutes, depending on your connection.
4. When it's finished, click **Restart** at the bottom of the start screen, and take the USB stick out.

If you see text instead of the start screen, type `nmtui` to connect to Wi-Fi, then `./install.sh` to install.

## Start kirkus

You see the kirkus logo for a moment, then the login screen. Log in with the password you chose.

- **If a PC starts the other system instead,** open its boot menu (the same key as before) and choose
  **kirkus**. To make that permanent, move kirkus to the top of the boot order in the computer's firmware
  settings.
- **On a Mac,** hold **Option (⌥)** while it turns on to choose between macOS and kirkus, which is called
  "EFI Boot" there. If it isn't there, see
  [My Mac doesn't show kirkus](help.md#starting-and-logging-in).
- **kirkus's own boot menu is hidden.** To see it, to start from a snapshot for example, tap **Esc** while the
  kirkus logo is on the screen.

Next: [your first steps](using.md).
