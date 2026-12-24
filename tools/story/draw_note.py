#!/usr/bin/env python3
"""Draws the note on the Standing Man below Cold Acre: pencil on ruled paper.

Run from the repository's root: python3 tools/story/draw_note.py
Everything is drawn here, letters too: no font and no photo is used. The same
every time (one seed). Needs numpy and Pillow; the game does not load this.
"""
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = "assets/textures/story_note/note_walking.png"
SIZE = (1024, 768)
SCALE = 2
LINES = ["Four Orrels walking.", "Jory would not come.", "Captain brought him.", "In by Seven.", "I. Tamblyn, Day 2."]
# Strokes of each letter: x to the right, y up from the line; small letters are
# half as high as tall ones. A letter's last entry is how wide it is.
GLYPHS = {
    "F": ([[(0, 0), (.02, 1)], [(0, 1), (.5, 1.02)], [(.01, .54), (.4, .55)]], .5),
    "O": ([[(.32, 1), (.06, .82), (0, .45), (.12, .08), (.36, 0), (.62, .2), (.66, .6), (.5, .92), (.3, 1)]], .68),
    "J": ([[(.14, 1), (.56, 1)], [(.38, 1), (.38, .22), (.24, .0), (.06, .06), (0, .22)]], .54),
    "C": ([[(.56, .84), (.38, 1), (.12, .84), (0, .46), (.12, .1), (.34, 0), (.58, .16)]], .56),
    "I": ([[(.14, 0), (.14, 1)], [(0, 1), (.28, 1)], [(0, 0), (.28, 0)]], .3),
    "S": ([[(.5, .86), (.32, 1), (.08, .9), (.06, .68), (.26, .53), (.46, .38), (.46, .14), (.24, 0), (.0, .12)]], .5),
    "T": ([[(0, 1), (.6, 1.01)], [(.3, 1), (.29, 0)]], .56),
    "D": ([[(0, 0), (.01, 1)], [(0, 1), (.32, .94), (.56, .7), (.58, .34), (.36, .06), (0, 0)]], .6),
    "2": ([[(.02, .78), (.14, .97), (.34, .98), (.46, .8), (.4, .55), (.0, .01), (.52, .02)]], .54),
    "a": ([[(.4, .42), (.22, .52), (.04, .38), (.02, .14), (.16, 0), (.34, .1), (.4, .3)], [(.41, .5), (.4, .1), (.48, .0)]], .47),
    "b": ([[(.02, 1), (.02, 0)], [(.02, .32), (.2, .52), (.4, .38), (.4, .12), (.22, 0), (.02, .12)]], .42),
    "c": ([[(.36, .42), (.2, .52), (.03, .36), (.03, .13), (.18, 0), (.38, .1)]], .37),
    "d": ([[(.4, .4), (.2, .52), (.03, .36), (.03, .12), (.2, 0), (.4, .14)], [(.41, 1), (.41, 0)]], .44),
    "e": ([[(.03, .28), (.38, .3), (.32, .48), (.16, .52), (.02, .34), (.04, .1), (.2, 0), (.38, .09)]], .38),
    "g": ([[(.38, .4), (.2, .52), (.03, .36), (.04, .12), (.2, .02), (.38, .16)], [(.39, .5), (.38, -.12), (.22, -.25), (.03, -.18)]], .42),
    "h": ([[(.01, 1), (.01, 0)], [(.01, .3), (.2, .52), (.36, .4), (.37, 0)]], .4),
    "i": ([[(.05, .5), (.05, 0)], [(.05, .72), (.06, .74)]], .11),
    "k": ([[(.01, 1), (.01, 0)], [(.34, .5), (.02, .22)], [(.1, .29), (.37, 0)]], .37),
    "l": ([[(.04, 1), (.04, .06), (.1, 0)]], .12),
    "m": ([[(.01, .5), (.01, 0)], [(.01, .3), (.15, .52), (.27, .42), (.28, 0)], [(.28, .3), (.42, .52), (.54, .4), (.55, 0)]], .57),
    "n": ([[(.01, .5), (.01, 0)], [(.01, .3), (.19, .52), (.35, .4), (.36, 0)]], .38),
    "o": ([[(.2, .52), (.03, .38), (.03, .12), (.19, 0), (.37, .12), (.37, .38), (.19, .52)]], .4),
    "p": ([[(.01, .5), (.01, -.25)], [(.01, .32), (.2, .52), (.39, .38), (.39, .12), (.2, 0), (.01, .12)]], .41),
    "r": ([[(.01, .5), (.01, 0)], [(.01, .28), (.14, .48), (.28, .48)]], .27),
    "s": ([[(.31, .44), (.17, .52), (.04, .42), (.1, .3), (.26, .22), (.3, .08), (.15, 0), (.0, .08)]], .32),
    "t": ([[(.14, .86), (.14, .1), (.24, 0), (.32, .05)], [(0, .56), (.31, .57)]], .31),
    "u": ([[(.01, .5), (.02, .12), (.16, 0), (.34, .16)], [(.36, .5), (.36, 0)]], .39),
    "v": ([[(0, .5), (.17, 0), (.36, .5)]], .36),
    "w": ([[(0, .5), (.13, 0), (.26, .42), (.4, 0), (.54, .5)]], .54),
    "y": ([[(.0, .5), (.18, .06)], [(.37, .5), (.18, .02), (.05, -.25)]], .37),
    ".": ([[(.04, .01), (.06, .03)]], .1),
    ",": ([[(.07, .04), (.02, -.14)]], .1),
}
random.seed(812)
rng = np.random.default_rng(812)


