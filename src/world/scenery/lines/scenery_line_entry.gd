class_name SceneryLineEntry
extends Resource
## One ropeway or tramway laid by hand, from point to point. In a
## SceneryLayout the points are canonical; in a SceneryArrangement they are the
## arrangement's own. What becomes of it on the way, its towers, gaps and
## wagons, comes from its seed.
##
## In a layout a viaduct needs a stretch that runs along x or z, for no solid
## may cross the border of a chunk.

enum Kind { ROPEWAY, TRAMWAY }

const USUAL: SceneryLineRules = preload("res://src/world/scenery/lines/default_line_rules.tres")

@export var kind: Kind = Kind.ROPEWAY
## x and z, m. A ropeway has a support at each and towers in between.
@export var points: PackedVector2Array = PackedVector2Array()
@export var from_seed: int = 1
## Its own state, or none for what the world's lines are like.
@export var rules: SceneryLineRules
## Whether a tramway ends for good, with buffers, at its first and last point.
@export var buffers: Vector2i = Vector2i.ZERO


func line(land: LineLand, usual: SceneryLineRules) -> SceneryLine:
	var by: SceneryLineRules = rules if rules != null else usual
	if kind == Kind.TRAMWAY:
		return SceneryTramway.new(land, by, points, from_seed, buffers)
	var seeds: PackedInt32Array = PackedInt32Array()
	for index: int in points.size():
		seeds.append(hash([from_seed, index]))
	return SceneryRopeway.new(land, by, points, from_seed, seeds, true)
