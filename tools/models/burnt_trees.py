"""The burnt trees, each near (about 1,500 triangles), further off (300), far
off (45), on the skyline (24) and as what casts its shadow: six that stand alone, and a clump of
young ones that burnt together. Heights are those of the middle size;
ScatterKit.SCALES makes them 4 to 16 m."""
import math

import numpy as np

import growth
import shapes
import solid_boxes
from growth import Limb, branch, foot_shape, grow, moved_with, side_way, skin
from shapes import Mesh, unit

# How deep the trunk goes into the ground, m: a slope must not show its end.
SUNK = 0.55
# How high over the ground its rings lie where the roots spread, m.
GROUND = (0.0, 0.42, 0.18, 0.85)
NEAR, MID, FAR, SHADOW = 1500, 300, 45, 72
# With fewer sides than this the splinters of a broken trunk are shorter.
COARSE = 9


def bent(points, radii, step=0.16):
    """A trunk through a few points, bent smoothly."""
    points, radii = np.array(points, float), np.array(radii, float)
    knots = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))]
    many = np.linspace(0.0, knots[-1], int(knots[-1] / step) + 1)
    slopes = np.gradient(points, knots, axis=0)
    line = np.empty((len(many), 3))
    for n, s in enumerate(many):
        k = min(np.searchsorted(knots, s, "right") - 1, len(knots) - 2)
        h = knots[k + 1] - knots[k]
        t = (s - knots[k]) / h
        line[n] = ((2 * t**3 - 3 * t**2 + 1) * points[k] + (t**3 - 2 * t**2 + t) * h * slopes[k]
                   + (3 * t**2 - 2 * t**3) * points[k + 1] + (t**3 - t**2) * h * slopes[k + 1])
    return line, np.interp(many, knots, radii)


class Tree:
    """Trunks first, then limbs; a coarser figure leaves out the slightest."""

    def __init__(self, name, seed, height, look, sides=10):
        self.name, self.seed, self.height, self.look, self.sides = name, seed, height, look, sides
        self.trunks, self.limbs, self.shapes, self.jags = [], [], [], []

    def trunk(self, limb, shape=None, jag=0.35):
        self.trunks.append(limb)
        self.shapes.append(shape)
        self.jags.append(jag)
        return limb

    def add(self, limbs):
        self.limbs += limbs
        return limbs

    def build(self, most, trunk, orders, inside=0.0, shaped=True, broken=None):
        """`trunk`: sides and lengths; `orders`: the same for limbs of each
        order. As many limbs as fit into `most` triangles, largest first, and
        none without the one it grew from. `broken`: which trunk ends how far
        along it, and how, where the figure is too coarse for its thin end."""
        mesh, rng = Mesh(), np.random.default_rng(self.seed + 1)
        drawn = {id(limb): limb for limb in self.trunks}
        which, cut, end = broken or (-1, 1.0, "")
        for number, (limb, shape, jag) in enumerate(zip(self.trunks, self.shapes, self.jags)):
            if number == which:
                kept = round(cut * (len(limb.line) - 1)) + 1
                limb = Limb(limb.line[:kept], limb.radii[:kept], end, limb.weight, limb.order)
            share = max(0.45, min(1.0, limb.length * limb.radii[0] / (self.trunks[0].length * self.trunks[0].radii[0]) + 0.25))
            is_first = limb is self.trunks[0]
            sides = trunk[0] if is_first else max(3, round(trunk[0] * 0.75))
            pieces = trunk[1] if is_first else max(min(2, trunk[1]), round(trunk[1] * share))
            # One corner of few that stands high is a horn as well.
            jag *= min(1.0, sides / COARSE)
            heights = GROUND[:max(2, trunk[1] - 6)] if is_first and shaped else ()
            skin(mesh, limb, sides, pieces, self.look, rng, shape if shaped else None, inside, jag, heights, 3)
        for limb in sorted(self.limbs, key=lambda limb: -limb.weight):
            if limb.parent is not None and id(limb.parent) not in drawn:
                continue
            if which >= 0 and limb.parent is self.trunks[which] and limb.share > cut:
                continue
            sides, pieces = orders[min(limb.order, len(orders)) - 1]
            cost = sides * (2 * pieces - 1 if limb.end == "point" else 2 * pieces + 1)
            if len(mesh) + cost > most:
                if sides == 3 and pieces == 1:
                    break
                continue
            limb = moved_with(limb, drawn, pieces)
            skin(mesh, limb, sides, pieces, self.look, rng, None, inside, 0.09)
        return mesh


