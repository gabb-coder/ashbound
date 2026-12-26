"""What covers the ground between the larger things. Only drawn, never solid.

The plants: grass in swathes and tall in clumps, tussocks, bracken, bare
stalks, heather, and what of them lies flat. Each is a patch of cards, most
of them upright and crossed, on which paint_plants.py has painted some dozens
of blades: as triangles so many would cost a hundred times as much. No card
shows a straight edge, and those that lie flat close the ground under the
upright ones, for a player looks down at his feet as well.

The stones: a drift of pebbles, shards of slate, a family of stones sunk in the
ground. And roots, that come out of it round a tree."""
import math

import numpy as np

import rocks
import shapes
from growth import Look, grow, skin
from paint_plants import CELLS, SIDE
from shapes import Mesh, smooth, unit

# Flat things are so far over the ground, m: more than the ground is off
# between two of its corners there.
LIFT = 0.03
# How far upright cards go into the ground, m.
SUNK = 0.05
# Share of a stone's height that is under the ground.
STONE_SUNK = 0.36


def card(mesh, cell, foot, along, up, wide, high, tint, share=(0.0, 1.0), ash=0.0, bend=0.0):
    """One cell of the picture (`share`: from where to where across it), its
    lower edge `wide` m long through `foot`. `bend`: how far its upper edge
    hangs over, m; it has two pieces then."""
    left, top, across, down = CELLS[cell]
    low_u, high_u = [(left + 1.0 + (across - 2.0) * s) / SIDE for s in share]
    if mesh.flip:
        low_u, high_u = high_u, low_u
    rows = [0.0, 0.55, 1.0] if bend else [0.0, 1.0]
    over = unit(np.cross(along, up))
    # Lit as part of the whole patch, not as a sheet of paper: mostly from above.
    normal = unit(np.asarray(up) * 0.75 + over * 0.45 + [0.0, 0.35, 0.0])
    before = None
    for row in rows:
        middle = np.asarray(foot, float) + np.asarray(up) * high * row + over * bend * row ** 2
        v = (top + down - 1.0 - (down - 2.0) * row) / SIDE
        corners = [mesh.corner(middle + np.asarray(along) * wide * side, (u, v), tint, 0.0, ash * row, row, normal, along)
                   for side, u in ((-0.5, low_u), (0.5, high_u))]
        if before is not None:
            mesh.face(before[0], before[1], corners[1], corners[0])
        before = corners


def flat(mesh, cell, middle, turn, size, tint, lift=LIFT):
    """A card that lies on the ground, its rim a little lower than its middle."""
    left, top, across, down = CELLS[cell]
    along, over = np.array([math.cos(turn), 0.0, math.sin(turn)]), np.array([-math.sin(turn), 0.0, math.cos(turn)])
    corners = [mesh.corner(np.asarray(middle, float) + (along * x + over * z) * size * 0.5 + [0.0, lift, 0.0],
                           ((left + 1 + (across - 2) * (x + 1) / 2) / SIDE, (top + 1 + (down - 2) * (z + 1) / 2) / SIDE),
                           tint, 0.0, 0.0, 0.0, (0.0, 1.0, 0.0), along)
               for x, z in ((-1, -1), (-1, 1), (1, 1), (1, -1))]
    mesh.face(*corners)


def patch():
    """A mesh made of cards: paint_plants.py's picture is laid on by UV."""
    mesh = Mesh()
    mesh.flip = False
    return mesh


def fitted(mesh, like):
    """`mesh`, for further off, stretched to fill the same room as `like`: a
    patch must not change its size where one takes over from the other."""
    points, others = np.array(mesh.points), np.array(like.points)
    low, high = points.min(0), points.max(0)
    ratio = (others.max(0) - others.min(0)) / (high - low)
    moved = others.min(0) + (points - low) * ratio
    # The ground stays where it is.
    up = points[:, 1]
    moved[:, 1] = np.where(up > 0, up * others[:, 1].max() / high[1], np.maximum(up, others[:, 1].min()))
    mesh.points = list(moved)
    return mesh


