class_name FarmHouse
extends Node3D
## The timber and the tiles of the house at Cold Acre: floor, partition with
## its five hooks, the roof over the kitchen from inside and from outside,
## torn off and burnt where the bedroom begins, the door that has come off its
## hinge, the window.
##
## What is outside on the roof is on a visual layer of its own: the box of the
## kitchen's ReflectionProbe has no slopes and must leave it alone.

## Visual layer 20: left out by the kitchen's probe.
const OUTSIDE: int = 1 << 19
const FLOOR_Y: float = 0.12
const ROOMS_Z: Vector2 = Vector2(-11.05, -4.95)
const WEST_X: float = 8.45
const EAST_X: float = 19.55
const BOARD: float = 0.185
## The partition's kitchen face, and its opening (z).
const WALL_X: float = 16.0
const OPENING: Vector2 = Vector2(-6.5, -4.95)
const RIDGE_Z: float = -8.0
const EAVES: float = 2.6
const OILED: Color = Color(0.72, 0.6, 0.48)
const DARK: Color = Color(0.5, 0.42, 0.35)
const PAINTED: Color = Color(0.7, 0.66, 0.56)
## Share of its lightness that the rail's paint has kept under the coats.
const WORN: float = 0.62
const PORCELAIN: Color = Color(0.86, 0.85, 0.8)

## The hooks of the five: z and height, m; the last one is a child's.
@export var hooks: Array[Vector2] = [
	Vector2(-8.8, 1.55), Vector2(-8.3, 1.55), Vector2(-7.8, 1.55), Vector2(-7.3, 1.55), Vector2(-6.8, 0.9),
]
@export var solids: Node3D
@export var timber: Material
@export var tile: Material
@export var iron: Material
## Hooks and hinges are drawn no further than this, m.
@export var iron_seen_to: float = 86.0

var _plan: FarmPlan
var _wood: FarmMesh = FarmMesh.new(21)
var _tiles: FarmMesh = FarmMesh.new(22)
var _iron: FarmMesh = FarmMesh.new(23)


func _ready() -> void:
	_plan = FarmPlan.new(solids)
	_lay_floor()
	_build_partition()
	_hang_hooks()
	FarmRoof.new(_plan, _wood, _tiles).build()
	_build_window()
	_build_door()
	_wood.place(self, "Timber", timber)
	_tiles.place(self, "Tiles", tile, OUTSIDE)
	FarmMesh.end_at(_iron.place(self, "Iron", iron), iron_seen_to)


func _lay_floor() -> void:
	# Only their upper sides are ever seen.
	var under: Array[int] = [0, 1, 2, 3, 5]
	var z: float = ROOMS_Z.x
	while z < ROOMS_Z.y - 0.01:
		var wide: float = minf(BOARD, ROOMS_Z.y - z)
		var x: float = WEST_X
		while x < EAST_X - 0.01:
			var to: float = minf(x + _wood.rng.randf_range(2.2, 4.1), EAST_X)
			# The boards of the two rooms meet under the partition.
			if x < WALL_X + 0.05 and to > WALL_X - 0.8:
				to = WALL_X + 0.05
			var middle: float = (x + to) * 0.5
			var is_burnt: bool = middle > WALL_X
			_wood.tint = OILED * _wood.rng.randf_range(0.8, 1.05)
			# Trodden smooth from door to door, dull along the walls.
			_wood.gloss = 0.0 if is_burnt else 0.42 * (1.0 - absf(z - RIDGE_Z) / 4.0)
			_wood.ash = 1.0 if is_burnt else 0.13
			var burns: Vector2 = Vector2(0.34, 0.5) if is_burnt else Vector2.ZERO
			var y: float = FLOOR_Y - 0.0125 + _wood.rng.randf_range(-0.0025, 0.0)
			_wood.board(
				Vector3(x + 0.0015, y, z + wide * 0.5), Vector3(to - 0.0015, y, z + wide * 0.5),
				wide - 0.004, 0.025, Vector3.BACK, burns, under,
			)
			x = to
		z += BOARD
	_wood.gloss = 0.0
	# Dark between the boards.
	_wood.ash = 0.0
	_wood.burn = 1.0
	_wood.box(
		Vector3((WEST_X + EAST_X) * 0.5, FLOOR_Y - 0.03, RIDGE_Z),
		Vector3(EAST_X - WEST_X, 0.01, ROOMS_Z.y - ROOMS_Z.x),
	)
	_wood.burn = 0.0