def tall():
    """A thin fir: a bare spar with the snapped whorls of its limbs."""
    rng = np.random.default_rng(41)
    tree = Tree("tree_tall", 41, 10.0, growth.Look(41, 10.0, 0.42, 0.55), 9)
    line, radii = bent([[0, -SUNK, 0], [0, 0, 0], [0.05, 2.6, 0.02], [0.02, 5.4, 0.12], [0.16, 8.0, 0.1], [0.22, 9.9, 0.2]],
                       [0.25, 0.215, 0.165, 0.125, 0.075, 0.034])
    trunk = tree.trunk(Limb(line, radii, "torn"), foot_shape(rng, 4, 0.75, 0.7, fluting=0.03), 0.22)
    turn, up = 0.0, 1.5
    while up < 9.6:
        for _ in range(int(rng.integers(3, 5))):
            turn += growth.GOLDEN + rng.normal() * 0.3
            at, along, radius = trunk.at((up + SUNK + rng.uniform(-0.08, 0.08)) / 10.45)
            way = np.array([math.cos(turn), rng.uniform(-0.42, -0.05) + 0.055 * up, math.sin(turn)])
            whole = 1.75 * math.sin(math.pi * min(1.0, 0.18 + (9.9 - up) / 9.0 * 0.62)) * rng.uniform(0.7, 1.15)
            is_stub = rng.random() < 0.42 + 0.35 * (up < 3.2)
            length = rng.uniform(0.12, 0.42) if is_stub else whole
            thick, is_long = rng.uniform(0.018, 0.034), length > 0.8
            # A long one hangs and has turned where it lost a side limb; low
            # down, where men and beasts pass, one in three is snapped half way.
            is_snapped = is_long and up < 2.5 and rng.random() < 0.34
            if is_snapped:
                length *= 0.5
            limb = grow(rng, at, way, length + radius, thick, 0.012 if is_stub else thick * 0.6 if is_snapped else 0.004,
                        wander=0.10, lift=0.045, sag=0.14 if is_long else 0.05, kinks=0.15 if is_long else 0.05,
                        end="torn" if is_snapped else "point", order=2 if is_stub else 1)
            tree.add([limb])
            if not is_stub and length > 0.8:
                tree.add(branch(rng, limb, 3, 0.35, 0.92, 0.32, 3, snapped=0.0, lift=-0.05, share_of=(0.4, 0.6)))
        up += rng.uniform(0.42, 0.66)
    return tree


def crown(rng, tree, leader, mains, low=0.25, reach=0.55, swept=None, snapped=0.3, twigs=(4, 3), spread=(0.55, 0.95)):
    """The limbs of a broad tree on one leader."""
    first = tree.add(branch(rng, leader, mains, low, 0.93, reach, 1, spread, snapped, 0.012, swept, 0.075))
    for limb in first:
        if limb.length < 0.6:
            continue
        second = tree.add(branch(rng, limb, twigs[0], 0.3, 0.95, 0.5, 2, (0.5, 0.9), 0.25, 0.006, swept, 0.07))
        for twig in second:
            if twig.end == "point" and twig.length > 0.45:
                tree.add(branch(rng, twig, twigs[1], 0.3, 0.95, 0.55, 3, (0.45, 0.85), 0.0, 0.004, swept, 0.05))
        tree.add(branch(rng, limb, 3, 0.55, 0.98, 0.3, 3, (0.4, 0.8), 0.0, 0.004, swept, 0.05))


