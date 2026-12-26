"""Where the figures are solid: a few boxes each, for bodies, rounds and sight
to meet. Written out as numbers, turned axes and all, so that every peer has
the same ones to the last digit and nobody needs a mesh for them.

A box may stand out of what is drawn by TOLERANCE at the middle size: with
what lies between the points tried, that is less than 10 cm at the largest. It
fills as much of the figure as it can, and none is lower than the height that
makes a thing solid in the smallest size."""
import math

import numpy as np

import shapes
from shapes import unit

TOLERANCE = 0.045
LEAST_TOP = 0.68
# A trunk is solid up to here, m: over that no one walks and few rounds fly.
TRUNK_TO, TRUNK_FROM = 3.3, -0.35
# Half the side of a square as large as a circle of radius 1.
SQUARE = 0.886
# How far the edges of such a box may stand out of the round trunk, m.
EDGE_OUT = 0.005
GRID = 0.05


def row(axes, middle, half):
    """x axis, y axis, z axis, middle, half size: 15 numbers."""
    return [round(float(v), 4) for v in (*axes[0], *axes[1], *axes[2], *middle, *half)]


def along(line, radii, pieces, upright, top=None):
    """Boxes along a bent line, for trunks (`upright`: y runs along them) and
    logs (x does). Those of a trunk run into each other, unless it is cut off at
    `top`."""
    line, radii_kept = shapes.thin_out(line, radii, pieces)
    made = []
    for a, b, ra, rb in zip(line, line[1:], radii_kept, radii_kept[1:]):
        way, reach = unit(b - a), np.linalg.norm(b - a) / 2
        # Nor may its edges stand out of the thin end of the piece.
        wide = min((ra + rb) / 2 * SQUARE, (min(ra, rb) + EDGE_OUT) / math.sqrt(2))
        side = unit(np.cross(way, [0.0, 0.0, 1.0] if upright else [0.0, 1.0, 0.0]))
        if upright:
            axes, half = (side, way, np.cross(side, way)), (wide, reach + wide * 0.3, wide)
            if top:
                axes, a, b = np.eye(3), np.array([(a + b)[0] / 2, a[1], (a + b)[2] / 2]), np.array([(a + b)[0] / 2, top, (a + b)[2] / 2])
                half = (wide, (top - a[1]) / 2, wide)
        else:
            axes, half = (way, np.cross(side, way), side), (reach, wide, wide)
            # As high as what is solid has to be, and that much narrower.
            high = max(wide, (LEAST_TOP - (a + b)[1] / 2) / axes[1][1])
            if high > wide:
                half = (reach, high, math.sqrt((min(ra, rb) + EDGE_OUT) ** 2 - high ** 2))
        made.append(row(axes, (a + b) / 2, half))
    return made


def trunk(limbs, pieces):
    made = []
    for limb, count in zip(limbs, pieces):
        solid = (limb.line[:, 1] >= TRUNK_FROM) & (limb.line[:, 1] <= TRUNK_TO)
        made += along(limb.line[solid], limb.radii[solid], count, True)
    return made


class Filled:
    """Which part of space some closed meshes fill, and how far off it is."""

    def __init__(self, parts):
        whole = np.concatenate([points for points, _ in parts])
        self.low = whole.min(0) - 0.25
        count = np.ceil((whole.max(0) + 0.25 - self.low) / GRID).astype(int) + 1
        self.away = np.full(count, np.inf)
        for points, faces in parts:
            self._add(points, faces)
        grid = np.stack(np.meshgrid(*[self.low[k] + np.arange(count[k]) * GRID for k in range(3)], indexing="ij"), -1)
        inside = (self.away < 0.0) & (grid[..., 1] > 0.0)
        self.inside = grid[inside]

    def _add(self, points, faces):
        from mathutils import Vector
        from mathutils.bvhtree import BVHTree
        tree = BVHTree.FromPolygons([tuple(p) for p in points], [tuple(int(k) for k in f) for f in faces])
        for index in np.ndindex(*self.away.shape):
            at = Vector(self.low + np.array(index) * GRID)
            hits, start = 0, at.copy()
            while hits < 12:
                hit = tree.ray_cast(start, Vector((0.0171, 1.0, 0.0113)))
                if hit[0] is None:
                    break
                hits, start = hits + 1, hit[0] + Vector((0.0, 1e-4, 0.0))
            away = tree.find_nearest(at)[3] * (-1.0 if hits % 2 else 1.0)
            self.away[index] = min(self.away[index], away)

    def at(self, points):
        """How far off each point is; what lies inside is negative."""
        k = np.clip((points - self.low) / GRID, 0, np.array(self.away.shape) - 1.001)
        whole, part = k.astype(int), k - k.astype(int)
        total = 0.0
        for corner in np.ndindex(2, 2, 2):
            share = np.prod(np.where(corner, part, 1.0 - part), axis=1)
            total = total + share * self.away[tuple((whole + corner).T)]
        return total


LATTICE = np.stack(np.meshgrid(*[np.linspace(-1, 1, 7)] * 3, indexing="ij"), -1).reshape(-1, 3)


