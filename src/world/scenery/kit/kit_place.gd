class_name KitPlace
extends RefCounted
## A small place being put together out of modules, in its own frame. What
## looks like chance in it comes from its seed alone: how much of it still
## stands, which of the three stones it is built of, how burnt it is, whether
## it is the mirror image of what the recipe says, and what lies about.

## How much is left: a fifth of all places are whole, half are damaged.
enum State { WHOLE, DAMAGED, RUIN }

const WHOLE_SHARE: float = 0.2
const DAMAGED_SHARE: float = 0.5
const BURNS: Vector2 = Vector2(0.2, 0.7)
## What may lie about any place, and never twice at one.
const LOOSE: Array[StringName] = [
	&"barrel", &"barrel_down", &"barrel_staves", &"crate", &"crate_broken", &"bucket", &"beam",
	&"wheel_down", &"poles_down", &"hurdle_down", &"ladder_down", &"butt",
]
const MOST_LOOSE: int = 2
## How far from the middle they lie, m, and how much room is left round them:
## enough to walk through.
const LOOSE_FROM: float = 2.6
const LOOSE_TO: float = 6.0
const LOOSE_ROOM: float = 1.6
const LOOSE_TRIES: int = 12
## Modules whose two ends differ. In a mirror image they are turned end for
## end; all others keep their front.
const ENDED: Array[StringName] = [
	&"wall_ragged", &"wall_raked", &"field_wall_end", &"jamb", &"derrick_jib", &"trunk_down",
	&"limb_down", &"cart_small", &"cart_small_broken", &"cart_big", &"barrow", &"plough", &"harrow",
	&"roller", &"ash_drift", &"gate", &"gate_down", &"truss_broken", &"beam", &"beam_up",
	&"trough_broken", &"weigh_post", &"torn_box",
]
## The length one piece of a field wall has at most, m.
const FIELD_LENGTH: float = 4.0

var kind: StringName
var state: State
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var burn: float
## A place that sees to its own two sides is never turned into its mirror
## image: its buildings have ends that lean on each other.
var keeps_its_sides: bool = false
## Nobody has lived here for a lifetime: no house of it is whole or shut up,
## and what roofs are left are torn (RecipesHamlet).
var is_old: bool = false

var _pieces: Array[SceneryPiece] = []
var _stone: int
var _is_mirrored: bool
var _later: Array[Callable] = []
var _buildings: int = 0


func _init(of_kind: StringName, from_seed: int) -> void:
	kind = of_kind
	rng.seed = hash([kind, from_seed])
	var luck: float = rng.randf()
	state = State.RUIN
	if luck < WHOLE_SHARE:
		state = State.WHOLE
	elif luck < WHOLE_SHARE + DAMAGED_SHARE:
		state = State.DAMAGED
	_stone = rng.randi() % KitWork.STONE_TINTS.size()
	_is_mirrored = rng.randf() < 0.5
	burn = rng.randf_range(BURNS.x, BURNS.y)


## One of three numbers, by how much is left.
func by_state(whole: float, damaged: float, ruin: float) -> float:
	return [whole, damaged, ruin][state]


func around(value: float, share: float = 0.12) -> float:
	return value * rng.randf_range(1.0 - share, 1.0 + share)


## A module with its foot `high` over the ground, turned about the upright
## and then tipped about its own x and z, degrees. ONE: its usual size.
func put(
	module: StringName, x: float, z: float, yaw_deg: float = 0.0, size: Vector3 = Vector3.ONE,
	high: float = 0.0, tilt_deg: Vector2 = Vector2.ZERO, burnt: float = -1.0
) -> void:
	var turn: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Basis.from_euler(
		Vector3(deg_to_rad(tilt_deg.x), 0.0, deg_to_rad(tilt_deg.y))
	)
	_pieces.append(
		SceneryPiece.make(
			module, Transform3D(turn, Vector3(x, high, z)), size, _variety(),
			burn if burnt < 0.0 else burnt
		)
	)


## A module that is `high` and `thick`, from one point of the ground to
## another.
func line(module: StringName, from: Vector2, to: Vector2, high: float, thick: float) -> void:
	var middle: Vector2 = (from + to) * 0.5
	var way: Vector2 = to - from
	put(module, middle.x, middle.y, rad_to_deg(-way.angle()), Vector3(way.length(), high, thick))


## A dry wall from one point to another, as whole as the place is.
func field_wall(from: Vector2, to: Vector2, high: float = 1.25, thick: float = 0.5) -> void:
	var count: int = maxi(ceili(from.distance_to(to) / FIELD_LENGTH - 0.05), 1)
	var down: float = by_state(0.0, 0.14, 0.32)
	var low: float = by_state(0.08, 0.3, 0.42)
	for index: int in count:
		var a: Vector2 = from.lerp(to, float(index) / count)
		var b: Vector2 = from.lerp(to, float(index + 1) / count)
		var luck: float = rng.randf()
		if luck < down:
			line(&"field_wall_tumbled", a, b, 0.28, 1.3)
		elif luck < down + low:
			line(&"field_wall_low", a, b, minf(high, 0.8), thick)
		else:
			line(&"field_wall", a, b, high, thick)


