"""Boulders and stones, cut down from CC0 photoscans (rock_moss_set_01, Poly
Haven) to a few hundred triangles. Only their shapes are used: the material
lays the repo's own rock on them from three sides, so that they are of the
same stone as the cliffs. Needs Blender's bpy.

A figure is a scan turned, made as large as it should be, let into the ground
and cut off below it. How dark each corner lies between the others is worked
out from the whole scan."""
import json
import math
import os

import bpy  # first: it brings the other two
import bmesh
import numpy as np
from mathutils import Euler, Vector
from mathutils.bvhtree import BVHTree

import shapes
from shapes import Mesh, smooth

SCAN = "rock_moss_set_01"
# The normals of two faces that lean further than this from each other stay
# apart: broken stone has edges.
CREASE = 34.0
# Those of a stone that has lain about: its edges are rubbed off, and at a few
# dozen triangles every other one would be a knife's.
WORN_CREASE = 62.0
RAYS = 72
AS_LARGE = 5.0
# What casts the shadow lies this far inside what is drawn, m: else its
# shadow blotches the side in the sun.
INSIDE = 0.045
NEAR, FAR, STONE, STONE_FAR = 350, 50, 120, 34

# Which of the scans, how it is turned (degrees), how large it stands over
# the ground (width, height, depth, m) and what share of it is under it.
BOULDERS = {
    "boulder_round": (4, (90, 70, 0), (1.8, 1.22, 1.6), 0.34),
    "boulder_slab": (4, (0, 90, 8), (2.45, 0.92, 1.55), 0.28),
    "boulder_split": (3, (0, 35, 0), (2.0, 1.35, 1.7), 0.26),
    "boulder_tall": (0, (74, 0, 10), (1.4, 1.95, 1.3), 0.22),
}
STONES = {
    "stone_flat": (4, (0, 40, 0), (0.40, 0.105, 0.31), 0.35),
    "stone_round": (4, (90, 70, 0), (0.33, 0.19, 0.29), 0.35),
    "stone_sharp": (2, (90, 110, 15), (0.34, 0.21, 0.24), 0.30),
}
BURIED = {"boulder": 0.55, "stone": 0.09}


def read_scan(scans):
    """Each rock of the set as points and triangles."""
    folder = os.path.join(scans, SCAN)
    with open(os.path.join(folder, SCAN + ".gltf")) as file:
        told = json.load(file)
    with open(os.path.join(folder, SCAN + ".bin"), "rb") as file:
        data = file.read()

    def numbers(index, kind, wide):
        part = told["accessors"][index]
        view = told["bufferViews"][part["bufferView"]]
        start = view.get("byteOffset", 0) + part.get("byteOffset", 0)
        return np.frombuffer(data, kind, part["count"] * wide, start).reshape(-1, wide)

    kinds = {5123: np.uint16, 5125: np.uint32}
    rocks = []
    for mesh in told["meshes"]:
        part = mesh["primitives"][0]
        points = numbers(part["attributes"]["POSITION"], np.float32, 3)
        corners = numbers(part["indices"], kinds[told["accessors"][part["indices"]]["componentType"]], 1)
        rocks.append((points.astype(float), corners.reshape(-1, 3)))
    return rocks


def _as_blender(points, faces):
    mesh = bpy.data.meshes.new("rock")
    mesh.from_pydata([tuple(p) for p in points], [], [tuple(int(k) for k in f) for f in faces])
    made = bmesh.new()
    made.from_mesh(mesh)
    bmesh.ops.remove_doubles(made, verts=made.verts, dist=0.0005)
    return made


def _numbers(made):
    made.verts.index_update()
    bmesh.ops.triangulate(made, faces=made.faces[:])
    return (np.array([v.co[:] for v in made.verts]), np.array([[v.index for v in f.verts] for f in made.faces]))


