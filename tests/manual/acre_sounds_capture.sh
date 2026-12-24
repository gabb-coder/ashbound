#!/usr/bin/env bash
# Records Chapter 2's sounds as the game mixes them and measures the
# recording by the ear's own weighting (A): how loud each set is beside the
# ones it has to fit in with, and how the wind and the barn's roof rise and
# fall. Fails when something is silent or the mix clips. Needs xvfb-run,
# ffmpeg and python3 with numpy.
#
#   GODOT=/path/to/godot bash tests/manual/acre_sounds_capture.sh sets|wind [out_dir]
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
PART="${1:-sets}"
OUT="${2:-$(mktemp -d)}"
mkdir -p "$OUT" && OUT="$(cd "$OUT" && pwd)" || exit 1
timeout 400 xvfb-run -a "$GODOT" --path . --rendering-method gl_compatibility \
	--resolution 160x90 --write-movie "$OUT/$PART.avi" --fixed-fps 60 \
	res://tests/manual/acre_sounds_capture.tscn -- "--part=$PART" > "$OUT/$PART.log" 2>&1
if ! ffmpeg -y -loglevel error -i "$OUT/$PART.avi" -vn "$OUT/$PART.wav"; then
	echo "FAIL: nothing was recorded, see $OUT/$PART.log"
	exit 1
fi
python3 - "$OUT/$PART.wav" "$OUT/$PART.log" "$PART" <<'PY'
import re
import sys
import wave

import numpy as np

sys.path.insert(0, "tools/audio")
import measure_sets as ear

with wave.open(sys.argv[1]) as source:
    rate = source.getframerate()
    raw = np.frombuffer(source.readframes(source.getnframes()), dtype=np.int16)
    both = raw.reshape(-1, source.getnchannels()).astype(float) / 32768.0
marks = [(name, float(at)) for name, at in
         re.findall(r"^CAPTURE (\S+) ([\d.]+)", open(sys.argv[2]).read(), re.M)]
# What both ears get together.
levels = np.sqrt(sum(ear.windows(ear.weighted(both[:, side], rate), rate) ** 2
                     for side in range(both.shape[1])) / both.shape[1])
levels = 20.0 * np.log10(np.maximum(levels, 1e-6))
failed = len(marks) < 2
seen = {}
for (name, at), (_, until) in zip(marks, marks[1:]):
    seen.setdefault(name, []).append(levels[int(at / ear.WINDOW):max(int(until / ear.WINDOW), 1)])
for name, takes in seen.items():
    if sys.argv[3] == "sets":
        loudest = [take.max() for take in takes]
        print("%-22s %6.1f dB(A) at its loudest, takes %s" % (
            name, np.mean(loudest), " ".join("%.1f" % level for level in loudest)))
        failed |= min(loudest) < -70.0
    else:
        take = np.concatenate(takes)[20:]
        print("%-8s quietest tenth %6.1f  middle %6.1f  loudest %6.1f dB(A)" % (
            name, np.percentile(take, 10), np.median(take), take.max()))
        print("   each half second: " + " ".join(
            "%.0f" % take[i:i + 10].max() for i in range(0, len(take), 10)))
        failed |= np.median(take) < -70.0
peak = 20.0 * np.log10(np.abs(both).max())
print("peak %.1f dBFS" % peak)
failed |= peak > -0.05
print("FAIL" if failed else "PASS")
sys.exit(1 if failed else 0)
PY
