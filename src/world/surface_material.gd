class_name SurfaceMaterial
extends Resource
## What a surface is made of, for anything that strikes it: the debris it
## throws, the mark it keeps, the sound it makes and how much of the blow it
## passes on.
##
## Tag a collider by setting its `surface` metadata to one of these; the tag
## also covers everything below that node. A Hitbox carries its own, and
## ground answers for itself by how steep it is (SURFACE_METHOD).

const META_KEY: StringName = &"surface"
## A collider with a property of this name (a Hitbox) carries its own.
const OWN_PROPERTY: StringName = &"surface"
## A collider made of more than one thing (TerrainChunk) has a method of this
## name: it takes the normal where it was struck and returns the surface.
const SURFACE_METHOD: StringName = &"surface_at"

## Colliders already reported as untagged, so each is reported once.
static var _reported: Dictionary[int, bool] = {}

## Stable name: flesh, armor, dirt, stone, metal, wood.
@export var id: StringName = &""

@export_group("Struck by a round")
## Burst of debris, dust or sparks thrown out from the surface.
@export var impact_scene: PackedScene
## Mark left on the surface. None for surfaces that do not keep one.
@export var decal_texture: Texture2D
## Width of the mark, m.
@export var decal_size: float = 0.1
## How long the mark stays, s.
@export var decal_seconds: float = 30.0
## The sound of the impact.
@export var impact_sound: SoundSet
## Share of the round's momentum passed on to what it hit (0 to 1). The rest
## goes into breaking the surface or leaves with the fragments.
@export_range(0.0, 1.0) var impulse_share: float = 0.5

@export_group("Walked on")
## The sound of a footfall on it. None for a surface nobody can stand on.
@export var footstep_sound: SoundSet


## The surface of `collider` where it faces `normal` (a unit vector): what a
## ray or a round met there.
static func at(collider: Object, normal: Vector3) -> SurfaceMaterial:
	if collider != null and collider.has_method(SURFACE_METHOD):
		return collider.call(SURFACE_METHOD, normal) as SurfaceMaterial
	return of(collider)


## The surface of `collider`: its own if it carries one, otherwise the
## nearest tag on it or above it. An untagged collider is reported and
## has no surface; it is never given a stand-in.
static func of(collider: Object) -> SurfaceMaterial:
	if collider == null:
		return null
	var own: SurfaceMaterial = collider.get(OWN_PROPERTY) as SurfaceMaterial
	if own != null:
		return own
	var node: Node = collider as Node
	while node != null:
		if node.has_meta(META_KEY) and node.get_meta(META_KEY) is SurfaceMaterial:
			return node.get_meta(META_KEY)
		node = node.get_parent()
	_report_untagged(collider)
	return null


static func _report_untagged(collider: Object) -> void:
	if collider == null or _reported.has(collider.get_instance_id()):
		return
	_reported[collider.get_instance_id()] = true
	var named: String = String((collider as Node).get_path()) if collider is Node else str(collider)
	push_warning("No surface material on %s: nothing shows or sounds on it" % named)
