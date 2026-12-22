#!/usr/bin/env bash
# Records the Ashmaw's sounds as the game mixes them and measures the
# recording: each sound is heard, and each breath in before an attack stops
# dead on the commit (the 50 ms after it are at least 20 dB below the 100 ms
# before it), standing or just come to a stop. Needs xvfb-run, ffmpeg and python3 with numpy.
#
#   GODOT=/path/to/godot bash tests/manual/creature_audio_capture.sh [out_dir]
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
OUT="${1:-$(mktemp -d)}"
mkdir -p "$OUT" && OUT="$(cd "$OUT" && pwd)" || exit 1
FPS=60
timeout 400 xvfb-run -a "$GODOT" --path . --rendering-method gl_compatibility \
	--resolution 160x90 --write-movie "$OUT/creature.avi" --fixed-fps "$FPS" \
	res://tests/manual/creature_audio_capture.tscn > "$OUT/creature.log" 2>&1
if ! ffmpeg -y -loglevel error -i "$OUT/creature.avi" -vn "$OUT/creature.wav"; then
	echo "FAIL: nothing was recorded, see $OUT/creature.log"
	exit 1
fi
python3 - "$OUT/creature.wav" "$OUT/creature.log" <<'PY'
import re
import sys
import wave

import numpy as np

QUIETER_DB = 20.0
AUDIBLE_DB = -50.0
# Breath at rest and a stalking paw, three metres off, are only just there.
FAINT_DB = -60.0
FAINT = ("breathing", "walking")

with wave.open(sys.argv[1]) as source:
    rate = source.getframerate()
    raw = np.frombuffer(source.readframes(source.getnframes()), dtype=np.int16)
    mix = raw.reshape(-1, source.getnchannels()).astype(float).mean(axis=1) / 32768.0
marks = [
    (name, float(at))
    for name, at in re.findall(r"^CAPTURE (\S+) ([\d.]+)", open(sys.argv[2]).read(), re.M)
]


def level(start: float, seconds: float) -> float:
    part = mix[int(start * rate) : int((start + seconds) * rate)]
    return 20.0 * np.log10(max(np.sqrt(np.mean(part**2)) if len(part) else 0.0, 1e-7))


failed = not marks
# The mix is a buffer or so behind the ticks: find how far, from where the
# breaths in are first heard over whatever else is going on.
lags = []
for name, at in marks:
    if name.startswith("windup_"):
        quiet = level(at - 0.05, 0.05)
        above = max(quiet + 6.0, -60.0)
        begun = (s for s in np.arange(0.0, 0.12, 0.002) if level(at + s, 0.004) > above)
        lags.append(next(begun, 0.0))
lag = float(np.median(lags)) if lags else 0.0
print("the mix is %.0f ms behind" % (lag * 1000.0))
for name, at in marks:
    if name.startswith("commit_"):
        commit = at + lag
        before, after = level(commit - 0.1, 0.1), level(commit + 0.01, 0.05)
        good = before > AUDIBLE_DB and before - after >= QUIETER_DB
        print("%s %-14s %6.1f dB before, %6.1f dB after"
              % ("ok  " if good else "FAIL", name, before, after))
    else:
        if name == "hunt":
            continue
        # Breathing at rest comes round every few seconds; the rest at once.
        steps = 80 if name == "breathing" else 30 if name == "walking" else 8
        heard = max(level(at + step * 0.05, 0.05) for step in range(steps))
        good = heard > (FAINT_DB if name in FAINT else AUDIBLE_DB)
        print("%s %-14s %6.1f dB at its loudest" % ("ok  " if good else "FAIL", name, heard))
    failed = failed or not good
peak = np.abs(mix).max() if len(mix) else 0.0
print("peak %.1f dBFS" % (20.0 * np.log10(max(peak, 1e-7))))
print("FAIL" if failed else "PASS")
sys.exit(1 if failed else 0)
PY
