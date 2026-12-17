# Audio architecture — X96 Max Plus Ultra (S905X4 / SC2)

## 1. Hardware blocks

| Block | DTS node / address | Driver |
|---|---|---|
| Audio clock controller | `clkc_audio: clock-controller@330000` (`0xfe330000`) | `s4-audio-clkc.ko` (built from `axg-audio.c`) |
| Internal codec (ACODEC) | `acodec: audio-controller@1a000` (`0xfe01a000`) | `snd-soc-meson-t9015.ko` (`amlogic,t9015`) |
| Internal DAC link | `toacodec: audio-controller@330740` | `s4-toacodec.ko` |
| HDMI TX link | `tohdmitx: audio-controller@330744` | `s4-tohdmitx.ko` |
| TDM / DDR FIFO | `sm1-frddr`, `sm1-tdmin/out`, `axg-tdm-iface` | `snd-soc-meson-axg-*.ko` |
| Line-out amplifier | `audio-amplifier-0` (`dioo2133`, simple-audio-amplifier) | `snd-soc-simple-amplifier.ko` |
| Power domain | `PWRC_SC2_AUDIO_ID` (10) via `power-domains = <&pwrc 10>` | built-in SC2 pwrc |

Sound card: `amlogic,axg-sound-card` (`snd-soc-meson-axg-sound-card.ko`),
card name **X96AUDIO**.

### Signal paths

Analog (Line-out):

```
FRDDR_A -> TDMOUT_B -> TDMIF_B -> TOACODEC (I2S B) -> ACODEC/T9015
        -> 10U2 amp (dioo2133) -> Line-out
```

HDMI:

```
TDMIF_B -> TOHDMITX (I2S B) -> dw-hdmi -> HDMI
```

The mixer script selects exactly these routes:

- `FRDDR_A SRC 1 EN` = on, `FRDDR_A SINK 1 SEL` = `OUT 1`
- `TDMOUT_B SRC SEL` = `IN 0`
- `TOACODEC SRC` = `I2S B`, `TOACODEC OUT EN` = on
- `ACODEC Playback Switch` = on, `ACODEC Playback Volume` = 85 %
- `TOHDMITX Switch` (or `TOHDMITX I2S OUT EN`) = on, `TOHDMITX I2S SRC` = `I2S B`
- optional `ACODEC Playback Channel Mode` = `Stereo`

## 2. Device tree changes

The base is the v4 source `files/dts/x96_audio_v4.dts`
(DTB SHA-256 `781ccc6f93e67ea89a95a1db326ede8155704511204dc9b48d59d2b0c47bb1dd`).
Compared with the vendor DTB it:

- replaces the vendor `auge-sound-card` / `sc2_codec_T9015` / `tm2-revb-snd-*`
  nodes with mainline nodes (`axg-sound-card`, `t9015`, `s4-toacodec`,
  `s4-tohdmitx`, `s4-audio-clkc`, `sm1-audio-arb`, `sm1-frddr`,
  `sm1-tdmout/tdmin`, `axg-tdm-iface`);
- sets `toacodec` compatible to `"amlogic,s4-toacodec", "amlogic,g12a-toacodec"`
  so `axg_card_cpu_is_codec()` sees the codec-to-codec link;
- connects `tohdmitx@330744` and `dai-link-3` (HDMI) to the card;
- adds `power-domains = <&pwrc 10>` to `clkc_audio`;
- adds the `dioo2133` amplifier (`simple-audio-amplifier`, enable GPIOH_8,
  VCC5V regulator on GPIOH_7) and routes the output through `10U2`;
- adds `clocks` / `assigned-clocks` on the sound node for HIFI_PLL, MPLL0 and
  MPLL1 (1179648000, 270950400, 338688000 Hz), as in the upstream S4 DTS.

## 3. Driver changes (S4 support)

`files/patch/s4-v8.diff` updates upstream drivers:

### g12a-toacodec.c → S4 mode

- S4 lane/data-selector is shifted: data-select LSB is bit 19
  (`CTRL0_DAT_SEL_S4_MSB/LSB`), one bit wider than SM1 (bit 18).
- `SRC` mux and `OUT EN` switch use `SND_SOC_NOPM` (virtual DAPM widgets),
  `OUT EN` is `SOC_DAPM_SINGLE_AUTODISABLE` (bit 31).
- Adds supplies `I2S BCLK EN` (bit 30) and `I2S MCLK EN` (bit 29).
- Adds a dedicated `s4_toacodec_routes[]`: `SRC` accepts `IN A/B/C Playback`,
  feeds `OUT EN`, which depends on the two clock supplies and feeds
  `OUT Capture`.
- Registers the `amlogic,s4-toacodec` compatible with its own component
  driver; the legacy `g12a-toacodec` path is unchanged.

### g12a-tohdmitx.c → S4 mode

- Adds S4 bit positions: `I2S CLK EN` bit 28, `I2S DATA EN` bit 29,
  `SPDIF CLK EN` bit 30, `SPDIF DATA EN` bit 31.
- S4 uses a virtual `Switch` (`SOC_DAPM_SINGLE_VIRT`) for `I2S OUT EN` and
  `SPDIF OUT EN`; clock/data enables are `SND_SOC_DAPM_SUPPLY_S` widgets.
- Adds `s4_tohdmitx_routes[]` and `s4_tohdmitx_component_drv`, selected via
  match data for the `amlogic,s4-tohdmitx` compatible.
- The legacy `amlogic,g12a-tohdmitx` path is unchanged.

### s4-audio-clkc (axg-audio.c)

- Supports `amlogic,s4-audio-clkc` (SC2/S4 audio clocks: HIFI_PLL, MPLL0/1,
  MCLK/SCLK/SPDIF/PDM clocks, TDM/SPDIF/FIFO).
- Creates the auxiliary reset device with the explicit name
  **`axg-audio-clkc`** instead of the default name derived from the device
  name (`<dev_name>.rst-sm1.0`). The built-in `reset_meson_aux` matches only
  `axg-audio-clkc.*`; without this the reset controller never registers and
  the ASoC card fails to probe.

### Module naming conflict

The out-of-tree `s4-toacodec.ko` and `s4-tohdmitx.ko` register the same
platform driver names as the in-tree modules (`g12a-toacodec`,
`g12a-tohdmitx`). If both are loaded, the kernel logs:

```
Error: Driver 'g12a-toacodec' is already registered, aborting...
Error: Driver 'g12a-tohdmitx' is already registered, aborting...
```

Therefore the in-tree modules must be blacklisted:

```
# /etc/modprobe.d/x96-audio.conf
blacklist snd_soc_meson_g12a_toacodec
blacklist snd_soc_meson_g12a_tohdmitx
```

and our modules loaded explicitly:

```
# /etc/modules-load.d/x96-audio.conf
s4_audio_clkc
s4_toacodec
s4_tohdmitx
```

## 4. DAPM mixer

`axg-sound-card` does not power up the DAPM graph by itself. The script
`x96-audio-mixer.sh` reads the full control names from `amixer contents`
(note: `scontrols` shows shortened names for some DAPM controls) and sets the
switches/muxes listed above. It is run by `x96-audio-mixer.service` after
`systemd-modules-load.service` and before `sound.target`, retrying for up to
30 seconds while the card appears.

## 5. Poweroff module

`x96-poweroff.ko` is separate from audio. It turns off the box through SMC
`0x82000042` and offlines the CPUs before poweroff, because the kernel has no
`CONFIG_POWER_RESET_MESON64`. On cold boot the box still starts Android
(`bootcmd=run storeboot`); Armbian is booted with `adb reboot update` or the
reset button.
