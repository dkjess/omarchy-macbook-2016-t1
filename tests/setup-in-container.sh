#!/bin/bash
# Rehearse `macbook-kit setup` (twice), `status`, the update check, the T1 backup copy and
# `uninstall` end to end inside an x86_64 Arch container with Omarchy's real kernel, using small
# stand-ins for the Omarchy commands. Catches script and packaging mistakes; it cannot test the
# Mac hardware itself.
#
#   DOCKER="docker --context colima-mbpkit" tests/setup-in-container.sh
set -euo pipefail
repo=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
DOCKER=${DOCKER:-docker}
$DOCKER build --platform linux/amd64 -t macbook-kit-test "$repo/tests" >/dev/null
$DOCKER run --rm --platform linux/amd64 -v "$repo:/kit:ro" macbook-kit-test bash -uo pipefail -c '
  fail=0
  check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fail=1; fi; }
  echo "=== shellcheck"
  shellcheck -S warning /kit/bin/macbook-kit /kit/install.sh /kit/files/usbmuxd-touchbar-override \
    /kit/files/macbook-kit-thunderbolt.sleep /kit/packages/mbp2016-t1-audio-dkms/prepare-kernel-source.sh && echo "shellcheck clean" || fail=1

  # Stand-ins for Omarchy tools
  for c in omarchy-version omarchy-snapshot omarchy-boot-rebuild omarchy-notification-send; do
    printf "#!/bin/sh\necho \"[stub] $c \$*\" >>/tmp/stub.log\n[ $c = omarchy-version ] && echo 4.6.1\nexit 0\n" >/usr/local/bin/$c; chmod +x /usr/local/bin/$c
  done
  pacman -S --noconfirm --needed snapper usbmuxd wireplumber >/dev/null 2>&1   # wireplumber: as on Omarchy
  pacman -D --asdeps dkms >/dev/null   # as on Omarchy, where dkms arrives as a dependency
  H=/home/builder
  mkdir -p $H/.config/omarchy/extensions /tmp/stick
  printf "{\n  // user comment\n  \"personal\": {\"icon\":\"x\",\"label\":\"Personal\"}\n}\n" >$H/.config/omarchy/extensions/omarchy-menu.jsonc
  chown -R builder $H/.config /tmp/stick
  cp -a /kit /tmp/kit && chown -R builder /tmp/kit
  # A stand-in Touch Bar chip firmware backup (no Apple disk in a container)
  install -d -m700 /var/lib/macbook-kit/t1-firmware
  ( cd /var/lib/macbook-kit/t1-firmware && for f in combined.memboot FDRData version.plist; do echo "fake $f" >$f; done \
    && sha256sum combined.memboot FDRData version.plist >SHA256SUMS )
  K=$(ls /usr/lib/modules | head -1)

  echo "=== setup (first run)"
  su builder -c "MACBOOK_KIT_FORCE=1 bash /tmp/kit/bin/macbook-kit setup" >/tmp/setup1.log 2>&1; rc=$?
  tail -45 /tmp/setup1.log
  check "first setup exits 0" "[ $rc -eq 0 ]"
  echo "=== setup (second run, over an existing install)"
  su builder -c "MACBOOK_KIT_FORCE=1 macbook-kit setup" >/tmp/setup2.log 2>&1; rc=$?
  grep -E "Stopped|✗|!|Done" /tmp/setup2.log
  check "second setup exits 0" "[ $rc -eq 0 ]"

  echo "=== checks"
  dkms status; grep -n -B4 "rror" /home/builder/.local/state/macbook-kit/logs/install.log
  check "three packages installed" "pacman -Q mbp2016-t1-kit mbp2016-t1-touchbar-dkms mbp2016-t1-audio-dkms >/dev/null"
  check "both modules built for $K" "dkms status | grep \"macbook-touchbar/0.3.0, $K, x86_64: installed\" >/dev/null && dkms status | grep \"macbook-audio/.*$K.*installed\" >/dev/null"
  check "dkms kept as explicit" "pacman -Qi dkms | grep -q \"Explicitly installed\""
  check "IgnorePkg protects the kit, in [options]" "awk \"/^\\\\[/{s=\\\$0} /^IgnorePkg = mbp2016-t1-touchbar-dkms/{print s}\" /etc/pacman.conf | grep -qx \"\\\\[options\\\\]\""
  check "IgnorePkg line added once" "[ \$(grep -c \"^IgnorePkg = mbp2016\" /etc/pacman.conf) -eq 1 ]"
  check "Wi-Fi files in firmware/updates" "ls /usr/lib/firmware/updates/brcm/brcmfmac43602-pcie.txt \"/usr/lib/firmware/updates/brcm/brcmfmac43602-pcie.Apple Inc.-MacBookPro13,3.txt\" >/dev/null"
  check "Wi-Fi file has a real MAC" "grep -Eq \"^macaddr=02(:[0-9a-f]{2}){5}\$\" /usr/lib/firmware/updates/brcm/brcmfmac43602-pcie.txt"
  check "sleep + keyboard settings installed" "[ -f /etc/limine-entry-tool.d/macbook-kit-sleep.conf ] && [ -f /etc/mkinitcpio.conf.d/macbook-kit-keyboard.conf ] && [ -f /usr/lib/udev/rules.d/90-macbook-kit-sleep.rules ]"
  check "usbmuxd override drops 8600, keeps iPhones" "! grep -q 8600 /etc/udev/rules.d/39-usbmuxd.rules && grep -q 5ac/12 /etc/udev/rules.d/39-usbmuxd.rules"
  pacman -S --noconfirm usbmuxd >/tmp/usbmuxd.log 2>&1
  check "pacman hook re-runs on usbmuxd upgrade" "grep -q \"Touch Bar chip\" /tmp/usbmuxd.log && ! grep -q unexpected /tmp/usbmuxd.log"
  check "T1 backup copied to home" "cd $H/.local/share/macbook-kit/t1-firmware && sha256sum -c --quiet SHA256SUMS"
  check "menu parses like Omarchy parses it, with icons and a when-guard" "python3 -c \"
