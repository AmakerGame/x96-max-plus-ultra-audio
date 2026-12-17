# Artifacts and checksums

## Prebuilt files (v4, kernel 6.18.64-meson64)

From `files/sha256sums`:

| File | SHA-256 | Notes |
|---|---|---|
| `meson-sc2-x96-max-plus-ultra.dtb` | `781ccc6f93e67ea89a95a1db326ede8155704511204dc9b48d59d2b0c47bb1dd` | 27 499 bytes |
| `s4-audio-clkc.ko` | `e5980fb7f1515e1abdacead7947f19d21317896fb1273973adc97c27cb031005` | 115 864 bytes |
| `s4-toacodec.ko` | `d488ff56193b2e56fee20aff1382e5cb9f6c82394a044d3d6381020d9da55a4a` | 23 704 bytes |
| `s4-tohdmitx.ko` | `3aa94337aa2a0b884c63caaaa3dc00fc5445ed89fe833ba27ade95abcc2aa411` | 24 936 bytes |
| `x96-audio-mixer.sh` | `774397805dbccec75a9dfb24c60c25aafd85efb434f9df633e37f7a6a4ea0180` | mixer setup script |
| `install-audio-v4.sh` | `059bc3e753a971b3051e2f3f36e265a8862a5824b2f4d7e21c66496b639aa6b9` | installer on the box |
| `x96_audio_v4.dts` | `31868d106d3db3e748c33dd9a496525a1fab497f5fabd6744cff58292579368e` | DTS source |
| `s4-v8.diff` | `05aa448497ebf9ad63017b25392e3df1655d15e2bbc9a951d44e60ff34b0af7c` | driver patch |
| `x96-poweroff.ko` | `40a76f56e9c36e14b30bbce1e83a998be935343dd0561d01c05bdf9662191603` | 7 632 bytes |
| `x96-poweroff.c` | `6859b47068ae2b7a297db7f81efcb466f86f40102ebf8ce2eef04652e2177dee` | source |
| `install-poweroff.sh` | `1a9da452ef0f5cc07682666e100f4fd6f6a19d808bc81136f4b977d3e8232dd0` | installer |

## Release assets

Attached to the [v4-6.18.64 release](https://github.com/AmakerGame/x96-max-plus-ultra-audio/releases/tag/v4-6.18.64).

- `x96-audio-v4-artifacts.tar.gz` — DTB, modules, scripts, DTS, patch,
  sha256sums, README.
- `6.18.64-audio-power.tar.gz` — SHA-256
  `67593e6a8b347eb1e367452ef00b121bba1f431c355af863f4fdd9f6bbbb47d6`:
  complete ophub-style kernel package based on the devmfc
  `6.18.64-meson64` kernel with our DTB, S4 audio modules, `x96-poweroff`
  and W1 modules. Contains `6.18.64/{boot,dtb,header,modules}` tarballs and
  `sha256sums`.

## Kernel package contents

- `boot-6.18.64-meson64.tar.gz` — devmfc `vmlinuz` (`f510a76d...`),
  `uInitrd`, `initrd.img`, `config`, `System.map` (unchanged).
- `dtb-amlogic-6.18.64-meson64.tar.gz` — flat DTB set including the v4
  `meson-sc2-x96-max-plus-ultra.dtb`.
- `header-6.18.64-meson64.tar.gz` — devmfc headers (unchanged).
- `modules-6.18.64-meson64.tar.gz` — devmfc modules plus (paths relative to
  the extracted `6.18.64-meson64/` root):
  - `kernel/sound/soc/meson/s4-audio-clkc.ko`,
    `s4-toacodec.ko`, `s4-tohdmitx.ko`;
  - `kernel/extra/x96-poweroff.ko`;
  - W1: `aml_sdio.ko`, `vlsicomm.ko`, `sdio_bt.ko`.
  `modules.dep`/aliases are regenerated with `depmod`. The base package also
  ships `snd-soc-meson-s4-tocodec-control.ko` and
  `snd-soc-meson-s4-padout.ko`.

## Base kernel

The kernel binary is the ready-made devmfc `6.18.64-meson64` package; it is
not rebuilt from an upstream tree.
