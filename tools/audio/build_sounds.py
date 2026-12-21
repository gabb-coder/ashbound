#!/usr/bin/env python3
"""Builds the game's sound files under assets/audio/.

Recorded sounds are cut from CC0 packs (see assets/audio/README.md for where
each file comes from); the rest are synthesised here. Last, creature_sounds.py
derives the sounds of bodies being hurt from the files just written.
Everything is written as 44.1 kHz 16-bit mono WAV, trimmed, faded and
levelled so that the mix is decided in the game's SoundSet resources and not
by the files.

Usage:  python3 tools/audio/build_sounds.py <downloads> <output>

<downloads> holds the unpacked packs, one folder each:
  firearm/  steps/  impact/  owlish/  sfx100/  metal-impact/  reload-a/  reload-b/
Needs ffmpeg and numpy. The result is the same on every run.
"""
import os
import subprocess
import sys
import wave

import numpy as np

import creature_sounds

RATE = 44100
SOURCES = sys.argv[1] if len(sys.argv) > 1 else "downloads"
OUT = sys.argv[2] if len(sys.argv) > 2 else "assets/audio"

FIREARM = "firearm/Prepared SFX Library/"
OWL = "owlish/"
SFX = "sfx100/sfx100v2_"
CLOTH = OWL + "Cloth, Rustle/"


# --- reading, shaping and writing -------------------------------------------

def load(name):
    """A source file as mono samples at RATE."""
    path = os.path.join(SOURCES, name)
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", path, "-ar", str(RATE), "-ac", "2", "-f", "f32le", "-"],
        capture_output=True, check=True,
    ).stdout
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).mean(axis=1).astype(np.float64)


def cut(x, start, length):
    first = max(int(start * RATE), 0)
    return x[first:first + int(length * RATE)].copy()


def onset(x, share=0.2):
    """Seconds to the first sample at `share` of the peak."""
    return int(np.argmax(np.abs(x) >= np.max(np.abs(x)) * share)) / RATE


def from_onset(x, length, lead=0.003, share=0.2):
    return cut(x, onset(x, share) - lead, length)


def fade(x, fade_in=0.002, fade_out=0.03):
    y = x.copy()
    a = min(int(fade_in * RATE), len(y))
    b = min(int(fade_out * RATE), len(y))
    if a > 0:
        y[:a] *= np.linspace(0.0, 1.0, a)
    if b > 0:
        y[-b:] *= np.linspace(1.0, 0.0, b) ** 2
    return y


def level(x, peak_db=-1.0):
    return x * (10 ** (peak_db / 20.0) / max(np.max(np.abs(x)), 1e-9))


