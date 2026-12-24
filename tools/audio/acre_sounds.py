#!/usr/bin/env python3
"""Builds the sounds Chapter 2 adds, for the farm called Cold Acre: roof
tiles underfoot and shot at, loose tin, the wind that gets up, a Standing Man
set on his feet, a coat, a note, a bandage, and an animal digging.

Every file is derived from recordings already under assets/audio (all CC0,
see assets/audio/README.md) or synthesised, so nothing has to be downloaded.
The result is the same on every run. creature_sounds.py calls build().
To rebuild only these:  python3 tools/audio/acre_sounds.py [<output>]
<output> defaults to assets/audio. Needs numpy.

Levels were set by measuring (tools/audio/measure_sets.py), not by ear.
"""
import os
import sys

import numpy as np

# Imported whole: these modules import one another while being loaded.
import build_sounds as dsp
import creature_sounds as creature

FOLDER = "story"
# What a roofing sheet of about 1 by 3 m rings at, over its lowest note.
TIN_MODES = [1.0, 1.37, 1.92, 2.31, 2.9, 3.44, 4.2, 5.05, 5.9, 7.1, 8.6, 10.4, 12.5, 15.2, 18.3]
# Over those lie the ones nobody can count, up to this, Hz.
WASH_NOTES = 140
WASH_TO = 6500.0
# How far apart an animal's strokes are, s: src/enemies has nine to a bout.
STROKE_SECONDS = 0.3
WIND_SECONDS = 14.0
# Standing a man up takes one player this long, s (field_marker_feel.tres).
LIFT_SECONDS = 2.5
# The engine fades a sound in the world in over the first block it mixes, up
# to 17 ms. A crack on the first sample is lost in that (8 dB of it, measured),
# so what begins with a blow begins this much late, s.
LEAD_SECONDS = 0.017
BLOWS = ("tile_step", "tile_burst", "tin_strike", "tin_ring", "roof_slam", "roof_ring", "dig_claw", "marker_seat")


# --- synthesis --------------------------------------------------------------------

def normal(x):
    return x / max(np.max(np.abs(x)), 1e-9)


def crack(rng, length, low, high, time):
    """A dry snap: no ring to it, gone in a few milliseconds."""
    snap = dsp.noise(rng, length, low, high) * dsp.decay(length, time)
    return normal(snap)


def shard(rng, length, lowest):
    """A piece of fired clay ticking against another: short, high, hollow."""
    notes = [lowest * ratio * rng.uniform(0.97, 1.03) for ratio in (1.0, 1.83, 2.71, 3.9)]
    ring = dsp.modes(rng, length, notes, [0.011, 0.007, 0.005, 0.003], [1.0, 0.7, 0.5, 0.3])
    return normal(ring + 0.5 * crack(rng, length, 2000, 9000, 0.0012))


def scatter(rng, length, count, make, early):
    """`count` of what `make` gives, thrown over `length` s, most of them
    soon and the late ones weak. `early` over 1 crowds the start."""
    y = np.zeros(int(length * dsp.RATE))
    for _ in range(count):
        share = rng.uniform(0.0, 1.0) ** early
        piece = make() * rng.uniform(0.25, 1.0) * (1.0 - 0.75 * share)
        at = int(share * (len(y) - 1))
        piece = piece[:len(y) - at]
        y[at:at + len(piece)] += piece
    return y


def wash(rng, turn, t, lowest, highest, time):
    """What makes a sheet a sheet and not a bell: so many notes that none can
    be told from the next. The high ones come up a moment after the blow, as
    the sheet passes it on to them, and are the first to go."""
    y = np.zeros(len(t))
    for share in np.linspace(0.0, 1.0, WASH_NOTES):
        note = lowest * (highest / lowest) ** (share + rng.uniform(-0.5, 0.5) / WASH_NOTES)
        comes = 0.002 + 0.03 * share
        dies = time * (1.0 - 0.72 * share) * rng.uniform(0.75, 1.25)
        y += (rng.uniform(0.4, 1.0) * 10 ** (-0.55 * share) * (1.0 - np.exp(-t / comes)) * np.exp(-t / dies)
              * np.sin(note * turn + rng.uniform(0, 6.28)))
    return normal(y)


