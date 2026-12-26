"""Rock that comes through the ground, and what frost has broken off it: beds
laid over each other, their edges broken off along joints. Nothing of it is
scanned; its stone is that of the boulders (rocks.py)."""
import math

import numpy as np

import rocks  # first: it brings mathutils
from mathutils import Euler

import shapes
import solid_boxes
from rocks import AS_LARGE, dressed, fewer, hull
from shapes import Mesh

BURIED = rocks.BURIED["boulder"]
# From far off an outcrop is so many times as fine as a boulder.
TIMES = 1.5
# An outcrop is made of beds of one stone that lean the same way,
# each broken off a little further back than the one under it. Of each bed how
# far it is turned (degrees), how large it is (along the slope, up, across it,
# m), where its middle lies, how many points its outline has and at which share
# of its height it steps back once more.
BEDS = (
    (8, (3.7, 1.00, 2.6), (0.40, 0.22, 0.0), 21, 0.56),
    (-14, (2.8, 0.66, 2.1), (-0.12, 0.74, -0.2), 18, None),
    (21, (1.8, 0.56, 1.5), (-0.5, 1.17, 0.12), 14, None),
    (35, (1.5, 0.62, 1.1), (1.45, -0.02, 1.2), 12, None),
    (-28, (1.2, 0.56, 1.0), (-1.7, 0.0, -1.1), 11, None),
)
# An outline is a square with round corners (the higher, the squarer) whose
# points lie so far inside of it, a share; here and there a joint has let go
# of a corner, two points wide.
SQUARE, UNEVEN, GONE = 4.0, 0.075, (0.10, 0.19)
# So far a bed steps back, m; how far its walls lean in; how its upper edge is
# rubbed off, inward and down, m; and how level it is, m.
STEP, LEANS, RUBBED, LEVEL = (0.07, 0.26), (0.0, 0.05), (0.085, 0.07), 0.035
# Two faces that lean further than this from each other end in an edge,
# degrees; and the dirt in a corner where one bed lies on another.
JOINT, DIRT = 40.0, 0.66
# It is solid in so many boxes: the loose blocks at its foot are lower than a
# knee.
BOXES = 6
# What is drawn has fewer corners than what the boxes are fitted to: they may
# stand out of that by less than usual, m. Looked for from the middles of the
# three great beds on, this share of each.
OUT, GUESS = 0.02, 0.62
# How they lean, degrees: up toward -x.
DIP = 13.0
# A tongue of broken stone, as it lies under a crag: how many, over how long
# and how wide a piece of ground, and how large, m.
SCREE, SCREE_OVER, SCREE_SIZE = 19, (1.55, 1.05), (0.13, 0.46)


def outline(rng, count, size, turn):
    """Where a bed is broken off, seen from above: across the clock."""
    angle = (np.arange(count) + rng.uniform(-0.2, 0.2, count)) * 2 * math.pi / count
    way = np.stack([np.cos(angle), np.sin(angle)], -1)
    way /= ((np.abs(way) ** SQUARE).sum(1, keepdims=True)) ** (1 / SQUARE)
    out = 1.0 - rng.uniform(0.0, UNEVEN, count)
    gone = rng.integers(count)
    out[[gone, (gone + 1) % count]] -= rng.uniform(*GONE)
    points = way * out[:, None]
    points = (points - (points.min(0) + points.max(0)) * 0.5) / np.ptp(points, axis=0)
    cos, sin = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    points = points * size @ np.array([[cos, sin], [-sin, cos]])
    return points * (np.array(size) / np.ptp(points, axis=0))


def moved_in(points, by):
    """The outline so far (m, each point its own) further in."""
    away = np.linalg.norm(points, axis=1, keepdims=True)
    return points * (1.0 - np.reshape(by, (-1, 1)) / away)


def bed(rng, size, count, turn, step):
    """One bed round its own middle: closed, its points ring by ring from the
    foot up, and which of them lie in a corner under a step."""
    half = size[1] * 0.5
    foot = outline(rng, count, (size[0], size[2]), turn)
    heights, rings, corners = [np.full(count, -half)], [foot], []
    top = half - RUBBED[1]
    if step:
        edge = moved_in(foot, rng.uniform(*LEANS, count))
        ledge = -half + size[1] * step + rng.uniform(-LEVEL, LEVEL, count)
        rings += [edge, moved_in(edge, rng.uniform(*STEP, count))]
        heights += [ledge, ledge + 0.03]
        corners = list(range(2 * count, 3 * count))
    edge = moved_in(rings[-1], rng.uniform(*LEANS, count))
    level = top + rng.uniform(-LEVEL, LEVEL * 0.3, count)
    rings += [edge, moved_in(edge, RUBBED[0] * rng.uniform(0.6, 1.7, count))]
    heights += [level, level + RUBBED[1] * rng.uniform(0.75, 1.0, count)]
    points = np.concatenate([np.stack([r[:, 0], h, r[:, 1]], -1) for r, h in zip(rings, heights)])
    faces = []
    for number in range(len(rings) - 1):
        for k in range(count):
            a, b = number * count + k, number * count + (k + 1) % count
            faces += [(a, a + count, b), (b, a + count, b + count)]
    faces += closed(range((len(rings) - 1) * count, len(rings) * count))
    faces += [face[::-1] for face in closed(range(count))]
    return points, np.array(faces), corners


