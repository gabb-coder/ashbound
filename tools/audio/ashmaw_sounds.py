#!/usr/bin/env python3
"""Builds the Ashmaw's sounds: its paws, its breath and its voice.

Every file is derived from recordings already under assets/audio (all CC0,
see assets/audio/README.md) or synthesised, so nothing has to be downloaded.
The result is the same on every run. creature_sounds.py calls build().
To rebuild only these:  python3 tools/audio/ashmaw_sounds.py [<output>]
<output> defaults to assets/audio. Needs numpy.
"""
import os
import sys

import numpy as np

# Imported whole: these modules import one another while being loaded.
import build_sounds as dsp
import creature_sounds as creature

FOLDER = "ashmaw"
# The telegraphs end where the attack commits (the archetype's commit_at):
# the breath stops dead, and the silence after it is the tell. Seconds.
INHALE_SECONDS = 0.55
HISS_SECONDS = 0.40
CUT_SECONDS = 0.005
# A long throat's formants, lower than a man's: centre Hz, bandwidth Hz, level.
THROAT = [(330.0, 90.0, 1.0), (840.0, 140.0, 0.55), (1650.0, 260.0, 0.22)]
OPEN_THROAT = [(480.0, 110.0, 1.0), (1050.0, 160.0, 0.6), (2100.0, 300.0, 0.25)]


# --- synthesis --------------------------------------------------------------------

def held(length, attack, release):
    """An envelope: up over `attack` s, held, down over `release` s."""
    t = dsp.seconds(length)
    return np.minimum(t / attack, 1.0) * np.clip((length - t) / release, 0.0, 1.0)


def swept(rng, length, start, end, width):
    """Noise through a band whose centre moves from `start` to `end` Hz.
    `width` is the band's width as a share of its centre."""
    t = dsp.seconds(length)
    steps = 12
    out = np.zeros(len(t))
    air = rng.standard_normal(len(t))
    for step in range(steps):
        share = step / (steps - 1.0)
        centre = start * (end / start) ** share
        part = dsp.band(air, centre * (1.0 - width / 2.0), centre * (1.0 + width / 2.0))
        # Each band sounds while the sweep passes it; neighbours cross-fade.
        weight = np.clip(1.0 - np.abs(t / length * (steps - 1) - step), 0.0, 1.0)
        out += part / max(np.std(part), 1e-9) * weight
    return out


def voice(rng, pitch, roughness, tilt=1.1):
    """A voiced buzz following `pitch` (Hz, one value per sample), its pulses
    uneven by `roughness` (0 to 1) as a big throat's are."""
    n = len(pitch)
    drift = dsp.band(rng.standard_normal(n), 0, 25)
    drift /= max(np.std(drift), 1e-9)
    phase = 2 * np.pi * np.cumsum(pitch * (1.0 + 0.012 * drift)) / dsp.RATE
    buzz = np.zeros(n)
    for harmonic in range(1, int(5000.0 / float(np.min(pitch)))):
        buzz += np.sin(harmonic * phase + rng.uniform(0, 2 * np.pi)) / harmonic ** tilt
    # Every other pulse weaker: a growl an octave under the note.
    buzz *= 1.0 - roughness * 0.5 * (1.0 + np.sin(phase * 0.5))
    return buzz


def growl(rng, length, start, end, roughness, vowel, air_db):
    """A voiced glide from `start` to `end` Hz through a throat shaped as
    `vowel`, over rushing air at `air_db`."""
    t = dsp.seconds(length)
    pitch = start * (end / start) ** ((t / length) ** 0.8)
    buzz = dsp.level(voice(rng, pitch, roughness), -3.0)
    air = dsp.level(dsp.noise(rng, length, 200, 5000), air_db)
    n = min(len(buzz), len(air))
    return creature.formants(buzz[:n] + air[:n], vowel, rng.uniform(0.94, 1.06))


# --- the files ----------------------------------------------------------------------

