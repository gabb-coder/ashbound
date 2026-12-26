class_name SceneryLine
extends RefCounted
## Something long that crosses the land chunk by chunk: a ropeway, a tramway.
## Worked out as a whole, a little at a time; a pure function of its points,
## its seed and the land, so that each chunk finds its own part of it alone.

## What stands or lies along it, canonical, by the chunk its foot is in.
var pieces: Dictionary[Vector2i, Array] = {}
var ropes: Array[HangingRope] = []
## Ground nothing else is to stand on: discs, x and z, radius.
var taken: PackedVector3Array = PackedVector3Array()
## All of it is in here, x and z: known before any of it is laid.
var area: Rect2
## Whether step() has done all of it (SceneryLines).
var is_whole: bool = false
## What whoever works at it asks: the land, the rules, and chance.
var land: LineLand
var rules: SceneryLineRules
var draw: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(on: LineLand, by: SceneryLineRules, from_seed: int) -> void:
	land = on
	rules = by
	draw.seed = from_seed


## Does one small piece of the work. Returns whether that was the last.
func step() -> bool:
	return true


func finish() -> void:
	while not step():
		pass


## Whether a disc of `radius` m round `at` lies on it.
func touches(at: Vector2, radius: float) -> bool:
	if not area.grow(radius).has_point(at):
		return false
	for disc: Vector3 in taken:
		var reach: float = disc.z + radius
		if at.distance_squared_to(Vector2(disc.x, disc.y)) < reach * reach:
			return true
	return false


func all_pieces() -> Array[SceneryPiece]:
	var all: Array[SceneryPiece] = []
	for some: Array in pieces.values():
		all.append_array(some)
	return all


## Adds a piece. `radius`: how much ground it takes, m; 0 for none.
func put(
	module: StringName, at: Transform3D, size: Vector3 = Vector3.ONE, variety: int = 0,
	burn: float = 0.0, radius: float = 0.0
) -> SceneryPiece:
	var piece: SceneryPiece = SceneryPiece.make(module, at, size, variety, burn)
	pieces.get_or_add(TerrainSettings.chunk_at(at.origin.x, at.origin.z), []).append(piece)
	if radius > 0.0:
		take(Vector2(at.origin.x, at.origin.z), radius)
	return piece


func take(at: Vector2, radius: float) -> void:
	taken.append(Vector3(at.x, at.y, radius))


## A frame whose x points along `way` across the ground, upright.
static func facing(way: Vector2) -> Basis:
	return ScatterStand.upright(Vector3.UP, way)
