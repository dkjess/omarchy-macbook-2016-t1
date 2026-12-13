# Step-by-step: Omarchy next to macOS on the 15-inch 2016 MacBook Pro

This keeps macOS on the Mac. That matters: the Touch Bar chip loads its firmware from macOS's
EFI partition every time the Mac powers on. Installing Omarchy *next to* macOS leaves that
partition alone. (The kit also saves a backup of that firmware, for the day you remove macOS.)

You need: a USB stick of 8 GB or more, a USB-C to USB-A adapter if your stick is USB-A, an hour,
and ideally a USB keyboard as a spare (not usually needed).

## 1. In macOS: make room

1. Back up anything important on the Mac.
2. Open **Disk Utility**, choose **View › Show All Devices**, select the main disk (the top-level
   item, not "Macintosh HD"), click **Partition**, press **+**, and choose **Add Partition**
   (not "Add Volume").
3. Give the new partition at least **64 GB**, name it anything, format **MS-DOS (FAT)**, click **Apply**.
4. Still in Disk Utility, select the new partition and click **−** (minus) to delete it again.
   This leaves the space **free** (unallocated), which is what Omarchy's installer looks for.
   Do not leave a formatted partition there: the installer only uses free space.

If you already made a partition for Omarchy, delete that partition (−) so its space is free.

## 2. Make the Omarchy USB stick

On any computer, download the Omarchy ISO from [omarchy.org](https://omarchy.org) and write it to
the USB stick with [balenaEtcher](https://etcher.balena.io).

## 3. Install Omarchy

1. Plug in the stick, shut the Mac down, then power on while holding **Option (⌥)**.
2. Pick the yellow **EFI Boot** entry.
3. Skip the "Disable Secure Boot" step in Omarchy's Mac manual: your Mac doesn't have it
   (that's for 2018 and newer Macs).
4. In the installer, choose **Install in free space** (not the whole disk).
5. Set your disk password, user name and password, and let it finish. No Wi-Fi is needed.

The Touch Bar stays black until the kit is installed, so there is no Esc key yet. You won't need it.

## 4. First start

1. Power on. The Mac should start Omarchy by itself (the installer makes it the default).
   If it starts macOS instead, stop there and ask for help: the fix is one command in macOS.
   (Once the kit is installed, Omarchy also appears as **EFI Boot** when you hold **Option** at power-on.)
2. Type your disk password. The built-in keyboard works here.
3. Connect to Wi-Fi from the top bar. Before the kit, Wi-Fi is slow and only sees 2.4 GHz
   networks; if yours doesn't show up, use a USB-C network adapter or a phone hotspot.
4. Open the Omarchy menu (**Super + Space**; Super is the Command ⌘ key), choose **Update › Omarchy**, and let it finish.
   If it offers to restart, you can say no.

## 5. Install the kit

Open a terminal (**Super + Enter**), paste this line, and press Enter:

```bash
curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016/main/install.sh | bash
```

Type your password when asked. It takes about five minutes. When it says **Done**:

**Shut down (not Restart), wait 10 seconds, press the power button.**

## 6. Check

After you log in, a notification tells you whether everything works. You can also open the
Omarchy menu › **MacBook › Status** at any time.

## Choosing macOS or Omarchy at power-on

Hold **Option** while powering on: **Macintosh HD** is macOS, **EFI Boot** is Omarchy.
In that list, holding **Control** while you click an entry should make it the default.

## If something goes wrong

- **The Mac hangs while starting** after installing the kit: power off (hold the power button),
  power on, and at the Omarchy boot menu choose a **Snapshot** from before the kit was installed.
- **Touch Bar black, sound missing**: Omarchy menu › MacBook › **Repair**, then shut down fully
  and power on.
- **After an Omarchy update something stopped working**: the update window says so. Start the
  snapshot from before the update (boot menu › Snapshots), and try Repair later.
