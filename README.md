# Raspberry Pi 5 Waveshare 4.26inch e-Paper Terminal

Kernel framebuffer support for using the Waveshare 4.26inch e-Paper HAT as the
Linux terminal display on a Raspberry Pi 5.

This repository contains:

- A custom out-of-tree DRM/fbdev driver for the Waveshare 4.26inch SSD1677
  e-paper panel.
- A Raspberry Pi 5 device-tree overlay for SPI0 CE0.
- A console setup service that makes `tty1` usable on the panel with a large
  font, black text on a white background, and no blinking cursor.
- A `tty1` autologin drop-in for the `aristath` user.

The implementation was validated on a Raspberry Pi 5 running:

```text
Linux 6.18.50+rpt-rpi-2712 aarch64
Root: /dev/nvme0n1p2
Boot firmware: /dev/nvme0n1p1
Target: multi-user.target
```

## Hardware Contract

The driver intentionally matches the working Waveshare userspace driver setup:

| Signal | Raspberry Pi GPIO | Physical Pin |
| --- | ---: | ---: |
| DIN / MOSI | GPIO10 | 19 |
| CLK / SCLK | GPIO11 | 23 |
| CS / CE0 | GPIO8 | 24 |
| DC | GPIO25 | 22 |
| RST | GPIO17 | 11 |
| BUSY | GPIO24 | 18 |
| PWR | GPIO18 | 12 |
| VCC | 3.3V | 17 |
| GND | GND | 20 |

SPI settings:

```text
bus: 0
device: 0
mode: 0
speed: 4000000 Hz
```

When this kernel driver is enabled it claims `spi0.0`, so `/dev/spidev0.0` is
not available. Stop or disable any userspace Waveshare demo/service before
using this driver.

## Display Behavior

The panel stays at its physical resolution, `800x480`. The terminal is made
readable by applying a 14x28 console font, giving an effective text grid of
about `57x17`.

The Waveshare black/white update path writes panel RAM command `0x24` and then
activates the display with command `0x22` followed by `0x20`, matching the
official Waveshare driver flow.

Partial refreshes are counted. By default, after `25` successful partial
refreshes the next update is promoted to a full refresh. This can be changed
with the module parameter:

```text
full_refresh_interval=25
```

Set it to `0` to disable automatic full-refresh promotion.

## Requirements

Install these on the Raspberry Pi:

```sh
sudo apt install build-essential device-tree-compiler raspberrypi-kernel-headers console-setup dkms
```

The module must be built on the Pi, or on a machine with matching Raspberry Pi
kernel headers for the target kernel.

## Build

```sh
./scripts/build.sh
```

Outputs:

```text
src/panel-ssd16xx.ko
overlays/waveshare-4in26-epaper-hat.dtbo
```

## Install

Run on the Raspberry Pi:

```sh
sudo ./scripts/install.sh
```

The installer:

- Builds the module and overlay.
- Registers `panel_ssd16xx` with DKMS and installs it for the selected kernel.
- Enables DKMS autoinstall so the driver is rebuilt when a future kernel and
  its matching headers are installed.
- Installs `waveshare-4in26-epaper-hat.dtbo` into
  `/boot/firmware/overlays/`.
- Enables `dtoverlay=waveshare-4in26-epaper-hat` in
  `/boot/firmware/config.txt`.
- Installs and enables `epaper-console-setup.service`.
- Installs a `tty1` autologin override for `aristath`.
- Runs `depmod`.
- Runs `update-initramfs -u -k $(uname -r)` when `update-initramfs` is
  available, because this driver may be loaded from initramfs during boot.

The script does not change Raspberry Pi boot order.

Reboot after install:

```sh
sudo reboot
```

## Verify

After reboot:

```sh
findmnt -n -o SOURCE,TARGET,FSTYPE /
systemctl get-default
systemctl is-active graphical.target
cat /sys/class/graphics/fb0/name
cat /sys/class/graphics/fb0/virtual_size
cat /sys/class/graphics/fbcon/cursor_blink
stty size -F /dev/tty1
readlink /sys/bus/spi/devices/spi0.0/driver
cat /sys/module/panel_ssd16xx/parameters/full_refresh_interval
dkms status panel-ssd16xx/1.0.0
```

Expected:

```text
multi-user.target
graphical.target inactive
fb0 name: ssd16xxdrmfb
fb0 virtual size: 800,480
cursor_blink: 0
tty1 size: 17 57
spi0.0 driver: ssd16xx
full_refresh_interval: 25
panel-ssd16xx/1.0.0: installed
```

## Files

```text
src/panel-ssd16xx.c
src/Makefile
dkms.conf
overlays/waveshare-4in26-epaper-hat-overlay.dts
scripts/build.sh
scripts/install.sh
scripts/epaper-console-setup
systemd/epaper-console-setup.service
systemd/getty@tty1-autologin.conf
```

## Notes

- The kernel driver is GPL-2.0-only, as declared by its SPDX header.
- The helper scripts and documentation are MIT licensed unless otherwise noted.
- The repo-level `LICENSE` file applies to the MIT-licensed files only.
