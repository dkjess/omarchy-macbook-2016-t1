#!/bin/bash
# DKMS PRE_BUILD for macbook-audio: assemble the patched Cirrus CS8409 codec sources for one kernel.
#
# The MacBook driver (davidjo/snd_hda_macbookpro) replaces the kernel's own snd-hda-codec-cs8409
# module, so it is compiled from that kernel's sound/hda sources plus Apple-specific patches.
# Kernel header packages do not ship sound/hda, so we fetch it from kernel.org, check it against
# kernel.org's published SHA-256 list, and cache only the small sound/hda part per kernel version
# (the ~150 MB download happens once per kernel version, not on every rebuild).
#
#   prepare-kernel-source.sh <kernelver>     (run by dkms in its build directory)

set -euo pipefail

kver=${1:?usage: prepare-kernel-source.sh <kernelver>}
here=$(cd -- "$(dirname -- "$(readlink -f -- "$0")")" && pwd -P)
cd "$here"
cache_root=${MACBOOK_KIT_SRC_CACHE:-/var/cache/macbook-kit/kernel-sound}

say() { printf 'macbook-audio: %s\n' "$*"; }
fail() {
  printf 'macbook-audio: %s\n' "$*" >&2
  printf 'macbook-audio: the speakers will stay silent on kernel %s until this is fixed.\n' "$kver" >&2
  printf 'macbook-audio: open the Omarchy menu > MacBook > Repair (or run: macbook-kit repair).\n' >&2
  exit 1
}

# 7.3.6-17-omarchy -> 7.3.6 ; 7.4.0-1-omarchy -> 7.4 (kernel.org names x.y.0 releases x.y)
base=${kver%%-*}
base=${base%%+*}
[[ $base =~ ^([0-9]+)\.([0-9]+)(\.([0-9]+))?$ ]] || fail "cannot read a kernel version from '$kver'"
major=${BASH_REMATCH[1]} minor=${BASH_REMATCH[2]} patchlvl=${BASH_REMATCH[4]:-0}
if (( patchlvl == 0 )); then tarver="$major.$minor"; else tarver="$major.$minor.$patchlvl"; fi
(( major > 6 || (major == 6 && minor >= 17) )) || fail "kernel $kver is older than 6.17; this package only supports 6.17 and newer"

cache="$cache_root/$tarver"
mkdir -p "$cache_root"
exec 9>"$cache_root/.lock"
flock 9

if [[ ! -f $cache/.complete ]]; then
  url_dir="https://cdn.kernel.org/pub/linux/kernel/v$major.x"
  tarball="linux-$tarver.tar.xz"
  tmp=$(mktemp -d "$cache_root/.download.XXXXXX")
  trap 'rm -rf "$tmp"' EXIT

  say "downloading the Linux $tarver source for the audio driver (about 150 MB, once per kernel version)..."
  curl -fL --retry 3 --connect-timeout 20 -o "$tmp/sha256sums.asc" "$url_dir/sha256sums.asc" ||
    fail "no internet connection (could not reach cdn.kernel.org)"
  curl -fL --retry 3 --connect-timeout 20 --progress-bar -o "$tmp/$tarball" "$url_dir/$tarball" ||
    fail "download of $tarball from cdn.kernel.org failed"

  expected=$(awk -v f="$tarball" '$2 == f { print $1 }' "$tmp/sha256sums.asc")
  [[ $expected =~ ^[0-9a-f]{64}$ ]] || fail "kernel.org's checksum list has no entry for $tarball"
  actual=$(sha256sum "$tmp/$tarball" | cut -d' ' -f1)
  [[ $actual == "$expected" ]] || fail "$tarball does not match kernel.org's published checksum"

  say "unpacking sound/hda..."
  mkdir -p "$tmp/src"
  tar -xJf "$tmp/$tarball" -C "$tmp/src" --strip-components=2 "linux-$tarver/sound/hda"
  [[ -f $tmp/src/hda/codecs/cirrus/cs8409.c ]] || fail "linux-$tarver has no sound/hda/codecs/cirrus/cs8409.c"

  rm -rf "$cache"
  mkdir -p "$cache"
  mv "$tmp/src/hda" "$cache/hda"
  touch "$cache/.complete"
  rm -rf "$tmp"
  trap - EXIT
fi

# Fresh build tree from the cached kernel sources.
rm -rf "$here/build"
mkdir -p "$here/build"
cp -a "$cache/hda" "$here/build/hda"
hda="$here/build/hda"

# Replace the kernel's Makefiles with ones that build only the CS8409 codec module.
cp makefiles/Makefile "$hda/Makefile"
cp makefiles/Makefile_common "$hda/common/Makefile"
cp makefiles/Makefile_codecs "$hda/codecs/Makefile"
cp makefiles/Makefile_cirrus "$hda/codecs/cirrus/Makefile"

# Apple-specific codec setup (from davidjo/snd_hda_macbookpro).
for f in cirrus_apple.h patch_cirrus_boot84.h patch_cirrus_new84.h patch_cirrus_real84.h \
  patch_cirrus_hda_generic_copy.h patch_cirrus_real84_i2c.h; do
  cp "patch_cirrus/$f" "$hda/codecs/cirrus/"
done

( cd "$hda" && patch -p1 --forward --no-backup-if-mismatch <"$here/patch_cs8409.c.diff" ) ||
  fail "the Apple audio patch does not apply to Linux $tarver's cs8409.c (the driver needs an update for this kernel)"
( cd "$hda" && patch -p1 --forward --no-backup-if-mismatch <"$here/patch_cs8409.h.diff" ) ||
  fail "the Apple audio patch does not apply to Linux $tarver's cs8409.h (the driver needs an update for this kernel)"

# Keep only the cached versions that match installed kernels (each is a few MB).
for d in "$cache_root"/*/; do
  v=$(basename "$d")
  keep=0
  for m in /usr/lib/modules/*/; do
    kbase=$(basename "$m"); kbase=${kbase%%-*}; kbase=${kbase%%+*}; [[ $kbase == *.0 ]] && kbase=${kbase%.0}
    [[ $kbase == "$v" ]] && keep=1
  done
  (( keep )) || rm -rf "$d"
done

say "sources ready for kernel $kver"
