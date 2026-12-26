class_name FarBlock
extends FarForm
## A box from far off. The lengths and storeys of a wall become one of them, and
## so does what a slope of a roof is made up of.

## Two are turned the same way if every axis of the one lies along one of the
## other, as a cosine.
const ONE_WAY: float = 0.995

## How it is turned, and its lowest and its highest corner along those axes.
var turn: Basis = Basis.IDENTITY
var low: Vector3 = Vector3.ZERO
var high: Vector3 = Vector3.ZERO


## `on`: how high the ground is there, m.
static func of(solid: ScenerySolid, on: float) -> FarBlock:
	var block: FarBlock = FarBlock.new()
	block.ground = on
	block.turn = solid.at.basis
	var middle: Vector3 = solid.at.origin * solid.at.basis
	block.low = middle - solid.half
	block.high = middle + solid.half
	block._measure()
	return block


func triangles() -> int:
	return KitMesh.TRIANGLES_OF_A_BOX


func cost_of(other: FarForm, settings: FarOutlineSettings) -> float:
	var block: FarBlock = other as FarBlock
	if block == null or not is_like(block, settings):
		return INF
	var here: Basis = turn.inverse() * block.turn
	for axis: int in 3:
		var along: Vector3 = here[axis].abs()
		if along[along.max_axis_index()] < ONE_WAY:
			return INF
	var span: AABB = block._span(here)
	var whole: Vector3 = _sides(high.max(span.end) - low.min(span.position))
	var shared: Vector3 = _sides(
		(high.min(span.end) - low.max(span.position)).max(Vector3.ZERO)
	)
	var added: Vector3 = whole - _sides(high - low) - _sides(span.size) + shared
	# What is added above is seen by nobody who stands on the ground.
	added *= _shows()
	var most: Vector3 = whole * settings.fills + Vector3.ONE * settings.fills_m2
	if added.x > most.x or added.y > most.y or added.z > most.z:
		return INF
	return maxf(added[added.max_axis_index()], 0.0)


func take(other: FarForm) -> void:
	var block: FarBlock = other as FarBlock
	var span: AABB = block._span(turn.inverse() * block.turn)
	take_look_of(block)
	low = low.min(span.position)
	high = high.max(span.end)
	var was: float = covers
	_measure()
	tints *= covers / was


func draw(mesh: KitMesh) -> void:
	_begin(mesh)
	mesh.box(
		turn * ((low + high) * 0.5), high - low, turn, KitMesh.Cut.SHARP, false,
		Rect2() if is_masonry or course > 0.0 else FarLook.SMOOTH
	)
	mesh.gloss = 0.0


## Where it is, and what shows of it over the ground.
func _measure() -> void:
	bounds = Transform3D(turn, Vector3.ZERO) * AABB(low, high - low)
	var sides: Vector3 = _sides(high - low) * _shows()
	covers = FROM_ANY_SIDE * (sides.x + sides.y + sides.z)
	covers = maxf(covers * _over_ground(), LEAST_COVERS)


## How much of the face across each axis is seen by who stands on the ground.
func _shows() -> Vector3:
	return Vector3(
		Vector2(turn.x.x, turn.x.z).length(), Vector2(turn.y.x, turn.y.z).length(),
		Vector2(turn.z.x, turn.z.z).length()
	)


## What it takes up along axes in which its own are `here`.
func _span(here: Basis) -> AABB:
	var half: Vector3 = (high - low) * 0.5
	var out: Vector3 = here.x.abs() * half.x + here.y.abs() * half.y + here.z.abs() * half.z
	return AABB(here * ((low + high) * 0.5) - out, out * 2.0)


## How large it is seen from the side, from above and from the front.
static func _sides(size: Vector3) -> Vector3:
	return Vector3(size.y * size.z, size.x * size.z, size.x * size.y)
