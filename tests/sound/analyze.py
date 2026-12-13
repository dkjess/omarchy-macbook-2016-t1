#!/usr/bin/env python3
"""Measure tones in what the fake sink wrote (raw S32LE stereo, 44.1 kHz).
The tone file is 1.5 s of each frequency followed by 0.5 s of silence, in the order given.
Prints one line per frequency: Hz, RMS dBFS, peak dBFS (left channel, then right)."""
import math, struct, sys
data = open(sys.argv[1], "rb").read()
n = len(data) // 8
frames = struct.unpack("<%di" % (n * 2), data[: n * 8])
FS = 44100
th = 2**31 * 10 ** (-70 / 20)
start = next((i // 2 for i, v in enumerate(frames) if abs(v) > th), None)
if start is None:
    print("silence"); sys.exit(1)
for k, f in enumerate(int(x) for x in sys.argv[2].split(",")):
    a = start + k * 2 * FS + int(0.4 * FS); b = a + int(0.8 * FS)
    out = [f]
    for ch in (0, 1):
        s = frames[2 * a + ch : 2 * b : 2]
        if not s:
            print("short"); sys.exit(1)
        rms = math.sqrt(sum(x * x for x in s) / len(s)) / 2**31
        peak = max(abs(x) for x in s) / 2**31
        out += [20 * math.log10(rms + 1e-12), 20 * math.log10(peak + 1e-12)]
    print(" ".join(f"{v:.2f}" if isinstance(v, float) else str(v) for v in out))
