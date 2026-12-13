#!/bin/bash
# Build both driver packages and their DKMS modules against Omarchy's current kernel headers,
# inside a throwaway x86_64 Arch container. Proves they compile; it cannot prove they work on a Mac.
#
#   tests/build-in-container.sh            (needs docker; on Apple Silicon a Rosetta-enabled VM)
#   DOCKER="docker --context colima-mbpkit" tests/build-in-container.sh
set -euo pipefail
repo=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
DOCKER=${DOCKER:-docker}
$DOCKER build --platform linux/amd64 -t macbook-kit-test "$repo/tests" >/dev/null
$DOCKER run --rm --platform linux/amd64 -v "$repo:/kit:ro" macbook-kit-test bash -euo pipefail -c '
  cp -a /kit /tmp/kit && chown -R builder /tmp/kit
  for p in mbp2016-t1-touchbar-dkms mbp2016-t1-audio-dkms; do
    echo "=== makepkg $p"
    su builder -c "cd /tmp/kit/packages/$p && makepkg -f --noconfirm" >/tmp/$p.log 2>&1 || { tail -30 /tmp/$p.log; exit 1; }
  done
  echo "=== pacman -U (DKMS builds for: $(ls /usr/lib/modules))"
  pacman -U --noconfirm /tmp/kit/packages/*/*.pkg.tar.zst 2>&1 | grep -v "^ *(" | tail -25
  dkms status
  echo "=== results"
  ok=1
  for m in apple-ibridge apple-touchbar snd-hda-codec-cs8409; do
    f=$(find /var/lib/dkms -name "$m.ko*" | head -1)
    if [[ -n $f ]]; then echo "BUILT  $f"; else echo "MISSING $m"; ok=0; fi
  done
  (( ok )) || { tail -40 /var/lib/dkms/macbook-*/*/build/make.log 2>/dev/null; exit 1; }
  modinfo -p "$(find /var/lib/dkms -name "apple-ibridge.ko*" | head -1)" | grep skip_acpi_power
  modinfo "$(find /var/lib/dkms -name "snd-hda-codec-cs8409.ko*" | head -1)" | grep -E "^(vermagic|description)"
'
