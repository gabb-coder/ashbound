#!/usr/bin/env python3
"""Builds the sounds of bodies being hurt: a player's here, and then the
Ashmaw's (ashmaw_sounds.py). Last it has the story's built (story_sounds.py).

Every file here is derived from recordings already under assets/audio (all
CC0, see assets/audio/README.md) or synthesised, so nothing has to be
downloaded. It uses build_sounds.py's shaping (pitch, band limits, fades,
levels) and writes the same 44.1 kHz 16-bit mono WAV. The result is the same
on every run.

build_sounds.py calls build() once it has written the files these come from.
To rebuild only these:  python3 tools/audio/creature_sounds.py [<output>]
<output> defaults to assets/audio. Needs numpy.
"""
import os
import sys
import wave

import numpy as np

# Imported whole rather than by name: build_sounds.py imports this module
# while it is itself still being loaded, and its functions are only needed
# once build() runs.
import build_sounds as dsp

PLAYER = "player"
# Formants of the open vowels a grunt passes through ("uh", "ah", "eh"):
# centre Hz, bandwidth Hz, level. One per variation, so no two sound alike.
GRUNT_VOWELS = [
    [(620.0, 110.0, 1.0), (1180.0, 130.0, 0.55), (2550.0, 220.0, 0.25)],
    [(760.0, 130.0, 1.0), (1240.0, 140.0, 0.6), (2600.0, 240.0, 0.2)],
    [(540.0, 100.0, 1.0), (1500.0, 150.0, 0.45), (2480.0, 220.0, 0.3)],
]


# --- reading and writing --------------------------------------------------------

def read(out_dir, name):
    """A file already built under `out_dir`, as samples from -1 to 1."""
    with wave.open(os.path.join(out_dir, name + ".wav"), "rb") as source:
        if (source.getframerate(), source.getnchannels(), source.getsampwidth()) != (dsp.RATE, 1, 2):
            raise ValueError("%s is not %d Hz 16-bit mono" % (name, dsp.RATE))
        raw = source.readframes(source.getnframes())
    return np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32767.0


def write(out_dir, folder, name, x):
    os.makedirs(os.path.join(out_dir, folder), exist_ok=True)
    samples = np.clip(x, -1.0, 1.0)
    with wave.open(os.path.join(out_dir, folder, name + ".wav"), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(dsp.RATE)
        out.writeframes((samples * 32767.0).astype("<i2").tobytes())


def delayed(x, seconds):
    return np.concatenate([np.zeros(int(seconds * dsp.RATE)), x])


def loudest(x, length):
    """The `length` seconds of `x` around its loudest 20 ms."""
    window = int(0.02 * dsp.RATE)
    power = np.convolve(x ** 2, np.ones(window), mode="same")
    middle = int(np.argmax(power)) / dsp.RATE
    return dsp.cut(x, middle - length * 0.35, length)


def crossfade(a, b, overlap):
    n = min(int(overlap * dsp.RATE), len(a), len(b))
    ramp = np.linspace(0.0, 1.0, n)
    return np.concatenate([a[:-n], a[-n:] * (1.0 - ramp) + b[:n] * ramp, b[n:]])


# --- synthesis --------------------------------------------------------------------

def formants(x, vowel, shift):
    """Shapes `x` by the formants of `vowel`, each moved by the factor `shift`."""
    spectrum = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / dsp.RATE)
    shape = np.full_like(f, 0.02)
    for centre, width, amount in vowel:
        shape += amount / (1.0 + ((f - centre * shift) / (width * 0.5)) ** 2)
    return np.fft.irfft(spectrum * shape, len(x))


def exhale(rng, vowel):
    """A breath forced out by a blow: a short voiced grunt over rushing air,
    its pitch falling, through the formants of an open `vowel`."""
    length = rng.uniform(0.22, 0.32)
    t = dsp.seconds(length)
    start = rng.uniform(150.0, 185.0)
    wobble = 1.0 + 0.012 * dsp.band(rng.standard_normal(len(t)), 0, 30)
    f0 = start * (1.0 - 0.25 * (t / length) ** 0.7) * wobble
    phase = 2 * np.pi * np.cumsum(f0) / dsp.RATE
    voice = np.zeros(len(t))
    for harmonic in range(1, int(4000.0 / start)):
        voice += np.sin(harmonic * phase) / harmonic ** 1.2
    voice *= np.minimum(t / 0.012, 1.0) * np.exp(-np.maximum(t - 0.03, 0.0) / rng.uniform(0.06, 0.09))
    air = dsp.noise(rng, length, 200, 6000) * np.minimum(t / 0.008, 1.0) * np.exp(-t / (length * 0.45))
    shift = rng.uniform(0.92, 1.08)
    grunt = formants(voice * rng.uniform(0.5, 0.7) + dsp.level(air, -6.0), vowel, shift)
    return dsp.band(grunt, 90, 5000)


