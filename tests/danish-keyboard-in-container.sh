#!/bin/bash
# Tests extras/danish-mac-keyboard/install.sh. Run: docker run --rm -v "$PWD/extras/danish-mac-keyboard:/w:ro" -v "$PWD/tests/fixtures:/fixtures:ro" -v "$PWD/tests:/t:ro" IMAGE bash /t/danish-keyboard-in-container.sh
# (the fixture is Omarchy's stock ~/.config/hypr/input.lua). Root in a throwaway container.
set -u
pacman -Sy --noconfirm --needed xkeyboard-config libxkbcommon lua shellcheck >/dev/null 2>&1
fails=0; pass() { echo "PASS $*"; }; fail() { echo "FAIL $*"; fails=$((fails+1)); }
shellcheck /w/install.sh && pass "shellcheck" || fail "shellcheck"
export HOME=/tmp/h; rm -rf $HOME; mkdir -p $HOME/.config/hypr
cp /fixtures/omarchy-input.lua $HOME/.config/hypr/input.lua
# the input.lua the user may already have: stock plus the earlier single-key paste
printf 'XKBLAYOUT=dk\n' >/etc/vconsole.conf
export DKMAC_BASE=file:///w
run() { bash /w/install.sh "$@" >/tmp/out 2>&1; }
run && pass "fresh install" || { fail "fresh install"; cat /tmp/out; }
n=$(grep -c 'kb_layout = "dkmac"' $HOME/.config/hypr/input.lua); [[ $n == 1 ]] && pass "one dkmac line" || fail "dkmac lines: $n"
cmp -s /w/dkmac $HOME/.config/xkb/symbols/dkmac && pass "layout installed" || fail "layout not installed"
xkbcli compile-keymap --layout dkmac >/dev/null 2>&1 && pass "installed layout compiles from ~/.config/xkb" || fail "compile"
luac -p $HOME/.config/hypr/input.lua && pass "input.lua parses as Lua" || fail "lua parse"
cp $HOME/.config/hypr/input.lua /tmp/after1
run && cmp -s /tmp/after1 $HOME/.config/hypr/input.lua && pass "second install changes nothing" || { fail "second install differs"; diff /tmp/after1 $HOME/.config/hypr/input.lua; }
run --remove && cmp -s /fixtures/omarchy-input.lua $HOME/.config/hypr/input.lua && [[ ! -e $HOME/.config/xkb/symbols/dkmac ]] && pass "remove restores input.lua exactly" || { fail "remove"; diff /fixtures/omarchy-input.lua $HOME/.config/hypr/input.lua; }
# earlier single-key paste present -> replaced, not duplicated
cp /fixtures/omarchy-input.lua $HOME/.config/hypr/input.lua
printf '\n-- Danish Mac keyboard: @ on Right Option + apostrophe\nhl.config({ input = { kb_layout = "dkmac" } })\n' >>$HOME/.config/hypr/input.lua
run && n=$(grep -c 'kb_layout = "dkmac"' $HOME/.config/hypr/input.lua) && [[ $n == 1 ]] && ! grep -q '@ on Right Option' $HOME/.config/hypr/input.lua && pass "replaces the earlier @-only lines" || { fail "earlier lines"; tail -5 $HOME/.config/hypr/input.lua; }
run --remove && cmp -s /fixtures/omarchy-input.lua $HOME/.config/hypr/input.lua && pass "remove after upgrade restores input.lua" || { fail "remove after upgrade"; diff /fixtures/omarchy-input.lua $HOME/.config/hypr/input.lua; }
# user lines after ours survive
cp /fixtures/omarchy-input.lua $HOME/.config/hypr/input.lua; run; printf 'hl.config({ input = { repeat_rate = 50 } })\n' >>$HOME/.config/hypr/input.lua
run --remove && grep -q 'repeat_rate = 50' $HOME/.config/hypr/input.lua && ! grep -q dkmac $HOME/.config/hypr/input.lua && pass "user's own lines kept" || fail "user lines"
# not Danish -> nothing changed
cp /fixtures/omarchy-input.lua $HOME/.config/hypr/input.lua; printf 'XKBLAYOUT=us\n' >/etc/vconsole.conf
run; rc=$?; [[ $rc != 0 ]] && cmp -s /fixtures/omarchy-input.lua $HOME/.config/hypr/input.lua && [[ ! -e $HOME/.config/xkb/symbols/dkmac ]] && pass "US layout: stops, nothing changed" || fail "US layout"
grep -q "not Danish" /tmp/out && pass "says why" || { fail "message"; cat /tmp/out; }
# Omarchy's own layout file wins over vconsole
mkdir -p $HOME/.config/omarchy; printf 'XKBLAYOUT=dk\n' >$HOME/.config/omarchy/keyboard-layouts
run && pass "layout read from ~/.config/omarchy/keyboard-layouts" || fail "keyboard-layouts"
# broken download -> nothing changed
cp /fixtures/omarchy-input.lua $HOME/.config/hypr/input.lua; rm -f $HOME/.config/xkb/symbols/dkmac
mkdir -p /bad; printf 'xkb_symbols "basic" { key <AE01> { [ nonsense_sym ' >/bad/dkmac
DKMAC_BASE=file:///bad bash /w/install.sh >/tmp/out 2>&1; rc=$?
[[ $rc != 0 ]] && cmp -s /fixtures/omarchy-input.lua $HOME/.config/hypr/input.lua && [[ ! -e $HOME/.config/xkb/symbols/dkmac ]] && pass "broken layout: stops, nothing changed" || { fail "broken layout"; cat /tmp/out; }
echo "failures: $fails"; exit $fails