func snag(x: float, z: float, high: float) -> void:
	var tall: float = around(high, 0.08)
	var thick: float = lerpf(0.3, 0.56, clampf((tall - 6.0) / 7.0, 0.0, 1.0))
	put(
		&"snag", x, z, rng.randf_range(0.0, 360.0), Vector3(thick, tall, thick), 0.0, Vector2.ZERO,
		0.9
	)


func building(spec: BuildingSpec, x: float = 0.0, z: float = 0.0, yaw_deg: float = 0.0) -> void:
	spec.from_seed = rng.randi() % 1000 * KitWork.STONE_TINTS.size() + _stone
	spec.burn = burn
	var frame: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(x, 0.0, z))
	for piece: SceneryPiece in spec.pieces():
		_pieces.append(piece.moved(frame))


## Puts down a whole building, given in its own frame.
func stand(pieces: Array[SceneryPiece], x: float, z: float, yaw_deg: float) -> void:
	var frame: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(x, 0.0, z))
	for piece: SceneryPiece in pieces:
		if piece.building >= 0:
			piece.building += _buildings
		_pieces.append(piece.moved(frame))
	_buildings += 1


## What a large place puts off, so that nobody has to wait for all of it at
## once: each of these is called with this place, in a step of its own, in
## this order. None may hold the place itself: a place that is dropped half
## built would then keep itself in memory for good.
func later(step: Callable) -> void:
	_later.append(step)


## Does the next thing that was put off. Returns whether there was one.
func build_more() -> bool:
	if _later.is_empty():
		return false
	(_later.pop_front() as Callable).call(self)
	return true


## Which of the three stones all of it is of.
func stone() -> int:
	return _stone


## What has been put down so far.
func laid_out() -> Array[SceneryPiece]:
	return _pieces


## All of it, with up to two loose things where there is room for them, none
## of which lies further out than `within`, m; 0 for none at all.
func done(within: float) -> Array[SceneryPiece]:
	if within > 0.0:
		_strew(within)
	if _is_mirrored and not keeps_its_sides:
		for piece: SceneryPiece in _pieces:
			piece.at = _mirrored(piece)
	return _pieces


## The same place seen in a mirror that stands across x. A piece cannot be
## mirrored itself, or its faces would point inward: it is turned as its image
## is.
static func _mirrored(piece: SceneryPiece) -> Transform3D:
	var mirror: Basis = Basis.from_scale(Vector3(-1.0, 1.0, 1.0))
	var turn: Basis = mirror * piece.at.basis * mirror
	if ENDED.has(piece.module):
		turn = turn * Basis(Vector3.UP, PI)
	return Transform3D(turn, mirror * piece.at.origin)


func _strew(within: float) -> void:
	var left: Array[StringName] = LOOSE.duplicate()
	var many: int = rng.randi_range(0, MOST_LOOSE)
	var taken: Array[Rect2] = []
	for piece: SceneryPiece in _pieces if many > 0 else ([] as Array[SceneryPiece]):
		_take(piece, taken)
	for index: int in many:
		var module: StringName = left.pop_at(rng.randi() % left.size())
		var angles: PackedFloat32Array = PackedFloat32Array()
		for attempt: int in LOOSE_TRIES:
			angles.append(rng.randf_range(0.0, 360.0))
		var most: float = within - SceneryKit.radius(
			SceneryPiece.make(module, Transform3D.IDENTITY)
		)
		var out: float = rng.randf_range(LOOSE_FROM, minf(LOOSE_TO, most))
		var yaw: float = rng.randf_range(0.0, 360.0)
		for angle: float in angles:
			var at: Vector2 = Vector2.from_angle(deg_to_rad(angle)) * out
			if _is_free(at, module, taken):
				put(module, at.x, at.y, yaw)
				_take(_pieces[-1], taken)
				break


## Whether `module` has room round it at `at`, with `taken` as _take() tells it.
func _is_free(at: Vector2, module: StringName, taken: Array[Rect2]) -> bool:
	var probe: SceneryPiece = SceneryPiece.make(module, Transform3D.IDENTITY)
	var reach: float = SceneryKit.radius(probe) + LOOSE_ROOM
	for area: Rect2 in taken:
		if at.clamp(area.position, area.end).distance_to(at) < reach:
			return false
	return true


## Adds the ground `piece` is solid over to `taken`, but for what is so high
## that one walks under it.
static func _take(piece: SceneryPiece, taken: Array[Rect2]) -> void:
	for solid: ScenerySolid in SceneryKit.solids(piece):
		var box: AABB = solid.at * AABB(-solid.half, solid.half * 2.0)
		if box.position.y <= KitWork.SOLID_FROM * 4.0:
			taken.append(
				Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
			)


func _variety() -> int:
	return _stone * KitWork.SHAPES + rng.randi() % KitWork.SHAPES