def scattered(rng, count, wide, long=1.0):
    """`count` spots in a disc `wide` m across, no two of them close."""
    spots = []
    apart = wide * 0.8 / math.sqrt(count)
    while len(spots) < count:
        reach, turn = wide * 0.5 * math.sqrt(rng.random()), rng.uniform(0, 2 * math.pi)
        spot = np.array([math.cos(turn) * reach * long, math.sin(turn) * reach])
        if all(np.linalg.norm(spot - other) > apart for other in spots):
            spots.append(spot)
        apart *= 0.985
    return spots


def standing(mesh, rng, cells, spots, wide, high, blown, tones=(0.8, 1.0), ash=0.0, bend=0.0, spread=0.9, turned=0):
    """Cards on `spots`, their faces to all sides but none edge-on to its
    neighbours, leaning by `blown` toward +x, the way the wind has gone. A
    painted blade leans to the right of its card, so that is turned to +x.
    `turned`: the number of the first, for those that are put down one by one."""
    for number, spot in enumerate(spots, turned):
        turn = (number * 2.4 + rng.uniform(-0.3, 0.3)) % math.pi - math.pi / 2
        turn *= spread
        along = np.array([math.cos(turn), 0.0, math.sin(turn)])
        up = unit(np.array([blown * rng.uniform(0.3, 1.3), 1.0, blown * 0.25 + rng.normal() * 0.12]))
        along = unit(along - up * (along @ up))
        size = rng.uniform(0.8, 1.1)
        tone = rng.uniform(*tones)
        card(mesh, cells[number % len(cells)], [spot[0], -SUNK * 0.5, spot[1]], along, up, wide * size, high * size,
             (tone, tone * rng.uniform(0.96, 1.0), tone * rng.uniform(0.9, 1.0)), ash=ash, bend=bend * rng.uniform(0.5, 1.2))


def swathe(folder):
    """A stretch of low wire grass, all of it blown one way."""
    near = None
    for level, count, mats, wide, high in (("near", 21, 5, 0.90, 0.36), ("far", 9, 0, 1.15, 0.36)):
        rng, mesh = np.random.default_rng(91), patch()
        for spot in scattered(rng, mats, 1.5) if mats else []:
            tone = rng.uniform(0.42, 0.60)
            flat(mesh, "straw", [spot[0], rng.uniform(0.0, 0.02), spot[1]], rng.uniform(0, 6.28), 1.15, (tone,) * 3)
        standing(mesh, rng, ("low_a", "low_b"), scattered(rng, count, 2.1 if level == "near" else 1.8), wide, high, 0.30)
        near = mesh if level == "near" else near
        shapes.write(folder, "swathe", level, mesh if level == "near" else fitted(mesh, near))


def trodden(folder):
    """What is left of grass where feet and wind keep it down: single short
    tufts and a little of their straw, nowhere higher than a boot. Thick in a
    few places, thinner and lower the further from them, so that nobody could
    say where it ends."""
    rng, mesh = np.random.default_rng(102), patch()
    # As light as the ground it lies on: darker it is a stain, not straw.
    for spot in scattered(rng, 3, 1.3):
        tone = rng.uniform(0.80, 0.95)
        flat(mesh, "straw", [spot[0], rng.uniform(0.0, 0.01), spot[1]], rng.uniform(0, 6.28), rng.uniform(0.40, 0.62), (tone,) * 3, lift=0.022)
    hearts = scattered(rng, 4, 1.7, 1.2)
    for number in range(27):
        heart = hearts[number % len(hearts)]
        off = rng.normal(size=2) * [0.62, 0.42] * (0.45 + 0.75 * (number / 27))
        spot = np.clip(heart + off, [-1.55, -1.35], [1.55, 1.35])
        low = 1.0 - 0.5 * smooth(0.35, 1.45, float(np.linalg.norm(spot)))
        standing(mesh, rng, (("low_b", "low_a")[number % 2],), [spot], 0.50 * low, 0.150 * low, 0.35, (0.82, 1.0), turned=number)
    shapes.write(folder, "trodden", "near", mesh)