import json,re
raw=open(\\\"$H/.config/omarchy/extensions/omarchy-menu.jsonc\\\").read()
s=re.sub(r\\\"(?m)^\\\\s*//[^\\\\n]*(\\\\n|$)\\\",\\\"\\\",raw); s=re.sub(r\\\",(\\\\s*[}\\\\]])\\\",r\\\"\\\\1\\\",s)
d=json.loads(s); assert set(d)>={\\\"personal\\\",\\\"macbook\\\",\\\"macbook.status\\\",\\\"macbook.uninstall\\\"}, d
assert all(d[k][\\\"icon\\\"] for k in d if k.startswith(\\\"macbook\\\")); assert d[\\\"macbook\\\"][\\\"when\\\"]
assert all(d[\\\"macbook.sound.\\\"+b][\\\"checked\\\"] and d[\\\"macbook.sound.\\\"+b][\\\"action\\\"]==\\\"macbook-kit sound \\\"+b for b in (\\\"strong\\\",\\\"normal\\\",\\\"subtle\\\",\\\"off\\\"))
\""
  check "hooks exit quietly when the kit is gone" "env PATH=/nonexistent /bin/bash $H/.config/omarchy/hooks/post-update.d/macbook-kit"
  check "speaker EQ installed where WirePlumber looks" "[ -f /usr/share/wireplumber/wireplumber.conf.d/60-macbook-kit-fuller-sound.conf ] && [ -f /usr/share/wireplumber/scripts/macbook-kit/fuller-sound.lua ]"
  check "setup says when the speaker EQ starts" "grep -q \"speaker EQ starts the next time you log in\" /tmp/setup1.log"
  su builder -c "macbook-kit sound off" >/tmp/sound.log 2>&1; rc=$?
  check "sound command stops cleanly with no sound system running" "[ $rc -ne 0 ] && grep -q \"log out and back in\" /tmp/sound.log"
  su builder -c "macbook-kit sound strong" >/tmp/sound.log 2>&1; rc=$?
  check "bass level stops cleanly with no sound system running" "[ $rc -ne 0 ] && grep -q \"log out and back in\" /tmp/sound.log"
  check "menu check marks run quietly with no sound system running" "su builder -c \"macbook-kit sound current\" >/tmp/cur.log 2>&1 && [ ! -s /tmp/cur.log ]"

  echo "=== T1 backup to a USB stick, restore with no EFI partition"
  su builder -c "macbook-kit backup-t1 --to /tmp/stick" 2>&1 | tail -3
  check "stick copy verifies" "cd /tmp/stick/macbook-t1-firmware-* && sha256sum -c --quiet SHA256SUMS"
  su builder -c "cd /tmp/stick && macbook-kit restore-t1 --from macbook-t1-firmware-* </dev/null" >/tmp/restore.log 2>&1; rc=$?
  check "restore (relative path) with no EFI partition stops cleanly" "[ $rc -ne 0 ] && grep -q \"no EFI partition\" /tmp/restore.log"
  mkdir -p "/run/media/builder/USB DISK" && chown builder "/run/media/builder/USB DISK"
  su builder -c "macbook-kit backup-t1 --to" 2>&1 | tail -2
  check "backup-t1 --to finds the one stick, even with a space in its name" "cd /run/media/builder/USB\\ DISK/macbook-t1-firmware-* && sha256sum -c --quiet SHA256SUMS"
  mkdir -p /run/media/builder/OTHER && chown builder /run/media/builder/OTHER
  su builder -c "macbook-kit backup-t1 --to" >/tmp/two.log 2>&1; rc=$?
  check "backup-t1 --to with two sticks asks for a name" "[ $rc -ne 0 ] && grep -q \"plug in one USB stick\" /tmp/two.log"

  echo "=== status"
  su builder -c "macbook-kit status" 2>&1 | tail -22

  echo "=== update check: a module missing is rebuilt"
  dkms remove macbook-touchbar/0.3.0 -k "$K" >/dev/null 2>&1
  sed -i "/^IgnorePkg = mbp2016/d" /etc/pacman.conf
  su builder -c "$H/.config/omarchy/hooks/post-update.d/macbook-kit" 2>&1 | tail -3
  check "update check rebuilt the Touch Bar module" "dkms status | grep \"macbook-touchbar/0.3.0, $K, x86_64: installed\" >/dev/null"
  check "update check re-added IgnorePkg" "grep -q \"^IgnorePkg = mbp2016\" /etc/pacman.conf"

  check "child menu rows carry the when-guard" "[ \$(grep -c \"\\\"when\\\":\\\"command -v macbook-kit\" $H/.config/omarchy/extensions/omarchy-menu.jsonc) -eq 10 ]"
  echo "=== uninstall"
  su builder -c "macbook-kit uninstall </dev/null" >/tmp/uninstall.log 2>&1; rc=$?
  tail -14 /tmp/uninstall.log
  check "uninstall exits 0" "[ $rc -eq 0 ]"
  check "packages gone" "! pacman -Q mbp2016-t1-kit mbp2016-t1-touchbar-dkms mbp2016-t1-audio-dkms 2>/dev/null"
  check "modules gone" "! dkms status | grep macbook- >/dev/null"
  check "Wi-Fi files gone" "! ls /usr/lib/firmware/updates/brcm/brcmfmac43602-pcie* 2>/dev/null"
  check "IgnorePkg lines gone" "! grep -q macbook-kit /etc/pacman.conf && ! grep -q mbp2016 /etc/pacman.conf"
  check "dkms handed back as a dependency" "pacman -Qi dkms | grep -q \"Installed as a dependency\""
  check "usbmuxd override gone" "[ ! -e /etc/udev/rules.d/39-usbmuxd.rules ]"
  check "speaker EQ gone" "[ ! -e /usr/share/wireplumber/wireplumber.conf.d/60-macbook-kit-fuller-sound.conf ] && [ ! -e /usr/share/wireplumber/scripts/macbook-kit ]"
  check "menu block gone, user entry kept" "! grep -q macbook $H/.config/omarchy/extensions/omarchy-menu.jsonc && grep -q personal $H/.config/omarchy/extensions/omarchy-menu.jsonc"
  check "hooks gone" "[ ! -e $H/.config/omarchy/hooks/post-update.d/macbook-kit ] && [ ! -e $H/.config/omarchy/hooks/post-boot.d/macbook-kit ]"
  check "T1 backup kept" "[ -f /var/lib/macbook-kit/t1-firmware/SHA256SUMS ] && [ -f $H/.local/share/macbook-kit/t1-firmware/SHA256SUMS ]"
  echo "=== stub calls"; sort /tmp/stub.log | uniq -c
  echo; if [ $fail -eq 0 ]; then echo "ALL CHECKS PASSED"; else echo "SOME CHECKS FAILED"; exit 1; fi
'
