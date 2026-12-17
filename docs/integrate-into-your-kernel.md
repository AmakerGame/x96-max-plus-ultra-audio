# Adding this audio support to your own kernel / board

Tested with kernel `6.18.64-meson64` (devmfc build). Other kernel versions
work only if the required config options exist and the out-of-tree modules
are rebuilt against matching kernel headers.

## 0. Requirements

Kernel configuration (from the working `config-6.18.64-meson64`):

```
CONFIG_SND_MESON_AXG_SOUND_CARD=m
CONFIG_SND_MESON_AXG_FIFO=m
CONFIG_SND_MESON_AXG_FRDDR=m
CONFIG_SND_MESON_AXG_TODDR=m
CONFIG_SND_MESON_AXG_TDM_FORMATTER=m
CONFIG_SND_MESON_AXG_TDM_INTERFACE=m
CONFIG_SND_MESON_AXG_TDMIN=m
CONFIG_SND_MESON_AXG_TDMOUT=m
CONFIG_SND_MESON_AXG_SPDIFOUT=m
CONFIG_SND_MESON_AXG_SPDIFIN=m
CONFIG_SND_MESON_CARD_UTILS=m
CONFIG_SND_MESON_CODEC_GLUE=m
CONFIG_SND_MESON_G12A_TOACODEC=m
CONFIG_SND_MESON_G12A_TOHDMITX=m
CONFIG_SND_SOC_MESON_T9015=m
CONFIG_SND_SOC_SIMPLE_AMPLIFIER=m
CONFIG_COMMON_CLK_AXG_AUDIO=y
CONFIG_COMMON_CLK_MESON_REGMAP=y
CONFIG_COMMON_CLK_MESON_CLKC_UTILS=y
```

Also needed: `CONFIG_SOUND`, `CONFIG_SND`, `CONFIG_SND_SOC`, the standard
meson DRM/HDMI audio support, and the reset/pwrc drivers for SC2.

## 1. Device tree

Option A — same board revision (X96 Max Plus Ultra 4 GB / 100 Mb):
install the provided DTB `meson-sc2-x96-max-plus-ultra.dtb` into
`/boot/dtb/amlogic/` (keep a backup of the old one).

Option B — your own DTS:
copy the audio-related nodes and overrides from `files/dts/x96_audio_v4.dts`
into your board DTS. Minimum set:

- `clkc_audio: clock-controller@330000` compatible
  `"amlogic,s4-audio-clkc"` (plus `power-domains = <&pwrc 10>`);
- `acodec: audio-controller@1a000` compatible `"amlogic,t9015"`;
- `toacodec: audio-controller@330740` compatible
  `"amlogic,s4-toacodec", "amlogic,g12a-toacodec"`, `sound-name-prefix = "TOACODEC"`;
- `tohdmitx: audio-controller@330744` compatible
  `"amlogic,s4-tohdmitx", "amlogic,g12a-tohdmitx"`, `sound-name-prefix = "TOHDMITX"`;
- TDM/FIFO nodes (`sm1-audio-arb`, `sm1-frddr`, `sm1-tdmout`, `sm1-tdmin`,
  `axg-tdm-iface` ×3) with `sound-name-prefix` values used by the card;
- `audio-amplifier-0` (`simple-audio-amplifier`, compatible `dioo2133`) with
  enable GPIOH_8 and VCC5V regulator GPIOH_7, wired through the `10U2` output;
- `sound` node compatible `"amlogic,axg-sound-card"` (name `X96AUDIO`) with
  `clocks` / `assigned-clocks` for HIFI_PLL, MPLL0, MPLL1 and dai-links
  FRDDR_A → TDMOUT_B → TDMIF_B → TOACODEC / TOHDMITX, plus the ACODEC link.

Verify the compiled DTB:

```sh
dtc -I dtb -O dts meson-sc2-x96-max-plus-ultra.dtb -o /tmp/x96.dts
grep -c 'amlogic,s4-audio-clkc' /tmp/x96.dts
grep -c 'amlogic,s4-toacodec' /tmp/x96.dts
grep -c 'amlogic,t9015' /tmp/x96.dts
```

## 2. Drivers — choose one way

### Way A (recommended for prebuilt kernels): out-of-tree modules

Sources are in `files/modules/`:

