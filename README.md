# Debos recipes for Citronics boards

This repository contains debos recipes to build bootable disk images for Citronics boards. It serves as the main entry point for the Citronics ecosystem, aggregating packages into ready-to-flash images.

## Ecosystem Overview

The Citronics ecosystem consists of several specialized repositories that feed into the final image build process:

```
citronics-kernel ──────────────────────────────┐
citronics-firmware ────────────────────────────┤
citronics-initramfs ───────────────────────────┤
unudhcpd-deb ──────────────────────────────────┼──► deb-packages (APT repo)
limeboard-extras, limeboard-firmware ──────────┤
modemmanager-deb ──────────────────────────────┘
                                               │
                                               ▼
                                        debos-citronics
                                       (builds disk images)
                                               │
                                               ▼
                         <os>-lime-<board>.img.xz (nightly release):
                 fastboot to userdata, or dd to a microSD card or USB disk
```

- **citronics-kernel**: Kernel packaging for FP2 (armhf) and FP3 (arm64).
- **citronics-firmware**: Firmware .deb packaging for FP2 and FP3.
- **citronics-initramfs**: Custom initramfs with USB networking, rootfs resize, and debug shell.
- **unudhcpd-deb**: USB DHCP daemon for device-side networking.
- **limeboard-extras**, **limeboard-firmware**: the Lime header tools (`limeboard-io`, `limeboard-ha`) and its STM32 firmware.
- **modemmanager-deb**: the patched ModemManager the images install.
- **deb-packages**: GitHub Pages APT repo aggregating all the above — live at `https://citronics.github.io/deb-packages/`.
- **debos-citronics**: THIS repo — builds bootable disk images using packages from the APT repo.

## Supported Boards

| Board | Name | Architecture | Carrier |
|-------|------|--------------|---------|
| `fp2` | Fairphone 2 | armhf | lime |
| `fp3` | Fairphone 3 | arm64 | lime |

Pass the architecture with `-t architecture:armhf` (FP2) or `-t architecture:arm64` (FP3): the recipes do not derive it from the board.

## Available Recipes

- `ubuntu.yaml`: Ubuntu Resolute (26.04 LTS).
- `debian.yaml`: Debian Trixie.
- `raspap.yaml`: Debian trixie with the RaspAP WiFi access point and MobileDataManager.

## Prerequisites

