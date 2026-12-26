"""Stumps, logs and the heaps of sticks that lie under burnt trees. Stumps and
logs about 300 triangles; both stand high enough to be solid in the smallest
size (ScatterKit.LEAST_SOLID)."""
import math

import numpy as np

import growth
import shapes
import solid_boxes
from burnt_trees import SUNK, bent
from growth import Limb, Look, foot_shape, grow, skin
from shapes import Mesh, smooth, unit

INSIDE = 0.03


# How deep the fire ate into what is left standing and into what fell, m. It
# is solid across its mouth, so it may not be deep: soot makes it look deeper.
STUMP_HOLLOW, LOG_HOLLOW = 0.05, 0.18


def hollowed(mesh, limb, sides, pieces, look, rng, shape, rim, jag, depth, lean=0.0, heights=()):
    """A trunk whose end is burnt out: a ragged rim `rim` of its radius thick,
    with a black hollow `depth` deep inside it. Gives the first ring of its
    skin."""
    line, radii = shapes.thin_out(limb.line, limb.radii, pieces, heights)
    first = len(mesh.triangles)
    teeth = rng.uniform(0.0, 1.0, sides) ** 1.6 * jag
    if lean:
        teeth = teeth + lean * (0.5 + 0.5 * np.cos(np.arange(sides) * 2 * math.pi / sides - 0.7)) ** 2
    rows = shapes.tube(mesh, line, radii, sides, look, shape, "open", growth.around(radii[0]), rng=rng)
    ring, out, _ = rows[-1]
    way = unit(line[-1] - line[-2])
    middle = ring[:-1].mean(0)
    # The last ring of the skin rises to the teeth; the hollow begins there.
    edge = len(mesh.points) - (sides + 1)
    for s in range(sides + 1):
        mesh.points[edge + s] = ring[s] + way * teeth[s % sides]
    mesh.smooth_normals(first)
    first = len(mesh.triangles)

    def row(share, down, burn, light=0.8):
        made = []
        for s in range(sides + 1):
            k = s % sides
            top = ring[k] + way * teeth[k]
            point = middle + (top - middle) * share - way * down
            tint = look(point[None])[0][0] * light
            made.append(mesh.corner(point, (s * 0.12, down + (1 - share) * 0.3), tint, burn, 0.5, tangent=out[s]))
        return made

    lip, inner, bottom = row(1.0, 0.0, 0.45), row(1.0 - rim, 0.03, 0.9, 0.5), row(0.55, depth, 1.0, 0.2)
    for low, high in ((lip, inner), (inner, bottom)):
        for s in range(sides):
            mesh.face(low[s], low[s + 1], high[s + 1], high[s])
    core = mesh.corner(middle - way * depth * 1.15, (0.0, 0.0), (0.05, 0.05, 0.05), 1.0, 0.0)
    for s in range(sides):
        mesh.face(bottom[s], bottom[s + 1], core)
    mesh.smooth_normals(first, 50.0)
    return rows[0][0]


def snapped(mesh, ring, way, look, rng):
    """The other end, where the trunk broke across: splinters round the edge,
    and what stood out longest near the middle."""
    middle, sides = ring[:-1].mean(0), len(ring) - 1
    first = len(mesh.triangles)
    rows = []
    for share, out, burn in ((1.0, (0.0, 0.0), 0.55), (0.78, (0.02, 0.15), 0.30), (0.40, (-0.08, 0.10), 0.62)):
        teeth = rng.uniform(*out, sides)
        rows.append([mesh.corner(point, (s * 0.09, (1 - share) * 0.3), look(point[None])[0][0] * 1.1, burn, 0.3, tangent=way)
                     for s in range(sides + 1)
                     for point in [middle + (ring[s] - middle) * share + way * teeth[s % sides]]])
    for low, high in zip(rows, rows[1:]):
        for s in range(sides):
            mesh.face(low[s + 1], low[s], high[s], high[s + 1])
    tip = middle + way * 0.02
    centre = mesh.corner(tip, (0.4, 0.3), look(tip[None])[0][0], 0.9, 0.3, tangent=way)
    for s in range(sides):
        mesh.face(rows[-1][s + 1], rows[-1][s], centre)
    mesh.smooth_normals(first, 35.0)


def stump(folder, name, seed, height, thick, jag, lean, lobes):
    rng = np.random.default_rng(seed)
    look = Look(seed, 2.4, 0.42, 0.15, 0.55)
    line, radii = bent([[0, -SUNK, 0], [0, 0, 0], [0.02, height * 0.45, 0.01], [0.05, height, 0.03]],
                       [thick * 1.3, thick * 1.12, thick * 0.98, thick * 0.9], 0.08)
    limb = Limb(line, radii)
    shape = foot_shape(rng, lobes, 1.15, height * 0.8, None, 0.06)
    mesh = Mesh()
    hollowed(mesh, limb, 18, 5, look, rng, shape, 0.26, jag, STUMP_HOLLOW, lean, (0.0, height * 0.2, height * 0.5))
    shapes.write(folder, name, "near", mesh)
    shadow = Mesh()
    top = Limb(line, radii - INSIDE, "blunt")
    shapes.tube(shadow, *shapes.thin_out(top.line, top.radii, 2), 6, look, None, "blunt")
    shapes.write(folder, name, "proxy", shadow)
    solid = line[:, 1] >= -0.3
    return solid_boxes.along(line[solid], radii[solid] * 1.04, 1, True, max(solid_boxes.LEAST_TOP, height * 0.96))


