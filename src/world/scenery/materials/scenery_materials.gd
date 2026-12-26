class_name SceneryMaterials
extends RefCounted
## What scenery is drawn with, by name. The only place that lists them. Each
## is one photographed set under scenery_surface.gdshader; cut stone (the great
## stones of the works yard, and what a mason dressed for any other wall), the
## plants that cover the ground and what is far off have shaders of their own.

const MASONRY: StringName = &"masonry"
const TIMBER: StringName = &"timber"
const IRON: StringName = &"iron"
const BARK: StringName = &"bark"
const ROCK: StringName = &"rock"
## The same rock where it has lain about in small pieces: rubbed pale and full
## of dust. As dark as a cliff, a stone on this ground looks like a lump of coal.
const LOOSE_STONE: StringName = &"loose_stone"
const CLOTH: StringName = &"cloth"
const ASHLAR: StringName = &"ashlar"
const DRESSED: StringName = &"dressed"
const SLATES: StringName = &"slates"
const PLANTS: StringName = &"plants"
## A few plain boxes for anything, from far off (FarLook).
const FAR: StringName = &"far"
const IDS: Array[StringName] = [
	MASONRY, TIMBER, IRON, BARK, ROCK, LOOSE_STONE, CLOTH, ASHLAR, DRESSED, SLATES, PLANTS,
	FAR,
]
const PATH: String = "res://src/world/scenery/materials/%s.tres"

## Kept once they are loaded: with nothing of a material in sight nobody else
## would hold it, and it would be read from the disk, photos and all, for the
## next place on the way.
static var _loaded: Dictionary[StringName, ShaderMaterial] = {}


static func ids() -> Array[StringName]:
	return IDS


## The one shared by everything made of `id`. Whoever needs other uniforms (a
## ring's distances) duplicates it.
static func of(id: StringName) -> ShaderMaterial:
	if not _loaded.has(id):
		_loaded[id] = load(PATH % id) as ShaderMaterial
	return _loaded[id]