# --- the files ----------------------------------------------------------------------

def player(out_dir):
    """A player hurt, going down and being revived (sets player_hurt,
    player_downed and player_revive)."""
    rng = np.random.default_rng(501)

    def put(name, index, x):
        write(out_dir, PLAYER, "%s_%02d" % (name, index + 1), x)

    for index in range(3):
        flesh = read(out_dir, "impacts/flesh_%02d" % (index + 1))
        blow = dsp.band(dsp.pitch(dsp.from_onset(flesh, 0.25), -6.0), 50, rng.uniform(1200, 1600))
        put("hurt_blow", index, dsp.level(dsp.fade(blow, 0.001, 0.12), -2.0))
    for index, number in enumerate((2, 4, 6)):
        jerk = dsp.band(dsp.pitch(loudest(read(out_dir, "foley/cloth_%02d" % number), 0.2), 2.0), 250, 9000)
        put("hurt_cloth", index, dsp.loudness(dsp.fade(jerk, 0.004, 0.06), -20.0))
    for index, vowel in enumerate(GRUNT_VOWELS):
        put("hurt_exhale", index, dsp.loudness(dsp.fade(exhale(rng, vowel), 0.002, 0.05), -20.0))

    for index in range(3):
        land = dsp.band(dsp.pitch(read(out_dir, "foley/land_%02d" % (index + 1)), -7.0), 30, 900)
        # Knees, then the body a moment later and softer.
        torso = dsp.level(dsp.pitch(land, -2.0), -9.0)
        fall = dsp.mix(dsp.level(land, -1.0), delayed(torso, rng.uniform(0.11, 0.16)))
        put("downed_fall", index, dsp.level(dsp.fade(fall, 0.002, 0.15), -2.0))
    for index, (first, second) in enumerate(((1, 4), (3, 2), (4, 1))):
        hit = dsp.pitch(read(out_dir, "foley/rattle_%02d" % first), -2.0)
        settle = dsp.level(dsp.pitch(read(out_dir, "foley/rattle_%02d" % second), -4.0), -12.0)
        rattle = dsp.band(dsp.mix(hit, delayed(settle, rng.uniform(0.07, 0.12))), 300)
        put("downed_rattle", index, dsp.level(dsp.fade(rattle, 0.002, 0.12), -6.0))
    for index, number in enumerate((1, 3, 5)):
        drag = dsp.band(dsp.pitch(read(out_dir, "foley/cloth_%02d" % number), -2.0), 120, 3000)
        put("downed_cloth", index, dsp.loudness(dsp.fade(drag, 0.02, 0.15), -20.0))

    for index, (first, second) in enumerate(((2, 5), (4, 1), (6, 3))):
        a = read(out_dir, "foley/cloth_%02d" % first)
        b = read(out_dir, "foley/cloth_%02d" % second)
        work = dsp.band(dsp.pitch(crossfade(a, b, 0.12), -1.0), 120, 4000)
        put("revive_cloth", index, dsp.loudness(dsp.fade(work, 0.05, 0.2), -20.0))
    for index, number in enumerate((2, 3, 4)):
        kit = dsp.band(dsp.pitch(read(out_dir, "foley/rattle_%02d" % number), -4.0), 150, 1600)
        put("revive_gear", index, dsp.level(dsp.fade(kit, 0.015, 0.12), -8.0))


def build(out_dir):
    """Builds every sound this script owns under `out_dir`, from files
    already there."""
    # Imported here: it uses this module's own functions.
    import acre_sounds
    import ashmaw_sounds
    import story_sounds
    player(out_dir)
    ashmaw_sounds.build(out_dir)
    story_sounds.build(out_dir)
    acre_sounds.build(out_dir)


if __name__ == "__main__":
    OUTPUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
    build(OUTPUT)
    print("built", len(os.listdir(os.path.join(OUTPUT, PLAYER))), "files in", os.path.join(OUTPUT, PLAYER))