def loudness(x, rms_db):
    """Levels by the loudest 50 ms instead of by the peak, for soft sounds."""
    window = int(0.05 * RATE)
    frames = x[:len(x) // window * window].reshape(-1, window)
    rms = np.sqrt(np.max(np.mean(frames ** 2, axis=1))) if len(frames) else np.sqrt(np.mean(x ** 2))
    y = x * (10 ** (rms_db / 20.0) / max(rms, 1e-9))
    return y / max(1.0, np.max(np.abs(y)) / 0.94)


def band(x, low=0.0, high=0.0, order=2):
    """Zero-phase Butterworth-shaped band limits, Hz. 0 leaves an end open."""
    spectrum = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    shape = np.ones_like(f)
    if high > 0:
        shape /= np.sqrt(1.0 + (f / high) ** (2 * order))
    if low > 0:
        shape *= 1.0 - 1.0 / np.sqrt(1.0 + (f / low) ** (2 * order))
    return np.fft.irfft(spectrum * shape, len(x))


def pitch(x, semitones):
    ratio = 2.0 ** (semitones / 12.0)
    positions = np.arange(0, len(x) - 1, ratio)
    return np.interp(positions, np.arange(len(x)), x)


def mix(*parts):
    y = np.zeros(max(len(p) for p in parts))
    for p in parts:
        y[:len(p)] += p
    return y


def save(folder, name, x):
    os.makedirs(os.path.join(OUT, folder), exist_ok=True)
    samples = np.clip(x, -1.0, 1.0)
    with wave.open(os.path.join(OUT, folder, name + ".wav"), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes((samples * 32767.0).astype("<i2").tobytes())


# --- synthesis ----------------------------------------------------------------

def seconds(length):
    return np.arange(int(length * RATE)) / RATE


def noise(rng, length, low=0.0, high=0.0, order=2):
    return band(rng.standard_normal(int(length * RATE)), low, high, order)


def decay(length, time):
    """Falls to 1/e in `time` seconds."""
    return np.exp(-seconds(length) / time)


def modes(rng, length, frequencies, times, amounts):
    t = seconds(length)
    y = np.zeros(len(t))
    for frequency, time, amount in zip(frequencies, times, amounts):
        y += amount * np.sin(2 * np.pi * frequency * t + rng.uniform(0, 6.28)) * np.exp(-t / time)
    return y


def grains(rng, length, count, low, high, time):
    """Scattered ticks, thinning out: falling grit."""
    y = np.zeros(int(length * RATE))
    for _ in range(count):
        at = int(rng.uniform(0, 1) ** 1.6 * (len(y) - 400))
        tick = noise(rng, 0.006, low, high) * decay(0.006, 0.0015) * rng.uniform(0.2, 1.0)
        y[at:at + len(tick)] += tick[:len(y) - at]
    return y * decay(length, time)


def dirt_thud(rng, texture):
    """A round into soil: a dull thump, a puff, then grit."""
    thump = modes(rng, 0.25, [rng.uniform(70, 110), rng.uniform(130, 180)], [0.035, 0.02], [1.3, 0.6])
    puff = noise(rng, 0.25, 150, rng.uniform(1100, 1700)) * decay(0.25, 0.035) * 0.9
    grit = grains(rng, 0.45, 40, 700, 3200, 0.12) * 0.2
    return mix(thump, puff, grit, level(band(texture, 0, 3500), -20.0))


def fly_by(rng):
    """A supersonic round passing: its crack, then the hiss dropping away."""
    crack = noise(rng, 0.03, 900, 9000) * decay(0.03, rng.uniform(0.0025, 0.004))
    crack[:8] *= np.linspace(0.0, 1.0, 8)
    length = rng.uniform(0.22, 0.3)
    t = seconds(length)
    centre = rng.uniform(2600, 3400) * np.exp(-t / 0.16) + 900
    hiss = np.sin(2 * np.pi * np.cumsum(centre) / RATE) * 0.25 + noise(rng, length, 1200, 5000) * 0.6
    hiss *= np.exp(-t / rng.uniform(0.05, 0.08)) * np.minimum(t / 0.004, 1.0)
    return mix(crack, hiss * 0.5)


def hum():
    """Two seconds that loop: transformer hum, a fan and a faint whine."""
    t = seconds(2.0)
    y = np.zeros(len(t))
    for harmonic, amount in [(1, 1.0), (2, 0.55), (3, 0.3), (4, 0.12), (6, 0.06)]:
        y += amount * np.sin(2 * np.pi * 60.0 * harmonic * t)
    y *= 1.0 + 0.08 * np.sin(2 * np.pi * 1.5 * t)
    y += 0.05 * np.sin(2 * np.pi * 1890.0 * t) * (1.0 + 0.3 * np.sin(2 * np.pi * 0.5 * t))
    rng = np.random.default_rng(60)
    air = np.fft.rfft(rng.standard_normal(len(t)))
    f = np.fft.rfftfreq(len(t), 1.0 / RATE)
    air *= 1.0 / (1.0 + (f / 700.0) ** 2) * (f > 80)
    return y + 0.35 * level(np.fft.irfft(air, len(t)), 0.0)


def servo(rng, start, end, length):
    """A motor driven hard for a moment: a whine that slides, with gear noise."""
    t = seconds(length)
    frequency = start + (end - start) * (t / length) ** rng.uniform(0.6, 1.4)
    phase = 2 * np.pi * np.cumsum(frequency) / RATE
    tone = np.sin(phase) + 0.4 * np.sin(2 * phase) + 0.2 * np.sin(3.01 * phase)
    teeth = 0.5 + 0.5 * np.sign(np.sin(phase * rng.uniform(0.11, 0.14)))
    grind = noise(rng, length, 800, 4500) * 0.35 * teeth
    shape = np.minimum(t / 0.015, 1.0) * np.minimum((length - t) / 0.06, 1.0)
    return band((tone * 0.6 + grind) * shape, 150, 6000)


# --- the files ----------------------------------------------------------------

def weapons():
    near = load(FIREARM + "SKS/U_14P.wav")
    for index, at in enumerate([3.58, 6.75, 10.21, 13.29, 16.77]):
        shot = from_onset(cut(near, at - 0.1, 1.2), 0.75, share=0.3)
        save("weapons/rifle", "shot_%02d" % (index + 1), level(fade(shot, 0.0005, 0.35), -0.5))
    far = load(FIREARM + "SKS/U_19P.wav")
    for index, at in enumerate([2.61, 8.02, 12.79]):
        tail = band(cut(far, at + 0.04, 1.9), 60, 2600)
        save("weapons/rifle", "tail_%02d" % (index + 1), level(fade(tail, 0.03, 0.9), -4.0))

    a = load("reload-a/assaultriflereload1_0.wav")
    g = load("reload-a/gunreload1.wav")
    lock = load(SFX + "lock_open_01.ogg")
    clicks = [load(SFX + "switch_01.ogg"), load(SFX + "switch_02.ogg"), load("reload-b/clipload2.wav")]
    for index, click in enumerate(clicks):
        save("weapons/rifle", "dry_%02d" % (index + 1), level(fade(from_onset(click, 0.12), 0.0005, 0.05), -6.0))
    cues = {
        "mag_out": [cut(a, 0.12, 0.34), cut(g, 0.07, 0.32), cut(lock, 0.03, 0.2)],
        "mag_in": [cut(a, 1.03, 0.17), load("reload-b/clipload1.wav"), load("reload-b/singlebullet1.wav")],
        "bolt": [cut(a, 1.2, 0.36), cut(g, 1.27, 0.31), cut(lock, 0.25, 0.39)],
    }
    for name, takes in cues.items():
        for index, take in enumerate(takes):
            save("weapons/rifle", "%s_%02d" % (name, index + 1), level(fade(take, 0.003, 0.05), -3.0))

    rng = np.random.default_rng(556)
    for index in range(4):
        save("rounds", "fly_by_%02d" % (index + 1), level(fade(fly_by(rng), 0.0, 0.03), -2.0))


def impacts():
    q = "impact/qubodupImpact/qubodupImpact"
    recorded = {
        "flesh": [q + "Meat01.flac", q + "Meat02.flac", OWL + "Impacts/fruit1.wav", OWL + "Impacts/fruit3.wav"],
        "armor": ["metal-impact/thud2.wav", "metal-impact/thud3.wav", OWL + "Impacts/clamour5.wav",
                  SFX + "metal_hit_01.ogg"],
        "metal": ["metal-impact/clink1_0.wav", "metal-impact/clink2.wav", "metal-impact/clink3.wav",
                  "metal-impact/bing1.wav", q + "Metal.flac"],
        "stone": [q + "Stone.flac", SFX + "stones_01.ogg", SFX + "stones_02.ogg", SFX + "stones_03.ogg"],
        "wood": [q + "Wood.flac", SFX + "wood_hit_01.ogg", SFX + "wood_hit_02.ogg", SFX + "wood_hit_03.ogg"],
    }
    for surface, names in recorded.items():
        for index, name in enumerate(names):
            take = from_onset(load(name), 0.5)
            save("impacts", "%s_%02d" % (surface, index + 1), level(fade(take, 0.0005, 0.12), -1.0))
    rng = np.random.default_rng(7)
    textures = ["steps/gravel.ogg", "steps/mud02.ogg", OWL + "Footsteps/grassy-footstep2.wav",
                OWL + "Footsteps/grassy-footstep3.wav"]
    for index, name in enumerate(textures):
        texture = pitch(from_onset(load(name), 0.4, share=0.1), -4.0)
        save("impacts", "dirt_%02d" % (index + 1), level(fade(dirt_thud(rng, texture), 0.0005, 0.1), -1.0))


def footsteps():
    grass = load(OWL + "Footsteps/grass_footsteps.wav")
    for index, at in enumerate([0.04, 0.6, 1.14, 1.7, 2.24, 2.84, 3.36]):
        step = band(cut(grass, at, 0.44), 70)
        save("footsteps", "dirt_%02d" % (index + 1), loudness(fade(step, 0.01, 0.1), -20.0))
    recorded = {
        "stone": [OWL + "Footsteps/hard-footstep%d.wav" % n for n in (1, 2, 3, 4)] + ["steps/stone01.ogg"],
        "wood": ["steps/wood01.ogg", "steps/wood03.ogg", SFX + "footstep_wood_01.ogg",
                 SFX + "footstep_wood_03.ogg", SFX + "footstep_wood_04.ogg"],
        "metal": [OWL + "Impacts/alt-toasterstep%d.wav" % n for n in (1, 2, 3, 4)],
    }
    for surface, names in recorded.items():
        for index, name in enumerate(names):
            step = band(from_onset(load(name), 0.4, lead=0.01, share=0.1), 60)
            save("footsteps", "%s_%02d" % (surface, index + 1), loudness(fade(step, 0.003, 0.1), -18.0))


def foley():
    cloth = [
        (CLOTH + "320138__owlstorm__blanket-movement-2.wav", 0.84, 0.4),
        (CLOTH + "320138__owlstorm__blanket-movement-2.wav", 1.2, 0.36),
        (CLOTH + "320144__owlstorm__blanket-movement-6.wav", 0.1, 0.42),
        (CLOTH + "320144__owlstorm__blanket-movement-6.wav", 0.55, 0.42),
        (CLOTH + "320142__owlstorm__blanket-movement-4.wav", 0.5, 0.38),
        (CLOTH + "320142__owlstorm__blanket-movement-4.wav", 1.3, 0.38),
    ]
    for index, (name, at, length) in enumerate(cloth):
        rustle = band(cut(load(name), at, length), 150)
        save("foley", "cloth_%02d" % (index + 1), loudness(fade(rustle, 0.08, 0.14), -20.0))
    for index, number in enumerate((1, 8, 4, 3)):
        rattle = band(from_onset(load(OWL + "Impacts/clamour%d.wav" % number), 0.32), 500)
        save("foley", "rattle_%02d" % (index + 1), level(fade(rattle, 0.002, 0.12), -6.0))
    for index, number in enumerate((2, 3, 4)):
        thud = band(pitch(from_onset(load(OWL + "Footsteps/step%d.wav" % number), 0.3, lead=0.01), -5.0), 40, 1800)
        save("foley", "land_%02d" % (index + 1), level(fade(thud, 0.003, 0.12), -2.0))
    scrapes = [(OWL + "Impacts/scrape1.wav", 0.02, 0.56), (OWL + "Impacts/scrape2.wav", 0.14, 0.6),
               (OWL + "Impacts/scrape3.wav", 1.66, 0.62)]
    for index, (name, at, length) in enumerate(scrapes):
        scrape = band(cut(load(name), at, length), 120)
        save("foley", "slide_%02d" % (index + 1), loudness(fade(scrape, 0.03, 0.2), -18.0))


def drone():
    save("drone", "hum", level(hum(), -6.0))
    rng = np.random.default_rng(21)
    for index in range(4):
        start = rng.uniform(380, 520)
        whine = servo(rng, start, start * rng.uniform(1.5, 1.9), rng.uniform(0.2, 0.3))
        save("drone", "servo_%02d" % (index + 1), level(whine, -6.0))
    for index, number in enumerate((7, 9, 10)):
        clatter = from_onset(load(OWL + "Impacts/clamour%d.wav" % number), 0.5)
        save("drone", "clatter_%02d" % (index + 1), level(fade(clatter, 0.001, 0.15), -3.0))
    crash = load(OWL + "Impacts/clamour2.wav")
    for index, at in enumerate([0.16, 1.3, 2.2]):
        length = rng.uniform(0.7, 0.9)
        wind_down = servo(rng, rng.uniform(700, 900), 60.0, length) * decay(length, 0.4)
        fall = level(fade(cut(crash, at, 0.9), 0.002, 0.3), -5.0)
        save("drone", "down_%02d" % (index + 1), level(mix(level(wind_down, -8.0), fall), -2.0))
    for index in range(3):
        length = rng.uniform(0.5, 0.65)
        wind_up = servo(rng, 90.0, rng.uniform(560, 700), length)
        save("drone", "up_%02d" % (index + 1), level(wind_up * np.minimum(seconds(length) / 0.2, 1.0), -8.0))


if __name__ == "__main__":
    weapons()
    impacts()
    footsteps()
    foley()
    drone()
    creature_sounds.build(OUT)
    print("built", sum(len(files) for _, _, files in os.walk(OUT)), "files in", OUT)
