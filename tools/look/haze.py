"""The sky and the sun under a layer of smoke, by following light.

One flat layer holds clear air, smoke and ozone. The sun's straight beam is
worked out; what the layer scatters is followed photon by photon (Monte Carlo)
at a few wavelengths, bounced off dark ground, and counted by where in the sky
it comes from. The result is a Grid: the light of the sun, of the whole sky, and
of each piece of the sky, as the game counts light (UNIT).

Smoke of burning vegetation (brown carbon) dims blue far more than red, by
scattering (angstrom) and by swallowing it (kept). What a Look asks for:

    sun_elevation   degrees
    smoke_depth     optical depth straight up, at 550 nm
    smoke_angstrom  how its depth falls with wavelength
    smoke_kept      share of light it scatters rather than swallows, at KEPT_AT nm
    photons, seed   at each wavelength; the same seed gives the same grid
"""
import json
import math
from multiprocessing import Pool

import numpy as np

import spectra

# One unit of light in the game, cd/m2: what today's sandbox was fitted at.
UNIT = 4403.0

WAVELENGTHS = np.array([420.0, 460.0, 500.0, 540.0, 580.0, 620.0, 660.0, 700.0])
GROUND_ALBEDO = 0.10
KEPT_AT = (440.0, 550.0, 670.0)
# How far forward smoke throws light (g), at 440 and 670 nm.
FORWARD_AT = (440.0, 670.0)
FORWARD = (0.68, 0.59)

# The pieces of the sky, degrees: from straight up, and to either side of the sun.
DOWN = np.array([0, 10, 20, 30, 40, 50, 60, 70, 76, 80, 83, 86, 88, 90], dtype=float)
ASIDE = np.array([0, 10, 25, 45, 70, 90, 120, 150, 180], dtype=float)
PHOTONS_AT_ONCE = 200000
# What a grid depends on.
ASKED = ("sun_elevation", "smoke_depth", "smoke_angstrom", "smoke_kept", "photons", "seed")


def air_mass(elevation):
    """How many times the straight way up the sun's beam comes through (Kasten and
    Young 1989)."""
    return 1.0 / (math.sin(math.radians(elevation)) + 0.50572 * (elevation + 6.07995) ** -1.6364)


def _smoke_depth(nm, asked):
    return asked["smoke_depth"] * (nm / 550.0) ** -asked["smoke_angstrom"]


def _turn(way, cosine, rng):
    """`way` (3 x n, z down) after scattering by angles of `cosine`."""
    x, y, z = way
    round_ = 2.0 * math.pi * rng.random(x.size)
    sine = np.sqrt(np.clip(1.0 - cosine * cosine, 0.0, 1.0))
    c, s = np.cos(round_), np.sin(round_)
    flat = np.sqrt(np.clip(1.0 - z * z, 1e-12, 1.0))
    upright = np.abs(z) > 0.99999
    turned = np.array([
        np.where(upright, sine * c, sine * (x * z * c - y * s) / flat + x * cosine),
        np.where(upright, sine * s, sine * (y * z * c + x * s) / flat + y * cosine),
        np.where(upright, np.sign(z) * cosine, -sine * c * flat + z * cosine),
    ])
    return turned / np.sqrt((turned ** 2).sum(axis=0))


def _scatter_cosines(count, clear_share, forward, rng):
    clear = rng.random(count) < clear_share
    chance = rng.random(count)
    q = 4.0 * (2.0 * chance - 1.0)
    d = np.sqrt(q * q / 4.0 + 1.0)
    by_air = np.cbrt(q / 2.0 + d) + np.cbrt(q / 2.0 - d)
    s = (1.0 - forward ** 2) / (1.0 - forward + 2.0 * forward * chance)
    by_smoke = (1.0 + forward ** 2 - s * s) / (2.0 * forward)
    return np.where(clear, by_air, by_smoke)


