# How the MacBook kit works

For a 15-inch Late 2016 MacBook Pro with Touch Bar (`MacBookPro13,3`, Apple T1 chip) on Omarchy 4.6
(kernel `linux-omarchy` 7.3.x, Limine boot loader). Researched and built in December 2026.

## The pieces

`macbook-kit setup` builds three small local Arch packages from this repository and installs them
with pacman, so everything is tracked. Remove it all with `macbook-kit uninstall` (a plain
`pacman -R` would leave the Wi-Fi file, the menu and the update checks behind).

| Package | What it holds |
|---|---|
| `mbp2016-t1-touchbar-dkms` | Touch Bar driver (`apple-ibridge` + `apple-touchbar`, DKMS module `macbook-touchbar`), rebuilt for every kernel |
| `mbp2016-t1-audio-dkms` | Apple CS8409 audio driver (replaces `snd-hda-codec-cs8409`, DKMS module `macbook-audio`), rebuilt for every kernel |
| `mbp2016-t1-kit` | the `macbook-kit` command, the speaker EQ, the sleep settings, the keyboard-at-boot setting, the usbmuxd guard, and a copy of this kit (Repair rebuilds from it; it needs internet for kernel headers and sources) |

**Why the odd names.** Omarchy's update also upgrades every package it can't find in its own
repositories from the AUR, without asking. A local package called, say, `macbook-kit` would be
replaced by any AUR package someone published under that name. So the names are unusual, and
the kit adds them to `IgnorePkg` in `/etc/pacman.conf` (re-added after every update, because
`omarchy refresh pacman` rewrites that file).

The kit package depends on the two driver packages and on `dkms`, and setup marks `dkms` and the
kernel headers as explicitly installed, so Omarchy's "remove orphaned packages" step after every
update never removes the tools that rebuild the drivers. Uninstall hands them back.

## Every change, and why