def forked():
    """An ash that parts at the height of a head."""
    rng = np.random.default_rng(7)
    tree = Tree("tree_forked", 7, 8.4, growth.Look(7, 8.4, 0.34, 0.45))
    line, radii = bent([[0, -SUNK, 0], [0, 0, 0], [0.08, 1.1, -0.04], [0.02, 2.2, 0.03], [-0.34, 3.5, 0.14], [-0.62, 5.2, 0.05], [-0.72, 6.9, 0.32], [-1.02, 8.3, 0.42]],
                       [0.36, 0.30, 0.255, 0.25, 0.165, 0.115, 0.066, 0.012])
    trunk = tree.trunk(Limb(line, radii), foot_shape(rng, 5, 0.85, 0.8, (0.9, 0.95, 1.5), 0.06))
    line, radii = bent([[0.03, 1.75, 0.02], [0.24, 2.5, -0.06], [0.72, 3.7, -0.2], [0.98, 5.0, -0.48], [1.55, 6.2, -0.5], [1.7, 7.4, -0.74]],
                       [0.17, 0.165, 0.125, 0.085, 0.052, 0.01])
    other = tree.trunk(Limb(line, radii), None)
    crown(rng, tree, trunk, 7, 0.42, 0.36)
    crown(rng, tree, other, 6, 0.32, 0.46)
    return tree


def broken():
    """An old oak, split from its fork down: one half stands, of the other a
    leaning shard."""
    rng = np.random.default_rng(23)
    tree = Tree("tree_broken", 23, 7.6, growth.Look(23, 7.6, 0.30, 0.65), 12)
    line, radii = bent([[0, -SUNK, 0], [0, 0, 0], [-0.03, 0.9, 0.0], [-0.12, 1.7, 0.02], [-0.42, 2.9, 0.1], [-0.52, 4.2, 0.36], [-0.95, 5.5, 0.42], [-1.1, 6.5, 0.7]],
                       [0.62, 0.53, 0.45, 0.40, 0.275, 0.225, 0.165, 0.115])
    trunk = tree.trunk(Limb(line, radii, "torn"), foot_shape(rng, 6, 0.7, 1.0, (-0.5, 0.8, 1.9), 0.08), 0.42)
    # It leaned out, turned up to the light and broke there: an even curve to a
    # thin end would be a horn.
    line, radii = bent([[0.1, 0.75, 0.0], [0.36, 1.45, -0.02], [0.73, 2.05, -0.13], [0.89, 2.65, -0.12], [1.02, 3.15, -0.2]],
                       [0.27, 0.265, 0.24, 0.195, 0.13])
    tree.trunk(Limb(line, radii, "torn"), lambda angles, share: 1.0 + 0.16 * np.sin(2 * angles + 0.6) + 0.07 * np.sin(5 * angles), 0.5)
    shard = grow(rng, [0.16, 1.5, 0.12], [0.22, 1.0, 0.3], 1.25, 0.09, 0.02, wander=0.05, kinks=0.0, order=1)
    tree.add([shard])
    limb = grow(rng, trunk.at(0.62)[0], [-0.95, 0.42, -0.35], 2.9, 0.135, 0.02, wander=0.19, lift=0.07, kinks=0.12)
    other = grow(rng, trunk.at(0.74)[0], [0.8, 0.6, 0.45], 2.5, 0.115, 0.016, wander=0.24, lift=0.06, kinks=0.2)
    third = grow(rng, trunk.at(0.86)[0], [-0.25, 0.9, -0.6], 2.1, 0.09, 0.014, wander=0.2, lift=0.05, kinks=0.2)
    for main in tree.add([limb, other, third]):
        second = tree.add(branch(rng, main, 5, 0.25, 0.95, 0.5, 2, (0.5, 0.95), 0.4, 0.006, None, 0.08))
        for twig in second:
            if twig.length > 0.4:
                tree.add(branch(rng, twig, 3, 0.3, 0.95, 0.5, 3, (0.5, 0.9), 0.0, 0.004))
    tree.add(branch(rng, trunk, 5, 0.45, 0.97, 0.2, 2, (0.7, 1.2), 0.75))
    return tree


