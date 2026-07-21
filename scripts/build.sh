#!/bin/sh
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
kernel=${KERNEL:-$(uname -r)}

make -C "/lib/modules/$kernel/build" M="$repo_dir/src" modules
dtc -@ -I dts -O dtb \
	-o "$repo_dir/overlays/waveshare-4in26-epaper-hat.dtbo" \
	"$repo_dir/overlays/waveshare-4in26-epaper-hat-overlay.dts"

printf '%s\n' "Built:"
printf '  %s\n' "$repo_dir/src/panel-ssd16xx.ko"
printf '  %s\n' "$repo_dir/overlays/waveshare-4in26-epaper-hat.dtbo"