**Touch Bar.** On this Mac Esc and F1–F12 only exist on the Touch Bar, and Linux has no driver for
the T1's Touch Bar (the in-kernel ones are for T2 Macs only). The kit uses
[AJ-dev-i60/t1-touchbar](https://github.com/AJ-dev-i60/t1-touchbar) (`apple-ib-drv`, a kernel-7 port
of Ronald Tschalär's apple-ibridge driver), vendored at commit `20d65c7` (driver code identical to
tag v0.3.0), plus two fixes from Omarchy's draft package
([omarchy-pkgs PR #298](https://github.com/omacom/omarchy-pkgs/pull/298), tested on a 13,3):
strip back after s2idle sleep, and no swallowed keys on T1. The T1 chip draws the strip itself.
- `/usr/lib/modprobe.d/macbook-touchbar.conf`: `skip_acpi_power=1`, a freeze guard
- `/usr/lib/modules-load.d/macbook-touchbar.conf`: load at boot
- `/usr/lib/udev/rules.d/99-macbook-touchbar.rules`: put the T1 in USB configuration 1 (this also
  exposes the FaceTime camera) and keep it out of USB autosuspend
- removes Omarchy's `macbook12-spi-driver-dkms`, which cannot build on kernels after 6.12 and
  ships a module with the same name (`apple-ibridge`)
- `usbmuxd` (iPhone support) can grab the T1 and keep the Touch Bar dark. If it is installed, the
  kit writes `/etc/udev/rules.d/39-usbmuxd.rules` without the T1's entry, and a pacman hook keeps
  that copy in step whenever usbmuxd is installed, upgraded or removed

**Audio.** Linux's own CS8409 driver only knows Dell machines; on Macs the speakers stay silent.
The kit uses [davidjo/snd_hda_macbookpro](https://github.com/davidjo/snd_hda_macbookpro) at commit
`1931615`, plus [PR #238](https://github.com/davidjo/snd_hda_macbookpro/pull/238) (not yet merged)
so it builds on Linux 7.3.6 and later. The driver is compiled from the running kernel's own
`sound/hda` sources: the DKMS build downloads that kernel's source from cdn.kernel.org, checks it
against kernel.org's published SHA-256 list, and caches the small `sound/hda` part in
`/var/cache/macbook-kit` (about 150 MB downloaded once per kernel version). At the first login
after setup the kit unmutes the internal microphone, once.

**Fuller speaker sound.** The driver sends the same plain stereo to all four speakers (a tweeter
and a woofer on each side), which sounds thin, harsh and quiet. The kit adds an EQ with a bass
enhancer and a limiter, in `/usr/share/wireplumber/wireplumber.conf.d/60-macbook-kit-fuller-sound.conf`
and `/usr/share/wireplumber/scripts/macbook-kit/fuller-sound.lua`:
- It runs inside the MacBook's own sound output (WirePlumber's in-node filter graph), so no extra
  output appears and the volume keys, the volume display and output switching work as before.
- It is on only while the speakers play: the script watches which port is active and removes the
  EQ when headphones are plugged in.
- The tone: a steep high-pass at 120 Hz (bass the speakers cannot play only rattles them), +4 dB
  of body around 200 Hz, −5 dB around 2.5 kHz where woofers and tweeters overlap, and +1.5 dB of air
  above 7 kHz.
- The bass enhancer: the speakers cannot play notes below about 120 Hz, but the ear hears a low
  note from its overtones alone (the "missing fundamental"). The enhancer takes the 35–120 Hz bass,
  makes its overtones (2 to 5 times the note), and mixes those in at 60–500 Hz, where the speakers
  can play them. A 60 Hz note that was silent before comes back as its overtones. The amount is
  set by the bass level: Subtle (0.35), Normal (0.7, the default), Strong (1.0) or none (0).
- The limiter: with nothing to keep the peaks down, the old EQ had to be 6 dB quieter, and loud
  bass could still distort. A look-ahead limiter now keeps every peak below full scale: at −2 dBFS
  for most material, and at least 0.8 dB below in the hardest cases tested, including the peaks
  that only appear between samples when the sound is resampled to the Mac's 44.1 kHz. So the EQ
  is now about as loud as no EQ
  (pink noise is 0.8 dB quieter). On very loud music with a hard kick drum, the limiter turns
  everything down by about 4 dB at Normal bass (about 5 dB at Strong) for about 60 ms on each kick; on ordinary levels it does nothing.
  If that "breathing" is audible, Subtle bass reduces it.
- `macbook-kit sound strong`, `normal`, `subtle` or `none` sets the bass (and turns the EQ on);
  `macbook-kit sound off` turns the EQ off and keeps it off, and `macbook-kit sound on` turns it
  back on. The Omarchy menu > MacBook > Speaker sound offers Strong, Normal, Subtle and Off, with a
  ✓ on the current one. Changes apply immediately, with a short click. Setup and repair restart
  the sound system once when the EQ is new or changed (sound pauses for a moment).
- `macbook-kit status` reports what the EQ is really doing: on (and with which bass level),
  paused for headphones, or not applied because the MacBook's speaker output is missing.
- It should cost about 1–2% of one processor core while sound plays (estimated, not yet measured
  on the Mac), and adds 5 ms of delay.
- If the EQ cannot load, the sound keeps working without it.
The curve comes from published measurements of this model and calculation, not from listening on
the Mac yet; the conf file explains how to change it.

**Wi-Fi.** The BCM43602 chip needs a board calibration file that no Linux package ships; without it
the Mac only sees weak 2.4 GHz networks. The kit installs the file that
[sloik](https://github.com/sloik/omarchy-macbookpro13-3-t1) verified on a 13,3 (5 GHz at −56 dBm)
in `/usr/lib/firmware/updates/brcm/` (the loader looks there first, and no package uses it), under
the generic and the model-specific name. The file needs a MAC address: the kit uses
`MACBOOK_KIT_WIFI_MAC` if you set it, else the Wi-Fi chip's real one if it reports it, else a
fixed locally administered address derived from this installation. Omarchy's own
`feature_disable=0x82000` Broadcom setting stays as it is.

**Sleep.** On the 15-inch, the default "deep" sleep wakes up with a dead Radeon GPU. The kit
applies the recipe from [nohzafk/omarchy-macbookpro-t1 PR #5](https://github.com/nohzafk/omarchy-macbookpro-t1)
by strawberry-code, verified on a 13,3:
- kernel options `mem_sleep_default=s2idle pcie_port_pm=off`
  (`/etc/limine-entry-tool.d/macbook-kit-sleep.conf`; setup warns if `/etc/default/limine`
  replaces the command line instead of adding to it)
- no D3cold for PCI devices, PCI bridges kept powered (`/usr/lib/udev/rules.d/90-macbook-kit-sleep.rules`).
  This also covers the SSD, which Omarchy's own NVMe sleep fix misses on this model (it writes to
  PCI `01:00.0`, the graphics card here, [omarchy #10826](https://github.com/omacom/omarchy/issues/10826));
  the two don't conflict, so Omarchy's is left alone
- the Thunderbolt driver unloaded around sleep (`/usr/lib/systemd/system-sleep/macbook-kit-thunderbolt`)

Wake needs a key press. s2idle uses more power than deep sleep: a full battery lasts roughly
3.5–5 hours asleep.

**Keyboard at the disk password prompt.** The built-in keyboard is on SPI; its drivers must be in
the boot image. Omarchy already writes this; the kit adds its own copy
(`/etc/mkinitcpio.conf.d/macbook-kit-keyboard.conf`) so it stays even if Omarchy's file changes.

**Option-key boot menu.** The Mac's boot picker lists `\EFI\BOOT\BOOTX64.EFI` as "EFI Boot".
Omarchy's Limine keeps that file current itself (`ENABLE_LIMINE_FALLBACK=yes`); the kit only
checks it is there, and tells you to run `sudo limine-update` if not.

**Touch Bar chip firmware.** The T1 has no built-in firmware: at every power-on the Mac loads it
from `EFI/APPLE/EMBEDDEDOS` on macOS's EFI partition. If that partition is wiped (by installing
Omarchy over the whole disk, or removing macOS carelessly) the Touch Bar, Esc key and camera go
dark. Setup mounts macOS's EFI partition read-only (only on the internal disk Omarchy is on) and
saves the three files, checked against SHA-256 sums, to `/var/lib/macbook-kit/t1-firmware` and
`~/.local/share/macbook-kit/t1-firmware` (the second copy survives rolling the system back to a
snapshot). Both are on the Mac's own disk, so `macbook-kit backup-t1 --to [DIR]` copies them to a
USB stick (the only one plugged in, if no folder is given) and checks the copy;
`macbook-kit restore-t1 [--from DIR]` puts them back. Restoring to Omarchy's own EFI partition,
after macOS's is gone, is untested. Without any
backup, [niconistal/t1-revive](https://github.com/niconistal/t1-revive) can rebuild them from
Apple's servers. The files are unique to each Mac: keep them private.

**Updates.** `~/.config/omarchy/hooks/post-update.d/macbook-kit` runs during every `omarchy update`,
after the system packages and before AUR updates: it re-adds the `IgnorePkg` line if needed,
checks that both drivers were built for every installed kernel (installing missing kernel headers
and retrying once), and tells you if not. `~/.config/omarchy/hooks/post-boot.d/macbook-kit`
checks quietly after login and only notifies on a problem (or once, when everything first works).
The MacBook menu entries are added to `~/.config/omarchy/extensions/omarchy-menu.jsonc` between
`macbook-kit:start` and `macbook-kit:end`, and hide themselves if the kit is gone. Logs go to
`~/.local/state/macbook-kit/logs`.

Before changing anything, setup saves an Omarchy snapshot.

## Known limits

- Touch ID and the ambient light sensor do not work (they would need a different Touch Bar stack,
  [t1bridge](https://github.com/standardagents/t1bridge), which does not support sleep).
- The Touch Bar stays at full brightness.
- Headphones are loud (the codec's headphone gain is fixed at 0 dB); the internal mic is quiet and
  can stop working after headphones are plugged in (davidjo issue #29). Audio can be lost after
  hibernation (the kit does not set up hibernation).
- The speaker EQ is only as good as the curve: it has not been tuned by ear on the Mac yet, and
  the bass enhancer's overtones can sound more like a growl than deep bass on some music. Bass
  and low mids now play up to about 5 dB louder than in 0.2; if the speakers rattle or buzz at
  full volume, choose Subtle bass or Off. Its
  headphone switch relies on the Mac's "Headphone Jack" sensor, which the driver provides; the
  switch itself has not been tried with headphones yet.
- Some owners of this model report rare Radeon freezes ("ring gfx timeout"); there is no fix yet.
- Wi-Fi can occasionally fail to come back after sleep.
- Both drivers are out-of-tree. A new kernel can break them, as Linux 7.3.6 did for the audio driver
  in December 2026. The update check and Omarchy's snapshots are the safety net.
- If Omarchy ships its own T1 Touch Bar package (`apple-ib-drv-dkms`, from PR #298), Status says
  so; the two would compete for the same module name, so keep only one.

## Testing

- `tests/build-in-container.sh` builds both driver packages and compiles both DKMS modules against
  Omarchy's current kernel in an x86_64 Arch container.
- `tests/setup-in-container.sh` rehearses `setup`, `status`, the update check and `uninstall` end
  to end in the same container, with stand-ins for the Omarchy commands, and checks what is left.
- `tests/sound/run.sh` runs PipeWire and WirePlumber in a container with a stand-in for the Mac's
  sound output that records what it would send to the speakers. It plays test tones through it and
  checks the EQ's curve, switching it off and on, the volume control, each bass level, that no
  peak reaches full scale (full-scale sines and squares, clipped noise, and a tone whose peaks fall
  between samples, all with the strongest bass), restarts, the output disappearing and coming back,
  what status reports, and that sound keeps working when the EQ is broken or missing. It cannot test the headphone switch:
  the stand-in output has no headphone jack.

- `tests/mac-text-keys-in-container.sh` checks the Mac line keys extra: what it adds to Omarchy's
  bindings file (run with stand-ins for Hyprland), that it can be added twice and removed cleanly,
  and that it puts the file back if Hyprland refuses it.

On 2026-12-13 the first two passed against `linux-omarchy 7.3.6-17`. That proves they build and install;
only a real Mac can prove the drivers work.

## Credits

Almost everything that makes this Mac work comes from other people. This kit gathers their work,
fixes what had stopped building, packages it for Omarchy and tests it. Thank you to all of them.

**Drivers**
- Touch Bar: [AJ-dev-i60/t1-touchbar](https://github.com/AJ-dev-i60/t1-touchbar) by Armandt
  (MIT), the kernel-7 port of the `apple-ibridge` and `apple-touchbar` drivers by Ronald Tschalär,
  from [roadrunner2/macbook12-spi-driver](https://github.com/roadrunner2/macbook12-spi-driver)
  (GPL-2.0). Two fixes come from the Omarchy team's draft package
  ([omarchy-pkgs PR #298](https://github.com/omacom/omarchy-pkgs/pull/298)).
- Audio: [davidjo/snd_hda_macbookpro](https://github.com/davidjo/snd_hda_macbookpro) by davidjo
  and its contributors (GPL-2.0), with the Linux 7.3.6 fix by Riccardo Setti
  (giskarda) from [PR #238](https://github.com/davidjo/snd_hda_macbookpro/pull/238). The driver is
  compiled from the Linux kernel's own sound sources.

**Recipes for this model**
- [sloik/omarchy-macbookpro13-3-t1](https://github.com/sloik/omarchy-macbookpro13-3-t1): the first
  verified Omarchy setup on a 13,3. The Wi-Fi calibration file, the usbmuxd guard and the overall
  recipe come from there.
- [nohzafk/omarchy-macbookpro-t1](https://github.com/nohzafk/omarchy-macbookpro-t1) and
  strawberry-code ([PR #5](https://github.com/nohzafk/omarchy-macbookpro-t1/pull/5)): the sleep
  settings, and the macOS resize steps in the install guide.
- [niconistal/t1-revive](https://github.com/niconistal/t1-revive): rebuilds the Touch Bar chip's
  firmware if it is ever lost.
- [Dunedan/mbp-2016-linux](https://github.com/Dunedan/mbp-2016-linux): years of hardware notes on
  these Macs.

**Speaker sound**
- simbilim measured this model's four speakers and their crossover
  ([davidjo issue #213](https://github.com/davidjo/snd_hda_macbookpro/issues/213),
  [simbilim/omarchy-macbookpro13-3-t1](https://github.com/simbilim/omarchy-macbookpro13-3-t1)).
  The EQ's cut around 2.5 kHz is based on those measurements.
- gavinmclelland's work on the 14,3
  ([gavinmclelland/omarchy-macbookpro14-3](https://github.com/gavinmclelland/omarchy-macbookpro14-3))
  and the reports in davidjo issues
  [#207](https://github.com/davidjo/snd_hda_macbookpro/issues/207) and
  [#252](https://github.com/davidjo/snd_hda_macbookpro/issues/252) showed what to avoid.
- The approach follows the speaker work of [Asahi Linux](https://asahilinux.org/docs/sw/audio-userspace/)
  and [t2linux](https://wiki.t2linux.org/guides/audio-config/). The EQ runs on
  [PipeWire](https://pipewire.org)'s built-in filters, loaded by
  [WirePlumber](https://gitlab.freedesktop.org/pipewire/wireplumber).
- The bass enhancer uses the long-known "missing fundamental" effect of hearing, the same idea as
  the bass enhancers in audio apps such as [Calf Studio Gear](https://calf-studio-gear.org)'s Bass
  Enhancer (used by EasyEffects). The kit's is built from PipeWire's built-in filters, so nothing
  extra is installed; while designing it, it was measured side by side with Calf's Bass Enhancer and
  the [x42](https://x42-plugins.com) limiter.

**Danish Mac keyboard (extra)**
- The layout is Apple's own: it is read from macOS's Danish keyboard layout on the Mac, and checked
  against the [Unicode CLDR](https://cldr.unicode.org) keyboard data. It builds on the `dk(mac)`
  layout from [xkeyboard-config](https://gitlab.freedesktop.org/xkeyboard-config/xkeyboard-config)
  and is compiled with [libxkbcommon](https://xkbcommon.org).

**Mac line keys (extra)**
- Sends the key the same way as Omarchy's own Command + C and Command + V shortcuts, using
  [Hyprland](https://hypr.land)'s `send_key_state`.

**Omarchy and Arch Linux**
- [Omarchy](https://omarchy.org) by DHH and the Omarchy team, which already handles the keyboard,
  trackpad and much more on this Mac, and [Arch Linux](https://archlinux.org), whose packages and
  DKMS do the building.

**How the kit itself was made**
The kit's own scripts, packaging, tests and these docs were written with
[Claude Code](https://claude.com/claude-code), Anthropic's AI coding tool, directed and tested on
the real Mac by the repository's owner. Where the kit's code differs from the sources above, the
difference is described in this document.
