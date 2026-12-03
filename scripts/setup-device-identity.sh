#!/bin/bash
set -euo pipefail

# Leave nothing in the image that identifies one board: boards flashed from
# it would share it. The initramfs writes each board's machine ID, derived
# from its serial number; citronics-ssh-host-keys.service generates its SSH
# host keys before sshd starts.

echo "Removing the SSH host keys generated during the build"
rm -f /etc/ssh/ssh_host_*

echo "Emptying the machine ID"
: > /etc/machine-id
mkdir -p /var/lib/dbus
ln -sf /etc/machine-id /var/lib/dbus/machine-id

systemctl enable citronics-ssh-host-keys.service

# With an empty machine ID (a board without a serial number, or an older
# initramfs) the boot is a first boot, and systemd-firstboot would wait on
# the console for a locale, time zone and root password.
systemctl mask systemd-firstboot.service
