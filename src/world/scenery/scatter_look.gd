class_name ScatterLook
extends RefCounted
## What one figure of the scatter looks like at each distance (ScatterKit).
## Exactly one of `near`, `mid`, `far` and `afar` is drawn of each that stands: the
## shader decides by how far it is from the eye.

## Foot at the origin, all with the same outline. A null `mid`, `far` or `afar`:
## there is no such level, and the distance before it goes on.
var near: Mesh
var mid: Mesh
var far: Mesh
var afar: Mesh
## What casts its shadow; null for none. It lies a little inside the others.
var proxy: Mesh
## Its material, one of SceneryMaterials.ids().
var material: StringName = &""
## From how far off `mid` takes over from `near`, and `far` from it, and
## `afar` from that, m.
var mid_from: float = 0.0
var far_from: float = 0.0
var afar_from: float = 0.0
## Nothing of it is drawn further off than this, m; it has shrunk away into its
## foot over the last `shrink` of that.
var draw_to: float = 0.0
var shrink: float = 0.0
## It casts a shadow as far off as this, m, and that of `afar`, if it has one,
## from here on.
var shadow_to: float = 0.0
var shadow_afar_from: float = INF