The phone boots these images with U-Boot, which the stock LK loads from the
`boot` partition. On the Fairphone 2 they also boot with the `lk2nd` that
Lime boards are delivered with
([lk2nd-noscreen](https://github.com/Citronics/lk2nd-noscreen/releases/tag/20.0-noscreen)),
but only U-Boot falls back to the previous kernel after a failed update
([Kernel updates](#kernel-updates)). Take `u-boot-fp2.img` or `u-boot-fp3.img`
from the latest
[Citronics/u-boot release](https://github.com/Citronics/u-boot/releases/latest)
and, from LK fastboot (Volume Down at power-on; on the Lime carrier, Debug mode
with the `DWN` and `TRIG` pins of the FP2 connector shorted at power-up), try
it from RAM, then flash it:

```bash
fastboot boot u-boot-fp2.img
fastboot flash boot u-boot-fp2.img
```

The Fairphone 3 flashes `u-boot-fp3.img` to the boot partition of its active
slot, and needs an empty overlay in its `dtbo` partition.

The Fairphone 2 U-Boot resets an environment saved by another U-Boot build
when it starts. On the Fairphone 3, a board that has a U-Boot environment
saved with `saveenv` keeps the commands of its previous U-Boot: at the U-Boot
prompt, run `env default -a` and `saveenv` after the update.

Prebuilt images are in the
[nightly release](https://github.com/Citronics/debos-citronics/releases/tag/nightly):
`debian-lime-fp2.img.xz`, `ubuntu-lime-fp2.img.xz` and `raspap-lime-fp2.img.xz`
(and their `-fp3` counterparts), with `SHA256SUMS`. Check a download with
`sha256sum -c --ignore-missing SHA256SUMS`.

Install the flashing tools, and debos to build images:

```bash
sudo apt install fastboot android-sdk-libsparse-utils xz-utils
sudo apt install debos
```

## Building images

Run debos with the carrier and board parameters:

```bash
# FP2 — Ubuntu
sudo debos -t carrier:lime -t board:fp2 -t architecture:armhf ubuntu.yaml

# FP3 — Ubuntu
sudo debos -t carrier:lime -t board:fp3 -t architecture:arm64 ubuntu.yaml

# FP2 — Debian
sudo debos -t carrier:lime -t board:fp2 -t architecture:armhf debian.yaml

# FP2 — RaspAP
sudo debos -t carrier:lime -t board:fp2 -t architecture:armhf raspap.yaml

# FP3 — RaspAP
sudo debos -t carrier:lime -t board:fp3 -t architecture:arm64 raspap.yaml
```

Without debos on the host, `build-image.sh` runs the build in Docker:
`./build-image.sh --phone fp2 --carrier lime --suite debian --output debian-lime-fp2.img`
(the defaults are `fp3`, `lime` and `ubuntu`).

## Flashing

Decompress a downloaded image first (`xz -d ubuntu-lime-fp2.img.xz`), then make a sparse image of it and flash that, with the phone in fastboot mode (see [Prerequisites](#prerequisites)).

### Fairphone 2

⚠️ Only flash the `userdata` partition.

```bash
img2simg ubuntu-lime-fp2.img sparse-ubuntu-lime-fp2.img
fastboot flash userdata sparse-ubuntu-lime-fp2.img
fastboot reboot
```

### Fairphone 3

⚠️ **CRITICAL**: Only flash the `userdata` partition. Never flash `system_a` or other partitions.

```bash
img2simg ubuntu-lime-fp3.img sparse-ubuntu-lime-fp3.img
fastboot flash userdata sparse-ubuntu-lime-fp3.img
```

### microSD card or USB disk

The same image boots from a microSD card or a USB disk, with U-Boot as the
bootloader: write it to the whole card or disk, not to a partition.

```bash
xz -dc ubuntu-lime-fp2.img.xz | sudo dd of=/dev/sdX bs=4M conv=fsync status=progress
```

U-Boot tries the microSD card before the image in `userdata`. The Fairphone 2
tries a USB disk first when its USB port is a host: on the Lime carrier in its
default (DFLT) mode, with an OTG adapter, or with `usb_mode=host` in the U-Boot
environment. A Lime board therefore boots from a USB disk plugged into the
carrier, with no system on the eMMC or microSD card. The kernel command line names
the root and boot filesystems by UUID, and the initramfs looks for them in the
same order (USB, microSD, eMMC), so with the same image on two of them the
copy that was booted runs. Images built before citronics-initramfs could find
a root by UUID name the eMMC partitions and boot from `userdata` only.

## Directory Structure

```
debos-citronics/
├── ubuntu.yaml              # Generic Ubuntu recipe (FP2 + FP3)
├── debian.yaml              # Generic Debian recipe (FP2 + FP3)
├── raspap.yaml              # RaspAP recipe (FP2 + FP3)
├── carriers/
│   └── lime/
│       ├── overlays/        # Lime carrier overlays (carrierinfo)
│       └── scripts/         # Lime carrier setup (packages, services)
├── boards/
│   ├── fp2/
│   │   ├── overlays/        # FP2-specific overlays (deviceinfo, extlinux.conf)
│   │   └── scripts/         # FP2 networking setup
│   └── fp3/
│       ├── overlays/        # FP3-specific overlays (deviceinfo, extlinux.conf)
│       └── scripts/         # FP3 networking setup
├── overlays/                # Common overlays (all boards)
└── scripts/                 # Common scripts
```

## Adding a New Board

1. Create `boards/<board>/overlays/usr/share/deviceinfo/deviceinfo`:
   ```bash
   deviceinfo_name="My Board"
   deviceinfo_codename="myboard"
   deviceinfo_getty="ttyMSM0;115200"
   deviceinfo_arch="arm64"
   deviceinfo_modules_initfs="module1 module2"
   ```
2. Create `boards/<board>/overlays/boot/extlinux/extlinux.conf` with appropriate kernel params.
3. Create `boards/<board>/scripts/setup-networking.sh`.
4. Create meta-package `citronics-<carrier>-<board>` in [deb-packages](https://github.com/Citronics/deb-packages).
5. Build: `sudo debos -t carrier:lime -t board:<board> -t architecture:<arch> ubuntu.yaml`

## Adding a New Carrier

1. Create `carriers/<carrier>/overlays/usr/share/carrierinfo/carrierinfo`:
   ```bash
   carrierinfo_name="My Carrier"
   carrierinfo_codename="mycarrier"
   ```
2. Create `carriers/<carrier>/scripts/setup-carrier.sh`, run in the image after the overlays (it may do nothing).
3. Create kernel and firmware repos for the new carrier.
4. Add meta-packages to [deb-packages](https://github.com/Citronics/deb-packages).
5. Build: `sudo debos -t carrier:<carrier> -t board:<board> -t architecture:<arch> ubuntu.yaml`

## Post-boot setup

Log in as `citro`, password `citro` (in the `sudo` group; root is locked).
Change the password before putting the board on a network you do not control.

The RaspAP image keeps RaspAP's defaults for its web interface (user `admin`,
password `secret`) and its access point (SSID `RaspAP`, passphrase
`ChangeMe`, the board at `10.3.141.1`): change them at first login.

The FP2 images have one entry in `extlinux.conf`, `Fairphone2`, and the same
image boots a phone and a Lime carrier: U-Boot detects the setup at each boot.
A panel turns the display on; the Limeboard's USB hub (carrier in Default
mode) selects the carrier's device tree, with the 4.3 V minimum input voltage
its supply needs; a battery means a phone, never the carrier. U-Boot passes
what it found to Linux as `citronics.carrier=`, `citronics.battery=` and
`citronics.display=` on the command line. Flash U-Boot from the latest
[Citronics/u-boot release](https://github.com/Citronics/u-boot/releases/latest)
first: an older U-Boot boots these images with the phone's device tree, so a
Lime carrier then has no second USB-A port and keeps the phone's 4.45 V input
floor. A device updated by apt keeps its old
`postmarketOS` and `lime-rig` entries until it runs that U-Boot; at its first
boot on it, `citronics-bootset migrate` converts `extlinux.conf` to the single
entry.

### Kernel updates

Kernel and initramfs updates come with apt, unattended-upgrades included.
By hand: `sudo apt update && sudo apt full-upgrade` (`apt upgrade` holds back
a new kernel, which is a new package).
Each update is written to a new directory of `/boot` and becomes the boot
kernel by one rename of `extlinux.conf`: an update that fails or is cut off
leaves the previous kernel booting. The `previous` entry of `extlinux.conf`
boots the last kernel that booted (`setenv pxe_label_override previous; boot`
at the U-Boot prompt, on the serial console of a Lime board); `citronics-bootset
status` shows both. Under lk2nd nothing falls back by itself.

On the Fairphone 2, with a U-Boot release from
`citronics-2027.01-rc2-00132-gac962ea32180` on, a new kernel is a trial:
U-Boot counts its boots, and when two of them fail (a panic, a hang, or no
boot marked good 90 s after start) it boots the previous kernel, which then
becomes the default again. See
[citronics-initramfs](https://github.com/Citronics/initramfs#kernel-updates).

### Connecting over USB

Plugged into a computer with a USB cable, the board shows up on the computer
as a USB network adapter and you log in over SSH. This works with a Fairphone 2
or Fairphone 3 phone, and with a Lime carrier in Debug mode (on its USB-C
connector). In Default mode the Lime's USB-C connector only powers the board:
use the carrier's Ethernet port (DHCP), or set up Wi-Fi from the serial
console.

What the computer needs:

- a USB cable that carries data (not a charge-only cable);
- a USB Ethernet driver: Linux includes one;
- a DHCP client on the new network interface: NetworkManager, as on most
  desktop distributions, sets one up by itself;
- no other network or VPN using `10.250.0.0/16`.

Once the board has booted, it gives the computer an address in `10.250.x.x`.
**The board's address is the computer's address minus 1** (last number only):
if the computer got `10.250.180.146`, the board is `10.250.180.145`. Each
board has its own pair of addresses, which stays the same across reboots,
updates and reflashes, so several boards can be connected at once. The
computer's interface name may change each time the board boots; the
addresses do not.

```sh
ip -4 -br addr | grep ' 10\.250\.'    # e.g. enx0a8a66a33021  UP  10.250.180.146/30
ssh citro@10.250.180.145
```

To print the login command of every board connected to the computer:

```sh
ip -4 -br addr | awk '$3 ~ /^10\.250\./ { split($3, a, "[./]"); printf "%s  ssh citro@%s.%s.%s.%d\n", $1, a[1], a[2], a[3], a[4] - 1 }'
# enx0a8a66a33021  ssh citro@10.250.180.145
```

If no `10.250` address shows up:

- `ip -br link` should show a new interface (`enx…`, `enp…u…` or `usb0`)
  once the board has booted; if not, check the cable and, on a Lime carrier,
  Debug mode;
- ask for an address on that interface: `nmcli device connect <interface>`,
  or `sudo dhcpcd <interface>` / `sudo dhclient <interface>` without
  NetworkManager;
- otherwise, log in on the serial console and read the board's address with
  `ip -4 -br addr show usb0`.

### Using WiFi

Networking is managed by Network Manager's `nmcli`.

1. Connect to your device via SSH.
2. Run: `nmcli --ask dev wifi connect <YOURSSID>`

### Using the modem

1. Connect to your device via SSH.
2. Create the connection: `nmcli connection add type gsm ifname '*' con-name gsm apn <YOUR APN> gsm.initial-eps-bearer-apn <YOUR APN>`
3. Bring the connection up: `nmcli connection up gsm`

`gsm.initial-eps-bearer-apn` is the APN the modem attaches to LTE with: left at another operator's APN (the modem keeps the one it was given under Android), the connection fails on LTE (`multiple-connection-to-same-pdn-not-allowed`) or the phone stays on 2G. On the FP2, the modem's settings come back from its eMMC storage at every boot, so `citronics-lime-fp2` also sets LTE first and the connection's APN as the attach APN at boot, before ModemManager starts (`msm-modem-attach-apn.service`, which also covers connections created without `gsm.initial-eps-bearer-apn`). Mobile data is up about a minute after boot.

The images install ModemManager from the Citronics repository: Debian trixie's and Ubuntu 26.04's crash at every start after the first one on these phones, and cannot set the FP2 modem's attach APN ([modemmanager-deb](https://github.com/Citronics/modemmanager-deb)). On an installation from an older image, run `sudo apt update && sudo apt full-upgrade` twice: the first run adds the repository's `trixie`/`resolute` suite, the second installs the patched ModemManager.

### Lime: the header (GPIO, I2C, SPI, ADC, UART)

With the Limeboard I/O firmware on its STM32, the Lime's Raspberry Pi style header shows up as standard Linux devices through the kernel's `citronics-dln2` driver, with the Pi's BCM numbering: GPIO chip `citronics-dln2` (lines 0-27 = GPIO0-27, 28-31 = RGB LED and user button), I2C buses on GPIO2/3 and GPIO0/1, SPI0 on GPIO7-11 and SPI1 on GPIO16-21, an 8-channel IIO ADC, and the UART (GPIO14/15) as `/dev/serial0`. Use the usual tools: libgpiod or `/sys/class/gpio`, `i2cdetect -y -r <bus>`, `spidev`, the IIO files. The driver binds to the firmware's USB ID by itself; it needs a kernel built with `CONFIG_CITRONICS_DLN2`. The tools come from the `limeboard-io` and `limeboard-ha` packages ([limeboard-extras](https://github.com/Citronics/limeboard-extras)), which `citronics-lime-fp2` installs and apt keeps up to date; the image's user is in the `gpio`, `spi`, `i2c` and `dialout` groups, so the header works without sudo.

As on a Raspberry Pi, the I2C and SPI buses are off until `/etc/limeboard/config.txt` turns them on, with the same lines (`dtparam=i2c_arm=on`, `dtparam=spi=on`, `dtoverlay=spi1-3cs`, `dtoverlay=i2c0`); `sudo limeboard-config enable i2c1` adds a line and applies it at once.

Raspberry Pi gpiozero code runs unchanged with `GPIOZERO_PIN_FACTORY=limeboard`: the `limeboard` pin factory is gpiozero's lgpio factory on the `citronics-dln2` chip, and names the onboard LED and button `LED_R`, `LED_G`, `LED_B` and `BUTTON`. Use `LED` and `RGBLED(..., pwm=False)`: the firmware has no PWM. RPi.GPIO (rpi-lgpio) and Adafruit Blinka work as well: at Python startup, `limeboard_compat` selects the `limeboard` factory, points RPi.GPIO at the `citronics-dln2` chip and gives Blinka the Limeboard's `board` module (Blinka itself is installed with pip). `LIMEBOARD_COMPAT=0` turns it off.

The STM32 firmware updates itself when the packaged one is newer. `sudo limeboard-config firmware install` replaces the CircuitPython the board ships with by it, or flashes a custom `.bin` (`firmware install FILE`), saving the previous firmware and the board's files in `/var/backups/limeboard`. `limeboard-config` is also the Limeboard's `raspi-config`: it turns the buses and a login console on `/dev/serial0` on and off, and a `raspi-config` command answers HAT installers' `raspi-config nonint` calls through it.

By hand: `dfu-util -e` reboots the STM32 into its ROM bootloader (also reached by holding the user button at power-on), then `dfu-util -d 0483:df11 -a 0 -s 0x08000000:leave -D limeboard-io.bin`. Back up the whole flash first with `dfu-util -d 0483:df11 -a 0 -s 0x08000000:524288:leave -U backup.bin`.

### Lime: Home Assistant

`limeboard-ha` (one Python script on paho-mqtt, psutil and gpiozero) makes the board a Home Assistant device through MQTT discovery: the phone's system sensors, its accelerometer (with a tilt angle), gyroscope, magnetometer, and light and proximity sensors when present (every second), a reboot button, and the board's RGB LED (8 colours) and user button.

1. In Home Assistant: install the Mosquitto broker add-on, add the MQTT integration, and create a user for the board (`homeassistant` is reserved by the add-on).
2. On the board: `sudo limeboard-config ha setup` asks for the broker, user and password and turns the agent on (it is off until then).

The board appears under Settings > Devices & services > MQTT. Entities, MQTT topics and design: `/usr/share/doc/limeboard-ha/README.md`.

## Resizing the rootfs

The rootfs expands automatically to fill the `userdata` partition, or the whole microSD card or USB disk, during the first boot. Wait a few seconds for the process to complete.
