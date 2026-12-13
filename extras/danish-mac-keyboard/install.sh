#!/bin/bash
# Make the keyboard type exactly like a Danish Mac keyboard on macOS: every key with Shift, Option
# and Shift + Option (@ on Option + ', $ on the key left of 1, [ ] { } | \ on Option + 8 9 7 i ...).
# Option is the Right Option key: Left Option stays Alt, which Omarchy's shortcuts use.
#
#   curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016-t1/main/extras/danish-mac-keyboard/install.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016-t1/main/extras/danish-mac-keyboard/install.sh | bash -s -- --remove

set -euo pipefail

BASE=${DKMAC_BASE:-https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016-t1/main/extras/danish-mac-keyboard}
CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}
SYMBOLS=$CONFIG/xkb/symbols/dkmac
INPUT=$CONFIG/hypr/input.lua
MARKER='-- Danish Mac keyboard: added by danish-mac-keyboard (run it with --remove to undo)'
LINE='hl.config({ input = { kb_layout = "dkmac" } })'

say() { printf '  %s\n' "$*"; }
stop() { printf '\nStopped: %s\n' "$*" >&2; exit 1; }

# Take out our lines, including the single-key version from before this script existed.
remove_lines() {
  [[ -f $INPUT ]] || return 0
  local tmp; tmp=$(mktemp)
  # A blank line is held back one line, so the one we add before our comment goes with it.
  awk -v marker="$MARKER" -v old='-- Danish Mac keyboard: @ on Right Option + apostrophe' '
    function flush() { if (blank) { print ""; blank = 0 } }
    skip { skip = 0; if ($0 ~ /^hl\.config\(\{ input = \{ kb_layout = "dkmac" \} \}\)$/) next }
    $0 == marker || $0 == old { blank = 0; skip = 1; next }
    $0 == "" { flush(); blank = 1; next }
    { flush(); print }
    END { flush() }
  ' "$INPUT" >"$tmp"
  cat "$tmp" >"$INPUT" && rm -f "$tmp"
}

reload() { command -v hyprctl >/dev/null 2>&1 && hyprctl reload >/dev/null 2>&1 || true; }

if [[ ${1:-} == --remove ]]; then
  remove_lines
  rm -f "$SYMBOLS"
  reload
  say "Removed: the keyboard is back to Omarchy's Danish layout."
  exit 0
fi

[[ -f $INPUT ]] || stop "$INPUT is missing; this is made for Omarchy"

# Only switch a Danish keyboard: anything else would change more than you expect.
# Omarchy's own choice wins over the console's; either file may be missing.
layout_of() { [[ -r $1 ]] && sed -n 's/^XKBLAYOUT=//p' "$1" | tr -d '"' || true; }
layout=$(layout_of "$CONFIG/omarchy/keyboard-layouts")
[[ -n $layout ]] || layout=$(layout_of /etc/vconsole.conf)
[[ ${layout%%,*} == dk ]] || stop "your keyboard layout is '${layout:-unknown}', not Danish (dk); nothing was changed"

tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
curl -fsSL "$BASE/dkmac" -o "$tmp/dkmac" || stop "could not download the layout from $BASE"
grep -q 'xkb_symbols "basic"' "$tmp/dkmac" || stop "the downloaded layout looks wrong; nothing was changed"

install -d "$(dirname "$SYMBOLS")"
install -m644 "$tmp/dkmac" "$SYMBOLS"
# Check it compiles before telling Hyprland to use it: a broken layout would leave a US keyboard.
if command -v xkbcli >/dev/null 2>&1 && ! xkbcli compile-keymap --layout dkmac >/dev/null 2>"$tmp/err"; then
  rm -f "$SYMBOLS"
  stop "the layout did not compile ($(head -1 "$tmp/err")); nothing was changed"
fi

remove_lines
printf '\n%s\n%s\n' "$MARKER" "$LINE" >>"$INPUT"
reload

cat <<'EOF'
  Done: the keyboard now types like a Danish Mac keyboard on macOS.
  Hold Right Option for the Option characters: @ is Right Option + ' (the key left of Return),
  [ ] are Right Option + 8 9, { } add Shift, | is Right Option + i, \ is Right Option + Shift + 7.
  Left Option stays Alt for Omarchy's shortcuts.
  To undo it, paste this line:
    curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016-t1/main/extras/danish-mac-keyboard/install.sh | bash -s -- --remove
EOF