def tall_grass(folder):
    """A clump of seeded grass, thigh high, that the wind has bent over."""
    near = None
    for level, count, wide, high in (("near", 15, 0.70, 0.66), ("far", 6, 0.86, 0.70)):
        rng, mesh = np.random.default_rng(92), patch()
        if level == "near":
            flat(mesh, "straw", [0.0, 0.0, 0.0], 0.7, 1.2, (0.5,) * 3)
        standing(mesh, rng, ("tall_a", "tall_b"), scattered(rng, count, 0.95 if level == "near" else 0.62), wide, high, 0.26, bend=0.10 if level == "near" else 0.0)
        near = mesh if level == "near" else near
        shapes.write(folder, "tall_grass", level, mesh if level == "near" else fitted(mesh, near))


def tussock(folder):
    """Three hummocks that grass has made of its own dead leaves, with ash
    caked on their crowns."""
    hummocks = ((-0.38, -0.12, 0.30), (0.36, 0.22, 0.26), (0.02, -0.52, 0.20))
    near = None
    for level, cards in (("near", 7), ("far", 2)):
        rng, mesh = np.random.default_rng(93), patch()
        for x, z, high in hummocks:
            for number in range(cards):
                turn = number * math.pi / cards + rng.uniform(-0.2, 0.2)
                mesh.flip = number % 2 == 1
                along = np.array([math.cos(turn), 0.0, math.sin(turn)])
                aside = np.array([-math.sin(turn), 0.0, math.cos(turn)]) * rng.normal() * 0.035 * (level == "near")
                tone = rng.uniform(0.62, 0.85)
                card(mesh, "low_b", np.array([x, -SUNK, z]) + aside, along, (0, 1, 0), high * 2.5, high * 1.25 + SUNK, (tone,) * 3, (0.08, 0.92), ash=1.0)
        near = mesh if level == "near" else near
        shapes.write(folder, "tussock", level, mesh if level == "near" else fitted(mesh, near))


def bracken(folder):
    """A stand of bracken, dead a winter and half gone down: low clumps close
    together, single fronds that arch out from between them, and what has
    fallen lying under both. Further off only the clumps are left."""
    near = None
    for level, clumps, wide in (("near", 11, 0.80), ("far", 8, 0.92)):
        rng, mesh = np.random.default_rng(94), patch()
        for spot in scattered(rng, 3, 1.2) if level == "near" else []:
            flat(mesh, "fallen", [spot[0], 0.0, spot[1]], rng.uniform(0, 6.28), 1.0, (0.85,) * 3)
        for number, spot in enumerate(scattered(rng, clumps, 1.55 if level == "near" else 1.3)):
            mesh.flip = number % 2 == 1
            tone = rng.uniform(0.74, 1.0)
            standing(mesh, rng, ("brake",), [spot], wide, wide * 0.62, 0.16, (tone, tone), ash=0.2, turned=number)
        mesh.flip = False
        for number, spot in enumerate(scattered(rng, 14, 1.35)) if level == "near" else []:
            turn = number * 2.4 + rng.uniform(-0.4, 0.4)
            way = unit(np.array([math.cos(turn) + 0.35, 0.0, math.sin(turn) + 0.1]))
            _arch(mesh, "frond", np.array([spot[0], 0.0, spot[1]]), way, rng.uniform(0.44, 0.64), rng.uniform(0.18, 0.40), rng)
        near = mesh if level == "near" else near
        shapes.write(folder, "bracken", level, mesh if level == "near" else fitted(mesh, near))


def _arch(mesh, cell, foot, way, long, high, rng):
    """A frond along `way` that rises to `high` m and comes down again: its
    foot is on the lower edge of its cell."""
    left, top, across, down = CELLS[cell]
    wide = long * across / down
    side = unit(np.cross([0.0, 1.0, 0.0], way) + [0.0, rng.normal() * 0.3, 0.0])
    tone, before = rng.uniform(0.78, 1.0), None
    for share, rise in ((0.0, -0.02), (0.52, high), (1.0, high * rng.uniform(0.15, 0.7) + 0.05)):
        middle = foot + way * long * share + [0.0, rise, 0.0]
        v = (top + down - 1.0 - (down - 2.0) * share) / SIDE
        # In the shade of the others where it comes out between them.
        lit = tone * (0.6 + 0.4 * min(1.0, share * 2.0))
        corners = [mesh.corner(middle + side * wide * s, ((left + 1.0 + (across - 2.0) * (s + 0.5)) / SIDE, v), (lit, lit * 0.98, lit * 0.95), 0.0, 0.2, share * 0.6,
                               unit([way[0] * 0.3 * (2 * share - 1), 1.0, way[2] * 0.3 * (2 * share - 1)]), way)
                   for s in (-0.5, 0.5)]
        if before is not None:
            mesh.face(before[0], before[1], corners[1], corners[0])
        before = corners


