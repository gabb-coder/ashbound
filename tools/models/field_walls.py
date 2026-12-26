"""Dry stone field walls in lengths of 2 m along x, that meet end to end: what
the ends look like is the same for every length of a kind. Whole (1.25 m),
low (0.8 m, its top gone) and rubble (what lies where one fell, never higher
than 0.3 m)."""
import math

import numpy as np

import shapes
import solid_boxes
from shapes import Mesh, unit

LENGTH, SUNK = 2.0, 0.5
# Half as thick at the foot and at the top, m: such a wall leans into itself.
FOOT, TOP = 0.31, 0.225
INSIDE = 0.04


def _stone(mesh, rng, middle, size, turn, tint, skip_under=True, lean=0.0, rough=0.2):
    """A rough block; the side it lies on is left out."""
    c, s = math.cos(turn), math.sin(turn)
    spin = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]) @ np.array(
        [[1, 0, 0], [0, math.cos(lean), -math.sin(lean)], [0, math.sin(lean), math.cos(lean)]])
    corners = []
    for k in range(8):
        corner = np.array([size[0] if k & 1 else -size[0], size[1] if k & 2 else -size[1], size[2] if k & 4 else -size[2]]) * 0.5
        corner *= 1.0 + rng.uniform(-rough, rough, 3)
        if k & 2:
            corner[[0, 2]] *= rng.uniform(0.74, 0.95)
        corners.append(middle + spin @ corner)
    faces = [(6, 7, 3, 2), (4, 5, 7, 6), (1, 0, 2, 3), (5, 1, 3, 7), (0, 4, 6, 2)] + ([] if skip_under else [(0, 1, 5, 4)])
    first = len(mesh.triangles)
    shift = rng.uniform(0, 3, 2)
    for face in faces:
        points = [corners[k] for k in face]
        right = unit(points[1] - points[0])
        normal = unit(np.cross(points[1] - points[0], points[2] - points[0]))
        up = np.cross(normal, right)
        tone = rng.uniform(0.86, 1.06)
        mesh.face(*[mesh.corner(p, shift + [(p - points[0]) @ right, -(p - points[0]) @ up], np.array(tint) * tone, 0.0, 0.8, tangent=right)
                    for p in points])
    mesh.smooth_normals(first, 10.0)


def _tone(rng, value=0.82):
    v = value * rng.uniform(0.72, 1.12)
    return (v, v * rng.uniform(0.96, 1.0), v * rng.uniform(0.90, 0.99))


def _body(mesh, rng, columns, tops, rows, bulge):
    """Both sides of the wall, a little out of true between its ends. The ends
    stay as they are, so that the next length goes on from there."""
    xs = np.linspace(-LENGTH / 2, LENGTH / 2, columns + 1)
    ends = []
    for side in (1.0, -1.0):
        grid = []
        for n, x in enumerate(xs):
            column = []
            is_end = n in (0, columns)
            for row in range(rows + 1):
                share = row / rows
                y = -SUNK + (tops[n] + SUNK) * share if row else -SUNK
                half = FOOT + (TOP - FOOT) * max(0.0, y) / 1.25
                push = 0.0 if is_end or row == 0 else rng.uniform(-bulge, bulge)
                point = np.array([x, y, side * (half + push)])
                shade = 0.55 + 0.45 * float(shapes.smooth(-0.05, 0.5, y))
                column.append(mesh.corner(point, (x + 1.0 + (1.5 if side < 0 else 0.0), -y), np.array([0.80, 0.785, 0.75]) * shade, 0.10 * (1 - shade), 0.7,
                                          tangent=(side, 0, 0)))
            grid.append(column)
        first = len(mesh.triangles)
        for n in range(columns):
            for row in range(rows):
                a, b, c, d = grid[n][row], grid[n + 1][row], grid[n + 1][row + 1], grid[n][row + 1]
                mesh.face(*((a, b, c, d) if side > 0 else (b, a, d, c)))
        mesh.smooth_normals(first, 60.0)
        ends.append((grid[0], grid[-1]))
    # Closed at both ends: the last length of a wall is seen from there.
    for way, front, back in ((1.0, ends[0][1], ends[1][1]), (-1.0, ends[1][0], ends[0][0])):
        first = len(mesh.triangles)
        for row in range(rows):
            mesh.face(*[mesh.corner(mesh.points[k], (mesh.points[k][2] + 0.7, -mesh.points[k][1]), (0.55, 0.535, 0.51), 0.05, 0.9, tangent=(0, 0, -way))
                        for k in (front[row], back[row], back[row + 1], front[row + 1])])
        mesh.smooth_normals(first)
    return xs


def _core(mesh, xs, tops):
    """The top of the filling, seen between the stones on it."""
    first = len(mesh.triangles)
    rows = [[mesh.corner((x, t, z), (x, z), (0.42, 0.40, 0.38), 0.1, 1.0) for x, t in zip(xs, tops)] for z in (TOP, -TOP)]
    for n in range(len(xs) - 1):
        mesh.face(rows[0][n], rows[0][n + 1], rows[1][n + 1], rows[1][n])
    mesh.smooth_normals(first)