def log(folder, name, seed, points, radii, stubs, sides, pieces, roots=0):
    """A fallen trunk, along x: its thick end torn off or burnt hollow."""
    rng = np.random.default_rng(seed)
    look = Look(seed, 5.0, 0.12, 0.55, 1.0)
    line, radii = bent(points, radii, 0.12)
    limb = Limb(line, radii, "torn")
    starts = rng.uniform(0, 6, 2)

    def shape(angles, metres):
        swell = 0.045 * math.sin(2.9 * metres + starts[0]) + 0.03 * math.sin(6.1 * metres + starts[1])
        return (1.0 + swell + 0.07 * np.sin(2 * angles + starts[0] + 0.5 * metres)
                + 0.06 * np.sin(3 * angles - starts[1] + 1.1 * metres) + 0.04 * np.sin(5 * angles - starts[1] - 1.7 * metres))

    mesh = Mesh()
    # The hollow is at the thick end, so the skin is drawn from the thin one.
    back = Limb(line[::-1], radii[::-1])
    ring = hollowed(mesh, back, sides, pieces, look, rng, shape, 0.3, 0.30, LOG_HOLLOW)
    snapped(mesh, ring, unit(line[-1] - line[-2]), look, rng)
    for share, way, length, thick, end in stubs:
        at, along, radius = limb.at(share)
        stub = grow(rng, at, way, length + radius, thick, thick * 0.55 if end == "torn" else 0.012, 0.14, 0.03, 0.0, 0.1, end=end)
        skin(mesh, stub, 5, 3, look, rng)
    for k in range(roots):
        turn = (k + rng.uniform(-0.25, 0.25)) * 2 * math.pi / roots
        way = np.array([-0.55, math.cos(turn), math.sin(turn)])
        root = grow(rng, line[0] + [0.18, way[1] * 0.16, way[2] * 0.16], way, rng.uniform(0.55, 1.0), 0.085, 0.015, 0.26, 0.0, 0.0, end="point")
        if root.line[-1][1] > -0.05:
            skin(mesh, root, 4, 3, look, rng)
    shapes.write(folder, name, "near", mesh)
    shadow = Mesh()
    shapes.tube(shadow, *shapes.thin_out(line, radii - INSIDE, 3), 6, look, None, "blunt")
    for share, way, length, thick, end in stubs:
        if length > 0.6:
            at, along, radius = limb.at(share)
            shapes.tube(shadow, np.array([at, at + unit(way) * (length * 0.65 + radius)]), np.array([thick, 0.02]), 3, look)
    shapes.write(folder, name, "proxy", shadow)
    # Solid from a little inside the ragged end on.
    ways = np.linalg.norm(line - line[0], axis=1) >= LOG_HOLLOW / 2
    line, radii = line[ways], radii[ways]
    return solid_boxes.along(line, radii, 3 if len(line) > 30 else 2, False)


def stick_heap(folder):
    """Charred sticks, bent and forked, dropped over each other."""
    rng = np.random.default_rng(19)
    look = Look(19, 0.6, 0.9, 0.3, 0.6)
    mesh = Mesh()
    for number in range(13):
        turn = rng.uniform(0, 2 * math.pi)
        layer = number / 13
        middle = np.array([rng.normal() * 0.17, 0.02 + 0.115 * layer, rng.normal() * 0.17])
        way = np.array([math.cos(turn), rng.uniform(-0.10, 0.10), math.sin(turn)])
        length = rng.uniform(0.35, 1.0) * (1.15 - 0.4 * layer)
        thick = rng.uniform(0.007, 0.019)
        stick = grow(rng, middle - way * length * 0.5, way, length, thick, thick * 0.3, 0.32, 0.0, 0.0, 0.11, kinks=0.3)
        # It has come to rest: no part hangs far over the ground or in it.
        low = 0.004 + 0.07 * layer
        stick.line[:, 1] = np.clip(stick.line[:, 1], low, 0.20)
        skin(mesh, stick, 3, 3 if number < 8 else 2, look, rng)
        if number % 3 == 0:
            at, along, radius = stick.at(rng.uniform(0.35, 0.6))
            fork = grow(rng, at, unit(along + rng.normal(size=3) * [0.8, 0.1, 0.8]), length * 0.35, radius * 0.7, 0.003, 0.25, 0.0, 0.0, 0.08)
            fork.line[:, 1] = np.clip(fork.line[:, 1], low, 0.21)
            skin(mesh, fork, 3, 1, look, rng)
    shapes.write(folder, "stick_heap", "near", mesh)


def make(folder):
    """Writes them and gives where the stumps and logs are solid."""
    boxes = {}
    boxes["stump_low"] = stump(folder, "stump_low", 31, 0.66, 0.36, 0.10, 0.0, 5)
    boxes["stump_torn"] = stump(folder, "stump_torn", 32, 0.78, 0.30, 0.22, 0.42, 4)
    boxes["log_long"] = log(folder, "log_long", 33,
        [[-2.55, 0.35, 0.04], [-1.4, 0.385, -0.04], [0.0, 0.46, 0.07], [1.3, 0.52, 0.0], [2.45, 0.57, -0.12]],
        [0.46, 0.425, 0.36, 0.30, 0.25],
        [(0.62, [0.35, -0.6, 0.75], 0.75, 0.085, "point"), (0.80, [0.3, -0.75, -0.6], 0.6, 0.075, "torn"),
         (0.70, [0.45, 0.75, -0.4], 0.45, 0.07, "torn")], 9, 5, 4)
    boxes["log_broken"] = log(folder, "log_broken", 34,
        [[-1.5, 0.39, 0.0], [-0.5, 0.42, 0.05], [0.5, 0.45, -0.03], [1.45, 0.48, 0.05]],
        [0.46, 0.43, 0.39, 0.35],
        [(0.55, [0.4, 0.7, 0.5], 0.75, 0.10, "torn"), (0.3, [0.1, 0.35, -0.9], 0.24, 0.10, "torn")], 12, 5)
    stick_heap(folder)
    return boxes
