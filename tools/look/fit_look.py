"""Makes a Look (src/world/looks/look.gd) for one height of the sun:

    python3 tools/look/fit_look.py red_dusk --run     # follows the light again
    python3 tools/look/fit_look.py red_dusk           # fits the kept grid again
    python3 tools/look/fit_look.py red_dusk --check   # says whether the .tres is that
    python3 tools/look/fit_look.py today --run        # the sandbox's sky, to compare

Reads looks/<name>.json, what is asked for: haze.py says what its words mean, and
    haze_dust       share of its red, green and blue light that the haze near the
                    ground keeps once dust lies in it. It reddens the fog and the
                    band above the horizon and leaves the sky overhead alone
    sun_azimuth, horizon_band, exposure, haze_glow_share, sun_halo,
    sun_halo_reach, sun_bloom, sun_bloom_reach, crack_shine, block_gain_linear
                    as in look.gd
    keep            false to print the numbers and write nothing
--run follows the light (haze.py) and keeps what it finds in looks/<name>.grid.json;
every run then fits the sky shader's terms to that and writes
looks/<name>.numbers.json and src/world/looks/<name>.tres.
Needs Python 3 with numpy.

"today" gives back the numbers the sandbox has, to a few hundredths, so the way
from smoke to light can be trusted. What the smoke of red_dusk is made of was
chosen by eye in the game: finer and browner than today's (smoke_angstrom,
smoke_kept), a little less of it, so that the sun still throws shadows from 7
degrees up, and rust-red dust low over the ground (haze_dust). Such smoke and
dust exist; that they are this strong here is the story's word.
"""
import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np

import haze
import spectra

HERE = Path(__file__).resolve().parent
LOOKS = HERE / "looks"
GAME = HERE.parent.parent / "src" / "world" / "looks"
# Directions tried in each piece of the sky, each way.
TRIED = 7
# The last pieces above the horizon are the haze's, not the fitted sky's; the ones
# from there up to HAZE_FROM say what colour the haze has. Degrees from straight up.
SKY_TO = 88.0
HAZE_FROM = 83.0
# What a player looks at most counts for more.
LOW_FROM = 70.0
LOW_WEIGHT = 3.0
SCATTER_POWER = 8.0
# Not the model's: chosen in the game, beside the other renderer.
BY_EYE = ("haze_glow_share", "sun_halo", "sun_halo_reach", "sun_bloom", "sun_bloom_reach",
          "crack_shine", "block_gain_linear")


class Pieces:
    """The pieces of a grid's sky between two heights: their light, per unit of the
    sun's luminance, and the directions tried in each."""

    def __init__(self, grid, down_from, down_to):
        self.light, self.solid, self.down = [], [], []
        cos_down, cos_sun = [], []
        self.sun_down = math.radians(90.0 - grid["of"]["sun_elevation"])
        luminance = spectra.luminance(np.array(grid["sun"]))
        for i, (a, b) in enumerate(zip(grid["down"], grid["down"][1:])):
            if a < down_from or b > down_to:
                continue
            for j, (c, d) in enumerate(zip(grid["aside"], grid["aside"][1:])):
                z = np.linspace(math.cos(math.radians(a)), math.cos(math.radians(b)), TRIED + 2)[1:-1]
                aside = np.radians(np.linspace(c, d, TRIED + 2)[1:-1])
                z, aside = (v.ravel() for v in np.meshgrid(z, aside, indexing="ij"))
                cos_down.append(z)
                cos_sun.append(self.cos_from_sun(z, aside))
                self.light.append(np.array(grid["sky"][i][j]) / luminance)
                self.solid.append((math.cos(math.radians(a)) - math.cos(math.radians(b))) * math.radians(d - c))
                self.down.append(a)
        self.light, self.solid, self.down = map(np.array, (self.light, self.solid, self.down))
        self.cos_down, self.cos_sun = np.array(cos_down), np.array(cos_sun)

    def cos_from_sun(self, z, aside):
        flat = np.sqrt(1.0 - z * z)
        return np.clip(z * math.cos(self.sun_down) + flat * math.sin(self.sun_down) * np.cos(aside), -1.0, 1.0)


