#!/bin/bash
# One-line installer for the MacBook kit (15-inch 2016 MacBook Pro with Touch Bar, on Omarchy):
#
#   curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016-t1/main/install.sh | bash
#
# Downloads the kit and runs `macbook-kit setup`, which explains each step and asks for your password.
set -euo pipefail
repo=${MACBOOK_KIT_REPO:-https://github.com/dkjess/omarchy-macbook-2016-t1}
ref=${MACBOOK_KIT_REF:-main}
if (( EUID == 0 )); then echo "Run this as yourself, not with sudo."; exit 1; fi
command -v git >/dev/null || { echo "git is missing. Run the Omarchy update first (menu > Update > Omarchy)."; exit 1; }
tmp=$(mktemp -d)
echo "Downloading the MacBook kit..."
git clone --depth 1 --branch "$ref" -q "$repo" "$tmp/kit"
# Read from the terminal, not the pipe this script arrived through (when there is one).
if ( : </dev/tty ) 2>/dev/null; then exec bash "$tmp/kit/bin/macbook-kit" setup </dev/tty; fi
exec bash "$tmp/kit/bin/macbook-kit" setup </dev/null