def loose_sheet(rng, length, lowest, time, brightness, washes=0.0):
    """A big sheet of tin held on one side: struck, its many notes sag as it
    bends and it goes on flapping, so the ring comes and goes."""
    t = dsp.seconds(length)
    flap = rng.uniform(5.0, 7.5)
    bend = 0.035 * np.exp(-t / 0.22) + 0.012 * np.sin(2 * np.pi * flap * t) * np.exp(-t / (time * 0.8))
    turn = 2 * np.pi * np.cumsum(1.0 + bend) / dsp.RATE
    y = np.zeros(len(t))
    for index, ratio in enumerate(TIN_MODES):
        note = lowest * ratio * rng.uniform(0.98, 1.02)
        dies = time / (1.0 + 0.2 * index) * rng.uniform(0.8, 1.2)
        for split in (0.0, rng.uniform(1.0, 3.5)):
            y += (brightness ** index * rng.uniform(0.6, 1.0) * np.exp(-t / dies)
                  * np.sin((note + split) * turn + rng.uniform(0, 6.28)))
    breathes = 1.0 + 0.35 * np.exp(-t / time) * np.sin(2 * np.pi * flap * t + rng.uniform(0, 6.28))
    y = normal(y)
    if washes > 0.0:
        y += washes * wash(rng, turn, t, lowest * 4.0, WASH_TO, time)
    return normal(y * breathes * np.minimum(t / 0.002, 1.0))


def chatter(rng, length, first_gap, lowest):
    """The free edge against its nails: ticks that crowd as they weaken."""
    y = np.zeros(int((length + 0.12) * dsp.RATE))
    at, gap, strength = rng.uniform(0.03, 0.06), first_gap, 1.0
    while at < length and strength > 0.02:
        notes = [lowest * ratio * rng.uniform(0.96, 1.04) for ratio in (1.0, 1.6, 2.7, 4.1)]
        tick = dsp.modes(rng, 0.1, notes, [0.03, 0.02, 0.012, 0.007], [0.6, 1.0, 0.7, 0.4])
        tick += 0.6 * crack(rng, 0.1, 1200, 7000, 0.002)
        start = int(at * dsp.RATE)
        y[start:start + len(tick)] += normal(tick) * strength * rng.uniform(0.7, 1.0)
        at += gap * rng.uniform(0.8, 1.2)
        gap = max(gap * 0.88, 0.024)
        strength *= 0.86
    return y


def stick_slip(rng, length, start, end, low, high):
    """Something heavy turning in a tight hole: small jerks at a rate that
    slides from `start` to `end` a second, heard through what carries it."""
    y = np.zeros(int(length * dsp.RATE))
    at = 0.0
    while at < length - 0.03:
        share = at / length
        jerk = crack(rng, 0.02, low, high, 0.0025) * rng.uniform(0.5, 1.0)
        first = int(at * dsp.RATE)
        jerk = jerk[:len(y) - first]
        y[first:first + len(jerk)] += jerk
        at += 1.0 / (start + (end - start) * share) * rng.uniform(0.85, 1.15)
    return y


def through(x, body):
    """`x` heard through a thing that answers like `body`."""
    n = len(x) + len(body)
    return np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(body, n), n)


def round_noise(rng, n, shape):
    """`n` samples of noise with no seam from its end to its start. `shape`:
    how much of each frequency (Hz) there is."""
    spectrum = np.fft.rfft(rng.standard_normal(n)) * shape(np.fft.rfftfreq(n, 1.0 / dsp.RATE))
    x = np.fft.irfft(spectrum, n)
    return x / np.std(x)


def hump(low, high):
    """For round_noise(): what lies between two frequencies, softly."""
    def shape(f):
        up = 1.0 - 1.0 / np.sqrt(1.0 + (f / low) ** 4)
        return up / np.sqrt(1.0 + (f / high) ** 4)
    return shape


# --- the files ----------------------------------------------------------------------