def paws(put, read, rng):
    for index in range(6):
        step = dsp.pitch(read("footsteps/dirt_%02d" % (index + 1)), -7.0)
        # Short: at a gallop the next paw is down a tenth of a second later.
        pad = dsp.band(dsp.from_onset(step, 0.32, 0.01), 40, 1200)
        put("step_pad", index, dsp.level(dsp.fade(pad, 0.002, 0.16), -2.0))
    for index in range(4):
        tick = dsp.band(dsp.pitch(read("footsteps/metal_%02d" % (index + 1)), 5.0), 2000, 9000)
        tick = dsp.level(dsp.from_onset(tick, 0.09), -3.0)
        # Several claws, each landing on its own.
        for _claw in range(3):
            grain = dsp.noise(rng, 0.012, 3000, 7000) * np.exp(-dsp.seconds(0.012) / 0.003)
            grain = dsp.level(grain, rng.uniform(-14.0, -8.0))
            tick = dsp.mix(tick, creature.delayed(grain, rng.uniform(0.0, 0.035)))
        put("step_claw", index, dsp.level(dsp.fade(tick, 0.0005, 0.03), -3.0))
    for index in range(3):
        drag = dsp.band(dsp.pitch(read("foley/slide_%02d" % (index + 1)), -4.0), 60, 1800)
        put("skid", index, dsp.loudness(dsp.fade(drag, 0.01, 0.15), -16.0))


def breath(put, rng):
    for index in range(5):
        length = rng.uniform(0.42, 0.58)
        air = swept(rng, length, rng.uniform(520, 640), rng.uniform(380, 460), 1.1)
        air = dsp.band(air, 300, 1500) * held(length, 0.12, 0.28)
        put("breath", index, dsp.loudness(dsp.fade(air, 0.02, 0.1), -24.0))
    for index in range(4):
        # Two bursts of air through the nose, the second harder.
        short, gap = rng.uniform(0.09, 0.12), rng.uniform(0.13, 0.17)
        long = rng.uniform(0.2, 0.26)
        first = dsp.noise(rng, short, 180, 2600) * held(short, 0.006, short * 0.8)
        second = dsp.noise(rng, long, 140, 3200) * held(long, 0.008, long * 0.85)
        burst = dsp.mix(dsp.level(first, -8.0), creature.delayed(dsp.level(second, -2.0), gap))
        nose = [(140.0, 50.0, 1.0), (520.0, 200.0, 0.5), (1300.0, 500.0, 0.3)]
        put("huff", index, dsp.level(dsp.fade(creature.formants(burst, nose, 1.0), 0.002, 0.05), -3.0))
    for index in range(4):
        flutter = 1.0 + 0.45 * np.sin(2 * np.pi * rng.uniform(23.0, 27.0) * dsp.seconds(INHALE_SECONDS))
        air = swept(rng, INHALE_SECONDS, 400.0, 2000.0, 0.9)
        t = dsp.seconds(INHALE_SECONDS)
        n = min(len(air), len(t))
        rising = 0.25 + 0.75 * np.minimum(t[:n] / (INHALE_SECONDS * 0.8), 1.0)
        pull = air[:n] * flutter[:n] * rising
        put("inhale", index, dsp.loudness(dsp.fade(pull, 0.03, CUT_SECONDS), -14.0))
    for index in range(4):
        low = rng.uniform(1900, 2300)
        air = dsp.noise(rng, HISS_SECONDS, low, 3800)
        t = dsp.seconds(HISS_SECONDS)
        n = min(len(air), len(t))
        spit = air[:n] * (0.4 + 0.6 * np.minimum(t[:n] / 0.3, 1.0))
        put("hiss", index, dsp.loudness(dsp.fade(spit, 0.015, CUT_SECONDS), -14.0))