## Boards on end between posts, from the floor to under the roof.
func _build_partition() -> void:
	var back: float = _plan.box("House/Partition/Boards").end.x
	for side: int in 2:
		var x: float = WALL_X + 0.012 if side == 0 else back - 0.012
		_wood.ash = 0.0
		var z: float = ROOMS_Z.x
		while z < ROOMS_Z.y - 0.01:
			var wide: float = minf(_wood.rng.randf_range(0.17, 0.23), ROOMS_Z.y - z)
			var middle: float = z + wide * 0.5
			var foot: float = 2.12 if middle > OPENING.x else FLOOR_Y
			var top: float = EAVES + (3.5 - absf(middle - RIDGE_Z)) * 0.736 - 0.12
			_wood.tint = Color(0.78, 0.66, 0.53) * _wood.rng.randf_range(0.88, 1.04)
			var burns: Vector2 = Vector2.ZERO if side == 0 else Vector2(0.2, 0.75)
			_wood.board(
				Vector3(x, foot, middle), Vector3(x, maxf(top, foot + 0.1), middle), wide - 0.004,
				0.024, Vector3.BACK, burns, [2, 3],
			)
			z += wide
	_wood.tint = DARK
	var middle_x: float = (WALL_X + back) * 0.5
	var thick: float = back - WALL_X + 0.03
	for post: float in [OPENING.x, OPENING.y - 0.06]:
		_wood.board(Vector3(middle_x, FLOOR_Y, post), Vector3(middle_x, 2.14, post), 0.12, thick, Vector3.BACK)
	_wood.board(
		Vector3(middle_x, 2.13, OPENING.x - 0.12), Vector3(middle_x, 2.13, OPENING.y), 0.13, thick, Vector3.UP
	)
	# The rail the hooks are on, painted, so that they show, and a skirting.
	_iron.ash = 0.12
	_iron.gloss = 0.15
	_iron.tint = PAINTED * WORN
	_iron.board(Vector3(WALL_X - 0.014, 1.6, -9.05), Vector3(WALL_X - 0.014, 1.6, -7.05), 0.15, 0.028, Vector3.UP)
	_iron.board(Vector3(WALL_X - 0.014, 0.95, -6.98), Vector3(WALL_X - 0.014, 0.95, -6.62), 0.15, 0.028, Vector3.UP)
	_wood.tint = DARK
	_wood.gloss = 0.0
	_wood.ash = 0.15
	_wood.board(
		Vector3(WALL_X - 0.01, FLOOR_Y + 0.07, ROOMS_Z.x), Vector3(WALL_X - 0.01, FLOOR_Y + 0.07, OPENING.x),
		0.14, 0.02, Vector3.UP,
	)


## Forged hooks, each two arms on a plate with a porcelain knob at the end:
## in the half dark of the kitchen the knobs are what one sees of them.
func _hang_hooks() -> void:
	for hook: Vector2 in hooks:
		var foot: Vector3 = Vector3(WALL_X - 0.03, hook.y, hook.x)
		_iron.ash = 0.0
		_iron.tint = Color(0.13, 0.12, 0.115)
		_iron.box(foot + Vector3(0.0, 0.05, 0.0), Vector3(0.01, 0.14, 0.04))
		for arm: Array in [
			[Vector3(0.0, 0.02, 0.0), Vector3(-0.06, 0.0, 0.0), Vector3(-0.08, 0.04, 0.0)],
			[Vector3(0.0, 0.09, 0.0), Vector3(-0.085, 0.105, 0.0), Vector3(-0.115, 0.15, 0.0)],
		]:
			_iron.gloss = 0.5
			_iron.tint = Color(0.13, 0.12, 0.115)
			_iron.board(foot + arm[0], foot + arm[1], 0.017, 0.017, Vector3.BACK)
			_iron.board(foot + arm[1], foot + arm[2], 0.016, 0.016, Vector3.BACK)
			_iron.tint = PORCELAIN
			_iron.turned(foot + arm[2] - Vector3.UP * 0.008, [
				Vector2(0.001, 0.05), Vector2(0.015, 0.045), Vector2(0.023, 0.028),
				Vector2(0.02, 0.01), Vector2(0.008, 0.0),
			], 8)
		_iron.gloss = 0.0


