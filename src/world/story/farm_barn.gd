class_name FarmBarn
extends Node3D
## The two things at Cold Acre that ring: the barn, tin on a wooden frame and
## barred from outside, and the water house (FarmWaterHouse). The sheet on the
## barn's roof that has come loose hangs from LooseSheet.

const SHED: String = "Barn/Tin/Shed"
const GREY: Color = Color(0.72, 0.64, 0.55)
const TARRED: Color = Color(0.3, 0.26, 0.23)
## The barn's doors, on its yard side: middle (x), half width and height, m.
const DOORS: Vector3 = Vector3(-1.4, 1.75, 3.35)
## How far the roof goes out over the walls, m.
const OVER: float = 0.22
## The loose sheet, across its waves and along them, m.
const LOOSE: Vector2 = Vector2(0.9, 2.05)
## Its hinges and straps are drawn no further than this, m.
const IRON_SEEN_TO: float = 86.0

@export var solids: Node3D
@export var tin: Material
@export var timber: Material
@export var iron: Material
## The node the loose sheet hangs from; it is drawn there.
@export var loose: Node3D

var _plan: FarmPlan
var _tin: FarmMesh = FarmMesh.new(41)
var _wood: FarmMesh = FarmMesh.new(42)
var _iron: FarmMesh = FarmMesh.new(43)
var _sheets: FarmSheets = FarmSheets.new(_tin)


func _ready() -> void:
	_plan = FarmPlan.new(solids)
	_tin.ash = 0.6
	_build_shed()
	_build_roof()
	_build_doors()
	FarmWaterHouse.new(_plan, _tin, _wood, _iron).build()
	_tin.place(self, "Tin", tin)
	_wood.place(self, "Frame", timber)
	FarmMesh.end_at(_iron.place(self, "Iron", iron), IRON_SEEN_TO)
	FarmSheets.hang(loose, -0.28, LOOSE, tin)


func _build_shed() -> void:
	var room: AABB = _plan.box(SHED)
	# Two sheets are gone from the walls: boards nailed over from inside.
	_sheets.walls(room, [[Vector2i(13, 1)], [], [Vector2i(4, 0)], []])
	_wood.ash = 0.3
	for post: Vector2 in [
		Vector2(room.position.x, room.position.z), Vector2(room.end.x, room.position.z),
		Vector2(room.position.x, room.end.z), Vector2(room.end.x, room.end.z),
	]:
		_wood.tint = TARRED * _wood.rng.randf_range(0.9, 1.1)
		_wood.board(Vector3(post.x, -0.1, post.y), Vector3(post.x, room.end.y - 0.02, post.y), 0.17, 0.17, Vector3.RIGHT)
	# What shows where a sheet is missing.
	_wood.tint = TARRED * 0.7
	_boards_behind(Vector3(-5.6, 0.0, room.position.z + 0.03), Vector3.LEFT)
	_boards_behind(Vector3(-5.8, 1.95, room.end.z - 0.03), Vector3.RIGHT)
	FarmSheets.darken(_wood, room, ridge_height(_plan) - 0.12)
	# A sill of old sleepers round the foot.
	_wood.tint = TARRED
	var low: Vector3 = room.position - Vector3(0.05, 0.0, 0.05)
	var high: Vector3 = room.end + Vector3(0.05, 0.0, 0.05)
	for z: float in [low.z, high.z]:
		_wood.board(Vector3(low.x, 0.07, z), Vector3(high.x, 0.07, z), 0.2, 0.12, Vector3.UP)
	for x: float in [low.x, high.x]:
		_wood.board(Vector3(x, 0.07, low.z), Vector3(x, 0.07, high.z), 0.2, 0.12, Vector3.UP)


func _boards_behind(corner: Vector3, right: Vector3) -> void:
	for index: int in 8:
		var y: float = corner.y + 0.14 + index * 0.3
		_wood.board(corner + Vector3.UP * (y - corner.y), corner + right * 1.1 + Vector3.UP * (y - corner.y), 0.27, 0.012, Vector3.UP)


func _build_roof() -> void:
	var room: AABB = _plan.box(SHED)
	var ridge_z: float = room.get_center().z
	for path: String in ["Barn/Tin/RoofNorth", "Barn/Tin/RoofSouth"]:
		var at: Transform3D = _plan.frame(path)
		var size: Vector3 = _plan.size(path)
		var down: Vector3 = at.basis.z if at.basis.z.y < 0.0 else -at.basis.z
		var top: Vector3 = at.origin - down * size.z * 0.5 + at.basis.y * size.y * 0.5
		var is_north: bool = down.z < 0.0
		var left_x: float = room.end.x + OVER if is_north else room.position.x - OVER
		var right: Vector3 = (Vector3.LEFT if is_north else Vector3.RIGHT) * (room.size.x + OVER * 2.0)
		# The one that is loose hangs from its own hinge.
		var gaps: Array[Vector2i] = []
		if is_north:
			gaps.append(Vector2i(16, 0))
		_sheets.cover(Vector3(left_x, top.y, top.z), right, down * (size.z + OVER), gaps)
		for x: float in [room.position.x - OVER * 0.6, room.end.x + OVER * 0.6]:
			_wood.tint = TARRED
			var foot: Vector3 = Vector3(x, top.y, top.z) - at.basis.y * 0.1
			_wood.board(foot, foot + down * (size.z + OVER * 0.8), 0.2, 0.035, at.basis.y)
		if is_north:
			# Under the loose one: laths over the dark.
			_wood.tint = GREY * 0.6
			for index: int in 6:
				var from: Vector3 = Vector3(-8.4, top.y, top.z) - at.basis.y * 0.02 + down * (0.2 + index * 0.42)
				_wood.board(from, from + Vector3.LEFT * 0.95, 0.09, 0.03, down)
	_ridge(room, ridge_z)
	var eaves: float = room.end.y
	var peak: float = ridge_height(_plan)
	_sheets.gable(
		Vector3(room.position.x, eaves, room.position.z), Vector3(room.position.x, peak, ridge_z),
		Vector3(room.position.x, eaves, room.end.z),
	)
	_sheets.gable(
		Vector3(room.end.x, eaves, room.end.z), Vector3(room.end.x, peak, ridge_z),
		Vector3(room.end.x, eaves, room.position.z),
	)