def leaning():
    """A thorn the wind bent to the east all its life (+x)."""
    rng = np.random.default_rng(12)
    tree = Tree("tree_leaning", 12, 6.4, growth.Look(12, 6.4, 0.30, 0.35))
    line, radii = bent([[-0.12, -SUNK, 0], [0, 0, 0], [0.22, 0.8, 0.09], [0.42, 1.6, -0.02], [0.92, 2.6, -0.1], [1.62, 3.5, 0.1], [2.25, 4.5, 0.05], [3.1, 5.4, 0.22]],
                       [0.31, 0.26, 0.215, 0.20, 0.15, 0.105, 0.062, 0.01])
    trunk = tree.trunk(Limb(line, radii), foot_shape(rng, 4, 0.9, 0.75, (2.6, 0.8, 0.9), 0.09))
    line, radii = bent([[0.36, 1.35, 0.0], [0.42, 2.1, 0.32], [0.86, 3.2, 0.66], [1.2, 4.3, 0.8], [1.95, 5.2, 1.1]], [0.12, 0.115, 0.082, 0.05, 0.01])
    other = tree.trunk(Limb(line, radii), None)
    wind = np.array([0.42, 0.10, 0.08])
    crown(rng, tree, trunk, 8, 0.34, 0.36, wind, 0.22, (4, 3), (0.5, 1.0))
    crown(rng, tree, other, 6, 0.35, 0.42, wind, 0.22, (4, 3), (0.5, 1.0))
    return tree


def young():
    """A young birch of three stems."""
    rng = np.random.default_rng(5)
    tree = Tree("tree_young", 5, 5.6, growth.Look(5, 5.6, 0.36, 0.6), 7)
    line, radii = bent([[0, -SUNK, 0], [0, 0, 0], [0.04, 1.4, 0.05], [-0.06, 2.9, 0.12], [0.1, 4.3, 0.08], [0.05, 5.6, 0.2]], [0.13, 0.105, 0.078, 0.057, 0.034, 0.005])
    trunk = tree.trunk(Limb(line, radii), foot_shape(rng, 3, 0.7, 0.4, None, 0.03))
    line, radii = bent([[0.03, -0.3, 0.02], [0.13, 0.4, -0.05], [0.42, 1.7, -0.2], [0.6, 3.1, -0.24], [0.95, 4.5, -0.42]], [0.075, 0.07, 0.054, 0.035, 0.005])
    other = tree.trunk(Limb(line, radii), None)
    line, radii = bent([[-0.02, -0.3, 0.03], [-0.13, 0.35, 0.1], [-0.36, 1.2, 0.34], [-0.46, 2.0, 0.42]], [0.06, 0.055, 0.045, 0.034])
    tree.trunk(Limb(line, radii, "torn"), None, 0.18)
    for leader, count in ((trunk, 11), (other, 9)):
        for limb in tree.add(branch(rng, leader, count, 0.3, 0.95, 0.34, 1, (0.45, 0.8), 0.25, 0.005, None, 0.05)):
            if limb.length > 0.5:
                tree.add(branch(rng, limb, 4, 0.3, 0.95, 0.42, 3, (0.4, 0.8), 0.0, 0.004, None, -0.02))
    return tree


