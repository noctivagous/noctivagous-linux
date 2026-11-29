#!/bin/bash
# Runs INSIDE the VirtualBox guest as root (vagrant ssh + sudo).
# READ-ONLY survey for the boot-experience staging work:
# what boot path does this guest actually use, is Plymouth
# present/installable, what would a theme install have to touch?
echo "== identity =="
hostname; uname -r
echo "== cmdline =="
cat /proc/cmdline
echo "== plymouth packages =="
dpkg -l | grep -i plymouth || echo NO-PLYMOUTH-PKG
which plymouthd plymouth plymouth-set-default-theme 2>/dev/null || echo NO-PLYMOUTH-BIN
ls /usr/share/plymouth/themes/ 2>/dev/null || echo NO-THEMES-DIR
echo "== apt can see plymouth? =="
apt-cache policy plymouth 2>/dev/null | head -4
echo "== boot dir =="
ls -la /boot/ 2>/dev/null | head -20
echo "== grub =="
ls /boot/grub/ 2>/dev/null; grep -E "linux|splash|quiet" /boot/grub/grub.cfg 2>/dev/null | head -6
cat /etc/default/grub 2>/dev/null | grep -E "CMDLINE|GFX" || echo NO-ETC-DEFAULT-GRUB
echo "== initramfs =="
which update-initramfs; ls /etc/initramfs-tools/ 2>/dev/null | head
echo "== efi or bios =="
ls /sys/firmware/efi 2>/dev/null && echo EFI || echo LEGACY-BIOS
echo "== session stack (sanity) =="
systemctl is-active greetd; ls -la /usr/lib/nct/compositor/labwc 2>/dev/null
echo "== drm/fb =="
ls /dev/dri/ 2>/dev/null; ls /dev/fb* 2>/dev/null; cat /sys/class/graphics/fb0/name 2>/dev/null
echo SURVEY_DONE
