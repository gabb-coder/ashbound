"""What the scatter's figures are built with: a mesh under construction, tubes
along a bent line, a little noise, and the writing of what came out.

Metres, y up, the foot of a figure at the origin. Every corner carries what
scenery_surface.gdshader reads: UV in metres (v down the grain), UV2.x how
much ash can lie there, UV2.y how worn it is, COLOR a tint and in its alpha how
burnt it is. The same seed gives the same figure on every run.
"""
import json
import math
import os

import numpy as np

# Every tint is a share of the palest the material can be, for a mesh keeps
# its colours as bytes: nothing can be made brighter than the material.


def unit(v):
    v = np.asarray(v, float)
    length = np.linalg.norm(v)
    return v / length if length > 1e-9 else v


def smooth(low, high, x):
    t = np.clip((np.asarray(x, float) - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


class Noise:
    """Smooth noise in space, about -1 to 1."""

    def __init__(self, seed):
        rng = np.random.default_rng(seed)
        self.waves = rng.normal(size=(10, 3))
        self.shifts = rng.uniform(0.0, 2.0 * math.pi, 10)

    def at(self, points, size):
        """At each of `points`, with features about `size` metres wide."""
        turn = np.asarray(points, float) @ self.waves.T * (2.2 / size) + self.shifts
        return np.sin(turn).sum(-1) / math.sqrt(10.0) * 0.9


class Mesh:
    def __init__(self):
        self.points, self.normals, self.tangents = [], [], []
        self.uvs, self.uv2s, self.colors, self.triangles = [], [], [], []

    def __len__(self):
        """How many triangles."""
        return len(self.triangles)

    def corner(self, point, uv=(0.0, 0.0), tint=(1.0, 1.0, 1.0), burn=0.0, ash=1.0, worn=0.0,
               normal=(0.0, 0.0, 0.0), tangent=(1.0, 0.0, 0.0)):
        self.points.append(np.asarray(point, float))
        self.normals.append(np.asarray(normal, float))
        self.tangents.append(np.asarray(tangent, float))
        self.uvs.append((float(uv[0]), float(uv[1])))
        self.uv2s.append((float(np.clip(ash, 0, 1)), float(np.clip(worn, 0, 1))))
        self.colors.append((*[float(np.clip(c, 0, 1)) for c in tint], float(np.clip(burn, 0, 1))))
        return len(self.points) - 1

    def face(self, *corners):
        """A flat piece, its corners the way the clock does not go, seen from outside."""
        for index in range(1, len(corners) - 1):
            self.triangles.append((corners[0], corners[index], corners[index + 1]))

    def smooth_normals(self, first=0, crease=None):
        """Normals for the triangles from number `first` on: of all that meet
        in a point, or with `crease` (degrees) only of those that lean no
        further than that from each other."""
        faces = self.triangles[first:]
        if not faces:
            return
        points = np.array(self.points)
        a, b, c = (points[[f[k] for f in faces]] for k in range(3))
        flat = np.cross(b - a, c - a)
        size = np.linalg.norm(flat, axis=1, keepdims=True)
        lean = flat / np.maximum(size, 1e-12)
        near = {}
        for number, face in enumerate(faces):
            for corner in face:
                near.setdefault(tuple(np.round(points[corner], 4)), []).append(number)
        if crease is None:
            for corner in {corner for face in faces for corner in face}:
                self.normals[corner] = unit(flat[near[tuple(np.round(points[corner], 4))]].sum(0))
            return
        least = math.cos(math.radians(crease))
        made = {}
        for number, face in enumerate(faces):
            corners = []
            for corner in face:
                here = near[tuple(np.round(points[corner], 4))]
                same = [other for other in here if lean[other] @ lean[number] >= least]
                normal = unit(flat[same].sum(0))
                key = (corner, tuple(np.round(normal, 3)))
                if key not in made:
                    made[key] = self._twin(corner, normal)
                corners.append(made[key])
            self.triangles[first + number] = tuple(corners)

    def _twin(self, corner, normal):
        for part in (self.points, self.normals, self.tangents, self.uvs, self.uv2s, self.colors):
            part.append(part[corner])
        self.normals[-1] = normal
        return len(self.points) - 1

    def join(self, other, turn=np.eye(3), at=(0.0, 0.0, 0.0), scale=1.0):
        first = len(self.points)
        self.points += [turn @ p * scale + at for p in other.points]
        self.normals += [turn @ n for n in other.normals]
        self.tangents += [turn @ t for t in other.tangents]
        self.uvs += other.uvs
        self.uv2s += other.uv2s
        self.colors += other.colors
        self.triangles += [tuple(k + first for k in face) for face in other.triangles]

    def arrays(self):
        """Only the corners that are used, ready to be written."""
        used = sorted({k for face in self.triangles for k in face})
        number = {k: index for index, k in enumerate(used)}
        normals = np.array([self.normals[k] for k in used])
        tangents = np.array([self.tangents[k] for k in used])
        tangents -= normals * (tangents * normals).sum(1, keepdims=True)
        length = np.linalg.norm(tangents, axis=1, keepdims=True)
        spare = np.cross(normals, [0.0, 0.0, 1.0]) + 1e-6
        spare /= np.linalg.norm(spare, axis=1, keepdims=True)
        tangents = np.where(length > 1e-3, tangents / np.maximum(length, 1e-9), spare)
        return {
            "points": np.array([self.points[k] for k in used]),
            "normals": normals, "tangents": tangents,
            "uvs": np.array([self.uvs[k] for k in used]),
            "uv2s": np.array([self.uv2s[k] for k in used]),
            "colors": np.array([self.colors[k] for k in used]),
            "triangles": np.array([[number[k] for k in face] for face in self.triangles]),
        }


def write(folder, figure, level, mesh):
    """As JSON for pack_scatter.gd, which makes the engine's own file of it."""
    os.makedirs(folder, exist_ok=True)
    made = {key: np.round(part, 5).ravel().tolist() for key, part in mesh.arrays().items()}
    with open(os.path.join(folder, f"{figure}_{level}.json"), "w") as file:
        json.dump(made, file)
    points = mesh.arrays()["points"]
    print(f"{figure}_{level}: {len(mesh)} triangles, {len(points)} corners, "
          f"{points.min(0).round(2)} to {points.max(0).round(2)}")


def points_of(path):
    """The corners of what write() wrote."""
    with open(path) as file:
        return np.array(json.load(file)["points"]).reshape(-1, 3)


def thin_out(line, radii, pieces, heights=()):
    """The `pieces` + 1 points of a bent line that keep its shape best, among
    them those nearest to `heights`, where a trunk spreads into its roots."""
    kept = sorted({0, len(line) - 1} | {int(np.abs(line[:, 1] - h).argmin()) for h in heights})
    while len(kept) < min(pieces + 1, len(line)):
        worst, at = -1.0, None
        for a, b in zip(kept, kept[1:]):
            if b - a < 2:
                continue
            span = line[b] - line[a]
            t = np.clip(((line[a + 1:b] - line[a]) @ span) / max(span @ span, 1e-9), 0, 1)
            off = np.linalg.norm(line[a] + t[:, None] * span - line[a + 1:b], axis=1)
            off = off + 0.02 * np.linalg.norm(span) * (1 - np.abs(2 * t - 1))
            k = int(off.argmax())
            if off[k] > worst:
                worst, at = off[k], a + 1 + k
        if at is None:
            break
        kept = sorted(kept + [at])
    return line[kept], radii[kept]


def frames(line):
    """Along a bent line: which way it goes, and two directions across it that
    turn as little as they can."""
    steps = np.diff(line, axis=0)
    along = np.array([unit(v) for v in steps])
    along = np.array([along[0]] + [unit(a + b) for a, b in zip(along, along[1:])] + [along[-1]])
    side = np.cross(along[0], [0.0, 0.0, 1.0] if abs(along[0][2]) < 0.9 else [1.0, 0.0, 0.0])
    sides = []
    for way in along:
        side = unit(side - way * (side @ way))
        sides.append(side)
    sides = np.array(sides)
    return along, sides, np.cross(along, sides)


def tube(mesh, line, radii, sides, look, shape=None, end="point", girth=None, end_depth=0.1,
         rng=None, down=0.0):
    """A skin of `sides` round a bent line. `look(points)` gives the tint, the
    burn, the ash and the wear of each corner; `shape(angles, metres)` how far
    out of round it is so far along. `end`: "point", "blunt", "torn" or "open"; `girth` is
    how many metres of the photo go round it."""
    first = len(mesh.triangles)
    along, across, over = frames(line)
    lengths = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    girth = girth or max(2.0 * math.pi * float(radii[0]), 0.12)
    angles = np.arange(sides + 1) * 2.0 * math.pi / sides
    is_point = end == "point"
    rows = []
    for k in range(len(line) - (1 if is_point else 0)):
        reach = np.full(sides + 1, float(radii[k]))
        if shape is not None:
            reach = reach * shape(angles, lengths[k])
            reach[-1] = reach[0]
        out = np.cos(angles)[:, None] * across[k] + np.sin(angles)[:, None] * over[k]
        rows.append((line[k] + out * reach[:, None], out, lengths[k]))
    if end == "torn":
        points, out, length = rows[-1]
        jag = rng.uniform(0.0, 1.0, sides + 1) ** 1.5 * end_depth
        jag[-1] = jag[0]
        rows[-1] = (points + along[-1] * jag[:, None] - out * (jag * 0.15)[:, None], out, length)
    numbers = []
    for points, out, length in rows:
        tints, burns, ashes, worn = look(points)
        numbers.append([
            mesh.corner(points[s], (girth * s / sides, down - length), tints[s], burns[s], ashes[s],
                        worn[s], tangent=np.cross(along[0], out[s]))
            for s in range(sides + 1)])
    for low, high in zip(numbers, numbers[1:]):
        for s in range(sides):
            mesh.face(low[s], low[s + 1], high[s + 1], high[s])
    if is_point:
        tints, burns, ashes, worn = look(line[-1:])
        for s in range(sides):
            tip = mesh.corner(line[-1], (girth * (s + 0.5) / sides, down - lengths[-1]), tints[0],
                              burns[0], ashes[0], tangent=across[-1])
            mesh.face(numbers[-1][s], numbers[-1][s + 1], tip)
    mesh.smooth_normals(first)
    if end in ("blunt", "torn"):
        _cap(mesh, rows[-1][0], along[-1], look, end_depth if end == "torn" else 0.0)
    return rows


def _cap(mesh, ring, along, look, depth):
    """The broken end: its own corners, so that the edge stays sharp."""
    first = len(mesh.triangles)
    middle = ring[:-1].mean(0) - along * depth * 0.35
    tints, burns, ashes, worn = look(ring)
    side = unit(ring[0] - middle)
    lift = np.cross(along, side)
    def flat(point):
        return ((point - middle) @ side, (point - middle) @ lift)
    core = mesh.corner(middle, flat(middle), tints[0] * 0.8, min(1.0, burns[0] + 0.15), ashes[0], tangent=side)
    rim = [mesh.corner(p, flat(p), tints[k], burns[k], ashes[k], tangent=side) for k, p in enumerate(ring)]
    for s in range(len(ring) - 1):
        mesh.face(rim[s], rim[s + 1], core)
    mesh.smooth_normals(first)
