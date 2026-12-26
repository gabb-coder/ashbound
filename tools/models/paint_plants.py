#!/usr/bin/env python3
"""Paints what the dead plants of the ground are cut out of: grass low and
tall, bracken, bare stalks, bushes of heather, and what of all that
lies flat. Made up from nothing but numbers; no photo is used.

Usage:  python3 -I tools/models/paint_plants.py assets/models/scenery/plants/dead_plants.png

Needs numpy and Pillow. The result is the same on every run. Its colours are
the plants' own, as light as they are in even light. Where each plant is in the
picture stands in CELLS, which ground_cover.py reads too.
"""
import math
import sys

import numpy as np

# Name: left, top, width and height, px, in a picture of SIDE px a side. An
# upright plant has its foot on the lower edge of its cell, a frond too, and its
# stem goes straight up the middle.
SIDE = 1024
CELLS = {
    "low_a": (0, 0, 512, 256), "low_b": (512, 0, 512, 256),
    "tall_a": (0, 256, 256, 256), "tall_b": (256, 256, 256, 256),
    "brake": (512, 256, 400, 256), "frond": (912, 256, 112, 256),
    "straw": (0, 512, 256, 256), "twigs": (256, 512, 256, 256),
    "fallen": (512, 512, 256, 256), "stalks": (768, 512, 256, 256),
    "heather_a": (0, 768, 512, 256), "heather_b": (512, 768, 512, 256),
}
# Nothing is painted nearer to the edge of a cell than this, px, or it would
# show in the next one further off.
RIM = 6
FINER = 4

PALE = np.array([0.70, 0.65, 0.54])
STRAW = np.array([0.57, 0.50, 0.37])
OLD = np.array([0.40, 0.35, 0.28])
FOOT = np.array([0.19, 0.155, 0.12])
DARK_RUST = np.array([0.20, 0.148, 0.108])
# Bracken a winter old: straw-coloured stems and ribs, brown leaflets that
# bleach toward their tips, and some fronds gone grey altogether.
RIB = np.array([0.62, 0.54, 0.42])
LEAF = np.array([0.355, 0.295, 0.222])
LEAF_TIP = np.array([0.475, 0.402, 0.308])
LEAF_GREY = np.array([0.49, 0.44, 0.37])
GREY_WOOD = np.array([0.47, 0.43, 0.385])
# Heather and stalks that died in the heat and not in the fire: the brown of
# dead bark, and that of dry flowers and seed heads. Black they would be holes
# in the pale ground, for nothing on a card this thin shows any form of its own.
DEAD_BARK = np.array([0.375, 0.335, 0.29])
DRY_BELLS = np.array([0.475, 0.405, 0.335])


class Sheet:
    """One cell while it is painted: x to the right and y up, both in px from
    the middle of its lower edge."""

    def __init__(self, cell, seed):
        from PIL import Image, ImageDraw
        self.left, self.top, self.wide, self.high = cell
        self.image = Image.new("RGBA", (self.wide * FINER, self.high * FINER), (0, 0, 0, 0))
        self.draw = ImageDraw.Draw(self.image)
        self.rng = np.random.default_rng(seed)

    def shape(self, points, colour):
        told = [((x + self.wide / 2) * FINER, (self.high - y) * FINER) for x, y in points]
        shade = tuple(int(np.clip(c, 0, 1) * 255) for c in colour)
        self.draw.polygon(told, fill=(*shade, 255))

    def blade(self, foot, way, length, bend, wide, low, high, pieces=7):
        """A leaf or a stalk that bends as it gets on, its foot in the shade of
        the others, one half of it lighter than the other."""
        at, turn, line = np.array(foot, float), way, []
        for k in range(pieces + 1):
            line.append((at.copy(), turn))
            at = at + np.array([math.sin(turn), math.cos(turn)]) * length / pieces
            turn += bend / pieces * (0.4 + 1.2 * k / pieces)
        for k in range(pieces):
            (a, turn_a), (b, turn_b) = line[k], line[k + 1]
            share = (k + 0.5) / pieces
            tone = low + (high - low) * min(1.0, share * 1.7) ** 0.8
            thick = [wide * 0.5 * (1.0 - (j / pieces) ** 2.2) + 0.25 for j in (k, k + 1)]
            side = [np.array([math.cos(t), -math.sin(t)]) for t in (turn_a, turn_b)]
            inside = self.inside
            left_a, left_b = inside(a - side[0] * thick[0]), inside(b - side[1] * thick[1])
            right_a, right_b = inside(a + side[0] * thick[0]), inside(b + side[1] * thick[1])
            self.shape([left_a, left_b, inside(b), inside(a)], tone * 1.10)
            self.shape([inside(a), inside(b), right_b, right_a], tone * 0.84)
        return line

    def inside(self, point):
        return (np.clip(point[0], RIM - self.wide / 2, self.wide / 2 - RIM), np.clip(point[1], 0.0, self.high - RIM))

    def finished(self):
        from PIL import Image
        many = np.asarray(self.image, float) / 255.0
        many = many.reshape(self.high, FINER, self.wide, FINER, 4)
        cover = many[..., 3:].mean((1, 3))
        tone = (many[..., :3] * many[..., 3:]).mean((1, 3)) / np.maximum(cover, 1e-6)
        return np.concatenate([tone, cover], 2)


