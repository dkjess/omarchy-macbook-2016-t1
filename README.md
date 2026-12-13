# MacBook kit for Omarchy: 15-inch 2016 MacBook Pro with Touch Bar

One command that makes the hardware of a **15-inch Late 2016 MacBook Pro with Touch Bar**
(model `MacBookPro13,3`, Apple T1 chip) work properly on [Omarchy](https://omarchy.org):

| | Plain Omarchy | With the kit |
|---|---|---|
| Touch Bar | black: no Esc, no F-keys | Esc, brightness, keyboard light, volume, media; hold **Fn** for F1–F12 |
| Speakers, headphones, microphone | silent | working |
| Wi-Fi | weak, 2.4 GHz only | fast 5 GHz |
| Closing the lid | can crash the graphics on wake | sleeps, wakes with a key press |
| After Omarchy updates | n/a | drivers rebuilt and checked automatically |

Keyboard, trackpad, keyboard backlight, screen, camera and Bluetooth already work in Omarchy;
the kit makes sure they stay that way.

## Install

**New to this?** Follow [the step-by-step guide](docs/INSTALL-GUIDE.md): it covers getting Omarchy
onto the Mac next to macOS, too.

With Omarchy installed and updated (Omarchy menu › Update › Omarchy), open a terminal and paste:

```bash
curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016/main/install.sh | bash
```

It explains each step, asks for your password, and takes about five minutes. When it says so,
**shut down (not Restart), wait 10 seconds, and press the power button**.

## Afterwards

The Omarchy menu gets a **MacBook** section:

- **Status**: a plain-English check of every fix
- **Repair**: rebuild the drivers and re-apply the fixes
- **Update**: get the newest version of the kit
- **Uninstall**: remove the kit and undo its changes

After every Omarchy update the kit checks that the Touch Bar and audio drivers were rebuilt for
the new kernel, and tells you if not. Omarchy also keeps a snapshot from before each update,
which you can start from the boot menu (Snapshots) if anything goes wrong.

## Good to know

- **Sleep**: closing the lid on battery puts the Mac to sleep; press a key to wake it. Sleep uses
  more battery than on macOS (a full charge lasts roughly 4–5 hours asleep).
- **Headphones are loud**: start with the volume low. The internal microphone is quiet by design.
- **Touch Bar brightness** is fixed; the bar does not dim on its own.
- **Not supported**: Touch ID, and the automatic screen brightness sensor.
- **Battery life** is under 4 hours of use. That is Linux on this hardware, not the kit.
- **Graphics**: the AMD graphics card drives the screen so the USB-C ports can drive external
  displays. A few owners report rare graphics freezes that need a restart.

## What it changes

See [How it works](docs/HOW-IT-WORKS.md): every file, every setting, and the people whose work
this is built on.

## Licence

The kit is MIT. The two drivers it builds are GPL-2.0 and keep their own licence files.
