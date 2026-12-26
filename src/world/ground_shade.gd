class_name GroundShade
extends Node3D
## What keeps the sun off the drawn ground: the parts of its tiles that do
## (ShadeJob), square by square of the land, so that each of the shadow maps
## takes only the squares it covers. Finds out which parts those are, a little
## each frame, and does it all again under another sun.

const SHADE: Shader = preload("res://src/world/shaders/terrain_shade.gdshader")
## All tiles smaller than this one lie in its square; those of its size and
## bigger have one each.
const SQUARE: int = 2
## The light that casts the shadows, and how far it may turn before they are
## worked out anew, as a length of the difference.
const SUN_GROUP: StringName = &"sun"
const SAME_SUN: float = 0.002
## Bits a tile's parts take in the number that tells whether it is the same.
const TOLD_BITS: int = 16
## The corners of a wide picture are so many times as far from the eye as they
## are deep in it, and the sun's shadows end by depth.
const CORNERS: float = 2.2

var _part: ArrayMesh = TerrainTile.part_grid()
var _look: ShaderMaterial = ShaderMaterial.new()
var _sheets: Dictionary[Vector3i, GroundSheet] = {}
## What is in each square now: a number for each tile that tells whether it is
## still the same.
var _shown: Dictionary[Vector3i, PackedInt64Array] = {}
var _spare: Array[GroundSheet] = []
## The way to the sun; ZERO without one, and then everything shades.
var _to_sun: Vector3 = Vector3.ZERO
## No shadow is seen further from the eye than this, m.
var _seen_to: float = INF
## Tiles of which it is not known what they shade, and what is being found out
## about the last of them.
var _unknown: Array[TerrainTile] = []
var _job: ShadeJob


func _init() -> void:
	_look.shader = SHADE
	_look.set_shader_parameter(&"parts", ShadeJob.PARTS)
	_look.set_shader_parameter(&"part_quads", ShadeJob.QUADS)


## What it is drawn with, to be told of the ground.
func look() -> ShaderMaterial:
	return _look


## Looks where the sun is. `tiles` are all there are.
func look_at_sun(tiles: Dictionary[Vector3i, TerrainTile]) -> void:
	var sun: Node3D = get_tree().get_first_node_in_group(SUN_GROUP) as Node3D
	var to_sun: Vector3 = sun.global_basis.z.normalized() if sun != null else Vector3.ZERO
	if to_sun.distance_to(_to_sun) < SAME_SUN:
		return
	_to_sun = to_sun
	if sun is DirectionalLight3D:
		_seen_to = (sun as DirectionalLight3D).directional_shadow_max_distance * CORNERS
	_job = null
	_unknown.clear()
	for tile: TerrainTile in tiles.values():
		tile.shading = ShadeJob.ALL
		add(tile)


## Another tile, which may shade with all its parts until more is known.
func add(tile: TerrainTile) -> void:
	if _to_sun != Vector3.ZERO:
		_unknown.append(tile)


func drop(tile: TerrainTile) -> void:
	if not _unknown.is_empty() and _unknown[-1] == tile:
		_job = null
	_unknown.erase(tile)


## Whether it is known of every tile what it shades.
func is_done() -> bool:
	return _unknown.is_empty()


## Goes through `rows` more rows of a tile. Returns whether that was the last
## there was to find out.
func step(rows: int) -> bool:
	var tile: TerrainTile = _unknown[-1]
	if _job == null:
		_job = ShadeJob.new(tile.heights, tile.spacing, _to_sun)
	if _job.step(rows):
		tile.shading = _job.parts
		_job = null
		_unknown.pop_back()
	return _unknown.is_empty()


## Has those of `tiles` that `drawn` names keep the sun off, and no others, as
## far as that is seen from `eye` (canonical x and z).
func show_tiles(
	drawn: Array[Vector3i], tiles: Dictionary[Vector3i, TerrainTile], eye: Vector2
) -> void:
	var squares: Dictionary[Vector3i, Array] = {}
	var lowest: float = INF
	for key: Vector3i in drawn:
		var area: Rect2 = tiles[key].area
		if eye.distance_to(eye.clamp(area.position, area.end)) < _seen_to:
			lowest = minf(lowest, tiles[key].box.position.y)
	for key: Vector3i in drawn:
		if tiles[key].shading != 0 and _is_shade_seen(tiles[key], eye, lowest):
			squares.get_or_add(_square_of(key), []).append(tiles[key])
	for square: Vector3i in _sheets.keys():
		if not squares.has(square):
			_sheets[square].lay(PackedFloat32Array(), AABB())
			_spare.append(_sheets[square])
			_sheets.erase(square)
			_shown.erase(square)
	for square: Vector3i in squares:
		var now: PackedInt64Array = PackedInt64Array()
		for tile: TerrainTile in squares[square]:
			now.append((tile.get_instance_id() << TOLD_BITS) ^ tile.shading)
		if _shown.get(square) == now:
			continue
		_shown[square] = now
		if not _sheets.has(square):
			_sheets[square] = _another()
		_lay(_sheets[square], squares[square])


## The sheets that are in use.
func sheets() -> Array[GroundSheet]:
	return _sheets.values()


## Whether the shadow of `tile` can fall on anything near enough to `eye`, where
## no ground is lower than `lowest`: it is a strip that ends where a ray over
## the tile's highest point comes down there.
func _is_shade_seen(tile: TerrainTile, eye: Vector2, lowest: float) -> bool:
	if _to_sun.y <= 0.0:
		return true
	var flat: Vector2 = Vector2(_to_sun.x, _to_sun.z)
	var fall: Vector2 = flat * maxf(tile.box.end.y - lowest, 0.0) / _to_sun.y
	var middle: Vector2 = tile.area.get_center()
	var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(eye, middle, middle - fall)
	return nearest.distance_to(eye) < _seen_to + tile.area.size.length() * 0.5


func _lay(sheet: GroundSheet, tiles: Array) -> void:
	var floats: PackedFloat32Array = PackedFloat32Array()
	var box: AABB = (tiles[0] as TerrainTile).box
	for tile: TerrainTile in tiles:
		floats.append_array(tile.shading_floats())
		box = box.merge(tile.box)
	sheet.lay(floats, box)


func _another() -> GroundSheet:
	if not _spare.is_empty():
		return _spare.pop_back()
	var sheet: GroundSheet = GroundSheet.new(
		_part, _look, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	)
	add_child(sheet)
	return sheet


static func _square_of(key: Vector3i) -> Vector3i:
	var up: int = maxi(SQUARE - key.z, 0)
	return Vector3i(key.x >> up, key.y >> up, key.z + up)
