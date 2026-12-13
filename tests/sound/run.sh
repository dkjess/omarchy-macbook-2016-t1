#!/bin/bash
# The kit's speaker EQ, tested end to end without the Mac: PipeWire and WirePlumber run in a container,
# with a real ALSA sink node named like the MacBook's that writes what it would send to the speakers
# into a file. Tones are played through it and measured with the EQ off and on.
#
#   docker build -t macbook-kit-sound-test tests/sound
#   docker run --rm -v "$PWD:/kit:ro" macbook-kit-sound-test bash /kit/tests/sound/run.sh
#
# Not covered here (needs the Mac): switching the EQ off for headphones. The fake sink has no sound
# card, so 99-test-rig.conf treats "no card" as speakers. Like the Mac's, it runs at 44.1 kHz, so the
# 48 kHz graph is resampled after the limiter, as on the Mac. Its volume is PipeWire's own (software),
# while the Mac's is the ALSA softvol after PipeWire; the peak checks run at full volume.
# The curve is measured with the bass enhancer at none: the enhancer adds overtones, which the
# per-tone level would count. The bass levels are checked on their own below.
set -u
K=/kit; T=$K/tests/sound
fails=0; pass() { echo "PASS $*"; }; fail() { echo "FAIL $*"; fails=$((fails+1)); }
export XDG_RUNTIME_DIR=/tmp/xdg; mkdir -p "$XDG_RUNTIME_DIR"; chmod 700 "$XDG_RUNTIME_DIR"
cp $T/asound.conf /etc/asound.conf
install -Dm644 $T/50-fake-mac-sink.conf /etc/pipewire/pipewire.conf.d/50-fake-mac-sink.conf
install -Dm644 $K/files/wireplumber/60-macbook-kit-fuller-sound.conf /usr/share/wireplumber/wireplumber.conf.d/60-macbook-kit-fuller-sound.conf
install -Dm644 $K/files/wireplumber/fuller-sound.lua /usr/share/wireplumber/scripts/macbook-kit/fuller-sound.lua
install -Dm644 $T/99-test-rig.conf /etc/wireplumber/wireplumber.conf.d/99-test-rig.conf
pipewire >/tmp/pw.log 2>&1 & sleep 1.5
startwp() { wireplumber >>/tmp/wp.log 2>&1 & WP=$!; sleep 4; }
stopwp() { kill $WP; wait $WP 2>/dev/null; sleep 1; }
startwp
pipewire-pulse >/tmp/pp.log 2>&1 & sleep 1
SINK=alsa_output.pci-0000_00_1f.3.analog-stereo
F=60,200,1000,2500,10000
for f in ${F//,/ }; do sox -n -r 44100 -c 2 -b 32 -e signed /tmp/t$f.wav synth 1.5 sine $f gain -12 pad 0 0.5; done
sox /tmp/t{60,200,1000,2500,10000}.wav /tmp/tones.wav
play() { : >/tmp/out.raw; sleep 0.3; pw-play --target $SINK "${2:-/tmp/tones.wav}"; sleep 1; python3 -I $T/analyze.py /tmp/out.raw "${3:-$F}" >/tmp/$1.txt; }
# gains: compare a run with a baseline run, frequency by frequency; expected values within 0.5 dB
gains_are() { # name baseline expected-list label
  python3 -I - "$1" "$2" "$3" <<'PY' && pass "$4" || fail "$4"
import sys
a = [l.split() for l in open(f"/tmp/{sys.argv[1]}.txt")]
b = [l.split() for l in open(f"/tmp/{sys.argv[2]}.txt")]
want = [float(x) for x in sys.argv[3].split(",")]
ok = True
for (f, l, _, r, _), (_, bl, _, br, _), w in zip(a, b, want):
    gl, gr = float(l) - float(bl), float(r) - float(br)
    print(f"    {f:>6} Hz: {gl:+6.2f} dB left, {gr:+6.2f} dB right (want {w:+.1f})")
    ok &= abs(gl - w) < 0.5 and abs(gr - w) < 0.5
sys.exit(0 if ok else 1)
PY
}
EQ=-35.8,4.0,-0.5,-5.0,1.1
FLAT=0,0,0,0,0

eq_state() { timeout 5 pw-metadata -n macbook-kit 0 fuller-sound 2>/dev/null | sed -n "s/.*value:'\([^']*\)'.*/\1/p"; }
kit_says() { bash $K/bin/macbook-kit sound 2>&1 | tr -d '\033' | sed 's/\[[0-9;]*m//g'; }
says() { local out; out=$(kit_says); [[ $out == *"$1"* ]] && pass "$2" || fail "$2: $out"; }

n=$(pw-dump | jq '[.[] | select(.info.props["media.class"] == "Audio/Sink")] | length')
[[ $n == 1 ]] && pass "no extra output appears (1 sink)" || fail "sinks: $n"
[[ $(wpctl settings macbook-kit.fuller-sound 2>&1) == *true* ]] && pass "the setting exists and defaults to on" || fail "setting: $(wpctl settings macbook-kit.fuller-sound 2>&1)"
[[ $(wpctl settings macbook-kit.fuller-sound-bass 2>&1) == *"Value: 0.7"* && $(bash $K/bin/macbook-kit sound current) == normal ]] && pass "the bass setting exists and defaults to normal" || fail "bass: $(wpctl settings macbook-kit.fuller-sound-bass 2>&1)"
wpctl settings --save macbook-kit.fuller-sound-bass 0.0; sleep 1

wpctl settings macbook-kit.fuller-sound false; sleep 1; play off
wpctl settings macbook-kit.fuller-sound true; sleep 1; play on
gains_are on off $EQ "EQ on: the designed curve"
[[ $(eq_state) == "on no card" ]] && pass "the script reports what it did (on)" || fail "state: $(eq_state)"
says "fuller speaker sound is on, with no extra bass" "macbook-kit sound says it is on"
wpctl settings --save macbook-kit.fuller-sound false; sleep 1; play off2
gains_are off2 off $FLAT "turned off live: flat"
[[ $(eq_state) == "off setting is off" ]] && pass "the script reports what it did (off)" || fail "state: $(eq_state)"
wpctl settings macbook-kit.fuller-sound true >/dev/null; sleep 1   # live value differs from the saved one
says "fuller speaker sound is on" "a live value that differs from the saved one is read right"
wpctl settings macbook-kit.fuller-sound false >/dev/null; sleep 1
says "is off, as you chose" "macbook-kit sound says it is off"
wpctl settings --save macbook-kit.fuller-sound true; sleep 1; play on2
gains_are on2 off $EQ "turned on again live"

pactl set-sink-volume $SINK 50%; sleep 0.5; play vol
gains_are vol on -18.1,-18.1,-18.1,-18.1,-18.1 "the volume control still works on the same output (50% = -18 dB)"
pactl set-sink-volume $SINK 100%; sleep 0.5

sleep 8; play idle; gains_are idle off $EQ "still on after the output went idle and woke up"

# The bass levels: a 60 Hz tone the speakers cannot play comes out as its overtones, and each level
# adds more (subtle is 6 dB under normal, strong 3 dB over it). The menu sets them with these commands.
sox -n -r 44100 -c 2 -b 32 -e signed /tmp/b60.wav synth 1.5 sine 60 gain -12 pad 0 0.5
sox -n -r 44100 -c 2 -b 32 -e signed /tmp/b90.wav synth 1.5 sine 90 gain -12 pad 0 0.5
sox /tmp/b60.wav /tmp/b90.wav /tmp/bass.wav
for b in none subtle normal strong; do
  bash $K/bin/macbook-kit sound $b >/tmp/kit.txt 2>&1 || { fail "macbook-kit sound $b"; cat /tmp/kit.txt; }
  sleep 1; play bass-$b /tmp/bass.wav 60,90
done
[[ $(bash $K/bin/macbook-kit sound current) == strong ]] && pass "macbook-kit sound current tells the menu which level is on" || fail "current: $(bash $K/bin/macbook-kit sound current)"
python3 -I - <<'PY2' && pass "each bass level adds the bass it should" || fail "bass levels"
import sys
lv = {b: [float(l.split()[1]) for l in open(f"/tmp/bass-{b}.txt")] for b in ("none", "subtle", "normal", "strong")}
ok = True
for i, f in enumerate((60, 90)):
    n, s, m, g = (lv[b][i] for b in ("none", "subtle", "normal", "strong"))
    print(f"    {f} Hz at -12 dBFS comes out at: none {n:.1f}, subtle {s:.1f}, normal {m:.1f}, strong {g:.1f} dBFS")
    # 90 Hz still plays partly as itself, so adding its overtones raises it less than 60 Hz
    ok &= m - n > (15 if f == 60 else 6) and 4 < m - s < 7.5 and 2 < g - m < 4.5
sys.exit(0 if ok else 1)
PY2
bash $K/bin/macbook-kit sound off >/dev/null 2>&1; [[ $(bash $K/bin/macbook-kit sound current) == off ]] && pass "macbook-kit sound current says off" || fail "current after off"
bash $K/bin/macbook-kit sound strong >/dev/null 2>&1   # the loudest case for the peak checks

# Nothing reaches full scale: full-scale sines and squares (whose filter ringing peaked over full
# scale before the limiter) and clipped noise all stay below -0.3 dBFS, with the strongest bass.
for f in 50 100 150 200 300; do sox -n -r 44100 -c 2 -b 32 -e signed /tmp/h$f.wav synth 1.5 sine $f gain -0.1 pad 0 0.5; done
for f in 40 80 150 200 1000; do sox -n -r 44100 -c 2 -b 32 -e signed /tmp/q$f.wav synth 1.5 square $f gain -0.1 pad 0 0.5; done
sox -n -r 44100 -c 2 -b 32 -e signed /tmp/w.wav synth 1.5 whitenoise gain 6 pad 0 0.5   # clipped
sox -n -r 44100 -c 2 -b 32 -e signed /tmp/p.wav synth 1.5 pinknoise gain 6 pad 0 0.5
sox -n -r 44100 -c 2 -b 32 -e signed /tmp/k.wav synth 1.5 sine 12000 gain -0.1 pad 0 0.5   # peaks between samples
sox /tmp/h{50,100,150,200,300}.wav /tmp/q{40,80,150,200,1000}.wav /tmp/w.wav /tmp/p.wav /tmp/k.wav /tmp/hot.wav
play hot /tmp/hot.wav 50,100,150,200,300,40,80,150,200,1000,1,2,12000
python3 -I -c '
import sys
names = "sine 50,sine 100,sine 150,sine 200,sine 300,square 40,square 80,square 150,square 200,square 1000,white noise,pink noise,sine 12000".split(",")
peaks = [max(float(l.split()[2]), float(l.split()[4])) for l in open("/tmp/hot.txt")]
for n, p in zip(names, peaks): print(f"    {n:>12}: peak {p:6.2f} dBFS")
sys.exit(0 if len(peaks) == len(names) and all(p < -0.3 for p in peaks) else 1)' && pass "nothing reaches full scale, even full-scale squares and clipped noise" || fail "a peak reached full scale"
bash $K/bin/macbook-kit sound none >/dev/null 2>&1; sleep 1

# The output disappears and comes back (a profile switch): the EQ must come back too.
id=$(pw-dump | jq -r --arg n $SINK '.[] | select(.info.props["node.name"] == $n) | .id')
pw-cli destroy "$id" >/dev/null; sleep 1.5
[[ $(eq_state) == no-output ]] && pass "the script reports when the output is gone" || fail "state: $(eq_state)"
says "speaker output is not there" "macbook-kit sound says when the output is gone"
pw-cli create-node adapter "{ factory.name=api.alsa.pcm.sink node.name=$SINK node.description=Fake media.class=Audio/Sink api.alsa.path=mbpcap audio.format=S32LE audio.rate=44100 audio.channels=2 audio.position=[FL FR] priority.session=1000 object.linger=true }" >/dev/null
sleep 2
id2=$(pw-dump | jq -r --arg n $SINK '.[] | select(.info.props["node.name"] == $n) | .id')
echo "    sink id before $id, after $id2"
play back; gains_are back off $EQ "the EQ comes back when the output comes back"

stopwp; startwp; play rst; gains_are rst off $EQ "back on after WirePlumber restarts"

# A broken graph must leave sound working, just unprocessed.
cat >/etc/wireplumber/wireplumber.conf.d/99-broken.conf <<'EOT'
override.macbook-kit.fuller-sound.graph = { nodes = [ { type = builtin name = x label = no_such_filter } ] }
EOT
stopwp; startwp; play broken; gains_are broken off $FLAT "a broken EQ leaves sound working, unprocessed"
rm /etc/wireplumber/wireplumber.conf.d/99-broken.conf

# A WirePlumber that cannot load the script at all still starts and plays.
mv /usr/share/wireplumber/scripts/macbook-kit/fuller-sound.lua /tmp/
stopwp; startwp; play noscript; gains_are noscript off $FLAT "sound still works if the script is missing"
says "its script is not running" "macbook-kit sound says when the script is not running"
mv /tmp/fuller-sound.lua /usr/share/wireplumber/scripts/macbook-kit/

echo 'wireplumber.profiles = { main = { macbook-kit.fuller-sound = disabled } }' >/etc/wireplumber/wireplumber.conf.d/99-no-fuller-sound.conf
stopwp; startwp; play dis; gains_are dis off $FLAT "the documented hard off switch works"
rm /etc/wireplumber/wireplumber.conf.d/99-no-fuller-sound.conf

echo "failures: $fails"; exit $fails