def cut(points, faces, where, normal, close=False):
    """What lies on the side of the plane its normal points away from."""
    made = _as_blender(points, faces)
    geometry = made.verts[:] + made.edges[:] + made.faces[:]
    done = bmesh.ops.bisect_plane(made, geom=geometry, plane_co=where, plane_no=normal, clear_outer=True)
    if close:
        edges = [e for e in done["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        bmesh.ops.holes_fill(made, edges=edges, sides=0)
    return _numbers(made)


def fewer(points, faces, most):
    """The same shape in at most that many triangles."""
    made = _as_blender(points, faces)
    points, faces = _numbers(made)
    mesh = bpy.data.meshes.new("rock")
    mesh.from_pydata([tuple(p) for p in points], [], [tuple(int(k) for k in f) for f in faces])
    thing = bpy.data.objects.new("rock", mesh)
    bpy.context.scene.collection.objects.link(thing)
    bpy.context.view_layer.objects.active = thing
    share = most / len(faces)
    while True:
        change = thing.modifiers.new("fewer", "DECIMATE")
        change.ratio = share
        seen = thing.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        seen.calc_loop_triangles()
        if len(seen.loop_triangles) <= most:
            made = (np.array([v.co[:] for v in seen.vertices]),
                    np.array([t.vertices[:] for t in seen.loop_triangles]))
            bpy.data.objects.remove(thing)
            return made
        thing.modifiers.remove(change)
        share *= 0.96
        if share * len(faces) < 4:
            raise ValueError(f"no shape left in {most} triangles")


def hull(points):
    """The tightest skin round them without a hollow."""
    made = bmesh.new()
    for point in points:
        made.verts.new(point)
    done = bmesh.ops.convex_hull(made, input=made.verts[:])
    spare = {v for key in ("geom_interior", "geom_unused") for v in done[key] if isinstance(v, bmesh.types.BMVert)}
    bmesh.ops.delete(made, geom=list(spare), context="VERTS")
    return _numbers(made)


def fieldstone(rng, size, flatness, corners):
    """A stone `size` m long that has lain in the open for ages: the skin of
    `corners` points spread evenly over a flattened ball, some of them pushed
    in, one side of it broken flat. Below its middle it goes straight down, so
    that nothing looks in under it where it is let into the ground."""
    k = np.arange(corners) + 0.5
    up, round_it = 1.0 - 2.0 * k / corners, k * math.pi * (3.0 - math.sqrt(5.0)) + rng.uniform(0, 2 * math.pi)
    level = np.sqrt(1.0 - up ** 2)
    ways = np.stack([level * np.cos(round_it), up, level * np.sin(round_it)], -1)
    ways = ways @ np.array(Euler(rng.uniform(-0.5, 0.5, 3)).to_matrix()).T
    points = ways * rng.uniform(0.80, 1.08, (corners, 1))
    broken = rng.normal(size=3) + [0.0, 0.6, 0.0]
    broken /= np.linalg.norm(broken)
    points -= np.maximum(points @ broken - rng.uniform(0.55, 0.8), 0.0)[:, None] * broken
    lower = points[:, 1] < 0.0
    out = np.linalg.norm(points[lower][:, [0, 2]], axis=1, keepdims=True)
    points[np.ix_(lower, [0, 2])] *= np.maximum(out, 0.72) / np.maximum(out, 0.05)
    points = points * [0.5, 0.5 * flatness, 0.5 * rng.uniform(0.66, 0.88)] * size
    skin, faces = hull(points * AS_LARGE)
    return skin / AS_LARGE, faces


def stand(rock, turn, size, under, buried):
    """The whole scan, turned and made to stand `size` over the ground."""
    points, faces = rock
    turned = Euler([math.radians(a) for a in turn]).to_matrix()
    points = points @ np.array(turned).T
    low, high = points.min(0), points.max(0)
    points = (points - (low + high) * 0.5) / (high - low)
    points = points * [size[0], size[1] / (1.0 - under), size[2]]
    points[:, 1] += size[1] - points[:, 1].max()
    # Its foot is the middle of what stands on the ground.
    ring = points[np.abs(points[:, 1] - 0.05) < 0.12]
    points -= [ring[:, 0].mean(), 0.0, ring[:, 2].mean()]
    return cut(points, faces, (0.0, -buried, 0.0), (0.0, -1.0, 0.0), True)


class Shade:
    """How open the whole rock is at a point, 0 to 1, the ground included."""

    def __init__(self, points, faces, reach):
        self.tree = BVHTree.FromPolygons([tuple(p) for p in points], [tuple(int(k) for k in f) for f in faces])
        self.reach = reach
        rng = np.random.default_rng(3)
        rays = rng.normal(size=(RAYS, 3))
        self.rays = rays / np.linalg.norm(rays, axis=1, keepdims=True)

    def at(self, point, normal):
        free, all_of_it = 0.0, 0.0
        start = Vector(point + normal * 0.03 * self.reach)
        for ray in self.rays:
            slant = float(ray @ normal)
            if slant <= 0.05:
                continue
            all_of_it += slant
            into_ground = ray[1] < 0.0 and point[1] + ray[1] * self.reach < 0.0
            if not into_ground and self.tree.ray_cast(start, Vector(ray), self.reach)[0] is None:
                free += slant
        return free / max(all_of_it, 1e-6)


def dressed(points, faces, shade, seed, value=0.80, crease=CREASE):
    """As a figure: its tint darker between others, more ash where it is
    sheltered, a breath of soot at the foot."""
    mesh, noise = Mesh(), shapes.Noise(seed)
    for point in points:
        mesh.corner(point, (0.0, 0.0))
    for face in faces:
        mesh.face(*[int(k) for k in face])
    mesh.smooth_normals(0, crease)
    for k, (point, normal) in enumerate(zip(mesh.points, mesh.normals)):
        openness = shade.at(point, normal) if shade is not None else 1.0
        rough = float(noise.at(point[None], 0.7)[0])
        tone = value * (0.42 + 0.58 * openness) * (1.0 + 0.14 * rough)
        warm = 0.03 * float(noise.at(point[None] + 5.0, 1.1)[0])
        soot = 0.20 * (1.0 - float(smooth(0.0, 0.5, point[1]))) * (0.5 + 0.5 * rough)
        mesh.colors[k] = tuple(np.clip([tone * (1.0 + warm), tone, tone * (1.0 - warm)], 0, 1)) + (max(0.0, soot),)
        mesh.uv2s[k] = (float(np.clip(0.95 - 0.5 * openness + 0.25 * rough, 0.2, 1.0)), 0.0)
        mesh.uvs[k] = (float(point[0]), float(point[2] - point[1]))
    return mesh


def as_wide_as(points, model):
    """The same bounds as `model`: a figure must not grow as one draws near."""
    low, high = points.min(0), points.max(0)
    wide, tall = model.min(0), model.max(0)
    return (points - low) / np.maximum(high - low, 1e-6) * (tall - wide) + wide


def shrunk(points, faces):
    """Drawn in by INSIDE, for the shadow."""
    mesh = Mesh()
    for point in points:
        mesh.corner(point)
    for face in faces:
        mesh.face(*[int(k) for k in face])
    mesh.smooth_normals()
    return points - np.array(mesh.normals) * INSIDE


def split_in_two(points, faces):
    """A boulder the frost has parted: the smaller half has slid and leans."""
    normal = np.array([0.93, 0.16, 0.34]) / np.linalg.norm([0.93, 0.16, 0.34])
    where = np.array([0.22, 0.0, 0.0])
    larger = cut(points, faces, where, normal, True)
    smaller = cut(points, faces, where, -normal, True)
    lean = np.array(Euler((math.radians(-7), math.radians(6), math.radians(-13))).to_matrix())
    slid = (smaller[0] - where) @ lean.T + where + [0.17, -0.06, 0.05]
    slid = cut(slid, smaller[1], (0.0, points[:, 1].min(), 0.0), (0.0, -1.0, 0.0), True)
    return [larger, slid]


def draw(folder, figure, parts, seed, times=1.0):
    """Writes a boulder that is one piece or several, `times` as fine as
    others. Gives the whole of it."""
    joined = (np.concatenate([p for p, _ in parts]),
              np.concatenate([f + sum(len(q) for q, _ in parts[:k]) for k, (_, f) in enumerate(parts)]))
    shade = Shade(*joined, 0.6)
    weight = [np.ptp(p, axis=0).prod() ** 0.33 for p, _ in parts]
    made = {"near": Mesh(), "far": Mesh(), "proxy": Mesh()}
    for part, share in zip(parts, np.array(weight) / sum(weight) * times):
        near = fewer(*part, int(NEAR * share))
        # The parts of a split one have no hollows of their own to lose.
        far = fewer(*(hull(near[0]) if len(parts) > 1 else near), int(FAR * share))
        far = (as_wide_as(far[0], near[0]), far[1])
        made["near"].join(dressed(*near, shade, seed))
        made["far"].join(dressed(*far, shade, seed))
        made["proxy"].join(dressed(shrunk(*far), far[1], None, seed))
    for level, mesh in made.items():
        shapes.write(folder, figure, level, mesh)
    return joined


def make(folder, rocks):
    whole = {}
    for seed, (figure, (which, turn, size, under)) in enumerate(BOULDERS.items()):
        points, faces = stand(rocks[which], turn, size, under, BURIED["boulder"])
        parts = split_in_two(points, faces) if figure == "boulder_split" else [(points, faces)]
        whole[figure] = draw(folder, figure, parts, seed)
    for seed, (figure, (which, turn, size, under)) in enumerate(STONES.items()):
        # Worked on as a boulder: Blender welds what lies closer than a hair.
        points, faces = stand(rocks[which], turn, np.array(size) * AS_LARGE, under, BURIED["stone"] * AS_LARGE)
        # Without the hollows of its scan and straight down from where it is
        # widest: so small, a hollow is a black hole and an edge over the ground
        # a shell that somebody has put down.
        points, faces = hull(np.concatenate([points, points * [1.0, 0.0, 1.0] + [0.0, points[:, 1].min(), 0.0]]))
        shade = Shade(points, faces, 0.6)
        near = fewer(points, faces, STONE)
        for level, (corners, sides) in (("near", near), ("far", fewer(*near, STONE_FAR))):
            mesh = dressed(as_wide_as(corners, points), sides, shade, seed + 9, 0.92, WORN_CREASE)
            mesh.points = [point / AS_LARGE for point in mesh.points]
            shapes.write(folder, figure, level, mesh)
    return whole
