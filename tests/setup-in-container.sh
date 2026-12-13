#!/bin/bash
# Rehearse `macbook-kit setup`, `status` and `uninstall` end to end inside an x86_64 Arch container,
# with small stand-ins for the Omarchy commands and a fake "installed kernel". Catches script and
# packaging mistakes; it cannot test the Mac hardware itself.
#
#   DOCKER="docker --context colima-mbpkit" tests/setup-in-container.sh
set -euo pipefail
repo=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
DOCKER=${DOCKER:-docker}
$DOCKER build --platform linux/amd64 -t macbook-kit-test "$repo/tests" >/dev/null
$DOCKER run --rm --platform linux/amd64 -v "$repo:/kit:ro" macbook-kit-test bash -euo pipefail -c '
  pacman -S --noconfirm --needed shellcheck >/dev/null 2>&1 || true
  if command -v shellcheck >/dev/null; then
    echo "=== shellcheck"; shellcheck -S warning /kit/bin/macbook-kit /kit/install.sh /kit/packages/macbook-audio-dkms/prepare-kernel-source.sh && echo "shellcheck clean"
  fi
  # Stand-ins for Omarchy tools and a booted kernel
  k=$(ls /usr/lib/modules | head -1)
  touch /usr/lib/modules/$k/modules.order; echo linux-omarchy > /usr/lib/modules/$k/pkgbase
  for c in omarchy-version omarchy-snapshot omarchy-boot-rebuild omarchy-notification-send; do
    printf "#!/bin/sh\necho \"[stub] $c \$*\" >>/tmp/stub.log\n[ $c = omarchy-version ] && echo 4.6.1\nexit 0\n" >/usr/local/bin/$c; chmod +x /usr/local/bin/$c
  done
  pacman -S --noconfirm --needed snapper >/dev/null 2>&1 || true
  mkdir -p /home/builder/.config/omarchy/extensions
  printf "{\n  // user comment\n  \"personal\": {\"icon\":\"x\",\"label\":\"Personal\"}\n}\n" >/home/builder/.config/omarchy/extensions/omarchy-menu.jsonc
  chown -R builder /home/builder/.config
  cp -a /kit /tmp/kit && chown -R builder /tmp/kit

  echo "=== setup"
  su builder -c "MACBOOK_KIT_FORCE=1 bash /tmp/kit/bin/macbook-kit setup" 2>&1 | tail -40
  echo "=== installed"
  pacman -Q macbook-kit macbook-touchbar-dkms macbook-audio-dkms
  pacman -Qi dkms | grep "Install Reason"
  ls -l /usr/lib/firmware/brcm/brcmfmac43602-pcie*.txt
  grep ^macaddr /usr/lib/firmware/brcm/brcmfmac43602-pcie.txt
  ls /etc/limine-entry-tool.d /etc/mkinitcpio.conf.d /usr/lib/udev/rules.d/ | grep -i macbook
  dkms status
  echo "=== menu file (must parse the way Omarchy parses it)"
  python3 - <<PY
import json,re
raw=open("/home/builder/.config/omarchy/extensions/omarchy-menu.jsonc").read()
s=re.sub(r"(?m)^\s*//[^\n]*(\n|$)","",raw); s=re.sub(r",(\s*[}\]])",r"\1",s)
d=json.loads(s); print(sorted(d.keys()))
PY
  echo "=== hooks"; ls -l /home/builder/.config/omarchy/hooks/*/
  echo "=== stub calls"; cat /tmp/stub.log
  echo "=== status"; su builder -c "macbook-kit status" 2>&1 || true
  echo "=== after-update hook"; su builder -c "/home/builder/.config/omarchy/hooks/post-update.d/macbook-kit" 2>&1 || true
  echo "=== uninstall"
  su builder -c "macbook-kit uninstall </dev/null" 2>&1 | tail -12
  echo "=== leftovers"
  pacman -Q macbook-kit 2>&1 | head -1 || true; ls /usr/lib/firmware/brcm/brcmfmac43602-pcie*.txt 2>&1 | head -2 || true
  grep -c macbook /home/builder/.config/omarchy/extensions/omarchy-menu.jsonc || true
  ls /home/builder/.config/omarchy/hooks/*/ 2>&1 || true
  pacman -Qi dkms | grep "Install Reason"
'
