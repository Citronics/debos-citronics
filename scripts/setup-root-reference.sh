#!/bin/bash
set -euo pipefail

# Name the root and boot filesystems by UUID on the kernel command line, so
# the image boots wherever it is written: a USB disk, the microSD card or the
# eMMC's userdata partition. The board overlays name the partitions of the
# image in userdata (/dev/mmcblkXpYpZ); that stays when the initramfs cannot
# find a root by UUID yet. Runs on the deployed image, whose /etc/fstab holds
# the UUIDs of the filesystems just created.

CONF=/boot/extlinux/extlinux.conf
FUNCS=/usr/share/citronics-initramfs/functions.sh

if ! grep -q '^is_reference()' "$FUNCS" 2>/dev/null; then
  echo "citronics-initramfs cannot find a root by UUID: $CONF keeps the eMMC partitions"
  exit 0
fi

ROOT_UUID=$(awk '$2 == "/" && $1 ~ /^UUID=/ { sub("UUID=", "", $1); print $1 }' /etc/fstab)
BOOT_UUID=$(awk '$2 == "/boot" && $1 ~ /^UUID=/ { sub("UUID=", "", $1); print $1 }' /etc/fstab)
if [ -z "$ROOT_UUID" ] || [ -z "$BOOT_UUID" ]; then
  echo "ERROR: /etc/fstab names / or /boot by something other than a UUID"
  cat /etc/fstab
  exit 1
fi

sed -i -E \
  -e "s#rootfs=/dev/mmcblk[0-9]+p[0-9]+p[0-9]+#rootfs=UUID=$ROOT_UUID#g" \
  -e "s#bootpart=/dev/mmcblk[0-9]+p[0-9]+p[0-9]+#bootpart=UUID=$BOOT_UUID#g" \
  "$CONF"

if grep -qE '(rootfs|bootpart)=/dev/' "$CONF"; then
  echo "ERROR: $CONF still names a device path"
  grep -nE '(rootfs|bootpart)=' "$CONF"
  exit 1
fi
grep -nE 'rootfs=' "$CONF"
