#!/bin/bash
# Tests extras/mac-text-keys/install.sh. Run: docker run --rm -v "$PWD/extras/mac-text-keys:/w:ro" -v "$PWD/tests/fixtures:/fixtures:ro" -v "$PWD/tests:/t:ro" IMAGE bash /t/mac-text-keys-in-container.sh
# (the fixture is Omarchy's stock ~/.config/hypr/bindings.lua). Root in a throwaway container.
# Hyprland itself is not running here: its bindings are checked with stand-ins for hl and o that
# record what the file asks for.
set -u
pacman -Sy --noconfirm --needed lua shellcheck >/dev/null 2>&1
fails=0; pass() { echo "PASS $*"; }; fail() { echo "FAIL $*"; fails=$((fails+1)); }
shellcheck /w/install.sh && pass "shellcheck" || fail "shellcheck"
export HOME=/tmp/h; rm -rf $HOME; mkdir -p $HOME/.config/hypr
B=$HOME/.config/hypr/bindings.lua
cp /fixtures/omarchy-bindings.lua $B
run() { bash /w/install.sh "$@" >/tmp/out 2>&1; }
run && pass "fresh install" || { fail "fresh install"; cat /tmp/out; }
n=$(grep -c 'Mac text keys: begin' $B); [[ $n == 1 ]] && pass "one block" || fail "blocks: $n"
luac -p $B && pass "bindings.lua parses as Lua" || fail "lua parse"

# Run the file with stand-ins: what does it bind, and what does Command + Left send?
cat >/tmp/check.lua <<'LUA'
local binds, sent, timers = {}, {}, {}
hl = {
  dsp = {
    send_key_state = function(t) return { kind = "key", mods = t.mods, key = t.key, state = t.state } end,
    focus = function(t) return { kind = "focus", direction = t.direction } end,
  },
  dispatch = function(d) sent[#sent + 1] = d end,
  timer = function(fn, opts) timers[#timers + 1] = { fn = fn, opts = opts } end,
  unbind = function(keys) binds[keys] = nil end,
}
o = { bind = function(keys, desc, d) binds[keys] = { desc = desc, d = d } end }
o.rebind = function(keys, desc, d) hl.unbind(keys); o.bind(keys, desc, d) end
-- Omarchy's defaults for these keys, as in default/hypr/bindings/tiling.lua
o.bind("SUPER + LEFT", "Focus on left window", hl.dsp.focus({ direction = "l" }))
o.bind("SUPER + RIGHT", "Focus on right window", hl.dsp.focus({ direction = "r" }))
o.bind("SUPER + CTRL + LEFT", "Move grouped window focus left", {})
o.bind("SUPER + CTRL + RIGHT", "Move grouped window focus right", {})
dofile(arg[1])
local function check(ok, what) print((ok and "ok " or "BAD ") .. what); if not ok then os.exit(1) end end
for keys, want in pairs({ ["SUPER + LEFT"] = { "Go to start of line", "Home" }, ["SUPER + RIGHT"] = { "Go to end of line", "End" } }) do
  local b = binds[keys]
  check(b and b.desc == want[1] and type(b.d) == "function", keys .. " is " .. want[1])
  sent, timers = {}, {}
  b.d()
  check(#sent == 1 and sent[1].kind == "key" and sent[1].key == want[2] and sent[1].mods == "" and sent[1].state == "down",
    keys .. " presses " .. want[2] .. " with no modifiers")
  check(#timers == 1 and timers[1].opts.timeout == 50 and timers[1].opts.type == "oneshot", keys .. " schedules the release")
  timers[1].fn()
  check(#sent == 2 and sent[2].key == want[2] and sent[2].mods == "" and sent[2].state == "up", keys .. " releases " .. want[2])
end
for keys, dir in pairs({ ["SUPER + CTRL + LEFT"] = "l", ["SUPER + CTRL + RIGHT"] = "r" }) do
  local b = binds[keys]
  check(b and b.d.kind == "focus" and b.d.direction == dir and b.desc:find("^Focus on"), keys .. " moves between windows")
end
LUA
lua /tmp/check.lua $B >/tmp/lua.txt 2>&1 && pass "the keys do what they should (checked with stand-ins for Hyprland)" || { fail "bindings"; cat /tmp/lua.txt; }
grep -c '^ok' /tmp/lua.txt | sed 's/^/    checks: /'

cp $B /tmp/after1
run && cmp -s /tmp/after1 $B && pass "second install changes nothing" || { fail "second install differs"; diff /tmp/after1 $B; }
run --remove && cmp -s /fixtures/omarchy-bindings.lua $B && pass "remove restores bindings.lua exactly" || { fail "remove"; diff /fixtures/omarchy-bindings.lua $B; }

# the user's own lines, before and after ours, survive
cp /fixtures/omarchy-bindings.lua $B; printf 'o.bind("SUPER + SHIFT + R", "SSH", "ssh box")\n' >>$B; run
printf 'hl.unbind("SUPER + SHIFT + B")\n' >>$B
run --remove && grep -q 'SUPER + SHIFT + R' $B && grep -q 'SUPER + SHIFT + B' $B && ! grep -q 'Mac text keys' $B && pass "user's own lines kept" || { fail "user lines"; cat $B; }

# our block lost its end line -> remove stops instead of taking everything after it
cp /fixtures/omarchy-bindings.lua $B; run; sed -i '/Mac text keys: end/d' $B; printf 'o.bind("SUPER + SHIFT + R", "SSH", "ssh box")\n' >>$B; cp $B /tmp/broken
run --remove; rc=$?
[[ $rc != 0 ]] && cmp -s /tmp/broken $B && grep -q "lost their last line" /tmp/out && pass "block without its end line: stops, nothing removed" || { fail "broken block"; cat /tmp/out; }

# no bindings.lua (not Omarchy, or an older Omarchy) -> stops, nothing created
rm -f $B; run; rc=$?
[[ $rc != 0 && ! -e $B ]] && grep -q "made for Omarchy" /tmp/out && pass "no bindings.lua: stops and says why" || { fail "missing file"; cat /tmp/out; }

# Hyprland running but not taking the keys -> the file is put back as it was
cp /fixtures/omarchy-bindings.lua $B
mkdir -p /tmp/fakebin; cat >/tmp/fakebin/hyprctl <<'EOS'
#!/bin/bash
case $1 in version|reload) exit 0 ;; binds) printf 'bind\n\tdescription: Focus on left window\n' ;; esac
EOS
chmod +x /tmp/fakebin/hyprctl
PATH=/tmp/fakebin:$PATH bash /w/install.sh >/tmp/out 2>&1; rc=$?
[[ $rc != 0 ]] && cmp -s /fixtures/omarchy-bindings.lua $B && pass "Hyprland refuses it: file put back, says so" || { fail "refused"; cat /tmp/out; }
# ... and taking them -> kept
cat >/tmp/fakebin/hyprctl <<'EOS'
#!/bin/bash
case $1 in version|reload) exit 0 ;; binds) printf 'bind\n\tdescription: Go to start of line\n' ;; esac
EOS
PATH=/tmp/fakebin:$PATH bash /w/install.sh >/tmp/out 2>&1 && grep -q 'Mac text keys: begin' $B && pass "Hyprland takes it: kept" || { fail "accepted"; cat /tmp/out; }
echo "failures: $fails"; exit $fails
