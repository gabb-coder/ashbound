class_name GroundDrawing
extends Node3D
## The TerrainView's tiles as they are drawn: all that the camera may see in
## one draw, but for those with worn ways, whose look is their own and which
## are drawn one by one. Casts no shadows: that is GroundShade's part.

const NONE: GeometryInstance3D.ShadowCastingSetting = (
	GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
)

var _grid: ArrayMesh = TerrainTile.grid()
var _look: ShaderMaterial
var _worn: WornGround
var _in_view: GroundInView = GroundInView.new()
var _sheet: GroundSheet = GroundSheet.new(_grid, null, NONE)
var _worn_sheets: Dictionary[Vector3i, GroundSheet] = {}
## Sheets out of the tree, for tiles with worn ways to come.
var _spare: Array[GroundSheet] = []
## Whether it drew what lies all round when it was last gathered.
var _was_all: bool = false


func _init() -> void:
	add_child(_sheet)


func _ready() -> void:
	# By then the camera is where it will be drawn from.
	RenderingServer.frame_pre_draw.connect(follow_camera)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_free_spare()


## Another world, which looks like `look` and is worn as `worn` says. All tiles
## of the old one have to be dropped.
func start_over(look: ShaderMaterial, worn: WornGround) -> void:
	_look = look
	_worn = worn
	_sheet.material_override = look
	_free_spare()


func add(key: Vector3i, tile: TerrainTile) -> void:
	if _worn.touching(tile.area).pieces.is_empty():
		return
	var sheet: GroundSheet = (
		GroundSheet.new(_grid, _look.duplicate(), NONE) if _spare.is_empty() else _spare.pop_back()
	)
	_worn.show_on(sheet.material_override, tile.area)
	_worn_sheets[key] = sheet
	add_child(sheet)


func drop(key: Vector3i) -> void:
	if not _worn_sheets.has(key):
		return
	var sheet: GroundSheet = _worn_sheets[key]
	_worn_sheets.erase(key)
	sheet.lay(PackedFloat32Array(), AABB())
	remove_child(sheet)
	_spare.append(sheet)


## Draws those of `tiles` that `drawn` names, for an eye not further than
## `stray` m from `eye` (canonical x and z).
func show_tiles(
	drawn: Array[Vector3i], tiles: Dictionary[Vector3i, TerrainTile], eye: Vector2, stray: float
) -> void:
	var plain: Array[TerrainTile] = []
	var is_shown: Dictionary[Vector3i, bool] = {}
	for key: Vector3i in drawn:
		is_shown[key] = true
		if not _worn_sheets.has(key):
			plain.append(tiles[key])
	for key: Vector3i in _worn_sheets:
		var sheet: GroundSheet = _worn_sheets[key]
		if is_shown.has(key) != sheet.visible:
			var floats: PackedFloat32Array = PackedFloat32Array()
			sheet.lay(tiles[key].floats if is_shown.has(key) else floats, tiles[key].box)
	_in_view.look_from(plain, eye, stray)


## Gathers the tiles that the camera sees now, if they are not the ones it has.
## All round while the player cannot see the world: a reflection probe may
## look then, and it looks everywhere.
func follow_camera() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null:
		return
	var is_all: bool = ChunkManager.active != null and ChunkManager.active.is_covered
	if is_all == _was_all and not _in_view.is_out_of_date(camera):
		return
	_was_all = is_all
	var floats: PackedFloat32Array = PackedFloat32Array()
	var box: AABB = AABB()
	for tile: TerrainTile in _in_view.tiles_for(camera, is_all):
		box = tile.box if floats.is_empty() else box.merge(tile.box)
		floats.append_array(tile.floats)
	_sheet.lay(floats, box)


## The sheet of all plain tiles, and those of single worn ones that are drawn.
func sheets() -> Array[GroundSheet]:
	var found: Array[GroundSheet] = [_sheet]
	for sheet: GroundSheet in _worn_sheets.values():
		if sheet.visible:
			found.append(sheet)
	return found


## What tile `key` is drawn with.
func look_of(key: Vector3i) -> ShaderMaterial:
	return _worn_sheets[key].material_override if _worn_sheets.has(key) else _look


func _free_spare() -> void:
	for sheet: GroundSheet in _spare:
		sheet.free()
	_spare.clear()
