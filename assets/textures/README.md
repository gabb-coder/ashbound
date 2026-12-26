# Textures

Every file under this folder is **CC0 1.0** (public domain dedication,
<https://creativecommons.org/publicdomain/zero/1.0/>). No attribution is
required; the sources are listed so that each file can be traced. The files
are the 1K JPG maps exactly as each site publishes them (the checksums below
match the downloads), so any regrading (desaturating the soil toward ash,
lifting the rock) happens in the materials and shaders that use them, where it
is a named parameter.

Normal maps are the OpenGL (+Y) variants, which is the convention Godot uses.
`*_arm_*` maps pack ambient occlusion, roughness and metalness in R, G and B
(Godot's ORM order).

## Sources

| Folder | Set | Site | Author | Real size of one tile | Page |
| --- | --- | --- | --- | --- | --- |
| `forest_ground_04/` | forest_ground_04 | Poly Haven | Rob Tuytel | 3.15 m | https://polyhaven.com/a/forest_ground_04 |
| `gravel_024/` | Gravel024 | ambientCG | rubberduck (photoscan), ambientCG | 1.5 m | https://ambientcg.com/view?id=Gravel024 |
| `brushed_concrete/` | brushed_concrete | Poly Haven | Dimitrios Savva, Dario Barresi | 2.5 m | https://polyhaven.com/a/brushed_concrete |
| `dark_rock/` | dark_rock | Poly Haven | Amal Kumar | 2.42 m | https://polyhaven.com/a/dark_rock |
| `rock_08/` | rock_08 | Poly Haven | Rob Tuytel | 1.5 m | https://polyhaven.com/a/rock_08 |
| `grey_roof_tiles_02/` | grey_roof_tiles_02 | Poly Haven | Rob Tuytel | 1.5 m | https://polyhaven.com/a/grey_roof_tiles_02 |
| `wood_planks_grey/` | wood_planks_grey | Poly Haven | Rob Tuytel | 1.5 m | https://polyhaven.com/a/wood_planks_grey |
| `broken_wall/` | broken_wall | Poly Haven | Rob Tuytel | 3.0 m | https://polyhaven.com/a/broken_wall |
| `metal_053c/` | Metal053C | ambientCG | ambientCG | not stated (used at 1 m) | https://ambientcg.com/view?id=Metal053C |

Each page was checked on 2026-12-20 (broken_wall, grey_roof_tiles_02: 2026-12-25) and showed CC0 as its only licence. Poly
Haven's licence page says "Our assets are all licensed as CC0"; ambientCG's
says "All ambientCG assets are provided under the Creative Commons CC0 1.0
Universal License".

One file is not as it was downloaded: `broken_wall_nor_gl_1k.jpg` came
gamma-encoded (mean 0.72, 0.72, 0.95, where a normal map's is near 0.5, 0.5),
which leaned every stone to one side. It was decoded from sRGB to linear and
saved again (2026-12-25).

## Import settings

Every map is imported VRAM-compressed with mipmaps (`.import` files are
committed, because a headless import otherwise picks lossless with no
mipmaps). Normal maps use `compress/normal_map=1` (BC5). Roughness (or the G
channel of an ARM map) uses `roughness/src_normal` with its set's normal map,
so the normal detail lost in far mips becomes roughness instead of glitter.
`dark_rock_diff_1k.jpg` uses high quality (BC7) because its material lifts a
very dark albedo, which would show BC1 banding.

All of this is downloaded by everybody who opens the browser build, where a 1K
map costs 0.7 MB, or 1.4 MB as BC5 or BC7. So the normal and ARM maps of
`broken_wall/`, `rock_08/` and `grey_roof_tiles_02/` are imported at 512 px
(`process/size_limit`), with their colour at 1K, in BC1. The normal map of
`metal_053c/` is at 512 px as well: it is all but flat. `tools/web/check_pack.sh`
holds the limit of the whole.

## Checksums (MD5)

```
af2c2c3d5ecf2b1bdf170c1f60c9e4db  broken_wall/broken_wall_arm_1k.jpg
1f22e636417695104ef214631b1f94f9  broken_wall/broken_wall_diff_1k.jpg
624fba5abf899ed2aa0f66d812fc4610  broken_wall/broken_wall_nor_gl_1k.jpg
1e7712c0e6f4094a594ac17e7b99b366  brushed_concrete/brushed_concrete_arm_1k.jpg
731d450cd11906e926adeb2d5caa29f9  brushed_concrete/brushed_concrete_diff_1k.jpg
fc8c03e505d0f2acb932dde6deae557a  brushed_concrete/brushed_concrete_nor_gl_1k.jpg
3f8428428560f43e80a84ccb70d87632  dark_rock/dark_rock_arm_1k.jpg
ee1bf662b14c31830e0683197f6a4c65  dark_rock/dark_rock_diff_1k.jpg
ec29e852e783b353c06b630121f5d61c  dark_rock/dark_rock_nor_gl_1k.jpg
a78ca94987c1d3c73e2cad5410f7c7e3  grey_roof_tiles_02/grey_roof_tiles_02_arm_1k.jpg
1c0ba5a73f832ae3e47921f083a38163  grey_roof_tiles_02/grey_roof_tiles_02_diff_1k.jpg
7aaab6831321d2afad5b1d86fbf6420f  grey_roof_tiles_02/grey_roof_tiles_02_nor_gl_1k.jpg
b638b4452c173dcd9e9cc59f70f40e56  rock_08/rock_08_arm_1k.jpg
2025c204133481612c74211135d7b371  rock_08/rock_08_diff_1k.jpg
583a63d500f362e5ea9f795daf3d0c61  rock_08/rock_08_nor_gl_1k.jpg
3fbb079d961f59b8fac7ec4f6dab9f20  forest_ground_04/forest_ground_04_arm_1k.jpg
6ad9df4d731a238299806f739a26af83  forest_ground_04/forest_ground_04_diff_1k.jpg
a010a0802c2d9a930c6f00d3b1f196d2  forest_ground_04/forest_ground_04_nor_gl_1k.jpg
a359542cdb679021289da231efae8f40  gravel_024/Gravel024_1K-JPG_Color.jpg
35383a7927e7aa0ad2517dae37e47228  gravel_024/Gravel024_1K-JPG_NormalGL.jpg
fd9c26880d1690593bb52fbd4c8cf77d  gravel_024/Gravel024_1K-JPG_Roughness.jpg
9711184191fb7ac79b8f00ea0eba63d6  metal_053c/Metal053C_1K-JPG_Color.jpg
a9514a5592296e065807979e6176c39e  metal_053c/Metal053C_1K-JPG_Metalness.jpg
96c83e86cf560b8e312303aa201b20b2  metal_053c/Metal053C_1K-JPG_NormalGL.jpg
9268b11354ae8a0ca968e9491e3dea27  metal_053c/Metal053C_1K-JPG_Roughness.jpg
2da2c5b43105bd0b1bcc8712e8164406  wood_planks_grey/wood_planks_grey_arm_1k.jpg
f2b4a70fed329c13850917c5f2d1498c  wood_planks_grey/wood_planks_grey_diff_1k.jpg
fe633ea606ac22b732d4204a7fa52b03  wood_planks_grey/wood_planks_grey_nor_gl_1k.jpg
```
