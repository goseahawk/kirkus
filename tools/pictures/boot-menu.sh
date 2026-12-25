#!/bin/bash
# A picture of the snapshots in the boot menu: kirkus's GRUB theme and fonts, in the real GRUB, in a virtual
# machine. The snapshots are made up; their lines are written the way grub-btrfs writes them.
#
#     tools/pictures/boot-menu.sh OUT            (as root, in the Arch Linux that take.sh runs in)
set -euo pipefail
out=${1:?a folder}
mkdir -p "$out"
t=$(mktemp -d)
vm=
trap '[[ -z $vm ]] || kill "$vm" 2>/dev/null || true; rm -rf -- "$t"' EXIT

/usr/local/bin/kirk-grub-theme-font
theme=/boot/grub/themes/kirkus
version=$(sed -n 's/^VERSION=//p' /etc/kirk-release)
list() {      # list DAYS_AGO TIME WHAT_FOR...: one line of the list
  printf "menuentry '|%s %s|%-36s|' { echo }\n" "$(date -d "$1 days ago" +%F)" "$2" "$3"
}
{
  echo "insmod all_video; insmod gfxterm; insmod png; insmod gfxmenu"
  for font in "$theme"/*.pf2; do echo "loadfont (memdisk)$font"; done
  echo "loadfont unicode"
  echo "set gfxmode=1440x900; terminal_output gfxterm"
  echo "set theme=(memdisk)$theme/snapshots.txt; export theme"
  echo "set timeout=-1; set default=1"
  printf "menuentry '|%s|%s|' { echo }\n" "        Date       " "            Description             "
  list 0 06:02:11 "Before kirkus $version"
  list 1 09:00:04 "N/A"                    # (a daily one)
  list 6 19:47:52 "Before going back to kirkus $(date -d '14 days ago' +%y.%m.%d)"
  list 7 16:12:40 "Before kirkus $(date -d '7 days ago' +%y.%m.%d)"
  list 21 18:35:27 "Fresh install"
} > "$t/grub.cfg"
grub-mkstandalone -O x86_64-efi --fonts=unicode --locales= --themes= -o "$t/BOOTX64.EFI" \
  "boot/grub/grub.cfg=$t/grub.cfg" "$theme"/*

truncate -s 64M "$t/disk"
mkfs.fat -F 32 "$t/disk" > /dev/null
mmd -i "$t/disk" ::EFI ::EFI/BOOT
mcopy -i "$t/disk" "$t/BOOTX64.EFI" ::EFI/BOOT/BOOTX64.EFI
cp /usr/share/edk2/x64/OVMF_VARS.4m.fd "$t/vars"
qemu-system-x86_64 -M q35 -m 512 -display none -vga none -device VGA,xres=1440,yres=900 -net none \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/edk2/x64/OVMF_CODE.4m.fd \
  -drive if=pflash,format=raw,file="$t/vars" -drive format=raw,file="$t/disk" \
  -monitor unix:"$t/monitor",server=on,wait=off > "$t/vm.log" 2>&1 &
vm=$!
ask() { python3 -c 'import socket,sys,time; s=socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); time.sleep(.2); s.send((sys.argv[2]+"\n").encode()); time.sleep(1)' "$t/monitor" "$1"; }
# (the menu is there once the screen is mostly Ink and no longer changes)
was=
for _ in $(seq 60); do
  sleep 1
  kill -0 "$vm" || { cat "$t/vm.log" >&2; exit 1; }
  ask "screendump $t/screen.ppm" 2>/dev/null || continue
  now=$(sha1sum < "$t/screen.ppm" 2>/dev/null || true)
  if [[ $now == "$was" && $(magick "$t/screen.ppm" -format '%w %[hex:p{5,5}]' info:) == "1440 16171B" ]]; then break; fi
  was=$now
done
magick "$t/screen.ppm" "$out/boot-menu.png"
