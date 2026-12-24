#!/usr/bin/env python3
"""Builds the sounds the story adds to the yard: the lids, the fire in the
vents, the stone that falls, the far howls and the printer.

Every file is derived from recordings already under assets/audio (all CC0,
see assets/audio/README.md) or synthesised, so nothing has to be downloaded.
The result is the same on every run. creature_sounds.py calls build().
To rebuild only these:  python3 tools/audio/story_sounds.py [<output>]
<output> defaults to assets/audio. Needs numpy.

A first pass: levels and lengths were set by measuring, not by ear.
"""
import os
import sys

import numpy as np

# Imported whole: these modules import one another while being loaded.
import build_sounds as dsp
import creature_sounds as creature
import ashmaw_sounds as ashmaw
import measure_sets as ear

FOLDER = "story"
# The flare of Vent Five, as src/story/content/ch1/feel.tres has it: up,
# held, down. Seconds.
FLARE_UP, FLARE_HOLD, FLARE_DOWN = 1.5, 1.0, 3.0
# How loud the loudest 50 ms of a falling Standing Man are, dB(A).
MAN_FALL_DBA = -21.5
# What a thin steel sheet about 2 m across rings at, over its lowest note.
SHEET_MODES = [1.0, 1.52, 2.09, 2.57, 3.18, 3.93, 4.71, 5.62, 6.9, 8.4, 10.3, 12.9]


# --- synthesis --------------------------------------------------------------------

def echo(x, rng, room, decay, amount_db, high):
    """`x` with the tail a hard space `room` s across gives it, dying to 1/e
    in `decay` s, `amount_db` under the sound itself."""
    length = decay * 4.0
    tail = dsp.noise(rng, length, 60, high) * dsp.decay(length, decay)
    tail[:int(room * dsp.RATE)] = 0.0
    n = len(x) + len(tail)
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(tail, n), n)
    return dsp.mix(x, wet * (np.max(np.abs(x)) / np.max(np.abs(wet))) * 10 ** (amount_db / 20.0))


def sheet(rng, length, lowest, time, brightness):
    """A steel sheet struck: many notes that do not agree, the high ones
    gone first, beating as the two halves of each mode differ a little."""
    frequencies, times, amounts = [], [], []
    for index, ratio in enumerate(SHEET_MODES):
        note = lowest * ratio * rng.uniform(0.985, 1.015)
        for split in (0.0, rng.uniform(0.8, 2.6)):
            frequencies.append(note + split)
            times.append(time / (1.0 + 0.55 * index) * rng.uniform(0.8, 1.2))
            amounts.append(brightness ** index * rng.uniform(0.6, 1.0))
    return dsp.modes(rng, length, frequencies, times, amounts)


def fire(rng, length):
    """Coals under a strong draught: a low roar that flutters, and spits."""
    t = dsp.seconds(length)
    n = len(t)
    roar = dsp.band(rng.standard_normal(n), 45, 260)
    rush = dsp.band(rng.standard_normal(n), 300, 1500)
    swell = dsp.band(rng.standard_normal(n), 0, 5)
    swell = 1.0 + 0.28 * swell / np.std(swell)
    y = roar / np.std(roar) * swell + 0.22 * rush / np.std(rush) * swell ** 2
    for _spit in range(int(length * 7)):
        at = int(rng.uniform(0.0, 1.0) * (n - 1200))
        snap = dsp.noise(rng, 0.02, 900, 6500) * dsp.decay(0.02, rng.uniform(0.001, 0.004))
        y[at:at + len(snap)] += snap / np.max(np.abs(snap)) * rng.uniform(0.4, 2.2)
    return y


def looped(x, overlap):
    """`x` shortened by `overlap` s so that its end runs into its start."""
    n = int(overlap * dsp.RATE)
    ramp = np.linspace(0.0, np.pi / 2.0, n)
    y = x[:-n].copy()
    y[:n] = x[:n] * np.sin(ramp) + x[-n:] * np.cos(ramp)
    return y


# --- the files ----------------------------------------------------------------------

