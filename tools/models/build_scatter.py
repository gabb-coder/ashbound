#!/usr/bin/env python3
"""Builds the figures of the scatter: burnt trees, boulders, outcrops, stumps,
logs, field walls, stones, scrub, litter and the plants that cover the ground, each as fine as it is seen
from near and from far, and the boxes where they are solid.

Usage, from the project's folder (<python> has numpy and Blender's bpy 5.x):
  <python> -I tools/models/build_scatter.py <downloads> <json> src/world/scenery/scatter_boxes.gd
  godot --headless --path . -s tools/models/pack_scatter.gd -- <json> assets/models/scenery

<downloads> holds rock_moss_set_01/ as Poly Haven publishes it (glTF, its .bin).
<json> is a new folder for what goes from one to the other. The result is the
same on every run.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import burnt_trees  # noqa: E402
import fallen_wood  # noqa: E402
import field_walls  # noqa: E402
import ground_cover  # noqa: E402
import outcrops  # noqa: E402
import rocks  # noqa: E402
import shapes  # noqa: E402
import solid_boxes  # noqa: E402
import thrown_tree  # noqa: E402
import undergrowth  # noqa: E402


# More of them fill hardly more: what is left out is the low skirt, which must
# not be solid by itself, and the slanting corners.
BOULDER_BOXES = 6


def main(scans, folder, boxes_path):
    boxes = burnt_trees.make(folder)
    stone = rocks.read_scan(scans)
    for seed, (figure, (points, faces)) in enumerate(rocks.make(folder, stone).items()):
        boxes[figure] = solid_boxes.fit([(points, faces)], BOULDER_BOXES, seed)
    boxes.update(outcrops.make(folder))
    boxes.update(fallen_wood.make(folder))
    boxes.update(thrown_tree.make(folder))
    boxes.update(field_walls.make(folder))
    undergrowth.make(folder)
    ground_cover.make(folder)
    sizes = {}
    for name in sorted(os.listdir(folder)):
        if name.endswith("_near.json"):
            figure = name[:-len("_near.json")]
            sizes[figure] = solid_boxes.measure(
                shapes.points_of(os.path.join(folder, name)), boxes.get(figure, []), figure.startswith("tree"))
    solid_boxes.write(boxes_path, boxes, sizes)


main(*sys.argv[1:4])