- `s4-audio-clkc/` → `s4-audio-clkc.ko` (from `axg-audio.c` + headers)
- `s4-toacodec/` → `s4-toacodec.ko` (from `g12a-toacodec.c` + headers)
- `s4-tohdmitx/` → `s4-tohdmitx.ko` (from `g12a-tohdmitx.c` + headers)

Build against your kernel headers (or a full kernel source tree):

```sh
KDIR=/lib/modules/$(uname -r)/build sh files/scripts/build-modules.sh
# cross-compile:
# KDIR=/path/to/linux ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- sh files/scripts/build-modules.sh
```

Each module must have `vermagic` matching your kernel:

```sh
modinfo -F vermagic s4-audio-clkc.ko
# 6.18.64-meson64 SMP preempt mod_unload aarch64
```

Install:

```sh
KVER=$(uname -r)
MODDIR=/lib/modules/$KVER/kernel/sound/soc/meson
install -m644 s4-audio-clkc.ko s4-toacodec.ko s4-tohdmitx.ko "$MODDIR/"
depmod -a "$KVER"
```

### Way B: patch the in-tree drivers

Apply `files/patch/s4-v8.diff` to the kernel tree:

```sh
git apply files/patch/s4-v8.diff
```

Then rebuild the kernel modules and enable the config options above.
`s4-toacodec` / `s4-tohdmitx` compatibles are then handled by the in-tree
modules (`snd-soc-meson-g12a-toacodec.ko`,
`snd-soc-meson-g12a-tohdmitx.ko`); the separate `s4-toacodec.ko` /
`s4-tohdmitx.ko` and their blacklist entries are not needed in this case.
The clock driver still needs S4 support (`s4-audio-clkc` or in-tree
`axg-audio` with `amlogic,s4-audio-clkc`, plus the aux-reset name fix).

## 3. Module loading

If you use the out-of-tree modules (Way A):

```sh
cat > /etc/modprobe.d/x96-audio.conf <<'EOF'
blacklist snd_soc_meson_g12a_toacodec
blacklist snd_soc_meson_g12a_tohdmitx
EOF

cat > /etc/modules-load.d/x96-audio.conf <<'EOF'
s4_audio_clkc
s4_toacodec
s4_tohdmitx
EOF
```

`install-audio-v4.sh` does all of the above automatically, plus installing
the mixer script and systemd service.

## 4. Mixer

```sh
install -m755 files/scripts/x96-audio-mixer.sh /usr/local/sbin/x96-audio-mixer.sh
/usr/local/sbin/x96-audio-mixer.sh
```

Create `/etc/systemd/system/x96-audio-mixer.service`:

```ini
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
```

```sh
systemctl daemon-reload
systemctl enable x96-audio-mixer.service
```

## 5. Verification

```sh
cat /proc/asound/cards          # 0 [X96AUDIO]: axg-sound-card
cat /proc/asound/pcm
lsmod | grep s4_
dmesg | grep -iE 's4|toacodec|tohdmitx|t9015|axg|sound'
/usr/local/sbin/x96-audio-mixer.sh
aplay -l
aplay -D plughw:CARD=X96AUDIO,DEV=0 /usr/share/sounds/alsa/Front_Center.wav
```

Expected: card `X96AUDIO` exists, `s4_audio_clkc`, `s4_toacodec`,
`s4_tohdmitx` are loaded, mixer reports all controls applied, `aplay`
returns 0.

## 6. Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| No sound card in `/proc/asound/cards` | DTB still has vendor nodes, or clocks/reset not probed | Use the mainline DTB nodes; check `dmesg` for `clkc_audio` / `reset_meson_aux` |
| `Driver 'g12a-toacodec' is already registered` | In-tree and out-of-tree modules loaded together | Add blacklist, reboot |
| Card exists, `aplay` returns 0, but silence | DAPM graph not enabled | Run/install `x96-audio-mixer.sh` |
| No card, `reset_meson_aux` probe fails | Aux device name mismatch | Use the `s4-audio-clkc` module with explicit `axg-audio-clkc` aux name |
| `modprobe: invalid module format` | `vermagic` mismatch | Rebuild modules against the running kernel |
| Analog silent, HDMI works (or vice versa) | Amp GPIOs or dai-link routing differ on your board revision | Check `dioo2133` GPIOH_7/GPIOH_8 and the `10U2` route in DTS |
