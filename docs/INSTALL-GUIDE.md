# Step-by-step: Omarchy next to macOS on the 15-inch 2016 MacBook Pro

This keeps macOS on the Mac. That matters: the Touch Bar chip loads its software from macOS's
small EFI partition every time the Mac powers on. Installing Omarchy *next to* macOS leaves that
partition alone.

You need: a USB stick of 8 GB or more (and a USB-C adapter if the stick is USB-A), about two
hours, and ideally a USB keyboard as a spare (not usually needed).

**Ignore the "Mac" pages of Omarchy's own manual for this Mac.** They say an Intel Mac must be
wiped and that you must turn off Secure Boot. This guide replaces them: your Mac has no
Secure Boot setting, and wiping it would also erase the Touch Bar chip's software.

## 1. In macOS: make free space

The Omarchy installer needs **free (unallocated) space** on the disk. Disk Utility's partition
chart does not reliably leave free space, so this uses the Terminal (Applications › Utilities).
You type each line, press Enter, and type your Mac password when asked (it shows nothing as you type).

1. Back up anything important on the Mac (Time Machine or copies elsewhere).
2. Delete large files you have backed up and empty the Trash. macOS needs to keep its current use
   plus about 30 GB; Omarchy needs at least 64 GB. To see how much macOS uses, run
   `diskutil apfs list` and read **Capacity In Use By Volumes**.
3. Remove Time Machine's local snapshots (they stop the disk from shrinking):
   ```bash
   sudo tmutil deletelocalsnapshots /
   ```
4. Find macOS's container. Run:
   ```bash
   diskutil list
   ```
   Under `/dev/disk0 (internal)` you'll see a small `EFI` partition (about 314 MB, `disk0s1`) and a
   large `Apple_APFS Container` (usually `disk0s2`). Note the APFS one's name.

   **If you already made a partition for Omarchy** in Disk Utility, there is a third line
   (`disk0s3`). Remove it first, because the installer needs *free space*, not a partition. This
   erases whatever is on that partition, so check its size is the one you made. If its type is
   `Apple_APFS` (the line says `Container disk2` or similar), run, with that container's name:
   ```bash
   sudo diskutil apfs deleteContainer disk2
   ```
   Otherwise run:
   ```bash
   sudo diskutil eraseVolume "Free Space" dummy disk0s3
   ```
   Never run these on `disk0s1` or `disk0s2`. Then continue with step 5, which shrinks macOS
   so that its freed space joins this space.
5. **Plug in the charger.** Shrink the container, giving macOS what it uses now plus about 30 GB.
   For example, if macOS uses 80 GB (`caffeinate -i` keeps the Mac awake meanwhile):
   ```bash
   caffeinate -i sudo diskutil apfs resizeContainer disk0s2 110g
   ```
   **This takes about 20 minutes. Don't close the lid or the Terminal while it runs.** The "in
   use" figure may jump up during the resize; that is normal. If it complains about snapshots,
   run step 3 again and retry.
6. Check: run `diskutil list` again. You should now see a `(free space)` line of at least 64 GB,
   and `disk0s1 EFI` must still be there, about 314 MB. **Never delete or format that EFI partition.**

## 2. Make the Omarchy USB stick

