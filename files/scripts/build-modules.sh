#!/bin/sh
# Build the out-of-tree audio + poweroff modules against a kernel tree/headers.
#
# Usage:
#   KDIR=/lib/modules/$(uname -r)/build sh build-modules.sh
# Cross-compile:
#   KDIR=/path/to/linux ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- sh build-modules.sh
set -eu

KDIR=${KDIR:-/lib/modules/$(uname -r)/build}
ARCH=${ARCH:-$(uname -m)}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")/../modules" && pwd)

if [ ! -d "$KDIR" ]; then
    echo "build-modules: kernel tree not found: $KDIR" >&2
    exit 1
fi

for m in s4-audio-clkc s4-toacodec s4-tohdmitx x96-poweroff; do
    echo "=== building $m"
    make -C "$KDIR" M="$HERE/$m" ARCH="$ARCH" modules
done

echo "Done. Module files:"
find "$HERE" -name '*.ko' -print
echo "Check vermagic with: modinfo -F vermagic <module>.ko"
