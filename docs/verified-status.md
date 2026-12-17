# Verified status and limitations

## Tested configuration

- X96 Max Plus Ultra (S905X4/SC2), 4 GB RAM, 64 GB eMMC, 100 Mb Ethernet
- Kernel `6.18.64-meson64` (`vmlinuz` SHA-256
  `f510a76d66e19cd7a70fb77dbc2261196a0df1dd3e7ffafaccf22ab58b142fb6`),
  devmfc build
- Armbian (Debian 13 trixie userland)

## Verified on hardware

- ALSA card `X96AUDIO` (`axg-sound-card`) registers at boot.
- `s4-audio-clkc`, `s4-toacodec`, `s4-tohdmitx` load with vermagic
  `6.18.64-meson64 SMP preempt mod_unload aarch64`.
- `/usr/local/sbin/x96-audio-mixer.sh` applies all 10 mixer controls.
- `aplay` returns 0.
- `x96-poweroff.ko` powers the box off (remote power button turns it on
  again; cold boot starts Android, `adb reboot update` starts Armbian).
- DTB SHA-256 `781ccc6f93e67ea89a95a1db326ede8155704511204dc9b48d59d2b0c47bb1dd`
  decompiles with all expected audio nodes.

## Not verified / limitations

- **Audible output** on Line-out and HDMI has not been confirmed by a
  listener yet. Registering the card and returning 0 from `aplay` is not proof
  of sound at the jack/HDMI connector.
- `power-domains = <&pwrc 10>` on `clkc_audio` follows the upstream S4/SC2
  DTS and is not separately verified on hardware.
- The amplifier `dioo2133` (enable GPIOH_8, VCC5V regulator GPIOH_7) is taken
  from the upstream DTS of this board; the vendor Android DTB does not
  describe it. Analog may be quiet on a board revision without it; HDMI does
  not depend on it.
- Only the 4 GB / 100 Mb DTB is tested. 2 GB and 1000 Mb variants need their
  own DTB; the audio nodes are the same.
- Long-run stability and multiple poweroff cycles were not stress-tested.
- The prebuilt modules are for `6.18.64-meson64` only.

## Rollback

```sh
cp /boot/dtb/amlogic/meson-sc2-x96-max-plus-ultra.dtb.bak-<timestamp> \
   /boot/dtb/amlogic/meson-sc2-x96-max-plus-ultra.dtb
rm -f /lib/modules/6.18.64-meson64/kernel/sound/soc/meson/s4-*.ko
depmod -a 6.18.64-meson64
rm -f /etc/modprobe.d/x96-audio.conf /etc/modules-load.d/x96-audio.conf
systemctl disable x96-audio-mixer.service
reboot
```

If the box does not boot after a DTB change, mount the boot partition on a
PC and restore the `.bak-<timestamp>` file over
`meson-sc2-x96-max-plus-ultra.dtb`.