def tone_of(rng, back):
    """The colour of one blade: `back` 1 for the hindmost, 0 for the foremost."""
    share = rng.random()
    tone = STRAW + (PALE - STRAW) * share if share > 0.25 else OLD
    return tone * (1.0 - 0.42 * back) * rng.uniform(0.86, 1.08)


def grass(sheet, count, long, wide, upright, blown):
    """A stretch of tufts, blown over to the right."""
    rng, half = sheet.rng, sheet.wide / 2 - RIM
    many = max(3, count // 14)
    tufts = [((-0.84 + 1.42 * (k + rng.random()) / many) * half, rng.uniform(0.65, 1.0)) for k in range(many)]
    for number in range(count):
        back = 1.0 - number / count
        x, much = tufts[rng.integers(len(tufts))]
        foot = (x + rng.normal() * sheet.wide * 0.035, 0.0)
        length = sheet.high * much * rng.uniform(*long)
        way = blown * 0.55 + rng.normal() * upright
        sheet.blade(foot, way, length, blown * rng.uniform(0.4, 1.7), rng.uniform(*wide), FOOT, tone_of(rng, back))


def seeded(sheet, count, long):
    """Stalks of tall grass with what is left of their ears."""
    rng = sheet.rng
    for number in range(count):
        back = 1.0 - number / count
        tone = tone_of(rng, back) * 0.92
        foot = (rng.normal() * sheet.wide * 0.13 - sheet.wide * 0.18, 0.0)
        line = sheet.blade(foot, rng.normal(0.16, 0.16), sheet.high * rng.uniform(*long), rng.uniform(0.2, 0.9), 2.6, FOOT, tone, 9)
        for (at, turn) in line[-4:]:
            for side in (-1, 1):
                for step in range(2):
                    sheet.blade(at + [0, step * 3.0], turn + side * rng.uniform(0.3, 0.7), rng.uniform(9, 17), 0.2, 3.0, tone * 0.8, tone * 1.05, 2)


def frond_at(sheet, foot, way, long, bend, broad, light, bare=0.24, pairs=13):
    """One frond of bracken: a bare stalk, then leaflets in pairs, the lowest
    the longest and furthest apart, with as much air between two of them as
    they are wide. Each is a feather of its own, too small to paint but for its
    ragged edge. `broad`: how long the longest are, as a share of `long`."""
    rng, steps = sheet.rng, 60
    grey = rng.random() ** 2 * 0.7
    stem = sheet.blade(foot, way, long, bend, 4.2, RIB * 0.5 * light, RIB * light, steps)
    leaf, tip = [(one + (LEAF_GREY * much - one) * grey) * light for one, much in ((LEAF, 1.0), (LEAF_TIP, 1.1))]
    for number in range(pairs):
        share = number / pairs
        # Closer and closer together toward the tip.
        at, turn = stem[int(steps * (bare + (1.0 - bare) * (1.0 - (1.0 - share) ** 1.45)))]
        reach = long * broad * (1.0 - share) ** 0.95 * (0.75 + 0.25 * min(1.0, share * 8)) + 2.0
        for side in (-1, 1):
            # Some have broken off, and some hang.
            if rng.random() < 0.07:
                continue
            much, tone = reach * rng.uniform(0.78, 1.05), rng.uniform(0.82, 1.12)
            pieces = max(3, int(much / 6.0))
            rib = sheet.blade(at + [0.0, side * long * 0.006], turn + side * rng.uniform(0.95, 1.3), much, side * rng.uniform(0.0, 0.8), 1.6, RIB * light, tip, pieces)
            for j in range(pieces):
                where, on = rib[j]
                here = (leaf + (tip - leaf) * (j / pieces) ** 1.3) * tone
                for beside in (-1, 1):
                    sheet.blade(where, on + beside * rng.uniform(0.75, 1.1), min(long * 0.030, much * 0.26) * (1.2 - 0.9 * j / pieces) + 1.4, -beside * 0.5, 3.4,
                                here * 0.86, here * (1.08 if beside < 0 else 0.90), 2)
            sheet.blade(at, rib[0][1], much * 0.7, 0.0, 1.5, RIB * light * 0.95, RIB * light * 0.8, 2)


def frond(sheet):
    """A frond by itself, seen from above."""
    frond_at(sheet, (0.0, 0.0), 0.0, sheet.high - RIM - 8.0, 0.05, 0.27, 1.0, 0.14, 14)


def brake(sheet):
    """Bracken standing close, from the side: the hindmost fronds in the shade
    of the others, the foremost broken over and hanging to the ground."""
    rng = sheet.rng
    for number, place in enumerate(rng.permutation(17)):
        slope = (place - 8) / 8.0
        front = number / 16.0
        foot = (slope * sheet.wide * 0.20 + rng.normal() * 9.0, 0.0)
        side = 1.0 if slope + rng.normal() * 0.3 > 0 else -1.0
        frond_at(sheet, foot, slope * 0.55 + rng.normal() * 0.10, sheet.high * rng.uniform(0.72, 0.98) * (1.04 - 0.22 * front - 0.30 * abs(slope)),
                 side * rng.uniform(0.7, 2.2), 0.24, 0.55 + 0.47 * front, rng.uniform(0.12, 0.34), 11)


def fallen(sheet):
    """Fronds that lie flat and have come to pieces."""
    rng = sheet.rng
    for number in range(22):
        reach, turn = sheet.high * 0.33 * math.sqrt(rng.random()), number * 2.4
        at = np.array([math.cos(turn) * reach, sheet.high / 2 + math.sin(turn) * reach])
        way, long = rng.uniform(0, 2 * math.pi), sheet.high * rng.uniform(0.18, 0.44)
        foot = at - np.array([math.sin(way), math.cos(way)]) * long / 2
        frond_at(sheet, foot, way, long, rng.normal() * 0.5, 0.27, 0.45 + 0.45 * number / 21, 0.1, 8)


def lying(sheet, count, long, wide, tones, bend, heaps=0):
    """What lies flat, in every direction, thick in the middle, thin at the
    rim. With `heaps` it lies in so many small ones, some of it between them:
    a round mat has an outline, and an outline looks like something put there."""
    rng = sheet.rng
    middle = np.array([0.0, sheet.high / 2])
    heaped = [np.array([math.cos(k * 2.4), math.sin(k * 2.4)]) * sheet.high * 0.34 * math.sqrt((k + 0.4) / heaps) for k in range(heaps)]
    for number in range(count):
        back = 1.0 - number / count
        reach, turn = sheet.high * 0.40 * rng.random() ** 0.62, rng.uniform(0, 2 * math.pi)
        if heaps:
            middle = np.array([0.0, sheet.high / 2]) + heaped[number % heaps] * (number % 5 != 0)
            reach *= (0.20 + 0.10 * (number % heaps % 3)) if number % 5 else 1.0
        way = rng.uniform(0, 2 * math.pi)
        length = sheet.high * rng.uniform(*long)
        at = middle + np.array([math.cos(turn), math.sin(turn)]) * reach
        foot = at - np.array([math.sin(way), math.cos(way)]) * length / 2
        tone = tones[rng.integers(len(tones))] * (1.0 - 0.45 * back) * rng.uniform(0.85, 1.1)
        sheet.blade(foot, way, length, rng.normal() * bend, rng.uniform(*wide), tone * 0.75, tone, 4)


def stalks(sheet):
    """Docks and thistles, dead and dry where they stood."""
    rng = sheet.rng
    for number in range(9):
        foot = ((number - 4) * sheet.wide * 0.045 + rng.normal() * 5, 0.0)
        long = sheet.high * rng.uniform(0.55, 0.93)
        stem = DEAD_BARK * rng.uniform(0.72, 1.12)
        line = sheet.blade(foot, (number - 4) * 0.055 + rng.normal() * 0.07, long, rng.normal() * 0.45, 4.6, DARK_RUST, stem, 12)
        for k in range(5, 13):
            at, turn = line[k]
            if rng.random() < 0.72:
                side = 1 if k % 2 else -1
                twig = sheet.blade(at, turn + side * rng.uniform(0.45, 0.85), long * rng.uniform(0.08, 0.20), -side * 0.5, 2.6, stem * 0.8, stem * 1.1, 4)
                where, way = twig[-1]
                for ray in range(5):
                    sheet.blade(where, way + (ray - 2) * 0.55, rng.uniform(5, 10), 0.0, 3.2, stem, DRY_BELLS * 0.95, 2)
    # What is left of their leaves hangs at the foot.
    for number in range(16):
        sheet.blade((rng.normal() * sheet.wide * 0.15, rng.uniform(0, 14)), rng.choice([-1, 1]) * rng.uniform(0.9, 1.5), rng.uniform(26, 58), 0.9, 7.0, FOOT, DEAD_BARK * 0.85, 5)


def heather(sheet):
    """A bush of heather that the heat has killed: its stalks fork again and
    again, the hindmost in the shade of the others, and the last of them carry
    what is left of the flowers. So the bush has a lit crown and a dark heart."""
    rng = sheet.rng

    def fork(at, way, length, thick, left, light):
        high = 0.62 + 0.38 * min(1.0, at[1] / (sheet.high * 0.55))
        tone = (DEAD_BARK + (GREY_WOOD - DEAD_BARK) * rng.random() ** 1.6 * (0.45 if left > 1 else 0.9)) * light * high * rng.uniform(0.85, 1.15)
        line = sheet.blade(at, way, length, rng.normal() * 0.35, thick, tone * 0.78, tone, 4)
        if not left and rng.random() < 0.6:
            bells = DRY_BELLS * light * rng.uniform(0.75, 1.15)
            for where, turn in line[1:]:
                side = rng.choice([-1, 1])
                sheet.blade(where, turn + side * 0.8, rng.uniform(5, 9), side * 0.3, 4.2, bells * 0.8, bells, 2)
        if left:
            for _ in range(3 if left > 1 else 2):
                where, turn = line[rng.integers(2, 5)]
                fork(where, turn + rng.choice([-1, 1]) * rng.uniform(0.25, 0.75), length * rng.uniform(0.5, 0.75), thick * 0.66, left - 1, light)

    for depth, number in enumerate(rng.permutation(17)):
        slope = (number - 8) / 8 * 1.15 + rng.normal() * 0.09
        fork(np.array([(number - 8) * 5.5, 0.0]), slope, sheet.high * rng.uniform(0.34, 0.45), 4.6, 3, 0.62 + 0.46 * depth / 16)


def main(path):
    from PIL import Image
    whole = np.zeros((SIDE, SIDE, 4))
    tasks = {
        "low_a": lambda s: grass(s, 190, (0.5, 0.98), (3.4, 6.0), 0.24, 0.62),
        "low_b": lambda s: grass(s, 150, (0.35, 0.90), (3.4, 6.4), 0.32, 0.80),
        "tall_a": lambda s: (grass(s, 46, (0.35, 0.62), (3.2, 5.0), 0.26, 0.5), seeded(s, 15, (0.72, 0.98))),
        "tall_b": lambda s: (grass(s, 60, (0.40, 0.80), (3.2, 5.2), 0.24, 0.6), seeded(s, 8, (0.70, 0.95))),
        "brake": brake,
        "straw": lambda s: lying(s, 185, (0.16, 0.36), (3.0, 5.0), (STRAW, PALE, OLD, OLD), 0.5, 7),
        "twigs": lambda s: lying(s, 74, (0.10, 0.40), (2.6, 6.0), (DEAD_BARK * 0.8, DEAD_BARK, GREY_WOOD * 0.8, OLD * 0.7), 0.8),
        "fallen": fallen,
        "stalks": stalks, "heather_a": heather, "heather_b": heather, "frond": frond,
    }
    for seed, (name, paint) in enumerate(tasks.items()):
        sheet = Sheet(CELLS[name], 300 + seed)
        paint(sheet)
        left, top, wide, high = CELLS[name]
        whole[top:top + high, left:left + wide] = sheet.finished()
    made = Image.fromarray((np.clip(whole, 0, 1) * 255 + 0.5).astype(np.uint8))
    made.save(path, optimize=True)
    print({name: round(float(whole[t:t + h, l:l + w, 3].mean()), 2) for name, (l, t, w, h) in CELLS.items()})


if __name__ == "__main__":
    main(sys.argv[1])