def _follow(job):
    """Photons at one wavelength. Returns the share of the light on the layer that
    reaches the ground scattered, and that light divided by the cosine it comes at,
    by pieces of the sky."""
    nm, asked, sun_cosine, count, seed = job
    rng = np.random.default_rng(seed)
    air, smoke = spectra.rayleigh(nm), _smoke_depth(nm, asked)
    kept, forward = np.interp(nm, KEPT_AT, asked["smoke_kept"]), np.interp(nm, FORWARD_AT, FORWARD)
    total = air + smoke
    survives = (air + kept * smoke) / total
    clear_share = air / (air + kept * smoke)
    sun_flat = math.sqrt(1.0 - sun_cosine ** 2)
    way = np.repeat([[sun_flat], [0.0], [-sun_cosine]], count, axis=1)
    way[2] *= -1.0
    at, weight, scattered = np.zeros(count), np.ones(count), np.zeros(count, dtype=bool)
    flux, sky = 0.0, np.zeros((DOWN.size - 1, ASIDE.size - 1))
    while at.size:
        at = at - np.log(rng.random(at.size)) * way[2]
        inside = at >= 0.0
        at, weight, scattered, way = at[inside], weight[inside], scattered[inside], way[:, inside]
        landed = at >= total
        counted = landed & scattered
        if counted.any():
            w, (x, y, z) = weight[counted], way[:, counted]
            flux += w.sum()
            down = np.degrees(np.arccos(np.clip(z, -1.0, 1.0)))
            # Light that goes the sun's way comes from the sun's side.
            aside = np.degrees(np.abs(np.arctan2(y, x)))
            sky += np.histogram2d(down, aside, (DOWN, ASIDE), weights=w / np.maximum(z, 1e-6))[0]
        n = int(landed.sum())
        if n:
            up, round_ = np.sqrt(rng.random(n)), 2.0 * math.pi * rng.random(n)
            flat = np.sqrt(1.0 - up * up)
            way[:, landed] = [flat * np.cos(round_), flat * np.sin(round_), -up]
            at[landed] = total
            weight[landed] *= GROUND_ALBEDO
        air_borne = ~landed
        n = int(air_borne.sum())
        if n:
            cosines = _scatter_cosines(n, clear_share, forward, rng)
            way[:, air_borne] = _turn(way[:, air_borne], cosines, rng)
            weight[air_borne] *= survives
        scattered[:] = True
        # Of the faintest, one in ten goes on for all.
        faint = weight < 0.01
        lucky = rng.random(weight.size) < 0.1
        weight[faint] *= 10.0
        stays = ~faint | lucky
        at, weight, scattered, way = at[stays], weight[stays], scattered[stays], way[:, stays]
    return flux, sky


def make_grid(asked, workers):
    """The Grid of the sun and smoke of `asked`."""
    mass = air_mass(asked["sun_elevation"])
    sun_cosine = 1.0 / mass
    runs = max(1, asked["photons"] // PHOTONS_AT_ONCE)
    seeds = np.random.SeedSequence(asked["seed"]).spawn(len(WAVELENGTHS) * runs)
    jobs = [
        (nm, asked, sun_cosine, PHOTONS_AT_ONCE, seeds[i * runs + run])
        for i, nm in enumerate(WAVELENGTHS) for run in range(runs)
    ]
    with Pool(workers) as pool:
        done = pool.map(_follow, jobs, chunksize=1)
    count = runs * PHOTONS_AT_ONCE
    flux = np.array([sum(done[i * runs + r][0] for r in range(runs)) for i in range(len(WAVELENGTHS))])
    sky = np.array([sum(done[i * runs + r][1] for r in range(runs)) for i in range(len(WAVELENGTHS))])
    solid = np.outer(-np.diff(np.cos(np.radians(DOWN))), 2.0 * np.radians(np.diff(ASIDE)))
    flux, sky = flux / count * sun_cosine, sky / count * sun_cosine / solid

    nm = spectra.LAMBDA
    through_ozone = np.exp(-spectra.ozone() * mass)
    beam = np.exp(-(spectra.rayleigh(nm) + _smoke_depth(nm, asked)) * mass) * through_ozone

    def seen(by_wavelength):
        return spectra.light(spectra.SUN * through_ozone * np.interp(nm, WAVELENGTHS, by_wavelength))

    # A white card square to the light, or facing up under the sky, in UNITs.
    per_unit = math.pi * UNIT
    return {
        "of": {name: asked[name] for name in ASKED},
        "sun": (spectra.light(spectra.SUN * beam) / per_unit).tolist(),
        "sky_on_ground": (seen(flux) / per_unit).tolist(),
        "down": DOWN.tolist(), "aside": ASIDE.tolist(),
        "sky": [
            [(seen(sky[:, i, j]) / UNIT).tolist() for j in range(ASIDE.size - 1)]
            for i in range(DOWN.size - 1)
        ],
    }


def write(grid, path):
    with open(path, "w", encoding="utf-8") as file:
        json.dump(json.loads(json.dumps(grid), parse_float=lambda v: float(f"{float(v):.6g}")), file, indent=None)
        file.write("\n")


def read(path):
    with open(path, encoding="utf-8") as file:
        return json.load(file)