def _axes(turn, pitch, roll):
    cy, sy, cp, sp, cr, sr = (f(a) for a in (turn, pitch, roll) for f in (math.cos, math.sin))
    return (np.array([[cy, 0, -sy], [0, 1, 0], [sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cp, sp], [0, -sp, cp]])
            @ np.array([[cr, sr, 0], [-sr, cr, 0], [0, 0, 1]])).T


def _worth(box, filled, left, out):
    middle, half, axes = box[:3], np.abs(box[3:6]), _axes(*box[6:])
    if middle[1] + half[1] < LEAST_TOP or half.min() < 0.08 or np.abs(box[7:]).max() > 0.5:
        return -1.0
    points = middle + (LATTICE * half) @ axes
    over = points[:, 1] > 0.0
    if filled.at(points[over]).max() > out:
        return -1.0
    return float((np.abs((left - middle) @ axes.T) <= half).all(1).sum())


def fit(parts, count, seed=1, out=TOLERANCE, guesses=()):
    """The `count` boxes that fill most of a shape, one after the other. It may
    be of several bodies that run into each other: points and faces of each. A
    box stands out of it by `out` at most, m. `guesses`: boxes to begin with, as _worth takes them."""
    filled, made = Filled(parts), []
    left, whole = filled.inside, len(filled.inside)
    rng = np.random.default_rng(seed)
    for _ in range(count):
        best, most = None, 0.0
        for start in range(-len(guesses), 14):
            middle = left[rng.integers(len(left))]
            box = np.array([middle[0], LEAST_TOP / 2 - 0.05, middle[2], 0.1, LEAST_TOP / 2 + 0.06, 0.1, rng.uniform(0, math.pi), 0.0, 0.0])
            if start < 0:
                box = np.array(guesses[start])
            worth = _worth(box, filled, left, out)
            for step in range(700):
                size = 0.12 * 0.994 ** step + 0.004
                other = box + rng.normal(size=9) * size * [1, 1, 1, 1, 1, 1, 2, 0.8, 0.8] * (rng.random(9) < 0.4)
                there = _worth(other, filled, left, out)
                if there > worth or (there == worth and there >= 0.0):
                    box, worth = other, there
            if worth > most:
                best, most = box, worth
        if best is None or most < 0.02 * whole:
            break
        axes, half = _axes(*best[6:]), np.abs(best[3:6])
        made.append(row(axes, best[:3], half))
        left = left[~(np.abs((left - best[:3]) @ axes.T) <= half).all(1)]
    print(f"  {len(made)} boxes fill {100 * (1 - len(left) / whole):.0f} %")
    return made


def measure(points, rows, is_tree):
    """The box round what shows of a figure, and how far it reaches from its
    foot: a tree by the trunk as far as that is solid, not by its limbs."""
    shown = points[points[:, 1] > -0.02]
    size = [2 * np.abs(shown[:, 0]).max(), shown[:, 1].max(), 2 * np.abs(shown[:, 2]).max()]
    if is_tree:
        shown = np.concatenate([
            np.array(row[9:12]) + (LATTICE * row[12:15]) @ np.array(row[:9]).reshape(3, 3) for row in rows])
        shown = shown[shown[:, 1] > 0.0]
    return size, float(np.linalg.norm(shown[:, [0, 2]], axis=1).max())


def write(path, boxes, sizes):
    """As the GDScript that ScatterKit reads."""
    lines = [
        "class_name ScatterBoxes", "extends RefCounted",
        "## How large the figures of the scatter are and where they are solid, at their",
        "## middle size and with their foot at the origin (ScatterKit). Written by",
        "## tools/models/build_scatter.py: nothing here is changed by hand.", "",
        "## The box round what shows of each over the ground, its middle over the foot, m.",
        "const BODY: Dictionary[StringName, Vector3] = {"]
    lines += [f'\t&"{f}": Vector3({s[0]:.2f}, {s[1]:.3f}, {s[2]:.2f}),' for f, (s, _) in sizes.items()]
    lines += ["}", "## How far each reaches from its foot across the ground, m: a tree by its trunk",
              "## as far up as that is solid, not by its limbs.",
              "const REACH: Dictionary[StringName, float] = {"]
    lines += [f'\t&"{f}": {r:.2f},' for f, (_, r) in sizes.items()]
    lines += ["}", "## A box is NUMBERS_EACH numbers: its x, its y and its z axis, its middle and half",
              "## its size, m.", "const NUMBERS_EACH: int = 15",
              "const SOLID: Dictionary[StringName, Array] = {"]
    for figure, rows in boxes.items():
        lines.append(f'\t&"{figure}": [')
        for row in rows:
            told = [f"{v + 0.0:g}" if v % 1 else f"{v + 0.0:.1f}" for v in row]
            lines += ["\t\t" + ", ".join(told[:9]) + ",", "\t\t" + ", ".join(told[9:]) + ","]
        lines.append("\t],")
    with open(path, "w") as file:
        file.write("\n".join(lines + ["}"]) + "\n")
