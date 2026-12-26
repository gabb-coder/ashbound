"""How burnt wood grows and breaks: limbs as bent lines that taper, fork and
end where the fire or the wind took the rest of them, and the skin that is
drawn over them at any fineness. Every fineness is the same tree: the trunk
keeps its line and the largest limbs stay where they are."""
import math

import numpy as np

import shapes
from shapes import smooth, unit

# How many metres of the bark photo repeat round a trunk: bark.tres, tile_m.
TILE = 1.0
GOLDEN = math.radians(137.5)


class Limb:
    def __init__(self, line, radii, end="point", weight=1.0, order=1):
        self.line, self.radii = np.asarray(line, float), np.asarray(radii, float)
        self.end, self.order, self.weight = end, order, weight
        self.length = float(np.linalg.norm(np.diff(self.line, axis=0), axis=1).sum())
        # What it grew from, if that is a limb too, and how far along it.
        self.parent, self.share = None, 0.0

    def at(self, share):
        """Where it is, which way it goes and how thick it is there."""
        k = share * (len(self.line) - 1)
        low = min(int(k), len(self.line) - 2)
        t = k - low
        return (self.line[low] * (1 - t) + self.line[low + 1] * t,
                unit(self.line[low + 1] - self.line[low]),
                self.radii[low] * (1 - t) + self.radii[low + 1] * t)


def grow(rng, start, way, length, thick, thin, wander=0.16, lift=0.05, sag=0.0, step=0.16,
         taper=0.8, kinks=0.12, end="point", order=1):
    """One limb. `lift` turns it toward the light and `sag` toward the ground
    as it gets on; `kinks` is how likely it turns sharply where a side limb
    once was."""
    count = max(4, int(length / step))
    line, way = [np.asarray(start, float)], unit(way)
    drift = rng.normal(size=3)
    for k in range(count):
        drift = 0.75 * drift + 0.65 * rng.normal(size=3)
        push = drift * wander * 0.5
        if rng.random() < kinks:
            push = push + rng.normal(size=3) * 0.34
        share = k / count
        way = unit(way + push + np.array([0.0, lift - sag * share, 0.0]))
        line.append(line[-1] + way * length / count)
    along = np.linspace(0.0, 1.0, count + 1)
    radii = thin + (thick - thin) * (1.0 - along) ** taper
    return Limb(line, radii, end, length * thick, order)


def side_way(rng, along, turn, spread):
    """A way that leaves `along` at `spread` radians, turned round it."""
    side = unit(np.cross(along, [0.31, 0.17, 0.93]))
    over = np.cross(along, side)
    return unit(along * math.cos(spread)
                + (side * math.cos(turn) + over * math.sin(turn)) * math.sin(spread))


def branch(rng, parent, count, low, high, reach, order, spread=(0.6, 1.05), snapped=0.35,
           thinnest=0.005, swept=None, lift=0.06, sag=0.0, share_of=(0.45, 0.68), wander=0.2):
    """Side limbs of `parent` between two shares of its length, `reach` times
    as long as what is left of it."""
    made, turn = [], rng.uniform(0, 2 * math.pi)
    for k in range(count):
        share = low + (high - low) * (k + rng.uniform(0.15, 0.85)) / count
        at, along, radius = parent.at(share)
        turn += GOLDEN + rng.normal() * 0.35
        way = side_way(rng, along, turn, rng.uniform(*spread))
        if swept is not None:
            way = unit(way + swept)
        if way[1] < -0.25:
            way = unit(way * [1.0, 0.3, 1.0])
        thick = radius * rng.uniform(*share_of)
        length = parent.length * (1.0 - share * 0.62) * reach * rng.uniform(0.65, 1.3)
        end, thin = "point", thinnest
        if rng.random() < snapped:
            length *= rng.uniform(0.28, 0.6)
            thin, end = thick * rng.uniform(0.55, 0.75), "torn"
        if thick < 0.013:
            end, thin = "point", 0.003
        limb = grow(rng, at, way, length, max(thick, 0.008), thin, wander=wander, lift=lift,
                    sag=sag, end=end, order=order)
        limb.parent, limb.share = parent, share
        made.append(limb)
    return made


