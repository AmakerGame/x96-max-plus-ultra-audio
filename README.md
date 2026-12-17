# X96 Max Plus Ultra — audio on mainline Linux (Amlogic S905X4 / SC2)

Audio support for the **X96 Max Plus Ultra** TV box on mainline Linux / Armbian:
a working device tree, S4 audio driver fixes (out-of-tree modules and patch),
a DAPM mixer script, and installation/verification instructions.

Tested setup:

| Item | Value |
|---|---|
| Device | X96 Max Plus Ultra, 4 GB RAM, 64 GB eMMC, 100 Mb Ethernet |
| SoC | Amlogic S905X4 (SC2) |
| Kernel | `6.18.64-meson64` (devmfc build, `vmlinuz` SHA-256 `f510a76d66e19cd7a70fb77dbc2261196a0df1dd3e7ffafaccf22ab58b142fb6`) |
| OS | Armbian (Debian 13 trixie userland) |
| ALSA card | `X96AUDIO` (`axg-sound-card`) |

**Status:** the ALSA card registers, the mixer service applies the DAPM
controls, `aplay` returns 0, and the box powers off correctly. Audible output
on Line-out and HDMI has **not yet been confirmed by a listener**. See
[docs/verified-status.md](docs/verified-status.md).

## Why audio does not work out of the box

Mainline Linux has the meson AXG/S4 ASoC stack, but four things are missing for
this box:

1. **The vendor DTB uses vendor bindings** (`amlogic,auge-sound-card`,
   `amlogic,sc2_codec_T9015`, `tm2-revb-snd-*`). No mainline driver matches
   those names, so no sound card is created.
2. **Upstream `g12a-toacodec` / `g12a-tohdmitx` lack the S4 register layout.**
   S4 moves the data-source selector and the enable/clock bits to different
   bit positions (see [docs/audio-architecture.md](docs/audio-architecture.md)).
3. **The S4 audio clock controller needs an auxiliary device named
   `axg-audio-clkc`** so the built-in `reset_meson_aux` driver binds it; the
   generic name `s4-audio-clkc.rst-sm1.0` does not match.
4. **`axg-sound-card` does not enable its DAPM switches/muxes automatically.**
   Without the mixer settings the DAPM graph stays powered off and playback is
   silent even when the card exists.

The files in this repository fix all four points.

## Repository layout

| Path | Content |
|---|---|
| `files/dts/x96_audio_v4.dts` | Device tree source for the working DTB |
| `files/patch/s4-v8.diff` | Patch for `sound/soc/meson/g12a-toacodec.c` and `g12a-tohdmitx.c` (S4 support) |
| `files/modules/s4-audio-clkc/` | Source of `s4-audio-clkc.ko` (S4 audio clocks, aux name fix) |
| `files/modules/s4-toacodec/` | Source of `s4-toacodec.ko` (S4 internal codec link) |
| `files/modules/s4-tohdmitx/` | Source of `s4-tohdmitx.ko` (S4 HDMI TX link) |
| `files/modules/x96-poweroff/` | Source of `x96-poweroff.ko` (safe poweroff, SMC + CPU offline) |
| `files/scripts/x96-audio-mixer.sh` | Applies the DAPM mixer settings for `X96AUDIO` |
| `files/scripts/install-audio-v4.sh` | Installs DTB + modules + blacklist + mixer service on the box |
| `files/scripts/install-poweroff.sh` | Installs `x96-poweroff.ko` on the box |
| `files/scripts/build-modules.sh` | Helper to build the modules against your kernel headers |
| `files/sha256sums` | SHA-256 sums of the v4 artifacts |
| `docs/` | Architecture, kernel integration guide, verified status, artifact list |

Release assets (prebuilt DTB, modules, scripts, and the complete
`6.18.64-audio-power` kernel package) are attached to the
[v4-6.18.64 release](https://github.com/AmakerGame/x96-max-plus-ultra-audio/releases/tag/v4-6.18.64).

## Quick start (Armbian, kernel 6.18.64-meson64)

Copy the artifact files to the box (for example `/root/v4/`):

```sh
cd /root/v4
sh install-audio-v4.sh
sh install-poweroff.sh      # optional, enables safe poweroff
reboot
```

After boot:

```sh
cat /proc/asound/cards                # -> 0 [X96AUDIO]: axg-sound-card
lsmod | grep -E 's4_|x96_poweroff'    # s4_audio_clkc, s4_toacodec, s4_tohdmitx, x96_poweroff
systemctl is-active x96-audio-mixer   # active
aplay -D plughw:CARD=X96AUDIO,DEV=0 /usr/share/sounds/alsa/Front_Center.wav
```

## Adding audio to your own kernel or another board

Read [docs/integrate-into-your-kernel.md](docs/integrate-into-your-kernel.md).
In short:

1. Use a kernel that includes the mainline meson AXG/S4 ASoC drivers and the
   T9015 codec (config options are listed in the guide).
2. Add the audio nodes from `files/dts/x96_audio_v4.dts` to your board DTS
   (or use the provided DTB unchanged on the same board revision).
3. Apply `files/patch/s4-v8.diff` to the kernel tree **or** build the three
   out-of-tree modules from `files/modules/` against your kernel headers.
4. Blacklist `snd_soc_meson_g12a_toacodec` / `snd_soc_meson_g12a_tohdmitx`
   and load `s4_audio_clkc`, `s4_toacodec`, `s4_tohdmitx` instead.
5. Install `x96-audio-mixer.sh` and run it after boot.

## Known limitations

- Audible sound on Line-out/HDMI is not confirmed by the user yet.
- `power-domains` for `clkc_audio` follows the upstream S4/SC2 DTS and is not
  separately verified on hardware.
- The modules are built for `6.18.64-meson64` (`vermagic` must match your
  kernel). Rebuild them for any other kernel version.
- 2 GB and 1000 Mb board variants need their own DTB if memory or PHY layout
  differs; the audio nodes are the same.

## Credits and license

Kernel driver sources are based on the Linux kernel meson drivers by
Jerome Brunet / BayLibre and S4 audio patches, and are licensed under
GPL-2.0 (see `LICENSE`). `x96-poweroff.c` and the user-space scripts are
provided under the same GPL-2.0 terms.
