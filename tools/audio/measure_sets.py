#!/usr/bin/env python3
"""Measures the game's sound sets as they would reach a listener's ear, so
that a new one can be set beside those there are.

For each part of a set: how many recordings, how long, their peak, how loud
the loudest 50 ms is by the ear's own weighting (A), where the middle of its
energy lies, and how soon it has fallen by 20 dB. For the set: its level at
loudness 1, all parts together, close to and at the distances asked for, as
Godot thins sound out with distance (inverse, and to nothing at the limit).
What is in the way, the bus and the reverb are left out.

Usage:  python3 tools/audio/measure_sets.py [--at=2,20,100] [set ...]
Run from the project's root. Needs numpy. Nothing here replaces listening.
"""
import glob
import os
import re
import sys
import wave

import numpy as np

SETS = "src/audio/sets"
WINDOW = 0.05


def samples(path):
    with wave.open(path.replace("res://", ""), "rb") as source:
        rate = source.getframerate()
        raw = np.frombuffer(source.readframes(source.getnframes()), dtype="<i2")
    return raw.astype(np.float64) / 32768.0, rate


def db(x):
    return 20.0 * np.log10(max(x, 1e-9))


def weighted(x, rate):
    """`x` as the ear weighs it: little of the lows."""
    f = np.fft.rfftfreq(len(x), 1.0 / rate) ** 2
    a = 1.2589 * (12194.0 ** 2 * f ** 2) / (
        (f + 20.6 ** 2) * np.sqrt((f + 107.7 ** 2) * (f + 737.9 ** 2)) * (f + 12194.0 ** 2))
    return np.fft.irfft(np.fft.rfft(x) * a, len(x))


def windows(x, rate):
    n = max(int(WINDOW * rate), 1)
    padded = np.pad(x, (0, -len(x) % n))
    return np.sqrt(np.mean(padded.reshape(-1, n) ** 2, axis=1))


def measure(path):
    x, rate = samples(path)
    power = np.abs(np.fft.rfft(x)) ** 2
    centre = np.sum(power * np.fft.rfftfreq(len(x), 1.0 / rate)) / max(np.sum(power), 1e-12)
    heard = windows(weighted(x, rate), rate)
    loudest = int(np.argmax(heard))
    fallen = np.nonzero(heard[loudest:] < heard[loudest] * 0.1)[0]
    falls = (fallen[0] if len(fallen) else len(heard) - loudest) * WINDOW
    return len(x) / rate, db(np.max(np.abs(x))), db(heard[loudest]), centre, falls


def field(text, name, default):
    found = re.search(r"^%s = ([-\d.]+)" % name, text, re.M)
    return float(found.group(1)) if found else default


def read_set(path):
    text = open(path).read()
    files = dict(re.findall(r'type="AudioStream"[^\n]*?path="([^"]+)" id="([^"]+)"', text))
    files = {name: file for file, name in files.items()}
    layers = []
    for block in re.findall(r'\[sub_resource type="Resource"(.*?)(?=\n\[)', text, re.S):
        streams = re.search(r"streams = .*", block).group(0)
        layers.append({
            "files": [files[name] for name in re.findall(r'ExtResource\("([^"]+)"\)', streams) if name in files],
            "db": field(block, "volume_db", 0.0),
            "near": field(block, "full_volume_distance", 3.0),
            "far": field(block, "max_distance", 60.0),
            "from": field(block, "min_loudness", 0.0),
        })
    return layers, field(text, "hearing_radius", 0.0)


def thinned(layer, distance):
    gain = min(layer["near"] / distance, 10 ** (3.0 / 20.0))
    return gain * (max(1.0 - distance / layer["far"], 0.0) if layer["far"] > 0 else 1.0)


def main():
    options = [a for a in sys.argv[1:] if a.startswith("--")]
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    at = [float(d) for o in options if o.startswith("--at=") for d in o[5:].split(",")] or [2.0, 20.0, 100.0]
    if not names:
        names = sorted(os.path.basename(p)[:-5] for p in glob.glob(SETS + "/*.tres"))
    print("%-18s %-16s %2s %11s %6s %6s %6s %6s   %s" % (
        "set", "part", "n", "seconds", "peak", "dB(A)", "Hz", "-20dB", "  ".join("%4g m" % d for d in at)))
    for name in names:
        layers, radius = read_set("%s/%s.tres" % (SETS, name))
        sums = np.zeros(len(at))
        for layer in layers:
            all_of = np.array([measure(file) for file in layer["files"]])
            level = float(np.mean(all_of[:, 2])) + layer["db"]
            sums += [10 ** (level / 10.0) * thinned(layer, d) ** 2 for d in at]
            part = re.sub(r"_?\d+$", "", os.path.basename(layer["files"][0])[:-4])
            print("%-18s %-16s %2d %5.2f-%5.2f %6.1f %6.1f %6.0f %6.2f" % (
                "", part, len(all_of), all_of[:, 0].min(), all_of[:, 0].max(), all_of[:, 1].max(),
                level, np.mean(all_of[:, 3]), np.mean(all_of[:, 4])))
        print("%-18s %-65s %s" % (name, "heard by enemies to %.0f m" % radius,
                                  "  ".join("%6.1f" % (10 * np.log10(max(s, 1e-12))) for s in sums)))


if __name__ == "__main__":
    main()
