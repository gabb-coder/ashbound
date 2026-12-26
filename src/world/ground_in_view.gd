class_name GroundInView
extends RefCounted
## Which tiles of ground lie where the camera looks. They are all one draw,
## and the engine would leave out all of it or nothing. Goes by the points of
## the compass alone: what is hidden above or under the picture is little.
##
## Told where the eye is only once in a while (look_from), and asked in every
## frame whether what it said last still does (is_out_of_date).

## The list is good until the camera has turned this far, radians: it is made
## for so much more to either side.
const MARGIN: float = deg_to_rad(4.0)

var _tiles: Array[TerrainTile] = []
## Where the eye is taken to be, and how far from there the lists hold, m.
var _eye: Vector2 = Vector2.INF
var _stray: float = 0.0
## The way to the middle of each as an angle in the plane, and how far it
## reaches to either side of that, seen from anywhere the eye may be. TAU for
## one that it may stand in.
var _middle: PackedFloat32Array = PackedFloat32Array()
var _half: PackedFloat32Array = PackedFloat32Array()
## Where the last list was made for, and how far to either side.
var _made_for: float = 0.0
var _made_half: float = -1.0
var _was_asked_for_all: bool = false


## From now on it is about `tiles`, and an eye not further than `stray` m from
## `eye`, canonical x and z. The nearest come first: what they hide need not be
## painted.
func look_from(tiles: Array[TerrainTile], eye: Vector2, stray: float) -> void:
	var away: Dictionary[TerrainTile, float] = {}
	for tile: TerrainTile in tiles:
		away[tile] = eye.distance_squared_to(eye.clamp(tile.area.position, tile.area.end))
	_eye = eye
	_stray = stray
	_tiles = tiles.duplicate()
	_tiles.sort_custom(func(a: TerrainTile, b: TerrainTile) -> bool: return away[a] < away[b])
	_middle.resize(_tiles.size())
	_half.resize(_tiles.size())
	for index: int in _tiles.size():
		var area: Rect2 = _tiles[index].area.grow(stray)
		_middle[index] = (area.get_center() - eye).angle()
		_half[index] = TAU if area.has_point(eye) else _reach(area, eye, _middle[index])
	_made_half = -1.0


## Whether `camera` sees what the last list left out.
func is_out_of_date(camera: Camera3D) -> bool:
	var has_all: bool = _made_half == INF
	if has_all and _was_asked_for_all:
		return false
	if _has_strayed(camera):
		return not has_all
	var seen: Vector2 = compass_of(camera)
	if has_all:
		return seen.y + MARGIN < PI
	return absf(angle_difference(seen.x, _made_for)) + seen.y > _made_half


## The tiles that `camera` may see, or all there are.
func tiles_for(camera: Camera3D, is_all: bool) -> Array[TerrainTile]:
	var seen: Vector2 = compass_of(camera)
	_was_asked_for_all = is_all
	_made_for = seen.x
	_made_half = seen.y + MARGIN
	if is_all or _made_half >= PI or _has_strayed(camera):
		_made_half = INF
		return _tiles
	var found: Array[TerrainTile] = []
	for index: int in _tiles.size():
		if absf(angle_difference(_middle[index], _made_for)) < _half[index] + _made_half:
			found.append(_tiles[index])
	return found


## Whether `camera` is where nobody told of yet, put there a moment ago.
func _has_strayed(camera: Camera3D) -> bool:
	var at: Vector3 = WorldOrigin.to_world(camera.global_position)
	return _eye.distance_to(Vector2(at.x, at.z)) > _stray


## Where `camera` looks as an angle in the plane, and how far to either side it
## sees: PI, all round, if it sees straight up or down.
static func compass_of(camera: Camera3D) -> Vector2:
	var basis: Basis = camera.global_basis.orthonormalized()
	var size: Vector2 = camera.get_viewport().get_visible_rect().size
	var half: Vector2 = Vector2.ONE * tan(deg_to_rad(camera.fov) * 0.5)
	if camera.keep_aspect == Camera3D.KEEP_HEIGHT:
		half.x *= size.x / size.y
	else:
		half.y *= size.y / size.x
	var ahead: float = Vector2(-basis.z.x, -basis.z.z).angle()
	# Up, as the camera has it. Down is the same with all signs turned.
	var up: Vector3 = basis.inverse() * Vector3.UP
	if absf(up.x) <= half.x * absf(up.z) and absf(up.y) <= half.y * absf(up.z):
		return Vector2(ahead, PI)
	var most: float = 0.0
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var way: Vector3 = basis * Vector3(corner.x * half.x, corner.y * half.y, -1.0)
		most = maxf(most, absf(angle_difference(ahead, Vector2(way.x, way.z).angle())))
	return Vector2(ahead, most)


## How far the corners of `area` lie to either side of `middle`.
static func _reach(area: Rect2, eye: Vector2, middle: float) -> float:
	var most: float = 0.0
	for corner: Vector2 in [
		area.position, area.end, Vector2(area.end.x, area.position.y),
		Vector2(area.position.x, area.end.y),
	]:
		most = maxf(most, absf(angle_difference(middle, (corner - eye).angle())))
	return most
