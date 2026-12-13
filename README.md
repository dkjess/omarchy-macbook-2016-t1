# MacBook kit for Omarchy: 15-inch 2016 MacBook Pro with Touch Bar

One command that makes the hardware of a **15-inch Late 2016 MacBook Pro with Touch Bar**
(model `MacBookPro13,3`, Apple T1 chip) work properly on [Omarchy](https://omarchy.org):

| | Plain Omarchy | With the kit |
|---|---|---|
| Touch Bar | black: no Esc, no F-keys | Esc, brightness, keyboard light, volume, media; hold **Fn** for F1–F12 |
| FaceTime camera | not found | working (it sits behind the Touch Bar chip) |
| Speakers, headphones, microphone | silent | working, with fuller sound from the speakers |
| Wi-Fi | weak, 2.4 GHz only | fast 5 GHz |
| Closing the lid | can crash the graphics on wake | sleeps, wakes with a key press |
| After Omarchy updates | n/a | drivers rebuilt and checked automatically |

Keyboard, trackpad, keyboard backlight, screen and Bluetooth already work in Omarchy.

> **Status:** the drivers are tested to build against Omarchy 4.6.1's kernel (7.3.6), and the
> whole install and uninstall is rehearsed in a test machine. It has not yet run on a real Mac:
> the first real install is the real test.

## Install

**New to this?** Follow [the step-by-step guide](docs/INSTALL-GUIDE.md). It covers getting
Omarchy onto the Mac next to macOS, too.

With Omarchy installed and updated (Omarchy menu › Update › Omarchy), open a terminal and paste:

```bash
curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016-t1/main/install.sh | bash
```

It prints `Downloading the MacBook kit...`, explains each step, asks for your password, and takes
about five minutes. (If all you see is one line starting with `curl:`, the download failed:
check the internet connection and try again.) When it says **Done**:
**shut down (not Restart), wait 20 seconds, and press the power button**.

## Afterwards

The Omarchy menu gets a **MacBook** section:

- **Status**: a plain-English check of every fix
- **Repair**: rebuild the drivers and re-apply the fixes
- **Update**: get the newest version of the kit
- **Uninstall**: remove the kit and undo its changes

After every Omarchy update the kit checks that the Touch Bar and audio drivers were rebuilt for
the new kernel, and tells you if not. Omarchy also saves a snapshot before each update. To go
back to one, see [If something goes wrong](docs/INSTALL-GUIDE.md#if-something-goes-wrong).

## Before you ever remove macOS

The Touch Bar chip loads its software from macOS's small EFI partition every time the Mac
powers on. Erase that partition and the Touch Bar, Esc key and camera go dark. The kit saves a
copy of those files, but the copy is on the same disk, so also put one on a USB stick. Plug in
a stick (the Omarchy installer stick works once you've erased it; see the guide) and run:

```bash
macbook-kit backup-t1 --to
```

See [the guide](docs/INSTALL-GUIDE.md#removing-macos-later) for how to remove macOS safely.

## Good to know

- **Sleep**: closing the lid puts the Mac to sleep; press a key to wake it. Sleep uses more
  battery than on macOS (a full charge lasts roughly 3.5–5 hours asleep).
- **Fuller speaker sound**: the kit makes the speakers less harsh and warmer, and adds bass you can
  hear: the speakers cannot play deep bass, so it plays the bass notes' overtones and your ear fills
  in the rest. A limiter keeps loud music from clipping. It never applies to headphones. Choose
  Strong, Normal or Subtle bass, or Off, in the Omarchy menu > MacBook > Speaker sound (or
  `macbook-kit sound strong`, `normal`, `subtle`, `off`).
- **Headphones are loud**: start with the volume low. The internal microphone is quiet by design.
- **Touch Bar brightness** is fixed; the bar does not dim on its own.
- **Not supported**: Touch ID, and the automatic screen brightness sensor.
- **Battery life** is under 4 hours of use. That is Linux on this hardware, not the kit.
- **External displays** through USB-C are wired to the AMD graphics, which the kit leaves on.
  Not yet tested together with the kit's sleep settings. A few owners report rare graphics
  freezes that need a restart.

## Extra: a Danish Mac keyboard

Optional, and separate from the kit. It makes a Danish keyboard type exactly as macOS's Danish
layout does: every key with Shift, Option and Shift + Option (@ is Option + ', [ ] are Option +
8 9, | is Option + i, $ is the key left of 1). Use the **Right** Option key: Left Option stays
Alt for Omarchy's shortcuts.

```bash
curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016-t1/main/extras/danish-mac-keyboard/install.sh | bash
```

To undo it:

```bash
curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016-t1/main/extras/danish-mac-keyboard/install.sh | bash -s -- --remove
```

The layout was read from
macOS itself (`extras/danish-mac-keyboard/read-macos-layout.swift`) and is checked key by key.

## Extra: Mac line keys

Optional, and separate from the kit. **Command + Left** and **Command + Right** go to the start
and end of the line, as on a Mac. Omarchy normally uses those two keys to move between windows side
by side; that moves to **Command + Control + Left** and **Right**. (Those keys used to switch
tabs in a window group; that still works with Command + Alt + Tab.)

```bash
curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016-t1/main/extras/mac-text-keys/install.sh | bash
```

To undo it:

```bash
curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016-t1/main/extras/mac-text-keys/install.sh | bash -s -- --remove
```

## What it changes

See [How it works](docs/HOW-IT-WORKS.md): every file and every setting.

## Who made it

This kit is mostly other people's work. The Touch Bar driver comes from AJ-dev-i60, Ronald
Tschalär and roadrunner2; the audio driver from davidjo and giskarda. The Wi-Fi file, sleep fixes
and setup recipe come from sloik, nohzafk and strawberry-code, and the speaker measurements from
simbilim. The kit gathers their work, packages it for Omarchy and tests it on this one Mac. The full
list, with links, is in [Credits](docs/HOW-IT-WORKS.md#credits).

The kit's own scripts and docs were written with [Claude Code](https://claude.com/claude-code),
Anthropic's AI coding tool.

## Licence

The kit is MIT. The two drivers it builds are GPL-2.0 and keep their own licence files.
