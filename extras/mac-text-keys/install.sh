#!/bin/bash
# Command + Left and Command + Right go to the start and end of the line, as on a Mac.
# Omarchy uses those two keys to move between windows side by side; that moves to
# Command + Control + Left and Right (which Omarchy also used for windows grouped as tabs:
# those still switch with Command + Alt + Tab).
#
#   curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016-t1/main/extras/mac-text-keys/install.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016-t1/main/extras/mac-text-keys/install.sh | bash -s -- --remove

set -euo pipefail

CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}
BINDINGS=$CONFIG/hypr/bindings.lua
BEGIN='-- Mac text keys: begin (added by mac-text-keys; run it with --remove to undo)'
END='-- Mac text keys: end'

say() { printf '  %s\n' "$*"; }
stop() { printf '\nStopped: %s\n' "$*" >&2; exit 1; }

# The lines we add. Same key-press method as Omarchy's own Command + C and V: the key goes to the
# focused window with exactly the modifiers named (none here), pressed, then released 50 ms later.
block() {
  cat <<EOF
$BEGIN
do
  local function press(key)
    return function()
      hl.dispatch(hl.dsp.send_key_state({ mods = "", key = key, state = "down" }))
      hl.timer(function()
        hl.dispatch(hl.dsp.send_key_state({ mods = "", key = key, state = "up" }))
      end, { timeout = 50, type = "oneshot" })
    end
  end
  o.rebind("SUPER + LEFT", "Go to start of line", press("Home"))
  o.rebind("SUPER + RIGHT", "Go to end of line", press("End"))
  o.rebind("SUPER + CTRL + LEFT", "Focus on left window", hl.dsp.focus({ direction = "l" }))
  o.rebind("SUPER + CTRL + RIGHT", "Focus on right window", hl.dsp.focus({ direction = "r" }))
end
$END
EOF
}

# Take out our lines. A blank line is held back one line, so the one we add before our block goes with it.
remove_lines() {
  [[ -f $BINDINGS ]] || return 0
  # Without its end line, everything after the begin line would go: leave the file alone instead.
  if grep -qxF -- "$BEGIN" "$BINDINGS" && ! grep -qxF -- "$END" "$BINDINGS"; then
    stop "the Mac text keys lines in $BINDINGS have lost their last line ($END); nothing was changed. Remove the lines from '$BEGIN' by hand"
  fi
  local tmp; tmp=$(mktemp)
  awk -v begin="$BEGIN" -v end="$END" '
    function flush() { if (blank) { print ""; blank = 0 } }
    inside { if ($0 == end) inside = 0; next }
    $0 == begin { blank = 0; inside = 1; next }
    $0 == "" { flush(); blank = 1; next }
    { flush(); print }
    END { flush() }
  ' "$BINDINGS" >"$tmp"
  cat "$tmp" >"$BINDINGS" && rm -f "$tmp"
}

running() { command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1; }
reload() { running && hyprctl reload >/dev/null 2>&1 || true; }

if [[ ${1:-} == --remove ]]; then
  remove_lines
  reload
  say "Removed: Command + Left and Right move between windows again, as in plain Omarchy."
  exit 0
fi

[[ -f $BINDINGS ]] || stop "$BINDINGS is missing; this is made for Omarchy (with its Lua settings files)"

backup=$(mktemp); trap 'rm -f "$backup"' EXIT
cp "$BINDINGS" "$backup"
remove_lines
printf '\n%s\n' "$(block)" >>"$BINDINGS"

# Check Hyprland took it. If not, put the file back as it was: a broken bindings file would leave
# every one of your own shortcuts out.
if running; then
  hyprctl reload >/dev/null 2>&1 || true
  sleep 1
  if ! grep -q $'^\tdescription: Go to start of line$' <<<"$(hyprctl binds 2>/dev/null)"; then
    cat "$backup" >"$BINDINGS"
    reload
    stop "Hyprland did not take the new keys, so nothing was changed (details: hyprctl configerrors)"
  fi
fi

cat <<'EOF'
  Done: Command + Left and Command + Right now go to the start and end of the line.
  To move between windows side by side, use Command + Control + Left and Right.
  (Tabs in a window group, which those keys used to switch, still switch with Command + Alt + Tab.)
  To undo it, paste this line:
    curl -fsSL https://raw.githubusercontent.com/dkjess/omarchy-macbook-2016-t1/main/extras/mac-text-keys/install.sh | bash -s -- --remove
EOF