def sky_shape(terms, channel, z, cos_sun):
    """ash_sky.gdshader's perez() for one channel."""
    a, b, c, e = (terms[k][channel] for k in "abce")
    horizon = 1.0 + a * np.exp(b / np.maximum(z, 0.01))
    return horizon * (1.0 + c * np.exp(terms["d"] * np.arccos(cos_sun)) + e * cos_sun ** 2)


def _terms(p):
    return {"a": p[0:3], "b": p[3:6], "c": p[6:9], "d": p[9], "e": p[10:13], "scale": np.exp(p[13:16])}


def _descend(misses, p, rounds=400):
    """Least squares by Levenberg and Marquardt's way."""
    damping, r = 1e-2, misses(p)
    for _ in range(rounds):
        slope = np.empty((r.size, p.size))
        for k in range(p.size):
            nudge = np.zeros_like(p)
            nudge[k] = 1e-5 * max(1.0, abs(p[k]))
            slope[:, k] = (misses(p + nudge) - r) / nudge[k]
        square, pull = slope.T @ slope, slope.T @ r
        while True:
            step = np.linalg.solve(square + damping * np.diag(np.diag(square) + 1e-9), -pull)
            tried = misses(p + step)
            if tried @ tried < r @ r:
                break
            damping *= 4.0
            if damping > 1e8:
                return p
        p, r, damping = p + step, tried, max(damping / 3.0, 1e-7)
        if np.linalg.norm(step) < 1e-9:
            break
    return p


@np.errstate(over="ignore", invalid="ignore")
def fit_sky(grid):
    """The sky shader's terms, scaled so that the whole sky lights the ground as the
    grid's does. `scale` is per unit of the sun's luminance."""
    pieces = Pieces(grid, 0.0, SKY_TO)
    weight = pieces.solid * np.where(pieces.down >= LOW_FROM, LOW_WEIGHT, 1.0)
    weight = np.sqrt(weight / weight.sum())[:, None]
    wanted = np.log(pieces.light)

    def misses(p):
        terms = _terms(p)
        shape = np.stack([
            terms["scale"][k] * sky_shape(terms, k, pieces.cos_down, pieces.cos_sun).mean(axis=1) for k in range(3)
        ], axis=1)
        if not np.all(shape > 0.0) or not np.all(np.isfinite(shape)):
            return np.full(wanted.size, 10.0)
        return ((np.log(shape) - wanted) * weight).ravel()

    start = np.array([-1.3, -1.2, -0.6, -0.6, -0.6, -0.6, 15.0, 11.0, 6.5, -2.47, 0.28, 0.35, 0.36, -1.0, -1.0, -1.0])
    found = _descend(misses, start)
    terms = _terms(found)
    z, aside = np.meshgrid((np.arange(400) + 0.5) / 400, (np.arange(800) + 0.5) / 800 * 2.0 * math.pi, indexing="ij")
    cos_sun = pieces.cos_from_sun(z, aside)
    on_ground = np.array([2.0 * (terms["scale"][k] * sky_shape(terms, k, z, cos_sun) * z).mean() for k in range(3)])
    sky_ratio = np.array(grid["sky_on_ground"]) / spectra.luminance(np.array(grid["sun"]))
    terms["scale"] = terms["scale"] * sky_ratio / on_ground
    miss = misses(found)
    return terms, sky_ratio, math.sqrt(float(miss @ miss) / 3.0)