## Panes gone; its frame and a cross stand.
func _build_window() -> void:
	var under: AABB = _plan.box("House/Walls/UnderWindow")
	var sill: float = under.end.y
	var head: float = _plan.box("House/Walls/OverWindow").position.y
	var z: float = under.position.z + 0.16
	var left: float = under.position.x
	var right: float = under.end.x
	_wood.tint = Color(0.95, 0.92, 0.86)
	_wood.ash = 0.5
	for x: float in [left + 0.03, (left + right) * 0.5, right - 0.03]:
		_wood.board(Vector3(x, sill, z), Vector3(x, head, z), 0.055 if x != (left + right) * 0.5 else 0.035, 0.05, Vector3.RIGHT)
	for y: float in [sill + 0.035, lerpf(sill, head, 0.55), head - 0.03]:
		_wood.board(Vector3(left, y, z), Vector3(right, y, z), 0.05 if y != lerpf(sill, head, 0.55) else 0.035, 0.05, Vector3.UP)
	# A board for a sill inside, as wide as the wall is deep.
	_wood.gloss = 0.25
	_wood.board(Vector3(left - 0.06, sill + 0.012, z + 0.2), Vector3(right + 0.06, sill + 0.012, z + 0.2), 0.3, 0.026, Vector3.BACK)
	_wood.gloss = 0.0


## Swung in against the west wall and hanging from its lower hinge.
func _build_door() -> void:
	var opening: AABB = _plan.box("House/Walls/OverDoor")
	var hinge: Vector3 = Vector3(opening.position.x + 0.04, FLOOR_Y + 0.02, opening.end.z + 0.02)
	_wood.frame = Transform3D(
		Basis(Vector3.UP, -0.16) * Basis(Vector3.RIGHT, 0.075) * Basis(Vector3.BACK, 0.05), hinge
	)
	_wood.ash = 0.1
	var tall: float = 1.93
	for index: int in 5:
		_wood.tint = Color(0.62, 0.68, 0.62) * _wood.rng.randf_range(0.85, 1.0)
		var z: float = 0.1 + index * 0.19
		_wood.board(Vector3(0.0, 0.0, z), Vector3(0.0, tall, z), 0.184, 0.028, Vector3.BACK)
	_wood.tint = Color(0.52, 0.58, 0.52)
	for y: float in [0.28, 1.0, 1.68]:
		_wood.board(Vector3(0.028, y, 0.02), Vector3(0.028, y, 0.94), 0.12, 0.026, Vector3.UP)
	_wood.board(Vector3(0.027, 0.34, 0.08), Vector3(0.027, 0.95, 0.88), 0.11, 0.024, Vector3.UP)
	_wood.frame = Transform3D.IDENTITY
	_iron.frame = Transform3D(
		Basis(Vector3.UP, -0.16) * Basis(Vector3.RIGHT, 0.075) * Basis(Vector3.BACK, 0.05), hinge
	)
	_iron.tint = Color(0.12, 0.11, 0.105)
	for y: float in [0.28, 1.68]:
		_iron.board(Vector3(-0.018, y, 0.0), Vector3(-0.018, y, 0.6), 0.04, 0.006, Vector3.UP)
	_iron.board(Vector3(0.045, 1.02, 0.8), Vector3(0.045, 1.02, 0.95), 0.05, 0.03, Vector3.UP)
	_iron.frame = Transform3D.IDENTITY
	# Its frame, with the upper hinge torn out of it.
	_wood.tint = Color(0.6, 0.66, 0.6)
	for x: float in [opening.position.x + 0.03, opening.end.x - 0.03]:
		_wood.board(Vector3(x, FLOOR_Y, opening.end.z - 0.1), Vector3(x, 2.12, opening.end.z - 0.1), 0.06, 0.12, Vector3.RIGHT)
	_wood.board(
		Vector3(opening.position.x, 2.09, opening.end.z - 0.1), Vector3(opening.end.x, 2.09, opening.end.z - 0.1), 0.06, 0.12, Vector3.UP
	)
	_iron.box(Vector3(opening.position.x + 0.07, 1.82, opening.end.z - 0.05), Vector3(0.01, 0.045, 0.16), Basis(Vector3.RIGHT, 0.6))