## Of the barn, over the floor, m.
static func ridge_height(plan: FarmPlan) -> float:
	var at: Transform3D = plan.frame("Barn/Tin/RoofNorth")
	var size: Vector3 = plan.size("Barn/Tin/RoofNorth")
	return at.origin.y + size.z * 0.5 * absf(at.basis.z.y) + size.y * 0.5 * at.basis.y.y


func _ridge(room: AABB, ridge_z: float) -> void:
	var top: float = ridge_height(_plan) + 0.03
	var x: float = room.position.x - OVER
	while x < room.end.x + OVER - 0.1:
		var to: float = minf(x + 1.8, room.end.x + OVER)
		_tin.tint = Color.WHITE * _tin.rng.randf_range(0.6, 0.9)
		for side: float in [-1.0, 1.0]:
			var crown: Vector3 = Vector3(x, top, ridge_z)
			var end: Vector3 = Vector3(to, top - _tin.rng.randf_range(0.0, 0.015), ridge_z)
			var fall: Vector3 = Vector3(0.0, -0.1, 0.2 * side)
			# Laid with its waves along the ridge: it has none.
			if side > 0.0:
				_tin.quad(crown, end, end + fall, crown + fall)
			else:
				_tin.quad(end, crown, crown + fall, end + fall)
		x = to - 0.06


## Two leaves of boards, shut, a bar through both.
func _build_doors() -> void:
	var z: float = _plan.box(SHED).position.z - 0.06
	_wood.ash = 0.2
	for side: float in [-1.0, 1.0]:
		var from: float = DOORS.x + side * 0.02
		var count: int = 8
		for index: int in count:
			var x: float = from + side * (index + 0.5) * DOORS.y / count
			_wood.tint = GREY * _wood.rng.randf_range(0.72, 1.0)
			var foot: float = 0.05 + absf(_wood.rng.randfn(0.0, 0.03))
			_wood.board(
				Vector3(x, foot, z), Vector3(x, DOORS.z - _wood.rng.randf() * 0.02, z), DOORS.y / count - 0.006, 0.035, Vector3.RIGHT
			)
		_wood.tint = GREY * 0.7
		var far: float = DOORS.x + side * DOORS.y
		for y: float in [0.45, 1.75, 2.95]:
			_wood.board(Vector3(from, y, z - 0.03), Vector3(far, y, z - 0.03), 0.17, 0.035, Vector3.UP)
		_wood.board(Vector3(far - side * 0.1, 0.55, z - 0.028), Vector3(from + side * 0.1, 1.66, z - 0.028), 0.15, 0.03, Vector3.UP)
		_wood.board(Vector3(far - side * 0.1, 1.85, z - 0.028), Vector3(from + side * 0.1, 2.86, z - 0.028), 0.15, 0.03, Vector3.UP)
		_iron.ash = 0.0
		_iron.tint = Color(0.17, 0.1, 0.07)
		for y: float in [0.47, 2.97]:
			_iron.board(Vector3(far + side * 0.08, y, z - 0.052), Vector3(far - side * 0.95, y, z - 0.052), 0.065, 0.008, Vector3.UP)
		_iron.box(Vector3(DOORS.x + side * 0.5, 1.28, z - 0.1), Vector3(0.05, 0.2, 0.13))
	_wood.tint = GREY * 0.9
	_wood.board(Vector3(DOORS.x - 1.25, 1.28, z - 0.11), Vector3(DOORS.x + 1.3, 1.31, z - 0.11), 0.13, 0.075, Vector3.UP)
	_wood.tint = TARRED
	_wood.board(
		Vector3(DOORS.x - DOORS.y - 0.2, DOORS.z + 0.1, z), Vector3(DOORS.x + DOORS.y + 0.2, DOORS.z + 0.1, z), 0.2, 0.09, Vector3.UP
	)
	for side: float in [-1.0, 1.0]:
		var x: float = DOORS.x + side * (DOORS.y + 0.09)
		_wood.board(Vector3(x, -0.05, z), Vector3(x, DOORS.z + 0.02, z), 0.15, 0.08, Vector3.RIGHT)