On any computer, download the Omarchy ISO from [omarchy.org](https://omarchy.org) and write it to
the USB stick with [balenaEtcher](https://etcher.balena.io).

## 3. Install Omarchy

1. Plug in the stick, shut the Mac down, then power on while holding **Option (⌥)**.
2. Pick the yellow **EFI Boot** entry (the USB stick).
3. Go through the installer. When asked for the disk, choose the Mac's internal SSD
   (`APPLE SSD`), not the USB stick.
4. Choose **Free space install (alongside existing data)**.
   **If that option is not offered, stop: power off and do not continue.** Every other choice
   erases macOS and the Touch Bar chip's software. Go back to step 1 and check the free space.
5. The confirmation screen should say it installs into the free space you made (about the size
   you freed) and creates a **new** EFI partition there. If it mentions erasing the disk, or lists
   the existing ~314 MB EFI partition as formatted, used as `/boot` or changed in any way, power off.
6. Set your disk password, user name and password, and let it finish. No Wi-Fi is needed.

The Touch Bar stays black until the kit is installed, so there is no Esc key yet. You won't need it.

## 4. First start

1. Power on. The Mac should start Omarchy by itself. If macOS starts instead: shut down, power on
   holding **Option**, and pick **EFI Boot** (the Omarchy entry on the internal disk; unplug the
   USB stick first so you don't pick that one).
2. Type your disk password. The built-in keyboard works here.
3. Connect to Wi-Fi from the top bar. Before the kit, Wi-Fi is slow and only sees 2.4 GHz
   networks; if yours doesn't show up, use a USB-C network adapter or a phone hotspot.
4. Open the Omarchy menu (**Super + Space**; Super is the Command ⌘ key), choose
   **Update › Omarchy**, and let it finish. If it offers to restart, you can say no.

## 5. Install the kit

Open a terminal (**Super + Enter**), paste this line, and press Enter:

```bash
curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016-t1/main/install.sh | bash
```

It prints `Downloading the MacBook kit...` and then explains each step. Type your password when
asked. It takes about five minutes. (If all you see is a line starting with `curl:`, the download
failed: check the internet connection and run the line again.)

- If it ends with **Done**: shut down (not Restart), **wait 20 seconds**, press the power button.
- If it ends with **Stopped**: don't restart. Fix what the message says (usually the internet
  connection), then do what it says next (on a first install: paste the same line again).
- If it ends with **Finished with problems**: don't restart; run `macbook-kit repair`.

It also suggests copying the Touch Bar chip's software to a USB stick. Do that now. You can use
the Omarchy installer stick, but only after you've erased it, because as it is it can't be
written to. Wait until Omarchy has started and the kit said **Done**, then:

1. Restart into macOS (hold **Option** at the start, pick **Macintosh HD**).
2. Open **Disk Utility**, choose **View › Show All Devices**, and select the USB stick's
   top line (the device, not the volume under it). Check the size, so you're sure it's the stick.
3. Click **Erase**. Name: `T1BACKUP`, Format: **ExFAT**, Scheme: **Master Boot Record**.
4. Restart into Omarchy (hold **Option**, pick **EFI Boot**).

Plug the stick in and run `macbook-kit backup-t1 --to`. If several drives are plugged in, it asks you to name one; put the
name in quotes, for example `macbook-kit backup-t1 --to "/run/media/$USER/USB DISK"`
(`ls /run/media/$USER` lists the names).

Keep that stick for this backup only. If you ever erase it for something else, the copy is gone.
It's a good idea to also copy the `macbook-t1-firmware-…` folder to another computer or your
cloud storage. If you need the Omarchy installer again later, download it again and put it on a
different stick.

## 6. Check

After you log in, a notification tells you whether everything works. You can also open the
Omarchy menu › **MacBook › Status** at any time.

## Choosing macOS or Omarchy at power-on

Hold **Option** while powering on: **Macintosh HD** is macOS, **EFI Boot** is Omarchy. Holding
**Control** while you click an entry should make it the default.

## If something goes wrong

- **To go back to how things were** (after the kit or an update): press the power button and
  right away keep tapping the space bar (about twice a second) until a menu titled **Omarchy
  Bootloader** appears. If the Omarchy logo and password box appear instead, you were too late:
  hold the power button until the Mac switches off, and try again. Open **Snapshots** and pick
  the one from before the change. After you log in, click the restore notification (or run
  `omarchy snapshot restore` in a terminal) so it sticks; otherwise the next start is back to
  the broken state.
- **Touch Bar black, sound missing**: Omarchy menu › MacBook › **Repair**, then shut down fully,
  wait 20 seconds, and power on.
- **After an Omarchy update something stopped working**: the update window says so. Try Repair
  first; if that fails, go back to the snapshot from before the update (above).

## Removing macOS later

You may want the space back one day. The kit doesn't do this for you; whoever does it (you, or
someone helping) must follow these rules:

1. Make sure the Touch Bar chip's software is on a USB stick (`macbook-kit backup-t1 --to`).
2. Delete **only the macOS APFS container**. Keep the small **EFI** partition (`disk0s1`, about
   314 MB): it holds the Touch Bar chip's software.
3. Never reinstall Omarchy over the whole disk unless you have that USB copy. If you ever do, the
   Touch Bar and Esc key go dark. Reinstall the kit (step 5), then plug in the stick and run
   `macbook-kit restore-t1 --from "/run/media/$USER/STICK NAME/macbook-t1-firmware-DATE"`.
   This should bring them back but is untested on this Mac; if it doesn't,
   [t1-revive](https://github.com/niconistal/t1-revive) can rebuild the files from Apple's servers.

Note: the freed macOS space sits *before* Omarchy's partitions, so Omarchy can't simply grow
into it; you'd use it as a separate drive.
