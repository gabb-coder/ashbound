"""What fire leaves of a bush of gorse. Only drawn, never solid, and so thin
that one sees through it: a body goes through, and nobody hides in it. What
grew lower is in ground_cover.py."""
import math

import numpy as np

import shapes
from growth import Limb, Look, branch, grow, moved_with, skin
from shapes import Mesh


SCRUB_HIGH = 0.80
# Share of its burn that shows. The fire went through so thin a bush faster
# than it took to char it: a black one has no form left that could be seen.
CHARRED = 0.34


def scrub(folder):
    """A bush of gorse, waist high, scorched: bent stems that rise from one
    root, fork, and end in a tangle of broken twigs."""
    burnt = Look(83, SCRUB_HIGH, 0.3, 0.55, 0.15)

    def look(points):
        tints, burns, ash, worn = burnt(points)
        # Paler and warmer than a trunk: twigs keep their brown skin.
        return tints * [1.50, 1.36, 1.20], burns * CHARRED, ash, worn

    def flat(limb):
        # No higher than it is told to be, and none of it creeps in the ground.
        limb.line[:, 1] = np.clip(limb.line[:, 1], -0.05, SCRUB_HIGH)
        return limb

    rng = np.random.default_rng(83)
    stems, twigs = [], []
    for number in range(14):
        turn = number * 2.4 + rng.uniform(-0.3, 0.3)
        slope = 0.10 + 1.0 * math.sqrt((number + 0.3) / 14)
        way = np.array([math.cos(turn) * math.sin(slope), math.cos(slope), math.sin(turn) * math.sin(slope)])
        foot = np.array([math.cos(turn), 0.0, math.sin(turn)]) * rng.uniform(0.02, 0.10) + [0, -0.04, 0]
        length = rng.uniform(0.72, 0.95) if number % 4 else rng.uniform(0.5, 0.65)
        stem = flat(grow(rng, foot, way, length, rng.uniform(0.012, 0.020), 0.006, 0.42, 0.07, 0.0, 0.09, kinks=0.35))
        stems.append(stem)
        for twig in branch(rng, stem, 6, 0.28, 0.97, 0.52, 2, (0.45, 1.05), 0.0, 0.004, None, 0.08, share_of=(0.5, 0.75)):
            twigs.append(flat(twig))
    longest = sorted(twigs, key=lambda twig: -twig.length)
    for level, picks, pieces, count, wider in (("near", 14, 3, 76, 1.0), ("far", 8, 1, 16, 1.7), ("afar", 8, 1, 3, 2.6), ("proxy", 9, 1, 0, 1.2)):
        mesh, chance = Mesh(), np.random.default_rng(84)
        drawn = {}
        for stem in stems[:picks]:
            moved_with(stem, drawn, pieces)
            skin(mesh, Limb(stem.line, stem.radii * wider), 3, pieces, look, chance)
        for twig in [one for one in longest if id(one.parent) in drawn][:count]:
            twig = moved_with(twig, drawn, 1)
            skin(mesh, Limb(twig.line, np.maximum(twig.radii * wider, 0.0045 * wider)), 3, 1, look, chance)
        shapes.write(folder, "scrub", level, mesh)


def make(folder):
    scrub(folder)