def lids(put, read, rng):
    for index in range(3):
        lowest = rng.uniform(86.0, 104.0)
        ring = sheet(rng, 3.4, lowest, rng.uniform(0.95, 1.2), 0.95)
        ring *= np.minimum(dsp.seconds(3.4) / 0.004, 1.0)
        put("lid_ring", index, dsp.level(dsp.fade(ring, 0.0005, 1.0), -2.0))
        clash = dsp.pitch(dsp.from_onset(read("impacts/armor_%02d" % (index + 1)), 0.5), -5.0)
        slap = dsp.noise(rng, 0.09, 250, 5500) * dsp.decay(0.09, 0.012)
        thud = dsp.modes(rng, 0.4, [rng.uniform(52, 66)], [0.07], [1.0])
        strike = dsp.mix(dsp.level(clash, -3.0), dsp.level(slap, -5.0), dsp.level(thud, -3.0))
        put("lid_strike", index, dsp.level(dsp.fade(strike, 0.0005, 0.12), -1.0))
    for index in range(3):
        scrape = dsp.pitch(read("foley/slide_%02d" % (index + 1)), -3.0)
        # The sheet sings along with what it is dragged over.
        body = sheet(rng, 0.5, rng.uniform(140.0, 175.0), 0.12, 0.8)
        n = len(scrape) + len(body)
        sung = np.fft.irfft(np.fft.rfft(scrape, n) * np.fft.rfft(body, n), n)
        drag = dsp.mix(dsp.level(dsp.band(scrape, 120, 5000), -8.0), dsp.level(sung, -3.0))
        put("lid_drag", index, dsp.loudness(dsp.fade(drag[:int(0.95 * dsp.RATE)], 0.03, 0.3), -16.0))
    for index in range(5):
        # A handful of wet clay slapped down and pressed home.
        slap = dsp.mix(
            dsp.modes(rng, 0.22, [rng.uniform(85, 130), rng.uniform(190, 260)], [0.035, 0.018], [1.0, 0.5]),
            dsp.noise(rng, 0.12, 200, rng.uniform(1300, 2100)) * dsp.decay(0.12, 0.02) * 0.9,
        )
        wet = dsp.band(dsp.from_onset(read("impacts/flesh_%02d" % (index % 4 + 1)), 0.2), 150, 1800)
        press = dsp.band(dsp.pitch(read("foley/cloth_%02d" % (index + 1)), -9.0), 80, 1200)
        clod = dsp.mix(dsp.level(slap, -3.0), dsp.level(wet, -9.0),
                       creature.delayed(dsp.level(press[:int(0.3 * dsp.RATE)], -13.0), 0.07))
        put("lid_pack", index, dsp.level(dsp.fade(clod, 0.001, 0.12), -3.0))


def vents(out_dir, put, rng):
    loop = looped(fire(rng, 6.8), 0.8)
    creature.write(out_dir, FOLDER, "vent_fire", dsp.loudness(loop, -15.0))
    for index in range(3):
        # Short of air it gulps, three or four times, each weaker, and is out.
        length = rng.uniform(2.3, 2.7)
        t = dsp.seconds(length)
        burn = fire(rng, length)[:len(t)]
        shape = np.zeros(len(t))
        at, strength, gap = 0.0, 1.0, rng.uniform(0.34, 0.42)
        while at < length - 0.3:
            since = np.maximum(t - at, 0.0)
            shape += strength * (t >= at) * np.minimum(since / 0.03, 1.0) * np.exp(-since / 0.16)
            at, strength, gap = at + gap, strength * 0.62, gap * 1.15
        gulp = dsp.band(burn * shape, 35, rng.uniform(700, 1000))
        thump = dsp.modes(rng, 0.5, [rng.uniform(44, 54)], [0.12], [1.0])
        hiss = dsp.noise(rng, length, 1500, 5000)[:len(t)] * np.minimum(t / 0.5, 1.0) * np.exp(-t / 0.7)
        choke = dsp.mix(dsp.level(gulp, -2.0), dsp.level(thump, -5.0), dsp.level(hiss, -20.0))
        put("vent_choke", index, dsp.level(dsp.fade(choke, 0.003, 0.5), -2.0))
    for index in range(3):
        # Stoked: the roar climbs and brightens, holds, and dies away.
        length = FLARE_UP + FLARE_HOLD + FLARE_DOWN
        t = dsp.seconds(length)
        up = np.clip(t / FLARE_UP, 0.0, 1.0) ** 1.6
        down = np.clip((length - t) / FLARE_DOWN, 0.0, 1.0) ** 1.8
        low = fire(rng, length)[:len(t)]
        bright = dsp.band(fire(rng, length)[:len(t)], 250, 3500)
        flare = dsp.level(low, -6.0) * (0.15 + 0.85 * up) * down
        flare += dsp.level(bright, -8.0) * up ** 2 * down ** 2
        put("vent_flare", index, dsp.level(dsp.fade(flare, 0.05, 0.4), -2.0))


