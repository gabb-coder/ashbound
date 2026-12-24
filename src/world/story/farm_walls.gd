class_name FarmWalls
extends Node3D
## The stone of Cold Acre over its solids: the house's walls, limewashed
## inside, with their quoins, lintels, hearth and chimney; the byre's, broken
## off; the yard's, dry, with a coping; and the gateposts.

const HOUSE: String = "House/Walls"

@export var solids: Node3D
@export var stone: Material
@export var plaster: Material

var _plan: FarmPlan
var _out: FarmMesh = FarmMesh.new(11)
var _in: FarmMesh = FarmMesh.new(12)
var _mason: FarmMasonry = FarmMasonry.new(_out, _in)


func _ready() -> void:
	_plan = FarmPlan.new(solids)
	_build_house()
	_out.place(self, "House", stone)
	_in.place(self, "Rooms", plaster)
	var yard: FarmMesh = FarmMesh.new(13)
	FarmYardWalls.new(_plan, yard).build()
	yard.place(self, "Yard", stone)


func _build_house() -> void:
	for path: String in _plan.names(HOUSE):
		var title: String = path.get_file()
		if title.contains("Gable") or title.begins_with("Hearth") or title == "Chimney":
			continue
		var wall: AABB = _plan.box(path)
		_mason.sides(wall, true)
		_out.ash = 0.8
		if wall.end.y > 2.5 and wall.end.x < FarmMasonry.PARTITION_X:
			continue
		_mason.ragged_top(wall, 0.05 if wall.end.y > 2.5 else 0.12)
	var west: AABB = _plan.around(HOUSE, "WestGable")
	_gable(west.get_center().x, west.position.z, west.end.z, 0.0)
	var east_x: float = _plan.frame("House/Walls/EastGableNorth").origin.x
	_gable(east_x, -11.5, -8.0, 0.35)
	_gable(east_x, -4.5, -8.0, 0.35)
	_corners()
	_openings()
	FarmHearth.new(_plan, _mason).build()
	# What fell of the west wall lies beside where it stood.
	for index: int in 26:
		var out: float = absf(_out.rng.randfn(0.0, 0.7))
		var size: Vector3 = Vector3(
			_out.rng.randf_range(0.16, 0.4), _out.rng.randf_range(0.1, 0.2), _out.rng.randf_range(0.14, 0.28)
		)
		var at: Vector3 = Vector3(7.75 - out, FarmMasonry.GROUND + size.y * 0.3, _out.rng.randf_range(-5.0, -3.6))
		_out.stone(at, size, _out.rng.randf() * TAU, 0.3)


## A gable's half, from the eaves at `from_z` up to `to_z`, as steep as the
## roof that lay on it.
func _gable(middle_x: float, from_z: float, to_z: float, coping: float) -> void:
	var at: Transform3D = _plan.frame("House/Roof/North")
	var half: float = _plan.size("House/Walls/East").x * 0.5
	var eaves: float = _plan.box("House/Walls/East").end.y
	var pitch: float = absf(at.basis.y.z / at.basis.y.y)
	var steps: int = 8
	for side: int in 2:
		var x: float = middle_x + (half if side == 1 else -half)
		var is_room: bool = (side == 1) == (middle_x < 14.0)
		var by: FarmMesh = _in if is_room else _out
		by.ash = 0.0
		# Seen from the west, south is to the right; from the east, north.
		var right: Vector3 = Vector3.BACK if side == 0 else Vector3.FORWARD
		for step: int in steps:
			var z0: float = lerpf(from_z, to_z, float(step) / steps)
			var z1: float = lerpf(from_z, to_z, float(step + 1) / steps)
			if (z1 - z0) * right.z < 0.0:
				var kept: float = z0
				z0 = z1
				z1 = kept
			var tops: Vector2 = Vector2(
				eaves + absf(z0 - from_z) * pitch, eaves + absf(z1 - from_z) * pitch
			)
			_mason.piece_of(by, Vector3(x, 0.0, z0), Vector3(x, 0.0, z1), tops, eaves, right, is_room)
	_gable_edge(middle_x, half, from_z, to_z, eaves, pitch, coping)


## Slabs up the slope of a gable that stands free, and the ragged edge where
## one broke off half way.
func _gable_edge(
	x: float, half: float, from_z: float, to_z: float, eaves: float, pitch: float, coping: float
) -> void:
	var run: float = absf(to_z - from_z)
	var way: float = signf(to_z - from_z)
	_out.ash = 0.8
	if coping > 0.0:
		var lean: Basis = Basis(Vector3.RIGHT, -atan(pitch) * way)
		var count: int = 7
		for index: int in count:
			var along: float = (index + 0.5) / count * run
			var at: Vector3 = Vector3(x, eaves + along * pitch + 0.04, from_z + along * way)
			_out.burn = FarmMasonry.soot_at(at)
			_out.box(at, Vector3(half * 2.0 + 0.1, 0.1, run / count * 1.2), lean, 0.02)
		_out.burn = 0.0
		return
	var y: float = eaves
	while y < eaves + run * pitch:
		var tall: float = _out.rng.randf_range(0.17, 0.28)
		var deep: float = _out.rng.randf_range(0.2, 0.55)
		_out.stone(
			Vector3(x, y + tall * 0.5, to_z + way * (deep * 0.5 - 0.22)),
			Vector3(half * 2.0 + 0.02, tall * 0.98, deep), 0.0, 0.1,
		)
		y += tall


