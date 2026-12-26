class_name LineLand
extends RefCounted
## What somebody who lays a ropeway or a tramway asks about the land: how high
## it is, whether something may stand there, and whether that stays inside one
## chunk. Behind it is a whole world (SceneryPlan), or, for a line that is part
## of a level laid out by hand, no more than its ground.

const SOLID: int = SceneryClearing.SOLID
const UPRIGHT: int = SceneryClearing.UPRIGHT

var _height: Callable
var _clearing: SceneryClearing
## What each thing is besides SOLID and UPRIGHT: SEEDED, or nothing for what
## somebody has put there by hand.
var _what: int
## Whether each solid has to lie in a single chunk.
var _in_chunks: bool


## `height` takes x and z and returns how high the ground is, m; an empty one
## means level at 0.
func _init(height: Callable, clearing: SceneryClearing = null, is_seeded: bool = false) -> void:
	_height = height
	_clearing = clearing
	_what = SceneryClearing.SEEDED if is_seeded else 0
	_in_chunks = clearing != null


func height(at: Vector2) -> float:
	return _height.call(at.x, at.y) if _height.is_valid() else 0.0


func foot(at: Vector2) -> Vector3:
	return Vector3(at.x, height(at), at.y)


## How the ground rises towards +x and +z round `at`, metres for each metre.
func rise(at: Vector2, reach: float = 2.0) -> Vector2:
	return Vector2(
		height(at + Vector2(reach, 0.0)) - height(at - Vector2(reach, 0.0)),
		height(at + Vector2(0.0, reach)) - height(at - Vector2(0.0, reach))
	) / (2.0 * reach)


## Whether something that reaches `reach` m to every side and `top` m over the
## ground may stand at `at`. `what`: SOLID and UPRIGHT, or 0.
func allows(at: Vector2, reach: float, top: float, what: int) -> bool:
	return _clearing == null or _clearing.allows(at, reach, height(at), top, what | _what)


## Whether it stays inside its chunk.
func holds(at: Vector2, reach: float) -> bool:
	return not _in_chunks or nearest(at, reach).is_equal_approx(at)


## The nearest point to `at` from which it does.
func nearest(at: Vector2, reach: float) -> Vector2:
	if not _in_chunks:
		return at
	var low: Vector2 = Vector2(TerrainSettings.chunk_at(at.x, at.y) * TerrainSettings.CHUNK_SIZE)
	var rim: Vector2 = Vector2.ONE * reach
	return at.clamp(low + rim, low + Vector2.ONE * TerrainSettings.CHUNK_SIZE - rim)