def fit_haze(grid):
    """The fog's own colour, and its share of sunlight thrown forward, as the engine
    adds them: colour + PI * sun * cos(angle to the sun)^8 * scatter. In units."""
    pieces = Pieces(grid, HAZE_FROM, 90.0)
    sun = np.array(grid["sun"])
    luminance = spectra.luminance(sun)
    glow = (np.maximum(pieces.cos_sun, 0.0) ** SCATTER_POWER).mean(axis=1)
    rows, wanted, weights = [], [], []
    for i in range(glow.size):
        for k in range(3):
            row = np.zeros(4)
            row[k], row[3] = 1.0, math.pi * sun[k] / luminance * glow[i]
            rows.append(row)
            wanted.append(pieces.light[i, k])
            weights.append(math.sqrt(pieces.solid[i] / pieces.light[i, k]))
    weights = np.array(weights)
    found = np.linalg.lstsq(np.array(rows) * weights[:, None], np.array(wanted) * weights, rcond=None)[0]
    return found[:3] * luminance, found[3]


def make_numbers(asked, grid):
    sky, sky_ratio, miss = fit_sky(grid)
    haze_rgb, scatter = fit_haze(grid)
    sun = np.array(grid["sun"])
    numbers = {
        "sun_elevation": asked["sun_elevation"], "sun_azimuth": asked["sun_azimuth"],
        "sun_color": spectra.to_srgb(sun / sun.max()), "sun_energy": sun.max(),
        "haze_color": spectra.to_srgb(haze_rgb * np.array(asked["haze_dust"])), "haze_sun_scatter": scatter,
        "perez_a": sky["a"], "perez_b": sky["b"], "perez_c": sky["c"], "perez_d": sky["d"],
        "perez_e": sky["e"], "perez_scale": sky["scale"], "sky_irradiance_ratio": sky_ratio,
        "horizon_band": asked["horizon_band"], "exposure": asked["exposure"],
        **{name: asked[name] for name in BY_EYE},
    }
    rounded = {}
    for name, value in numbers.items():
        digits = np.vectorize(lambda v: float(f"{v:.5g}"))(value)
        rounded[name] = digits.tolist()
    return rounded, miss


def as_tres(numbers):
    lines = [
        '[gd_resource type="Resource" script_class="Look" load_steps=2 format=3]', "",
        '[ext_resource type="Script" path="res://src/world/looks/look.gd" id="1_look"]', "",
        "[resource]", 'script = ExtResource("1_look")',
    ]
    for name, value in numbers.items():
        if not isinstance(value, list):
            text = str(value)
        elif name.endswith("_color"):
            text = "Color(%s, 1)" % ", ".join(f"{v:g}" for v in value)
        else:
            text = "Vector3(%s)" % ", ".join(f"{v:g}" for v in value)
        lines.append(f"{name} = {text}")
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("name")
    parser.add_argument("--run", action="store_true")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--workers", type=int, default=2)
    options = parser.parse_args()
    asked = json.loads((LOOKS / f"{options.name}.json").read_text())
    kept = LOOKS / f"{options.name}.grid.json"
    if options.run:
        grid = haze.make_grid(asked, options.workers)
        if asked["keep"]:
            # What is kept is rounded, and so the same numbers come of it again.
            haze.write(grid, kept)
            grid = haze.read(kept)
    else:
        grid = haze.read(kept)
    if any(grid["of"][name] != asked[name] for name in haze.ASKED):
        sys.exit("The kept grid is of another sun or smoke: --run")
    numbers, miss = make_numbers(asked, grid)
    text = as_tres(numbers)
    print(text.split('_look")\n', 1)[1], f"\nThe fitted sky is off by {100.0 * miss:.1f} % (rms).", sep="")
    if options.check:
        same = (GAME / f"{options.name}.tres").read_text() == text
        sys.exit(0 if same else "The .tres is not what the tool makes")
    if not asked["keep"]:
        return
    (LOOKS / f"{options.name}.numbers.json").write_text(json.dumps(numbers, indent=1) + "\n")
    (GAME / f"{options.name}.tres").write_text(text)


if __name__ == "__main__":
    main()
