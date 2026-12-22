class_name TubeBuilder
extends RefCounted
## Builds smooth, closed tubes out of rings: the way a monster's body, limbs,
## plates and claws are all made. Each ring is an ellipse across the tube's
## path; its vertices follow one bone or are shared between two, so a tube
## can bend. Lengths are metres.

## How many texture repeats a metre of tube carries. Repeats round the tube
## are whole numbers, so the texture meets itself.
const REPEATS_PER_METRE: float = 1.6
## Corners round a plate.
const PLATE_SIDES: int = 18


## One ellipse of a tube.
class Ring:
	extends RefCounted
	var centre: Vector3
	## Half its width, across the body, and half its depth.
	var half_width: float
	var half_depth: float
	## The bones it follows, and how much of it the second one carries.
	var bone: int
	var other_bone: int
	var other_share: float
	## How far its edges hang below its middle: bends a flat tube over a back.
	var sag: float = 0.0
	## How deep the folds round it are, as a share of its size.
	var pleat: float = 0.0

	func _init(
		at: Vector3, width: float, depth: float, first: int, second: int = -1, share: float = 0.0
	) -> void:
		centre = at
		half_width = width
		half_depth = depth
		bone = first
		other_bone = second if second >= 0 else first
		other_share = share


var _tool: SurfaceTool
var _count: int = 0


func _init() -> void:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


## A ring at `at`, following `bone`, `share` of it carried by `other`.
static func ring(
	at: Vector3, width: float, depth: float, bone: int, other: int = -1, share: float = 0.0
) -> Ring:
	return Ring.new(at, width, depth, bone, other, share)


## Adds a tube through `rings`, `sides` round, capped at both ends. `across`
## is the way its rings' widths lie; `place` puts the tube's own space into
## the mesh's.
func add_tube(
	rings: Array[Ring], sides: int, across: Vector3 = Vector3.RIGHT,
	place: Transform3D = Transform3D.IDENTITY
) -> void:
	var first: int = _count
	var girth: float = 0.0
	for each: Ring in rings:
		girth = maxf(girth, TAU * maxf(each.half_width, each.half_depth))
	var repeats: float = maxf(roundf(girth * REPEATS_PER_METRE), 1.0)
	var along: float = 0.0
	for index: int in rings.size():
		var here: Ring = rings[index]
		var next: Vector3 = rings[mini(index + 1, rings.size() - 1)].centre
		var last: Vector3 = rings[maxi(index - 1, 0)].centre
		if index > 0:
			along += here.centre.distance_to(last)
		var forward: Vector3 = (next - last).normalized()
		var depth: Vector3 = across.cross(forward).normalized()
		for side: int in sides + 1:
			var angle: float = TAU * float(side) / sides
			var out: Vector2 = Vector2(cos(angle), sin(angle))
			if side % 2 == 1:
				out *= 1.0 - here.pleat
			var point: Vector3 = (
				here.centre + across * out.x * here.half_width
				+ depth * (out.y * here.half_depth) + Vector3.DOWN * here.sag * out.x * out.x
			)
			var uv: Vector2 = Vector2(repeats * side / sides, along * REPEATS_PER_METRE)
			_add_vertex(place * point, uv, here)
	for index: int in rings.size() - 1:
		for side: int in sides:
			var a: int = first + index * (sides + 1) + side
			var b: int = a + sides + 1
			_add_face(a, b, a + 1)
			_add_face(a + 1, b, b + 1)
	_add_cap(first, sides, rings[0], place, true)
	_add_cap(first + (rings.size() - 1) * (sides + 1), sides, rings[-1], place, false)


## One plate, `half_width` across and `half_length` along, bent over the
## back and tipped so its hind edge stands `tip` degrees proud.
func add_plate(
	at: Vector3, half_width: float, half_length: float, tip: float, bone: int
) -> void:
	var rings: Array[Ring] = []
	# Along the plate: how wide it is, how thick, and how high it stands.
	for row: Vector3 in [
		Vector3(-1.0, 0.45, 0.006), Vector3(-0.6, 0.85, 0.016), Vector3(0.0, 1.0, 0.026),
		Vector3(0.6, 0.86, 0.032), Vector3(0.92, 0.55, 0.026), Vector3(1.05, 0.2, 0.012),
	]:
		var strip: Ring = ring(
			Vector3(0.0, 0.0, row.x * half_length), row.y * half_width, row.z, bone
		)
		strip.sag = row.y * half_width * 0.62
		rings.append(strip)
	var place: Transform3D = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-tip)), at)
	add_tube(rings, PLATE_SIDES, Vector3.RIGHT, place)


## A ball stretched by `size` (its half extents), for one bone.
func add_ball(bone: int, centre: Vector3, size: Vector3, sides: int) -> void:
	var rings: Array[Ring] = []
	for index: int in range(1, 12):
		var angle: float = PI * index / 12.0
		var at: Vector3 = centre + Vector3(0.0, 0.0, cos(angle) * size.z)
		rings.append(ring(at, sin(angle) * size.x, sin(angle) * size.y, bone))
	add_tube(rings, sides)


## Finishes the tubes added so far as one more surface of `mesh`.
func commit(mesh: ArrayMesh, material: Material) -> void:
	_tool.generate_normals()
	_tool.generate_tangents()
	_tool.set_material(material)
	_tool.commit(mesh)


func _add_vertex(point: Vector3, uv: Vector2, of: Ring) -> void:
	_tool.set_uv(uv)
	_tool.set_bones(PackedInt32Array([of.bone, of.other_bone, 0, 0]))
	_tool.set_weights(PackedFloat32Array([1.0 - of.other_share, of.other_share, 0.0, 0.0]))
	_tool.add_vertex(point)
	_count += 1


## Three vertices counter-clockwise from outside; Godot's front faces are
## clockwise.
func _add_face(a: int, b: int, c: int) -> void:
	_tool.add_index(a)
	_tool.add_index(c)
	_tool.add_index(b)


func _add_cap(rim: int, sides: int, end: Ring, place: Transform3D, front: bool) -> void:
	var middle: int = _count
	_add_vertex(place * end.centre, Vector2(0.5, 0.0), end)
	for side: int in sides:
		if front:
			_add_face(middle, rim + side, rim + side + 1)
		else:
			_add_face(middle, rim + side + 1, rim + side)
