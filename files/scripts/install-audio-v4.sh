#!/bin/sh
# install-audio-v4.sh - install the v4 audio DTB, S4 modules and mixer script
# on an Armbian 6.18.64-meson64 system (X96 Max Plus Ultra, S905X4/SC2).
#
# Run as root from the directory that contains the artifacts:
#   sh install-audio-v4.sh
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
KVER=6.18.64-meson64
MODDIR=/lib/modules/$KVER/kernel/sound/soc/meson
DTB=/boot/dtb/amlogic/meson-sc2-x96-max-plus-ultra.dtb

if [ "$(id -u)" -ne 0 ]; then
    echo "install-audio-v4: run as root" >&2
    exit 1
fi
if [ ! -f "$DTB" ]; then
    echo "install-audio-v4: missing $DTB" >&2
    exit 1
fi
for f in meson-sc2-x96-max-plus-ultra.dtb s4-audio-clkc.ko s4-toacodec.ko s4-tohdmitx.ko x96-audio-mixer.sh; do
    if [ ! -f "$HERE/$f" ]; then
        echo "install-audio-v4: missing $HERE/$f" >&2
        exit 1
    fi
done

TS=$(date +%Y%m%d-%H%M%S)
cp -a "$DTB" "$DTB.bak-$TS"
echo "backup: $DTB.bak-$TS"

install -m644 "$HERE/meson-sc2-x96-max-plus-ultra.dtb" "$DTB"
mkdir -p "$MODDIR"
install -m644 "$HERE/s4-audio-clkc.ko" "$HERE/s4-toacodec.ko" "$HERE/s4-tohdmitx.ko" "$MODDIR/"

# Remove old copies from extra/ (the v3 test installed them there).
rm -f /lib/modules/$KVER/extra/s4-audio-clkc.ko \
      /lib/modules/$KVER/extra/s4-toacodec.ko \
      /lib/modules/$KVER/extra/s4-tohdmitx.ko
depmod -a "$KVER"

cat > /etc/modprobe.d/x96-audio.conf <<'EOF'
blacklist snd_soc_meson_g12a_toacodec
blacklist snd_soc_meson_g12a_tohdmitx
EOF

cat > /etc/modules-load.d/x96-audio.conf <<'EOF'
s4_audio_clkc
s4_toacodec
s4_tohdmitx
EOF

install -m755 "$HERE/x96-audio-mixer.sh" /usr/local/sbin/x96-audio-mixer.sh

cat > /etc/systemd/system/x96-audio-mixer.service <<'EOF'
[Unit]
Description=Configure X96AUDIO DAPM mixer
After=systemd-modules-load.service
Before=sound.target

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'i=0; while [ $i -lt 30 ]; do /usr/local/sbin/x96-audio-mixer.sh && exit 0; i=$((i+1)); sleep 1; done; exit 1'
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable x96-audio-mixer.service

# Poweroff module (optional: only if present next to this script).
if [ -f "$HERE/x96-poweroff.ko" ]; then
    mkdir -p "/lib/modules/$KVER/extra"
    install -m644 "$HERE/x96-poweroff.ko" "/lib/modules/$KVER/extra/x96-poweroff.ko"
    echo x96-poweroff > /etc/modules-load.d/x96-poweroff.conf
    depmod -a "$KVER"
    echo "Installed x96-poweroff.ko"
fi

echo "Installed v4 audio DTB, modules and mixer service."
echo "Reboot to load the new DTB and modules."