def tiles(put, read, rng):
    for index in range(5):
        # One tile gives under the boot, now and then a second beside it.
        # It gives as the weight comes onto it, not before.
        sole = dsp.band(read("footsteps/stone_%02d" % (index + 1)), 70, 900)
        sole = sole[max(int(np.argmax(np.abs(sole))) - int(0.006 * dsp.RATE), 0):]
        snaps = 0.85 * crack(rng, 0.05, 1100, 7500, rng.uniform(0.0022, 0.0036))
        late = creature.delayed(crack(rng, 0.04, 1500, 8000, 0.002) * rng.uniform(0.3, 0.6), rng.uniform(0.028, 0.06))
        body = shard(rng, 0.06, rng.uniform(850, 1250))
        y = dsp.mix(dsp.level(sole, -9.0), dsp.level(dsp.mix(snaps, late, 0.7 * body), -2.0))
        put("tile_step", index, dsp.level(dsp.fade(y, 0.0008, 0.08), -2.0))
    for index in range(4):
        grit = scatter(rng, 0.34, 26, lambda: shard(rng, 0.03, rng.uniform(1700, 3600)), 1.7)
        dust = dsp.grains(rng, 0.34, 45, 1500, 7000, 0.12)
        put("tile_grit", index, dsp.level(dsp.fade(dsp.mix(normal(grit), 0.5 * normal(dust)), 0.004, 0.1), -5.0))
    for index in range(4):
        # A round goes through it: it bursts, and the bits come down.
        burst = crack(rng, 0.12, 700, 9000, rng.uniform(0.006, 0.009))
        slap = dsp.modes(rng, 0.12, [rng.uniform(190, 260), rng.uniform(620, 840)], [0.012, 0.016], [1.0, 0.8])
        stone = dsp.band(dsp.pitch(read("impacts/stone_%02d" % (index + 1)), 3.0), 500)
        y = dsp.mix(dsp.level(burst, -2.0), dsp.level(slap, -6.0), dsp.level(stone, -8.0))
        put("tile_burst", index, dsp.level(dsp.fade(y, 0.0004, 0.1), -1.0))
    for index in range(4):
        fall = scatter(rng, 0.85, 22, lambda: shard(rng, 0.07, rng.uniform(950, 2600)), 0.9)
        put("tile_fall", index, dsp.level(dsp.fade(fall, 0.05, 0.2), -4.0))


def tin(put, read, rng):
    for index in range(5):
        # The round goes through: a hard clank, nearly a clap.
        clank = dsp.pitch(read("impacts/metal_%02d" % (index + 1)), -6.0)
        clap = crack(rng, 0.08, 500, 7500, 0.007)
        put("tin_strike", index, dsp.level(dsp.fade(
            dsp.mix(dsp.level(clank, -7.0), dsp.level(clap, -2.0)), 0.0004, 0.12), -1.0))
    for index in range(4):
        ring = loose_sheet(rng, 3.0, rng.uniform(88, 112), rng.uniform(1.0, 1.3), 0.97, 0.9)
        put("tin_ring", index, dsp.level(dsp.fade(ring, 0.0005, 1.0), -2.0))
    for index in range(4):
        buzz = chatter(rng, 1.1, rng.uniform(0.075, 0.1), rng.uniform(560, 760))
        put("tin_rattle", index, dsp.level(dsp.fade(buzz, 0.001, 0.2), -4.0))


def roof(put, rng):
    for index in range(4):
        # Four square metres coming down flat: the air under it, then the tin.
        air = dsp.modes(rng, 0.6, [rng.uniform(42, 52), rng.uniform(74, 92)], [0.11, 0.07], [1.0, 0.7])
        crash = crack(rng, 0.3, 260, 5200, rng.uniform(0.026, 0.036))
        second = creature.delayed(crack(rng, 0.2, 400, 6000, 0.016) * rng.uniform(0.35, 0.55), rng.uniform(0.045, 0.08))
        y = dsp.mix(dsp.level(air, -5.0), dsp.level(dsp.mix(crash, second), -2.0))
        put("roof_slam", index, dsp.level(dsp.fade(y, 0.0008, 0.15), -1.0))
    for index in range(4):
        ring = loose_sheet(rng, 3.8, rng.uniform(56, 70), rng.uniform(1.2, 1.5), 0.97, 0.7)
        put("roof_ring", index, dsp.level(dsp.fade(ring, 0.001, 1.3), -2.0))
    for index in range(4):
        # It bounces and settles against the battens.
        shake = chatter(rng, 1.3, rng.uniform(0.11, 0.15), rng.uniform(330, 430))
        body = loose_sheet(rng, 0.5, rng.uniform(120, 150), 0.12, 0.92)
        y = dsp.mix(dsp.level(shake, -4.0), dsp.level(through(shake, body), -4.0)[:int(1.6 * dsp.RATE)])
        put("roof_rattle", index, dsp.level(dsp.fade(y, 0.002, 0.3), -3.0))