def pine():
    """An old pine: a long bent spar without limbs, and high up what is left of
    a flat crown."""
    rng = np.random.default_rng(66)
    tree = Tree("tree_pine", 66, 11.4, growth.Look(66, 11.4, 0.28, 0.5), 10)
    line, radii = bent([[0, -SUNK, 0], [0, 0, 0], [0.14, 2.4, -0.06], [0.05, 5.0, -0.2], [0.42, 7.6, -0.08], [0.5, 9.4, 0.18], [0.95, 11.1, 0.2]],
                       [0.34, 0.285, 0.225, 0.19, 0.15, 0.105, 0.03])
    trunk = tree.trunk(Limb(line, radii), foot_shape(rng, 5, 0.65, 0.6, (1.9, 0.6, 1.2), 0.04))
    for up in (3.1, 4.0, 4.7, 5.6, 6.2):
        at, along, radius = trunk.at((up + SUNK) / 11.75)
        turn = rng.uniform(0, 2 * math.pi)
        tree.add([grow(rng, at, [math.cos(turn), rng.uniform(-0.3, 0.2), math.sin(turn)], rng.uniform(0.25, 0.7) + radius,
                       0.04, 0.026, 0.1, 0.0, 0.0, end="torn", order=2)])
    turn = 0.4
    for up, length in ((6.9, 2.2), (7.6, 2.9), (8.3, 2.5), (8.9, 3.0), (9.5, 2.1), (10.1, 1.9), (10.6, 1.2)):
        turn += growth.GOLDEN + rng.normal() * 0.3
        at, along, radius = trunk.at((up + SUNK) / 11.75)
        # They reach out level, sink under what they once bore, and turn up at the end.
        limb = grow(rng, at, [math.cos(turn), 0.12, math.sin(turn)], length, radius * 0.62, 0.014, 0.24, 0.10, 0.05, kinks=0.22)
        tree.add([limb])
        for twig in tree.add(branch(rng, limb, 4, 0.4, 0.97, 0.46, 2, (0.5, 0.95), 0.25, 0.006, None, 0.12)):
            if twig.length > 0.4:
                tree.add(branch(rng, twig, 3, 0.3, 0.95, 0.5, 3, (0.5, 0.9), 0.0, 0.004, None, 0.08))
    return tree


# How the stems of a clump stand about its middle, m, how high each is and how
# thick at its foot. Between two neighbours nobody fits through: from trunk to
# trunk less than 0.8 m.
CLUMP = ((0.0, 0.0, 4.9, 0.062), (0.62, 0.22, 4.1, 0.050), (0.30, 0.76, 3.3, 0.044), (-0.38, 0.62, 4.5, 0.056),
         (-0.72, -0.02, 2.6, 0.040), (-0.36, -0.66, 3.9, 0.050), (0.40, -0.60, 3.0, 0.042))


def thicket():
    """Young trees that stood too thick to live and burnt together: whips with
    a few twigs, drawn toward the light and bent apart."""
    rng = np.random.default_rng(91)
    tree = Tree("tree_thicket", 91, 4.9, growth.Look(91, 4.9, 0.55, 0.3), 5)
    for number, (x, z, height, thick) in enumerate(CLUMP):
        out = np.array([x, 0.0, z]) * 0.16 + rng.normal(size=3) * [0.12, 0.0, 0.12]
        points = [[x, -SUNK, z], [x, 0.0, z]] + [
            [x + out[0] * share ** 1.4 * height * 0.42 + rng.normal() * 0.05, share * height, z + out[2] * share ** 1.4 * height * 0.42 + rng.normal() * 0.05]
            for share in (0.3, 0.62, 1.0)]
        is_broken = number in (4, 6)
        line, radii = bent(points, [thick * 1.15, thick, thick * 0.78, thick * 0.5, thick * 0.34 if is_broken else 0.006])
        stem = tree.trunk(Limb(line, radii, "torn" if is_broken else "point"), None, 0.12)
        for limb in tree.add(branch(rng, stem, 9 if number < 4 else 6, 0.22, 0.97, 0.27, 2, (0.4, 0.8), 0.25, 0.004, None, 0.09)):
            if limb.length > 0.6:
                tree.add(branch(rng, limb, 2, 0.4, 0.9, 0.45, 3, (0.4, 0.8), 0.0, 0.003))
    return tree