def stalks(folder):
    """Docks and thistles, dead and dry."""
    near = None
    for level, count, wide in (("near", 6, 0.62), ("far", 2, 0.8)):
        rng, mesh = np.random.default_rng(95), patch()
        if level == "near":
            flat(mesh, "twigs", [0.05, 0.0, 0.0], 0.4, 1.0, (1.0,) * 3)
        standing(mesh, rng, ("stalks",), scattered(rng, count, 0.8 if count > 2 else 0.2), wide, wide * 1.05, 0.10)
        near = mesh if level == "near" else near
        shapes.write(folder, "stalks", level, mesh if level == "near" else fitted(mesh, near))


def ling(folder):
    """Heather where it still stands close: low bushes that run into each
    other, dead and brown."""
    near = None
    for level, count, wide in (("near", 11, 0.80), ("far", 4, 1.15)):
        rng, mesh = np.random.default_rng(96), patch()
        for spot in scattered(rng, 3, 1.0) if level == "near" else []:
            flat(mesh, "twigs", [spot[0], 0.0, spot[1]], rng.uniform(0, 6.28), 0.95, (0.95,) * 3)
        standing(mesh, rng, ("heather_a", "heather_b"), scattered(rng, count, 1.5 if level == "near" else 0.8), wide, wide * 0.46, 0.08)
        near = mesh if level == "near" else near
        shapes.write(folder, "ling", level, mesh if level == "near" else fitted(mesh, near))


def twig_litter(folder):
    """What has come down under the trees and lies there."""
    rng, mesh = np.random.default_rng(97), patch()
    for number, spot in enumerate(scattered(rng, 5, 1.7)):
        flat(mesh, "twigs" if number % 3 else "fallen", [spot[0], 0.012 * number, spot[1]], rng.uniform(0, 6.28), rng.uniform(0.9, 1.25), (0.95,) * 3)
    shapes.write(folder, "twig_litter", "near", mesh)


def _stone(rng, size, flatness, seed, value, corners=0):
    """A stone worn round, its foot a third of its height in the ground. A
    small one is hardly more than a dot and needs no more corners than that."""
    corners = corners or (15 if size > 0.2 else 10 if size > 0.11 else 7)
    points, faces = rocks.fieldstone(rng, size, flatness, corners)
    low, high = points[:, 1].min(), points[:, 1].max()
    points = points - [0.0, low + (high - low) * STONE_SUNK, 0.0]
    return rocks.dressed(points, faces, None, seed, value, rocks.WORN_CREASE)


def pebble_drift(folder):
    """Stones that rain has washed together: a few as large as a loaf, many as
    small as an egg, the small ones at the rim and between the large ones."""
    rng, mesh = np.random.default_rng(98), Mesh()
    for number in range(17):
        size = 0.26 * 0.88 ** number * rng.uniform(0.85, 1.15) + 0.045
        reach = 1.0 * math.sqrt(rng.random()) * (0.45 + 0.55 * number / 16)
        turn = rng.uniform(0, 2 * math.pi)
        at = np.array([math.cos(turn) * reach * 1.15, 0.0, math.sin(turn) * reach * 0.8])
        mesh.join(_stone(rng, size, 0.6, 500 + number, rng.uniform(0.78, 1.0)), at=at)
    shapes.write(folder, "pebble_drift", "near", mesh)