def wind(out_dir, put, rng):
    n = int(WIND_SECONDS * dsp.RATE)
    t = np.arange(n) / dsp.RATE

    def slow(turns, depth):
        """Comes and goes `turns` times and again, and ends as it began."""
        y = sum(np.sin(2 * np.pi * k * t / WIND_SECONDS + rng.uniform(0, 6.28)) / 1.4 ** i
                for i, k in enumerate(turns))
        return np.exp(depth * y / np.std(y))

    # Air over open ground, in the ruin's gaps, and what it drives before it.
    y = 1.0 * round_noise(rng, n, hump(70, 210)) * slow((2, 3, 7), 0.22)
    y += 0.62 * round_noise(rng, n, hump(260, 620)) * slow((3, 5, 11), 0.36)
    y += 0.2 * round_noise(rng, n, hump(900, 2100)) * slow((3, 5, 13), 0.5)
    y += 0.05 * round_noise(rng, n, hump(3600, 7000)) * slow((5, 9, 17), 0.6)
    creature.write(out_dir, FOLDER, "wind_bed", dsp.loudness(y, -17.0))
    for index in range(4):
        # One gust going by: it comes on, leans, and lets go, and what it
        # finds to whistle on goes up with it and down again.
        length = rng.uniform(3.4, 4.4)
        s = dsp.seconds(length)
        peak = length * rng.uniform(0.34, 0.44)
        rise = np.clip(s / peak, 0.0, 1.0)
        sink = np.clip((s - peak) / (length - peak), 0.0, 1.0)
        swell = np.sin(np.pi / 2 * rise) ** 2 * np.cos(np.pi / 2 * sink) ** 1.6
        low = dsp.noise(rng, length, 80, 420)[:len(s)]
        high = dsp.noise(rng, length, 500, 1700)[:len(s)]
        note = 330.0 + 260.0 * swell + 14.0 * np.sin(2 * np.pi * 2.3 * s)
        waver = np.cumsum(dsp.band(rng.standard_normal(len(s)), 0, 40))
        whistle = np.sin(2 * np.pi * np.cumsum(note) / dsp.RATE + 2.5 * normal(waver)) * swell ** 3
        breath = 1.0 + 0.5 * normal(dsp.band(rng.standard_normal(len(s)), 0, 6))
        y = normal(low) * swell + 0.5 * normal(high) * swell ** 2
        put("gust_air", index, dsp.level(dsp.fade(y * breath + 0.05 * whistle, 0.2, 0.5), -3.0))
    for index in range(3):
        # Ash carried along the ground and thrown at the walls.
        length = 3.2
        s = dsp.seconds(length)
        swell = np.sin(np.pi * np.clip((s - 0.3) / 2.8, 0, 1)) ** 2
        sand = dsp.grains(rng, length, 2600, 2200, 9000, 9.0)[:len(s)]
        hiss = dsp.noise(rng, length, 2500, 8000)[:len(s)]
        flutter = 1.0 + 0.6 * normal(dsp.band(rng.standard_normal(len(s)), 0, 9))
        put("gust_ash", index, dsp.level((normal(sand) + 0.35 * normal(hiss)) * swell * flutter, -6.0))


def standing_up(put, read, rng):
    for index in range(4):
        # His foot goes home in the packed ash.
        thud = dsp.band(dsp.pitch(read("foley/land_%02d" % (index % 3 + 1)), -4.0), 35, 700)
        clank = dsp.pitch(read("impacts/armor_%02d" % (index + 1)), -7.0)
        y = dsp.mix(dsp.level(thud, -3.0), creature.delayed(dsp.level(clank, -7.0), 0.012))
        put("marker_seat", index, dsp.level(dsp.fade(y, 0.001, 0.15), -2.0))
    for index in range(3):
        # Old iron takes the weight.
        jerks = stick_slip(rng, 0.62, rng.uniform(70, 90), rng.uniform(24, 34), 300, 4200)
        frame = dsp.modes(rng, 0.3, [rng.uniform(235, 280), 517, 893, 1420, 2210],
                          [0.05, 0.04, 0.03, 0.02, 0.012], [0.8, 1.0, 0.8, 0.5, 0.3])
        shape = np.sin(np.pi * np.linspace(0, 1, len(jerks)) ** 0.7)
        put("marker_creak", index, dsp.level(dsp.fade(through(jerks * shape, frame), 0.02, 0.2), -4.0))
    for index in range(3):
        # And the ash is trodden in round it.
        tread = dsp.band(dsp.pitch(read("footsteps/dirt_%02d" % (index + 1)), -3.0), 90, 3000)
        again = dsp.band(dsp.pitch(read("footsteps/dirt_%02d" % (index + 4)), -2.0), 90, 3000)
        y = dsp.mix(creature.delayed(dsp.level(tread, -4.0), 0.34), creature.delayed(dsp.level(again, -6.0), 0.78))
        put("marker_tread", index, dsp.fade(y, 0.001, 0.1))