# Near, further off, far off and the shadow: sides and lengths of the trunk,
# then of limbs of the first, second and third order.
FINE = {
    "tree_tall": [((9, 13), [(4, 3), (3, 1), (3, 1)]), ((5, 5), [(3, 2), (3, 1), (3, 1)]), ((3, 3), [(3, 1)]), ((4, 4), [(3, 1)])],
    "tree_forked": [((12, 14), [(5, 4), (3, 3), (3, 1)]), ((6, 6), [(3, 3), (3, 1), (3, 1)]), ((3, 4), [(3, 1)]), ((4, 4), [(3, 1)])],
    "tree_broken": [((14, 14), [(6, 5), (4, 3), (3, 2)]), ((7, 6), [(4, 3), (3, 1), (3, 1)]), ((3, 3), [(3, 1)]), ((4, 4), [(3, 2), (3, 1)])],
    "tree_leaning": [((11, 13), [(4, 4), (3, 3), (3, 1)]), ((5, 6), [(3, 3), (3, 1), (3, 1)]), ((3, 3), [(3, 1)]), ((4, 4), [(3, 1)])],
    "tree_young": [((7, 9), [(3, 4), (3, 2), (3, 1)]), ((4, 5), [(3, 2), (3, 1), (3, 1)]), ((3, 3), [(3, 1)]), ((3, 4), [(3, 1)])],
    "tree_pine": [((10, 13), [(5, 4), (3, 3), (3, 1)]), ((5, 6), [(3, 3), (3, 1), (3, 1)]), ((3, 4), [(3, 1)]), ((4, 4), [(3, 1)])],
    "tree_thicket": [((5, 5), [(3, 2), (3, 1), (3, 1)]), ((3, 3), [(3, 1), (3, 1), (3, 1)]), ((3, 1), [(3, 1)]), ((3, 2), [(3, 1)])],
}
# A clump is drawn by the hundred, and the fir has many limbs.
FEWER = {"tree_thicket": {"near": 620, "mid": 170, "far": 34, "proxy": 60}, "tree_tall": {"near": 948}}
LEVELS = (("near", NEAR), ("mid", MID), ("far", FAR), ("proxy", SHADOW))
# Where a limb is as thin as a pixel only the trunks are left, bent as they are,
# and the longest limbs. A clump is nothing but whips already.
# The broken one keeps the limb that is its top.
AFAR = {"tree_broken": 27}
AFAR_ELSE = 24
TRUNK_AFAR = {"tree_tall": (3, 1), "tree_forked": (3, 1), "tree_broken": (3, 1), "tree_leaning": (3, 2), "tree_young": (3, 1), "tree_pine": (3, 2)}
# Far off the second stem of the forked one ends broken: drawn to its thin tip
# with so few sides it would be a horn. On the skyline it is as high.
BROKEN = {"tree_forked": {"far": (1, 0.8, "torn"), "afar": (1, 0.8, "point")}}


# How many boxes stand for each trunk.
SOLID = {"tree_tall": [1], "tree_forked": [3, 1], "tree_broken": [2, 1], "tree_leaning": [4, 2], "tree_young": [2, 2],
         "tree_pine": [2], "tree_thicket": [1, 1, 2, 1, 3, 1, 1]}


def make(folder):
    """Writes them and gives where each is solid."""
    boxes = {}
    for tree in (tall(), forked(), broken(), leaning(), young(), pine(), thicket()):
        for number, (level, most) in enumerate(LEVELS):
            trunk, orders = FINE[tree.name][number]
            most = FEWER.get(tree.name, {}).get(level, most)
            mesh = tree.build(most, trunk, orders, 0.03 if level == "proxy" else 0.0, level in ("near", "mid"),
                              BROKEN.get(tree.name, {}).get(level))
            shapes.write(folder, tree.name, level, mesh)
        if tree.name in TRUNK_AFAR:
            shapes.write(folder, tree.name, "afar", tree.build(
                AFAR.get(tree.name, AFAR_ELSE), TRUNK_AFAR[tree.name], [(3, 1)], shaped=False,
                broken=BROKEN.get(tree.name, {}).get("afar")))
        boxes[tree.name] = solid_boxes.trunk(tree.trunks, SOLID[tree.name])
    return boxes
