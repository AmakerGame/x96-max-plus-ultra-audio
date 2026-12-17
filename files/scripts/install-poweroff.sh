#!/bin/sh
# Install x96-poweroff.ko (SMC 0x82000042 + CPU offline before poweroff).
# Usage: run on the box from the directory with x96-poweroff.ko
set -e
KVER=$(uname -r)
HERE=$(dirname "$0")
mkdir -p "/lib/modules/$KVER/extra"
cp "$HERE/x96-poweroff.ko" "/lib/modules/$KVER/extra/x96-poweroff.ko"
echo x96-poweroff > /etc/modules-load.d/x96-poweroff.conf
depmod -a "$KVER"
modprobe x96-poweroff
echo "installed: /lib/modules/$KVER/extra/x96-poweroff.ko"
lsmod | grep x96 || true