def stones(put, read, rng):
    for index in range(3):
        # Over the edge, a strike, a deeper one, and then nothing.
        rim = dsp.pitch(dsp.from_onset(read("impacts/stone_%02d" % (index + 2)), 0.3), -3.0)
        out = dsp.level(dsp.band(rim, 120, 5000), -7.0)
        at = rng.uniform(0.75, 0.9)
        for depth, (drop, peak, high) in enumerate(((-5.0, -3.0, 2400.0), (-8.0, -10.0, 1100.0))):
            hit = dsp.pitch(dsp.from_onset(read("impacts/stone_%02d" % ((index + depth) % 3 + 2)), 0.3), drop)
            hit = echo(dsp.band(hit, 70, high), rng, 0.02, 0.35 + 0.2 * depth, -9.0 + 4.0 * depth, high)
            out = dsp.mix(out, creature.delayed(dsp.level(hit, peak), at))
            at += rng.uniform(1.15, 1.4)
        put("stone_fall", index, dsp.fade(out, 0.0005, 0.6))


def howls(put, rng):
    for index in range(3):
        length = rng.uniform(3.2, 3.8)
        t = dsp.seconds(length)
        low, high = rng.uniform(205.0, 235.0), rng.uniform(385.0, 430.0)
        rise = np.sin(np.minimum(t / (length * 0.3), 1.0) * np.pi / 2.0)
        sag = np.clip((t - length * 0.6) / (length * 0.4), 0.0, 1.0)
        waver = 1.0 + 0.012 * np.sin(2 * np.pi * rng.uniform(4.2, 5.2) * t) * rise
        pitch = (low + (high - low) * rise) * (1.0 - 0.3 * sag ** 1.3) * waver
        call = creature.formants(ashmaw.voice(rng, pitch, 0.18, 1.5), ashmaw.OPEN_THROAT, 1.0)
        call *= ashmaw.held(length, 0.35, 1.2)
        # The far side of a valley: no edge left on it, and the rim answers.
        far = echo(dsp.band(call, 120, 1100), rng, 0.25, 0.9, -8.0, 900)
        far = far[:int((length + 2.0) * dsp.RATE)]
        put("howl_far", index, dsp.level(dsp.fade(far, 0.05, 1.8), -2.0))


def printer(put, rng):
    for index in range(5):
        # The head of a small printer: a pin on paper over a hard roller.
        tap = dsp.modes(rng, 0.05, [rng.uniform(1900, 2500), rng.uniform(3300, 4300)], [0.004, 0.0025], [1.0, 0.6])
        paper = dsp.noise(rng, 0.03, 1500, 8000) * dsp.decay(0.03, 0.003)
        case = dsp.modes(rng, 0.05, [rng.uniform(420, 560)], [0.009], [0.5])
        put("printer_tick", index, dsp.level(dsp.fade(dsp.mix(tap, paper * 0.5, case), 0.0003, 0.015), -6.0))


def standing_men(put, read, rng):
    for index in range(3):
        # Iron falling full length on packed ash, and its loose parts after.
        thud = dsp.band(dsp.pitch(read("foley/land_%02d" % (index + 1)), -6.0), 30, 900)
        clank = dsp.pitch(read("drone/clatter_%02d" % (index + 1)), -4.0)
        second = creature.delayed(dsp.level(dsp.pitch(clank, -2.0)[:int(0.4 * dsp.RATE)], -15.0), rng.uniform(0.16, 0.22))
        fall = dsp.mix(dsp.level(thud, -1.5), dsp.level(clank, -7.0), second)
        # Level to the ear, not by their peaks: one clatter is much the sharpest.
        fall = dsp.fade(fall, 0.001, 0.2)
        heard = ear.db(np.max(ear.windows(ear.weighted(fall, dsp.RATE), dsp.RATE)))
        put("man_fall", index, fall * 10 ** ((MAN_FALL_DBA - heard) / 20.0))


def build(out_dir):
    """Writes every sound of the story under `out_dir`, from files already
    there."""
    rng = np.random.default_rng(412)

    def put(name, index, x):
        creature.write(out_dir, FOLDER, "%s_%02d" % (name, index + 1), x)

    def read(name):
        return creature.read(out_dir, name)

    lids(put, read, rng)
    vents(out_dir, put, rng)
    stones(put, read, rng)
    howls(put, rng)
    printer(put, rng)
    standing_men(put, read, rng)


if __name__ == "__main__":
    OUTPUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
    build(OUTPUT)
    print("built", len(os.listdir(os.path.join(OUTPUT, FOLDER))), "files in", os.path.join(OUTPUT, FOLDER))
