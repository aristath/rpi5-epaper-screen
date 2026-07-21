#!/bin/sh
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
kernel=${KERNEL:-$(uname -r)}
overlay_name=waveshare-4in26-epaper-hat
config=/boot/firmware/config.txt
install_autologin=1
sudo_args=

usage() {
	cat <<EOF
Usage: $0 [--no-autologin]

Installs the Raspberry Pi 5 Waveshare 4.26inch e-paper terminal driver.

Options:
  --no-autologin   Do not install the tty1 autologin drop-in for aristath.
EOF
}

while [ "$#" -gt 0 ]; do
	case "$1" in
		--no-autologin)
			install_autologin=0
			sudo_args="$sudo_args --no-autologin"
			;;
		-h|--help)
			usage
			exit 0
			;;
		*)
			usage >&2
			exit 2
			;;
	esac
	shift
done

if [ "$(id -u)" -ne 0 ]; then
	# shellcheck disable=SC2086
	exec sudo "$0" $sudo_args
fi

"$repo_dir/scripts/build.sh"

install -D -m 0644 \
	"$repo_dir/src/panel-ssd16xx.ko" \
	"/lib/modules/$kernel/extra/panel-ssd16xx.ko"
depmod -a "$kernel"

install -D -m 0644 \
	"$repo_dir/overlays/$overlay_name.dtbo" \
	"/boot/firmware/overlays/$overlay_name.dtbo"

backup="$config.bak-before-$overlay_name-$(date +%Y%m%d-%H%M%S)"
cp "$config" "$backup"

if grep -qE "^[[:space:]]*#?[[:space:]]*dtoverlay=$overlay_name([[:space:]]|\$|,)" "$config"; then
	sed -i -E \
		"s|^[[:space:]]*#?[[:space:]]*dtoverlay=$overlay_name.*|dtoverlay=$overlay_name|" \
		"$config"
else
	{
		printf '\n'
		printf '# Waveshare 4.26inch e-Paper HAT terminal framebuffer\n'
		printf 'dtoverlay=%s\n' "$overlay_name"
	} >> "$config"
fi

install -D -m 0755 \
	"$repo_dir/scripts/epaper-console-setup" \
	/usr/local/sbin/epaper-console-setup
install -D -m 0644 \
	"$repo_dir/systemd/epaper-console-setup.service" \
	/etc/systemd/system/epaper-console-setup.service

if [ "$install_autologin" -eq 1 ]; then
	install -D -m 0644 \
		"$repo_dir/systemd/getty@tty1-autologin.conf" \
		/etc/systemd/system/getty@tty1.service.d/autologin.conf
fi

systemctl daemon-reload
systemctl enable epaper-console-setup.service

if command -v update-initramfs >/dev/null 2>&1; then
	update-initramfs -u -k "$kernel"
fi

printf '%s\n' "Installed. Config backup: $backup"
printf '%s\n' "Reboot to load the e-paper framebuffer driver."
