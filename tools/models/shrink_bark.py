#!/usr/bin/env python3
"""Halves the CC0 photos of pine bark for the burnt trees: 512 px a side.

Usage:  python3 -I tools/models/shrink_bark.py <downloads> assets/models/scenery/bark

<downloads> holds pine_bark_diff_1k.jpg, pine_bark_nor_gl_1k.jpg and
pine_bark_arm_1k.jpg as Poly Haven publishes them. Needs numpy and Pillow.
"""
import os
import sys

import numpy as np
from PIL import Image

SIDE, QUALITY = 512, 90


def halved(path):
    return np.asarray(Image.open(path).convert("RGB").resize((SIDE, SIDE), Image.LANCZOS), float)


def main(source, out):
    os.makedirs(out, exist_ok=True)
    for part in ("diff", "nor_gl", "arm"):
        photo = halved(os.path.join(source, f"pine_bark_{part}_1k.jpg"))
        if part == "nor_gl":
            lean = photo / 127.5 - 1.0
            lean /= np.linalg.norm(lean, axis=2, keepdims=True)
            photo = (lean + 1.0) * 127.5
        made = Image.fromarray(np.clip(photo + 0.5, 0, 255).astype(np.uint8))
        made.save(os.path.join(out, f"pine_bark_{part}_512.jpg"), quality=QUALITY, subsampling=0)
        if part == "diff":
            srgb = np.asarray(made, float) / 255.0
            linear = np.where(srgb <= 0.04045, srgb / 12.92, ((srgb + 0.055) / 1.055) ** 2.4)
            print("photo_mean", linear.mean((0, 1)).round(4))


main(*sys.argv[1:3])