def closed(ring):
    """The triangles of a flat many-sided piece, none of them a splinter: the
    outer ones first."""
    ring, faces = list(ring), []
    while len(ring) > 3:
        kept = []
        for k in range(0, len(ring) - 1, 2):
            faces.append((ring[k], ring[(k + 2) % len(ring)], ring[k + 1]))
            kept.append(ring[k])
        if len(ring) % 2:
            kept.append(ring[-1])
        ring = kept
    if len(ring) == 3:
        faces.append((ring[0], ring[2], ring[1]))
    return faces


def bedded():
    """The beds of an outcrop, laid over each other: the points and faces of
    each, and those in a corner. What lies on the ground goes down into it."""
    lean = np.array(Euler((0.0, 0.0, math.radians(-DIP))).to_matrix())
    rng, laid = np.random.default_rng(23), []
    for turn, size, at, count, step in BEDS:
        points, faces, corners = bed(rng, size, count, turn, step)
        points = points @ lean.T + at
        if at[1] < size[1] * 0.5:
            points[:count, 1] = -BURIED
        laid.append((points, faces, corners))
    return laid


def draw(folder, beds):
    """As rocks.draw(), but near as it was built, with dirt in its corners."""
    joined = (np.concatenate([p for p, _, _ in beds]),
              np.concatenate([f + sum(len(q) for q, _, _ in beds[:k]) for k, (_, f, _) in enumerate(beds)]))
    shade = rocks.Shade(*joined, 0.6)
    weight = np.array([np.ptp(p, axis=0).prod() ** 0.33 for p, _, _ in beds])
    made = {level: Mesh() for level in ("near", "far", "proxy")}
    for (points, faces, corners), share in zip(beds, weight / weight.sum()):
        near = dressed(points, faces, shade, 4, crease=JOINT)
        dirty = {tuple(np.round(points[k], 4)) for k in corners}
        for k, point in enumerate(near.points):
            if tuple(np.round(point, 4)) in dirty:
                near.colors[k] = (*[c * DIRT for c in near.colors[k][:3]], near.colors[k][3])
        made["near"].join(near)
        far = fewer(*hull(points), int(rocks.FAR * TIMES * share))
        far = (rocks.as_wide_as(far[0], points), far[1])
        made["far"].join(dressed(*far, shade, 4))
        made["proxy"].join(dressed(rocks.shrunk(*far), far[1], None, 4))
    for level, mesh in made.items():
        print(f"  outcrop {level}: {len(mesh)} triangles")
        shapes.write(folder, "boulder_outcrop", level, mesh)


def scree(folder):
    """Broken stone that has come down a slope, the largest furthest: each lies
    on a side of its own, and some on others."""
    for level, count in (("near", SCREE), ("far", 11)):
        rng, mesh = np.random.default_rng(14), Mesh()
        for number in range(count):
            share = (number + 0.5) / SCREE
            size = SCREE_SIZE[1] + (SCREE_SIZE[0] - SCREE_SIZE[1]) * share ** 0.6
            stone, _ = rocks.fieldstone(rng, size * 1.08, 0.52, 12 if number < 7 else 8)
            corners = stone @ np.array(Euler(rng.normal(size=3) * [0.22, 2.0, 0.22]).to_matrix()).T
            turn, reach = rng.uniform(0, 2 * math.pi), math.sqrt(rng.random())
            at = np.array([math.cos(turn) * reach * SCREE_OVER[0], size * 0.07, math.sin(turn) * reach * SCREE_OVER[1]])
            tone = 0.74 + 0.24 * rng.random()
            points, faces = hull(corners * AS_LARGE)
            if level == "far":
                points, faces = fewer(points, faces, 6)
            mesh.join(dressed(points / AS_LARGE + at, faces, None, 40 + number, tone, rocks.WORN_CREASE))
        shapes.write(folder, "stone_scree", level, mesh)


def make(folder):
    """Writes them and gives where each is solid."""
    beds = bedded()
    guesses = [[*at, *(np.array(size) * GUESS * 0.5), 0.0, 0.0, math.radians(DIP)] for _, size, at, _, _ in BEDS[:3]]
    draw(folder, beds)
    scree(folder)
    solid = [(points, faces) for points, faces, _ in beds]
    return {"boulder_outcrop": solid_boxes.fit(solid, BOXES, 3, OUT, guesses)}
