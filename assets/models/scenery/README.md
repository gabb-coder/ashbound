# Figures of the scatter

What stands and lies about on open ground by the thousand: burnt trees and
clumps of whips, boulders, outcrops, stumps, logs, a thrown tree with its
roots, lengths of field wall, stones, broken rock, shards and pebbles, roots,
scrub, and the plants that cover the ground: grass, tussocks, bracken, heather,
stalks and what of them lies flat.
`src/world/scenery/scatter_kit.gd` lists them; nothing else loads these files.
Everything here is either made for this project by the scripts in
`tools/models/` or **CC0 1.0** (public domain dedication,
<https://creativecommons.org/publicdomain/zero/1.0/>). No attribution is
required; the sources are listed so that each file can be traced.

## Meshes: `<figure>_<near|mid|far|afar|proxy>.res`

`afar` is a tree or a clump of scrub on the horizon, a trunk and a few limbs of
as few triangles as will do: what is drawn beyond `ScatterKit.AFAR_FROM` (260 m
for a tree and 48 m for a bush on the desktop, 170 m and 36 m in a browser). It
casts a tree's shadow too, from 60 m on, where shadows reach 120 m or further.
Nearer, and everywhere else, `proxy` is what casts the shadow: it lies a little
inside what is drawn, so that its shadow does not blotch the lit side. A figure
without a `mid`, a `far`, an `afar` or a `proxy` does without. They are at their middle size, in metres, foot
at the origin, and follow the vertex contract of `scenery_surface.gdshader`.

The trees, the wood, the walls, the plants, the broken rock (`stone_scree`),
the shards, the pebbles, `stone_family`, the roots and the outcrop are made up by
the scripts from nothing but numbers. The boulders
and the stones are cut down from photoscans; only their shapes are
used, no texture of theirs.

| Set | Site | Author | Page | Used for |
| --- | --- | --- | --- | --- |
| rock_moss_set_01 | Poly Haven | Kless Gyzen | https://polyhaven.com/a/rock_moss_set_01 | `boulder_*` but the outcrop, `stone_*` |

The page was read on 2026-12-25 and shows CC0 1.0 as its only licence.

`rock_moss_set_01.gltf` (1k download, only its geometry is read): md5
`c32152a1113cf7a594c40cc57ebe3fba`; `rock_moss_set_01.bin`: md5
`207a51c9f56d34732e9814bbf9cc07b1`.

To build them again (the result is the same on every run; Python needs numpy
and Blender's bpy 5.x):

```sh
<python> -I tools/models/build_scatter.py <downloads> <new folder> src/world/scenery/scatter_boxes.gd
godot --headless --path . -s tools/models/pack_scatter.gd -- <new folder> assets/models/scenery
```

The first also writes where each figure is solid (`scatter_boxes.gd`), so the
two always belong together. To look at them in the game's own light:
`tools/models/contact_boot.gd`.

## Plants: `plants/dead_plants.png`

Painted by `tools/models/paint_plants.py` from nothing but numbers, for this
project; no photograph is in it. Colour in sRGB, cut out by alpha. The plants of
`ground_cover.py` (`swathe`, `trodden`, `tall_grass`, `tussock`, `bracken`, `ling`,
`stalks`, `twig_litter`) are cards with pieces of it, under
`scenery_plants.gdshader`. To paint it again (needs numpy and Pillow; the
meshes know where in it each plant is, so build them again if that changes):

```sh
python3 -I tools/models/paint_plants.py assets/models/scenery/plants/dead_plants.png
```

It is imported as lossy WebP with mipmaps and not for the graphics card's own
compression, which frays the edges of blades one dot wide.

## Bark: `bark/pine_bark_*_512.jpg`

| Set | Site | Author | Real size of one tile | Page |
| --- | --- | --- | --- | --- |
| pine_bark | Poly Haven | Dimitrios Savva | 2 m (used at 1 m: the trees here are thinner) | https://polyhaven.com/a/pine_bark |

The page was read on 2026-12-25 and shows CC0 1.0 as its only licence. The
files are the 1K JPG maps made half as large by `tools/models/shrink_bark.py`;
nothing else was changed. The downloads:

| File | md5 |
| --- | --- |
| `pine_bark_diff_1k.jpg` | `7bb38cccfc647aeaf2f5b6488c815e75` |
| `pine_bark_nor_gl_1k.jpg` | `7b971070fc986e517b5d2795cec0f4e0` |
| `pine_bark_arm_1k.jpg` | `8f47278dc2643509cd1f9d9268214097` |

They are imported like the sets in `assets/textures/`: VRAM-compressed with
mipmaps, the normal map as BC5, and its lost relief turned into roughness.
