class_name FarmYardWalls
extends RefCounted
## The walls round the yard at Cold Acre, dry stone with a coping, the byre's,
## broken off when its roof went, and the gateposts.

const BYRE: String = "Byre/Walls"
const YARD: String = "Yard/Walls"
## A coping stone is so long, m, and about so many lie at the foot instead.
const COPING: Vector2 = Vector2(0.2, 0.42)
const FALLEN: float = 0.07

var _plan: FarmPlan
var _yard: FarmMesh
var _mason: FarmMasonry


func _init(plan: FarmPlan, yard: FarmMesh) -> void:
	_plan = plan
	_yard = yard
	_mason = FarmMasonry.new(yard)


func build() -> void:
	_build_byre()
	_build_yard()


func _build_byre() -> void:
	for path: String in _plan.names(BYRE):
		var wall: AABB = _plan.box(path)
		_mason.sides(wall, false)
		_yard.ash = 0.9
		_yard.burn = 0.3
		_mason.ragged_top(wall, 0.13)
		_yard.burn = 0.0


## Dry stone, with a coping of stones on edge; some have been pushed off.
func _build_yard() -> void:
	for path: String in _plan.names(YARD):
		var wall: AABB = _plan.box(path)
		var cap: float = 0.2
		var body: AABB = AABB(wall.position, wall.size - Vector3(0.0, cap, 0.0))
		_mason.sides(body, false)
		var along_x: bool = wall.size.x > wall.size.z
		var length: float = maxf(wall.size.x, wall.size.z)
		var done: float = 0.0
		while done < length - 0.1:
			var size: float = _yard.rng.randf_range(COPING.x, COPING.y)
			var along: float = done + size * 0.5
			done += size
			var at: Vector3 = wall.position + (
				Vector3(along, 0.0, wall.size.z * 0.5) if along_x else Vector3(wall.size.x * 0.5, 0.0, along)
			)
			var tall: float = cap * _yard.rng.randf_range(0.85, 1.25)
			at.y = body.end.y + tall * 0.5 - 0.02
			var measure: Vector3 = Vector3(size * 0.94, tall, 0.44) if along_x else Vector3(0.44, tall, size * 0.94)
			_yard.ash = 0.75
			if _yard.rng.randf() < FALLEN:
				# It lies at the foot of the wall, on the outer side.
				at.y = FarmMasonry.GROUND + 0.05
				at += (Vector3.BACK if along_x else Vector3.LEFT) * _yard.rng.randf_range(0.35, 0.7)
				measure = Vector3(measure.x, 0.2, measure.z)
			_yard.stone(at, measure, _yard.rng.randf_range(-0.09, 0.09), 0.16)
	for path: String in _plan.names("Gateposts/Posts"):
		var post: AABB = _plan.box(path)
		_yard.ash = 0.8
		_yard.box(
			post.get_center(), post.size, Basis.from_euler(Vector3(0.02, 0.6, -0.03)), 0.025
		)
