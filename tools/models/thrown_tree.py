"""A tree the wind has thrown: its plate of roots and earth stands up where it
was torn out, the trunk lies downwind (+x), its far end on the ground. About
450 triangles."""
import math

import numpy as np

import shapes
import solid_boxes
from burnt_trees import bent
from growth import Look, Limb, branch, grow, skin
from shapes import Mesh

NAME = "log_rooted"
# Of the trunk: where it goes and how thick it is, m. All of it stands high
# enough to be solid in the smallest size.
TRUNK = ([-1.7, 0.86, 0.0], [-0.9, 0.79, 0.03], [0.6, 0.60, -0.06], [2.1, 0.44, 0.05], [3.4, 0.36, -0.05])
THICK = (0.50, 0.40, 0.375, 0.355, 0.335)
# The plate: its middle and half its height and width, m, and how far it leans.
MIDDLE, HALF, LEAN = np.array([-1.85, 0.72, 0.0]), (1.22, 1.38), 0.15
RIM = 13
# Across it from the trunk's side to the other: how far out, and where.
ROWS = ((0.0, 0.34), (0.5, 0.27), (0.92, 0.10), (0.98, -0.06), (0.62, -0.30), (0.0, -0.42))
ROOTS, FINE_ROOTS = 12, 2
INSIDE = 0.03
PLATE_BOXES = 2


def plate(mesh, rng):
    """The earth that came up with the roots: a ragged disc, thick in the
    middle, cut off below ground."""
    noise, first = shapes.Noise(59), len(mesh.triangles)
    turns = (np.arange(RIM) + rng.uniform(-0.25, 0.25, RIM)) * 2 * math.pi / RIM
    reach = rng.uniform(0.74, 1.05, RIM)
    rows = []
    for share, out in ROWS:
        row = []
        for k in range(RIM if share else 1):
            off = np.array([0.0, math.sin(turns[k]) * HALF[0], math.cos(turns[k]) * HALF[1]]) * reach[k] * share
            rough = float(noise.at((off + out)[None], 0.5)[0])
            point = MIDDLE + off + [out + 0.17 * rough - LEAN * off[1], 0.0, 0.0]
            point[1] = max(point[1], -0.25)
            tone = 0.15 + 0.07 * rough
            row.append(mesh.corner(point, (point[2] * 0.7, point[1] * 0.7), (tone, tone * 0.95, tone * 0.88), 0.12, 0.35, tangent=(0, 0, 1)))
        rows.append(row)
    for low, high in zip(rows, rows[1:]):
        for k in range(RIM):
            after = (k + 1) % RIM
            if len(low) == 1:
                mesh.face(low[0], high[after], high[k])
            elif len(high) == 1:
                mesh.face(low[k], low[after], high[0])
            else:
                mesh.face(low[after], high[after], high[k], low[k])
    mesh.smooth_normals(first, 48.0)
    return turns, reach


def roots(mesh, rng, turns, reach):
    """Torn off all round it: thick where they leave it, forked and crooked."""
    look = Look(58, 2.6, 0.9, 0.35, 0.8)
    for k in range(ROOTS):
        turn = turns[k] + 0.24
        way = np.array([rng.uniform(-0.55, 0.15), math.sin(turn), math.cos(turn)])
        foot = MIDDLE + np.array([-LEAN * math.sin(turn) - 0.12, math.sin(turn) * HALF[0], math.cos(turn) * HALF[1]]) * 0.62 * reach[k]
        if way[1] < -0.35:
            continue
        root = grow(rng, foot, way, rng.uniform(0.85, 1.35), rng.uniform(0.045, 0.085), 0.008, 0.55, -0.05, 0.12, 0.13, kinks=0.4)
        fine = branch(rng, root, FINE_ROOTS, 0.35, 0.85, 0.6, 2, (0.5, 1.0), 0.0, 0.004, None, -0.05, wander=0.4)
        for limb, pieces in [(root, 4)] + [(one, 2) for one in fine]:
            limb.line[:, 1] = np.maximum(limb.line[:, 1], -0.10)
            skin(mesh, limb, 3, pieces, look, rng)


def make(folder):
    """Writes it and gives where it is solid."""
    rng, look = np.random.default_rng(57), Look(57, 6.0, 0.10, 0.5, 1.0)
    line, radii = bent(TRUNK, THICK, 0.12)
    trunk = Limb(line, radii, "torn")
    mesh = Mesh()
    skin(mesh, trunk, 9, 5, look, rng, None, 0.0, 0.34)
    for share, way, length, thick, end in ((0.52, [0.75, 0.5, 0.75], 0.75, 0.10, "torn"), (0.70, [0.75, 0.35, -0.8], 1.15, 0.085, "torn"),
                                           (0.84, [0.8, 0.75, 0.25], 1.25, 0.075, "point"), (0.93, [0.8, 0.1, 0.7], 0.9, 0.06, "point")):
        at, _, radius = trunk.at(share)
        limb = grow(rng, at, way, length + radius, thick, thick * 0.5 if end == "torn" else 0.01, 0.3, 0.03, 0.0, 0.1, kinks=0.3, end=end)
        skin(mesh, limb, 4, 3, look, rng)
    earth = Mesh()
    rim = plate(earth, rng)
    mesh.join(earth)
    roots(mesh, rng, *rim)
    shapes.write(folder, NAME, "near", mesh)
    shadow = Mesh()
    shapes.tube(shadow, *shapes.thin_out(line, radii - INSIDE, 2), 5, look, None, "blunt")
    disc = np.array([MIDDLE + [0.10, 0, 0], MIDDLE + [-0.12, 0, 0]])
    shapes.tube(shadow, disc, np.array([0.98, 0.98]), 9, look, None, "blunt")
    shapes.write(folder, NAME, "proxy", shadow)
    # First the plate, then along the trunk.
    solid = solid_boxes.fit([(np.array(earth.points), np.array(earth.triangles))], PLATE_BOXES)
    bare = line[:, 0] > MIDDLE[0] + 0.2
    return {NAME: solid + solid_boxes.along(line[bare], radii[bare], 3, False)}