class Look:
    """What the fire left on the wood: black from the foot up and wherever it
    was fed, elsewhere scorched bark, and pale dead wood where the bark fell."""

    def __init__(self, seed, height, black_to=0.35, bare=0.35, ash=0.75):
        self.noise, self.height = shapes.Noise(seed), height
        self.black_to, self.bare, self.ash = black_to, bare, ash

    def __call__(self, points):
        points = np.asarray(points, float)
        up = points[:, 1] / self.height
        rough = self.noise.at(points, 0.9)
        streak = self.noise.at(points * [1.0, 0.22, 1.0] + 7.0, 0.35)
        black = 1.0 - smooth(self.black_to - 0.22, self.black_to + 0.25, up + rough * 0.16)
        bare = smooth(0.25, 0.7, streak * 0.8 + rough * 0.5 + self.bare * smooth(0.15, 0.6, up))
        bare = bare * (1.0 - black * 0.85)
        burns = 0.43 + 0.60 * black + 0.22 * rough * (1.0 - 0.6 * black) - 0.33 * bare
        value = 0.33 + 0.08 * rough + 0.27 * bare
        tints = np.stack([value, value * (0.965 + 0.03 * bare), value * (0.90 + 0.08 * bare)], -1)
        return tints, burns, np.full(len(points), self.ash), 0.25 * bare


def foot_shape(rng, lobes, flare, reach, cat=None, fluting=0.05, sunk=0.55):
    """How far out of round a trunk is that begins `sunk` under the ground:
    roots that spread over its lowest `reach` metres, a little fluting further
    up and, with `cat` (which way it faces, half its width in radians, how high
    it goes, m), a hollow the fire ate into it."""
    starts = rng.uniform(0, 2 * math.pi, 3)
    middles = (np.arange(lobes) + rng.uniform(-0.3, 0.3, lobes)) * 2 * math.pi / lobes
    strength = rng.uniform(0.7, 1.15, lobes)

    def shape(angles, metres):
        up = metres - sunk
        near = max(0.0, 1.0 - max(0.0, up) / reach) ** 2.4
        # Nothing half way between two roots: there the ground comes up.
        root = np.max([much * np.cos(np.clip((angles - m + math.pi) % (2 * math.pi) - math.pi, -math.pi / lobes, math.pi / lobes) * lobes / 2)
                       for m, much in zip(middles, strength)], axis=0)
        out = 1.0 + near * flare * (0.1 + root)
        out += fluting * (np.sin(3 * angles + starts[0] + up * 0.7) + 0.6 * np.sin(5 * angles + starts[1] - up * 1.1))
        if cat is not None and up < cat[2]:
            off = np.abs((angles - cat[0] + math.pi) % (2 * math.pi) - math.pi)
            wide = cat[1] * (1.0 - max(0.0, up) / cat[2]) ** 0.7
            out -= 0.42 * (1.0 - smooth(wide * 0.45, wide, off)) * out
        return out
    return shape


def around(radius):
    """Metres of the photo round something that thick: a whole number of
    tiles, so that the seam does not show, unless it is too thin to tell."""
    girth = 2 * math.pi * radius
    return max(1, round(girth / TILE)) * TILE if girth > 0.55 * TILE else max(girth, 0.12)


def moved_with(limb, drawn, pieces):
    """The limb where that which it grew from is drawn: a bent one drawn as
    one straight length no longer goes through every place it went through."""
    whole, parent = limb, drawn.get(id(limb.parent))
    if parent is not None and limb.order > 1 and parent.order > 0:
        limb = Limb(limb.line + parent.at(limb.share)[0] - limb.line[0], limb.radii, limb.end, limb.weight, limb.order)
    line, radii = shapes.thin_out(limb.line, limb.radii, pieces)
    knots = np.linalg.norm(np.diff(line, axis=0), axis=1)
    many = np.linspace(0.0, 1.0, len(limb.line))
    along = np.r_[0.0, np.cumsum(knots)] / max(knots.sum(), 1e-9)
    drawn[id(whole)] = Limb(np.stack([np.interp(many, along, line[:, k]) for k in range(3)], -1),
                            np.interp(many, along, radii), limb.end, limb.weight, limb.order)
    return limb


def skin(mesh, limb, sides, pieces, look, rng, shape=None, inside=0.0, jag=0.12, heights=(), torn_from=4):
    """Draws one limb with `pieces` lengths of `sides` faces. `inside`: that
    much thinner, for what only casts a shadow. `heights`: where a length ends
    in any case. `torn_from`: with fewer sides a torn end is cut off flat."""
    line, radii = shapes.thin_out(limb.line, limb.radii, pieces, heights)
    # A prism lies inside the round limb it stands for: as wide as that on the mean.
    radii = np.maximum(radii * (1.0 + 0.9 / sides ** 1.6) - inside, 0.004)
    end = limb.end if sides >= torn_from else ("point" if limb.end == "point" else "blunt")
    shapes.tube(mesh, line, radii, sides, look, shape, end, around(limb.radii[0]),
                jag, rng, down=float(rng.uniform(0, 3.0)))