def cloth_and_paper(put, read, rng):
    for index in range(4):
        # A stiff winter coat turned over: heavy, slow, two folds of it.
        first = dsp.band(dsp.pitch(read("foley/cloth_%02d" % (index + 1)), -7.0), 90, 1900)
        second = dsp.band(dsp.pitch(read("foley/cloth_%02d" % ((index + 2) % 6 + 1)), -5.0), 110, 2600)
        drop = dsp.band(read("foley/land_%02d" % (index % 3 + 1)), 60, 420)
        y = dsp.mix(dsp.level(first, -4.0), creature.delayed(dsp.level(second, -6.0), rng.uniform(0.34, 0.44)),
                    creature.delayed(dsp.level(drop, -15.0), rng.uniform(0.78, 0.86)))
        put("coat_turn", index, dsp.loudness(dsp.fade(y, 0.05, 0.2), -19.0))
    for index in range(3):
        ash = dsp.grains(rng, 0.9, 120, 1200, 6000, 0.35)
        put("coat_ash", index, dsp.level(dsp.fade(ash, 0.1, 0.2), -8.0))
    for index in range(4):
        # Thin stiff paper: hundreds of tiny buckles, in two or three pulls.
        length = rng.uniform(0.62, 0.8)
        y = np.zeros(int(length * dsp.RATE))
        for pull in range(rng.integers(2, 4)):
            part = scatter(rng, 0.24, 90, lambda: crack(rng, 0.008, rng.uniform(900, 2200), 9500, 0.0007), 1.1)
            y = dsp.mix(y, creature.delayed(part * rng.uniform(0.6, 1.0), pull * length / 3.2))
        sheet = dsp.modes(rng, 0.04, [640, 1180, 2050], [0.008, 0.006, 0.004], [0.7, 1.0, 0.8])
        y = dsp.mix(normal(y), 0.5 * normal(through(y, sheet)))[:int(length * dsp.RATE)]
        put("paper_crackle", index, dsp.level(dsp.fade(y, 0.01, 0.12), -5.0))
    for index in range(3):
        slide = dsp.noise(rng, 0.3, 1700, 7000)
        slide *= np.sin(np.pi * np.linspace(0, 1, len(slide))) ** 1.5
        put("paper_slide", index, dsp.level(creature.delayed(slide, rng.uniform(0.0, 0.12)), -10.0))
    for index in range(3):
        # A strip torn off a roll of bandage: thread after thread, faster.
        rip = stick_slip(rng, 0.42, rng.uniform(80, 110), rng.uniform(240, 300), 700, 7000)
        rip *= np.linspace(0.45, 1.0, len(rip))
        put("dress_tear", index, dsp.level(dsp.fade(rip, 0.01, 0.03), -5.0))
    for index in range(4):
        # Wound round twice and pulled tight.
        y = np.zeros(1)
        for turn in range(3):
            cloth = dsp.pitch(read("foley/cloth_%02d" % ((index + turn * 2) % 6 + 1)), 2.0 - turn)
            y = dsp.mix(y, creature.delayed(dsp.level(dsp.band(cloth, 250, 5500), -4.0 - turn), 0.5 + 0.38 * turn))
        put("dress_wrap", index, dsp.loudness(dsp.fade(y, 0.002, 0.15), -20.0))