## Long and short stones up the corners of the house, and up the broken edge
## of the west wall.
func _corners() -> void:
	_out.ash = 0.5
	for corner: Vector2 in [Vector2(8, -11.5), Vector2(20, -11.5), Vector2(20, -4.5), Vector2(8, -4.5)]:
		var into: Vector2 = Vector2(14, -8) - corner
		var y: float = FarmMasonry.GROUND - 0.04
		var is_long: bool = false
		var most: float = 1.0 if corner == Vector2(8, -4.5) else 2.56
		while y < most:
			var tall: float = minf(_out.rng.randf_range(0.24, 0.33), most - y + 0.02)
			var long: Vector2 = Vector2(0.62, 0.34) if is_long else Vector2(0.34, 0.62)
			var at: Vector3 = Vector3(
				corner.x + signf(into.x) * (long.x * 0.5 - 0.018), y + tall * 0.5,
				corner.y + signf(into.y) * (long.y * 0.5 - 0.018)
			)
			_out.burn = FarmMasonry.soot_at(at) * 0.6
			_out.tint = Color.WHITE * _out.rng.randf_range(0.82, 1.0)
			_out.box(at, Vector3(long.x, tall - 0.012, long.y), Basis.IDENTITY, 0.007)
			is_long = not is_long
			y += tall
	_out.burn = 0.0
	_out.tint = Color.WHITE
	var broken: AABB = _plan.box("House/Walls/West")
	var height: float = 0.16
	while height < broken.end.y:
		var tall: float = _out.rng.randf_range(0.17, 0.3)
		var deep: float = _out.rng.randf_range(0.2, 0.45)
		_out.stone(
			Vector3(broken.get_center().x, height + tall * 0.5, broken.end.z - deep * 0.5 + _out.rng.randf_range(0.0, 0.07)),
			Vector3(broken.size.x + 0.03, tall * 0.98, deep), 0.0, 0.1,
		)
		height += tall


## Lintels and sills of dressed stone, and the worn step at each door.
func _openings() -> void:
	_out.ash = 0.7
	_out.tint = Color(0.95, 0.93, 0.9)
	var north: float = -11.5
	_out.box(Vector3(9.5, 2.25, north + 0.2), Vector3(1.5, 0.26, 0.44), Basis.IDENTITY, 0.01)
	_out.box(Vector3(12.95, 2.43, north + 0.2), Vector3(1.6, 0.24, 0.44), Basis.IDENTITY, 0.01)
	_out.box(Vector3(12.95, 1.265, north + 0.2), Vector3(1.4, 0.09, 0.54), Basis.IDENTITY, 0.006)
	_out.gloss = 0.35
	_out.box(Vector3(9.5, 0.06, north + 0.22), Vector3(1.02, 0.135, 0.47), Basis.IDENTITY, 0.004)
	var from: float = _plan.box("House/Walls/West").end.z
	var to: float = _plan.box("House/Walls/South").position.z
	_out.box(Vector3(8.2, 0.06, (from + to) * 0.5), Vector3(0.44, 0.135, to - from), Basis.IDENTITY, 0.006)
	_door_stones()
	_out.gloss = 0.0
	_out.tint = Color.WHITE


## A worn stone before each door, half as high as its threshold: over the
## two of them nobody is held up who does not take the door in the middle.
func _door_stones() -> void:
	# Swept by the wind and by feet: they are to be seen as stone.
	_out.ash = 0.3
	for path: String in _plan.names("House/Steps"):
		var stone: AABB = _plan.box(path)
		var middle: Vector3 = stone.get_center()
		var is_wide: bool = stone.size.x > stone.size.z
		var long: float = stone.size.x if is_wide else stone.size.z
		# Two slabs, one a little proud of the other.
		for index: int in 2:
			var share: float = 0.56 if index == 0 else 0.44
			var along: float = (-0.5 + share * 0.5 if index == 0 else 0.5 - share * 0.5) * long
			var size: Vector3 = Vector3(
				long * share - 0.008 if is_wide else stone.size.x - index * 0.03, 0.12,
				stone.size.z - index * 0.03 if is_wide else long * share - 0.008,
			)
			var at: Vector3 = Vector3(
				middle.x + (along if is_wide else 0.0), stone.end.y - 0.06 - index * 0.004,
				middle.z + (0.0 if is_wide else along),
			)
			_out.box(at, size, Basis(Vector3.UP, index * 0.012), 0.01)