def curve(points, steps=9):
    """Through every point (Catmull-Rom), as a hand goes."""
    if len(points) == 2:
        return [tuple(np.array(points[0]) + (np.array(points[1]) - np.array(points[0])) * s / steps) for s in range(steps + 1)]
    closed = [points[0]] + list(points) + [points[-1]]
    out = []
    for i in range(1, len(closed) - 2):
        p0, p1, p2, p3 = (np.array(closed[i + k], float) for k in (-1, 0, 1, 2))
        for s in range(steps):
            t = s / steps
            out.append(tuple(.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)))
    return out + [tuple(points[-1])]


def noise(size, cells):
    """Soft blotches, 0 to 1."""
    small = Image.fromarray((rng.random((max(cells * size[1] // size[0], 2), cells)) * 255).astype("uint8"))
    return np.asarray(small.resize(size, Image.BICUBIC), float) / 255


def paper():
    w, h = SIZE
    base = np.ones((h, w, 3)) * np.array([203, 190, 160.])
    blotch = noise(SIZE, 5) * .6 + noise(SIZE, 17) * .4
    base *= (.9 + .14 * blotch)[..., None]
    base *= (.97 + .06 * rng.random((h, w)))[..., None]
    y, x = np.mgrid[0:h, 0:w]
    # Handled at the edges, scorched at one corner, folded twice.
    edge = np.minimum(np.minimum(x, w - x), np.minimum(y, h - y)) / 70.
    base *= (1 - .22 * np.exp(-edge * (1.1 + noise(SIZE, 11))))[..., None]
    corner = np.hypot(x - w, y - h) / 190. + noise(SIZE, 14) * .5
    singe = np.clip(1.15 - corner, 0, 1)[..., None]
    base = base * (1 - singe * .75) + np.array([60, 38, 22.]) * singe * .75
    for fold, across in ((w * .497, x), (h * .52, y)):
        near = across - fold - 1.5 * np.sin((x + y) / 90.)
        base *= (1 - .17 * np.exp(-(near / 2.4) ** 2) + .07 * np.exp(-((near - 5) / 3.5) ** 2))[..., None]
    return base


def write(base):
    big = Image.new("L", (SIZE[0] * SCALE, SIZE[1] * SCALE), 0)
    pen = ImageDraw.Draw(big)
    left, step = 58, 141
    for row, line in enumerate(LINES):
        tall = 102.
        width = sum(.3 if c == " " else GLYPHS[c][1] + .125 for c in line)
        tall_x = min(tall, (SIZE[0] - left * 2 + 24) / width)
        x = left + random.uniform(-6, 12)
        base_y = 139 + row * step + random.uniform(-3, 3)
        slope = random.uniform(-.012, .004)
        for letter in line:
            if letter == " ":
                x += .3 * tall_x
                continue
            strokes, wide = GLYPHS[letter]
            lift, size = random.uniform(-2.5, 2.5), random.uniform(.95, 1.05)
            for stroke in strokes:
                points = curve([(px + random.uniform(-.012, .012), py + random.uniform(-.012, .012)) for px, py in stroke])
                for i, (px, py) in enumerate(points):
                    share = i / max(len(points) - 1, 1)
                    thick = (7.4 + 1.5 * math.sin(share * math.pi)) * SCALE * random.uniform(.94, 1.06)
                    at = ((x + (px + py * .1) * tall_x * size) * SCALE, (base_y + lift + slope * x - py * tall * size) * SCALE)
                    if i:
                        pen.line([last, at], fill=255, width=int(thick))
                    pen.ellipse([at[0] - thick / 2, at[1] - thick / 2, at[0] + thick / 2, at[1] + thick / 2], fill=255)
                    last = at
            x += (wide + .125) * tall_x
    ink = np.asarray(big.filter(ImageFilter.GaussianBlur(1.1)).resize(SIZE, Image.LANCZOS), float) / 255
    # Pencil catches on the paper's grain.
    ink *= .84 + .16 * rng.random(ink.shape)
    return base * (1 - ink[..., None] * .93) + np.array([26, 25, 27.]) * ink[..., None] * .93


if __name__ == "__main__":
    Image.fromarray(np.clip(write(paper()), 0, 255).astype("uint8")).quantize(192, dither=Image.Dither.FLOYDSTEINBERG).save(OUT, optimize=True)
    print(OUT)