def whole(folder):
    """With the row of stones on edge that keeps the rain out."""
    rng = np.random.default_rng(61)
    mesh, tops = Mesh(), [1.05, 1.06, 1.03, 1.07, 1.05]
    xs = _body(mesh, rng, 4, tops, 3, 0.035)
    x, n = -LENGTH / 2, 0
    widths = np.array([0.21, 0.17, 0.26, 0.19, 0.23, 0.15, 0.24, 0.20, 0.35])
    for wide in widths / widths.sum() * LENGTH:
        high = rng.uniform(0.17, 0.225)
        _stone(mesh, rng, np.array([x + wide / 2, 1.03 + high / 2, rng.uniform(-0.02, 0.02)]),
               (wide * 0.98, high, TOP * 2 + rng.uniform(0.0, 0.07)), rng.uniform(-0.07, 0.07), _tone(rng), True, rng.uniform(-0.05, 0.05))
        x += wide
    shapes.write(folder, "wall_whole", "near", mesh)
    _plain(folder, "wall_whole", 1.245, TOP + 0.015)


def low(folder):
    """The top courses are gone, and some of them lie at its foot."""
    rng = np.random.default_rng(62)
    mesh, tops = Mesh(), [0.70, 0.76, 0.66, 0.73, 0.70]
    xs = _body(mesh, rng, 4, tops, 2, 0.04)
    _core(mesh, xs, tops)
    for x, z, size in ((-0.82, 0.08, (0.30, 0.12, 0.26)), (-0.45, -0.09, (0.34, 0.10, 0.24)), (-0.12, 0.07, (0.24, 0.15, 0.27)),
                       (0.24, -0.05, (0.36, 0.11, 0.30)), (0.80, 0.02, (0.31, 0.12, 0.31))):
        top = float(np.interp(x, xs, tops))
        _stone(mesh, rng, np.array([x, top + size[1] / 2 - 0.03, z]), size, rng.uniform(-0.5, 0.5), _tone(rng))
    for x, z, size in ((-0.55, 0.50, (0.30, 0.17, 0.24)), (0.10, 0.58, (0.22, 0.14, 0.20)), (0.62, -0.50, (0.33, 0.18, 0.22))):
        _stone(mesh, rng, np.array([x, size[1] / 2 - 0.03, z]), size, rng.uniform(0, 3), _tone(rng, 0.74), True, rng.uniform(-0.3, 0.3))
    shapes.write(folder, "wall_low", "near", mesh)
    _plain(folder, "wall_low", 0.77, TOP + 0.03)


def rubble(folder):
    """Where a wall came down: a low spread of its stones."""
    rng = np.random.default_rng(63)
    mesh = Mesh()
    for number in range(13):
        x = -0.92 + 1.84 * (number + rng.uniform(0.1, 0.9)) / 13
        z = rng.normal() * 0.27
        size = np.array([rng.uniform(0.18, 0.38), rng.uniform(0.11, 0.20), rng.uniform(0.15, 0.28)])
        up = 0.30 * size[1] + (0.05 if abs(z) < 0.15 and number % 2 else 0.0)
        _stone(mesh, rng, np.array([x, up, z]), size, rng.uniform(0, 3), _tone(rng, 0.8), True, rng.uniform(-0.35, 0.35))
    shapes.write(folder, "wall_rubble", "near", mesh)
    first = np.array(mesh.points)[:, 1].max()
    assert first <= 0.3, first
    far = Mesh()
    _ridge(far, 0.20, 0.42)
    shapes.write(folder, "wall_rubble", "far", far)


def _ridge(mesh, top, half):
    first = len(mesh.triangles)
    rows = [[mesh.corner((x, y, z), (x, z - y), (0.62, 0.60, 0.57), 0.0, 0.9) for x in (-1.0, 1.0)]
            for y, z in ((-0.1, half), (top, 0.0), (-0.1, -half))]
    for low_row, high in zip(rows, rows[1:]):
        mesh.face(low_row[0], low_row[1], high[1], high[0])
    mesh.smooth_normals(first, 20.0)


def _plain(folder, name, top, half):
    """The same outline as a bare block, open below; and that a little smaller
    for the shadow. The ends are closed, for the next length may be gone."""
    for level, inside in (("far", 0.0), ("proxy", INSIDE)):
        mesh = Mesh()
        low_half, high_half, high = FOOT - inside, half - inside, top - inside
        corners = {(x, y, z): np.array([x * LENGTH / 2, high if y else -SUNK, z * (high_half if y else low_half)])
                   for x in (-1, 1) for y in (0, 1) for z in (-1, 1)}
        for face in ([(-1, 0, 1), (1, 0, 1), (1, 1, 1), (-1, 1, 1)], [(1, 0, -1), (-1, 0, -1), (-1, 1, -1), (1, 1, -1)],
                     [(-1, 1, 1), (1, 1, 1), (1, 1, -1), (-1, 1, -1)], [(1, 0, 1), (1, 0, -1), (1, 1, -1), (1, 1, 1)],
                     [(-1, 0, -1), (-1, 0, 1), (-1, 1, 1), (-1, 1, -1)]):
            points = [corners[key] for key in face]
            normal = unit(np.cross(points[1] - points[0], points[2] - points[0]))
            right = unit(points[1] - points[0])
            up = np.cross(normal, right)
            mesh.face(*[mesh.corner(p, (p @ right + 1.0, -(p @ up)), np.array([0.76, 0.745, 0.71]) * (0.6 if key[1] == 0 else 1.0), 0.0, 0.8,
                                    normal=normal, tangent=right) for p, key in zip(points, face)])
        shapes.write(folder, name, level, mesh)


def make(folder):
    """Writes them and gives where they are solid: straight boxes, that meet
    from length to length without a gap."""
    whole(folder)
    low(folder)
    rubble(folder)
    return {name: [solid_boxes.row(np.eye(3), (0.0, (top - SUNK) / 2, 0.0), (LENGTH / 2, (top + SUNK) / 2, half))]
            for name, top, half in (("wall_whole", 1.24, 0.245), ("wall_low", 0.79, 0.26))}
