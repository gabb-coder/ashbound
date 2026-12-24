class_name FarmHearth
extends RefCounted
## The hearth in Cold Acre's kitchen and the chimney behind it.

var _plan: FarmPlan
var _mason: FarmMasonry
var _out: FarmMesh


func _init(plan: FarmPlan, mason: FarmMasonry) -> void:
	_plan = plan
	_mason = mason
	_out = mason.out


## The hearth stands out from the south wall of the kitchen, under a beam;
## its chimney climbs the wall outside.
func build() -> void:
	var breast: AABB = _plan.around("House/Walls", "Hearth")
	var front: float = breast.position.z
	var left: float = breast.end.x
	var right: float = breast.position.x
	var jamb: float = 0.34
	var top: float = 1.12
	# Seen from the room, east is to the left.
	_mason.face(_mason.room, Vector3(left, breast.end.y, front), Vector3(right, breast.end.y, front), top + 0.16, true)
	_mason.face(_mason.room, Vector3(left, breast.end.y, breast.end.z), Vector3(left, breast.end.y, front), 0.1, true)
	_mason.face(_mason.room, Vector3(right, breast.end.y, front), Vector3(right, breast.end.y, breast.end.z), 0.1, true)
	_out.ash = 0.0
	_out.tint = Color(0.8, 0.76, 0.72)
	for side: float in [left - jamb * 0.5, right + jamb * 0.5]:
		var y: float = 0.12
		while y < top:
			_out.box(
				Vector3(side, y + 0.125, front + 0.19), Vector3(jamb + 0.02, 0.24, 0.42), Basis.IDENTITY, 0.008
			)
			y += 0.25
	# The back and sides of the fire's place are black.
	_out.burn = 0.95
	var deep: float = breast.end.z + 0.02
	_out.quad(Vector3(left, top + 0.2, deep), Vector3(right, top + 0.2, deep), Vector3(right, 0.1, deep), Vector3(left, 0.1, deep))
	_out.burn = 0.55
	_out.box(Vector3(12.3, 0.135, front + 0.1), Vector3(1.9, 0.05, 0.75), Basis.IDENTITY, 0.004)
	_out.burn = 0.0
	_out.tint = Color.WHITE
	var stack: AABB = _plan.box("House/Walls/Chimney")
	_mason.sides(stack, false)
	_out.ash = 0.9
	var crown: Vector3 = Vector3(12.3, stack.end.y, stack.get_center().z)
	_out.burn = 0.25
	_out.box(crown + Vector3.UP * 0.03, Vector3(1.28, 0.12, 0.68), Basis.IDENTITY, 0.012)
	_out.burn = 0.5
	for side: float in [-0.27, 0.27]:
		_out.turned(crown + Vector3(side, 0.09, 0.0), [
			Vector2(0.06, 0.02), Vector2(0.11, 0.38), Vector2(0.15, 0.38), Vector2(0.13, 0.3), Vector2(0.16, 0.0),
		], 9)
	_out.burn = 0.0