def calls(put, read, rng):
    howl_seconds = 1.1
    for index in range(3):
        t = dsp.seconds(howl_seconds)
        low, high = rng.uniform(265, 295), rng.uniform(495, 545)
        # Up to the top of the call by its middle, then sagging away.
        rise = np.sin(np.minimum(t / (howl_seconds * 0.45), 1.0) * np.pi / 2.0)
        sag = np.clip((t - howl_seconds * 0.7) / (howl_seconds * 0.3), 0.0, 1.0)
        pitch = (low + (high - low) * rise) * (1.0 - 0.18 * sag)
        call = creature.formants(voice(rng, pitch, 0.35, 1.25), OPEN_THROAT, rng.uniform(0.95, 1.05))
        call *= held(howl_seconds, 0.09, 0.35)
        put("howl_voice", index, dsp.level(dsp.fade(call, 0.01, 0.12), -1.5))
        air = dsp.noise(rng, howl_seconds, 500, 3500)
        n = min(len(air), len(t))
        rasp = air[:n] * (0.6 + 0.4 * np.sin(2 * np.pi * 30.0 * t[:n])) * held(howl_seconds, 0.12, 0.4)[:n]
        put("howl_rasp", index, dsp.loudness(dsp.fade(rasp, 0.02, 0.12), -18.0))
    for index in range(3):
        push = dsp.band(dsp.pitch(dsp.from_onset(read("foley/slide_%02d" % (index + 1)), 0.3), -3.0), 60, 3000)
        put("lunge_push", index, dsp.level(dsp.fade(push, 0.002, 0.12), -4.0))
        snarl = growl(rng, 0.42, rng.uniform(105, 125), rng.uniform(75, 90), 0.8, THROAT, -8.0)
        snarl *= held(0.42, 0.03, 0.2)[:len(snarl)]
        put("lunge_snarl", index, dsp.level(dsp.fade(snarl, 0.004, 0.06), -2.0))
    for index in range(4):
        # Teeth, then the plates of the jaw a moment behind.
        wood = dsp.pitch(dsp.from_onset(read("impacts/wood_%02d" % (index + 1)), 0.2), 4.0)
        clack = dsp.mix(dsp.level(wood, -2.0), creature.delayed(dsp.level(dsp.pitch(wood, 2.0), -7.0), 0.04))
        put("snap_clack", index, dsp.level(dsp.fade(dsp.band(clack, 250), 0.0005, 0.06), -1.5))
    for index in range(3):
        wet = dsp.band(dsp.from_onset(read("impacts/flesh_%02d" % (index + 1)), 0.2), 200, 5000)
        put("snap_wet", index, dsp.level(dsp.fade(wet, 0.001, 0.08), -6.0))
    for index in range(4):
        length = rng.uniform(0.32, 0.45)
        yelp = growl(rng, length, rng.uniform(420, 520), rng.uniform(150, 190), 0.55, OPEN_THROAT, -12.0)
        yelp *= held(length, 0.012, length * 0.6)[:len(yelp)]
        put("hurt", index, dsp.level(dsp.fade(yelp, 0.002, 0.06), -2.0))
    for index in range(3):
        length = rng.uniform(1.0, 1.25)
        rattle = growl(rng, length, rng.uniform(95, 115), rng.uniform(48, 58), 1.0, THROAT, -5.0)
        rattle *= held(length, 0.05, length * 0.75)[:len(rattle)]
        put("death_rattle", index, dsp.level(dsp.fade(rattle, 0.01, 0.2), -4.0))
        thud = dsp.band(dsp.pitch(read("foley/land_%02d" % (index + 1)), -9.0), 25, 700)
        put("death_thud", index, dsp.level(dsp.fade(thud, 0.002, 0.2), -1.5))
    for index in range(3):
        # The ash closing over it: a slow slide under trickling grit.
        slide = dsp.band(dsp.pitch(read("foley/slide_%02d" % (index + 1)), -8.0), 40, 700)
        length = 1.6
        grit = np.zeros(int(length * dsp.RATE))
        for _grain in range(140):
            at = int(rng.uniform(0.0, length - 0.03) * dsp.RATE)
            grain = dsp.noise(rng, 0.02, 700, 3800) * np.exp(-dsp.seconds(0.02) / 0.004)
            grit[at:at + len(grain)] += grain * rng.uniform(0.2, 1.0)
        grit *= held(length, 0.3, 0.8)[:len(grit)]
        bed = dsp.mix(dsp.level(slide, -4.0), dsp.level(grit, -10.0))
        put("sink", index, dsp.loudness(dsp.fade(bed, 0.08, 0.3), -20.0))


def build(out_dir):
    """Writes every Ashmaw sound under `out_dir`, from files already there."""
    rng = np.random.default_rng(733)

    def put(name, index, x):
        creature.write(out_dir, FOLDER, "%s_%02d" % (name, index + 1), x)

    def read(name):
        return creature.read(out_dir, name)

    paws(put, read, rng)
    breath(put, rng)
    calls(put, read, rng)


if __name__ == "__main__":
    OUTPUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
    build(OUTPUT)
    print("built", len(os.listdir(os.path.join(OUTPUT, FOLDER))), "files in", os.path.join(OUTPUT, FOLDER))