def slate_shards(folder):
    """Plates that frost has split off a bed, some still leaning on others."""
    rng, mesh = np.random.default_rng(99), Mesh()
    for number, spot in enumerate(scattered(rng, 17, 1.7, 1.2)):
        size, thick = 0.29 * 0.94 ** number * rng.uniform(0.8, 1.2) + 0.07, rng.uniform(0.018, 0.04)
        turns = np.sort(rng.uniform(0, 2 * math.pi, 5) * 0.35 + np.arange(5) * 2 * math.pi / 5)
        rim = np.array([[math.cos(t) * size * 0.5 * rng.uniform(0.7, 1.1), math.sin(t) * size * 0.38 * rng.uniform(0.7, 1.1)] for t in turns])
        up = unit([rng.normal() * 0.12, 1.0, rng.normal() * 0.12]) if number % 3 else unit([0.24, 1.0, -0.10])
        along = unit(np.cross([0.0, math.sin(number), math.cos(number)], up))
        over = np.cross(up, along)
        corners = np.array([along * x + over * z + up * (thick * s) for s in (-0.5, 0.5) for x, z in rim])
        points, faces = rocks.hull(corners * rocks.AS_LARGE)
        points = points / rocks.AS_LARGE
        plate = rocks.dressed(points, faces, None, 600 + number, rng.uniform(0.7, 1.0))
        # No two plates lie in the same plane, and none lies wholly in the ground.
        mesh.join(plate, at=np.array([spot[0], 0.018 - points[:, 1].min() * 0.55, spot[1]]))
    shapes.write(folder, "slate_shards", "near", mesh)


def stone_family(folder):
    """A stone let into the ground with smaller ones round it, down to
    pebbles: what lies about never comes in one size."""
    family = ((0.0, 0.0, 0.62, 0.62), (0.52, 0.20, 0.36, 0.75), (-0.42, 0.34, 0.30, 0.8), (0.16, -0.46, 0.24, 0.8), (-0.55, -0.22, 0.17, 0.9),
              (0.80, -0.14, 0.15, 0.9), (0.38, 0.56, 0.13, 0.9), (-0.12, 0.62, 0.10, 1.0), (-0.80, 0.22, 0.09, 1.0), (0.62, -0.46, 0.10, 1.0))
    near = None
    for level, count in (("near", 10), ("far", 3)):
        rng, mesh = np.random.default_rng(100), Mesh()
        for number, (x, z, size, flatness) in enumerate(family[:count]):
            mesh.join(_stone(rng, size, flatness * 0.85, 700 + number, 1.0 - 0.06 * (number % 4), 0 if level == "near" else 9), at=np.array([x, 0.0, z]))
        near = mesh if level == "near" else near
        shapes.write(folder, "stone_family", level, mesh if level == "near" else fitted(mesh, near))


def roots(folder):
    """Roots that come out of the ground beside a trunk, fork once and go in
    again: hardly thicker than a thumb, and most of each still buried."""
    rng, mesh = np.random.default_rng(101), Mesh()
    look = Look(101, 1.0, 0.35, 0.45, 0.8)
    for number in range(4):
        turn = number * 2 * math.pi / 4 + rng.uniform(-0.3, 0.3)
        way = np.array([math.cos(turn), 0.0, math.sin(turn)])
        root = grow(rng, way * 0.12, way, rng.uniform(0.8, 1.35), rng.uniform(0.03, 0.05), 0.010,
                    0.36, 0.0, 0.0, 0.22, kinks=0.25)
        waves, along = rng.uniform(1.4, 2.6), len(root.line) * 5 // 9
        lay(root, waves, 0.0)
        lean = turn + rng.choice([-1.0, 1.0]) * rng.uniform(0.5, 0.8)
        fork = grow(rng, root.line[along], np.array([math.cos(lean), 0.0, math.sin(lean)]),
                    rng.uniform(0.35, 0.55), root.radii[along] * 0.8, 0.008, 0.36, 0.0, 0.0, 0.16, kinks=0.25)
        height = root.line[along][1]
        lay(fork, 1.0, height)
        skin(mesh, root, 4, 5, look, rng)
        skin(mesh, fork, 3, 5, look, rng)
    shapes.write(folder, "roots", "near", mesh)


def lay(root, waves, start):
    """Lets a root rise and dip along its way and end under the ground."""
    share = np.linspace(0.0, 1.0, len(root.line))
    root.line[:, 1] = (0.030 * np.sin(share * math.pi * waves + 0.5) + 0.020) * (1 - share) - 0.06 * share ** 2
    root.line[:, 1] += (start - root.line[0][1]) * (1 - share) if start else 0.0


def make(folder):
    for one in (swathe, trodden, tall_grass, tussock, bracken, stalks, ling, twig_litter, pebble_drift, slate_shards, stone_family, roots):
        one(folder)