def digging(put, read, rng):
    for index in range(5):
        # One stroke, quick and careful: claws set, a scoop drawn back.
        claws = np.zeros(1)
        for claw in range(3):
            tick = crack(rng, 0.03, 1300, 6000, 0.0022) * rng.uniform(0.5, 1.0)
            claws = dsp.mix(claws, creature.delayed(tick, 0.006 * claw + rng.uniform(0, 0.004)))
        put("dig_claw", index, dsp.level(dsp.fade(claws, 0.0005, 0.01), -4.0))
        length = STROKE_SECONDS * rng.uniform(0.7, 0.85)
        s = dsp.seconds(length)
        draw = np.sin(np.pi * (s / length) ** 0.7) ** 1.4
        scoop = normal(dsp.noise(rng, length, 260, 1500)[:len(s)]) * draw
        grit = normal(dsp.grains(rng, length, 70, 900, 5000, 0.2)[:len(s)]) * draw
        earth = dsp.band(dsp.pitch(read("footsteps/dirt_%02d" % (index + 1)), -4.0), 90, 1400)[:len(s)]
        put("dig_ash", index, dsp.level(dsp.fade(
            dsp.mix(scoop, 0.45 * grit, 0.8 * normal(earth)), 0.004, 0.05), -3.0))
    for index in range(4):
        # The tin it digs beside trembles with it, no more than that.
        hum = loose_sheet(rng, 0.7, rng.uniform(150, 185), 0.14, 0.9)
        tap = chatter(rng, 0.3, 0.07, rng.uniform(520, 640))
        put("dig_tin", index, dsp.level(dsp.fade(
            dsp.mix(normal(dsp.band(hum, 120, 1800)), 0.25 * normal(tap)), 0.01, 0.25), -5.0))


def lifting(put, rng):
    """A Standing Man on his way up, for as long as it takes one pair of hands."""
    length = LIFT_SECONDS
    s = dsp.seconds(length)
    n = len(s)
    for index in range(3):
        # Old iron groans as the weight comes off the ground and onto it: slow
        # jerks that crowd toward the top, in two or three long heaves.
        heaves = rng.uniform(2.1, 2.9)
        pull = 0.4 + 0.6 * np.sin(np.pi * (heaves * s / length + rng.uniform(0.0, 0.15)) % np.pi) ** 2
        jerks = stick_slip(rng, length, rng.uniform(16, 22), rng.uniform(46, 60), 260, 3600)[:n] * pull
        frame = dsp.modes(rng, 0.34, [rng.uniform(205, 245), 431, 768, 1240, 1960],
                          [0.07, 0.05, 0.035, 0.022, 0.014], [0.9, 1.0, 0.7, 0.45, 0.25])
        groan = through(jerks, frame)[:n]
        put("lift_creak", index, dsp.level(dsp.fade(groan, 0.05, 0.35), -4.0))
    for index in range(3):
        # His foot turns in the ash and pushes a little heap of it before it;
        # what lay on him runs off, most of it at first.
        drag = normal(dsp.noise(rng, length, 110, 900)[:n])
        waver = 1.0 + 0.45 * normal(dsp.band(rng.standard_normal(n), 0, 5))
        grit = normal(dsp.grains(rng, length, 260, 1300, 6500, 6.0)[:n])
        off = normal(dsp.grains(rng, length, 320, 2200, 8000, 0.8)[:n])
        swell = np.sin(np.pi * np.clip(s / length, 0.0, 1.0)) ** 0.6
        y = (drag * waver + 0.5 * grit) * swell + 0.4 * off * np.exp(-s / 0.9)
        put("lift_ash", index, dsp.level(dsp.fade(y, 0.08, 0.4), -5.0))


def build(out_dir):
    """Writes every sound of the farm under `out_dir`, from files already
    there."""
    rng = np.random.default_rng(1207)

    def put(name, index, x):
        if name in BLOWS:
            x = creature.delayed(x, LEAD_SECONDS)
        creature.write(out_dir, FOLDER, "%s_%02d" % (name, index + 1), x)

    def read(name):
        return creature.read(out_dir, name)

    tiles(put, read, rng)
    tin(put, read, rng)
    roof(put, rng)
    wind(out_dir, put, rng)
    standing_up(put, read, rng)
    cloth_and_paper(put, read, rng)
    digging(put, read, rng)
    # Last: whatever draws on `rng` before the others changes them.
    lifting(put, rng)


if __name__ == "__main__":
    OUTPUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
    build(OUTPUT)
    print("built", len(os.listdir(os.path.join(OUTPUT, FOLDER))), "files in", os.path.join(OUTPUT, FOLDER))
