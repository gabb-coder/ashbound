class_name FarmFar
extends Node3D
## Cold Acre from afar: walls, roofs, chimney and tank as plain shapes, under
## 400 triangles, seen from where the real ones are no longer drawn.

## A wall is this much thinner here than the real one all round, m: where both
## are there, the real one is seen.
const INSIDE: float = 0.04
const MORTAR: Color = Color(0.86, 0.82, 0.78)

## Where one gives way to the other, m from the eye, and how far before that
## this one is already there, so that nothing is missing for a moment.
@export var from_m: float = 260.0
@export var early_m: float = 20.0
@export var solids: Node3D
@export var stone: Material
@export var tile: Material
@export var tin: Material
## Everything drawn under these is not drawn further away than `from_m`.
@export var near: Array[Node3D]
## Those of them that move: they cast their own shadows, the rest one for all.
@export var loose: Array[Node3D]

var _plan: FarmPlan


func _ready() -> void:
	_plan = FarmPlan.new(solids)
	var walls: FarmMesh = FarmMesh.new(71)
	var tiles: FarmMesh = FarmMesh.new(72)
	var sheets: FarmMesh = FarmMesh.new(73)
	_build_walls(walls)
	_build_house_roof(tiles, walls)
	_build_tin(sheets)
	for part: Array in [[walls, "Walls", stone], [tiles, "Roofs", tile], [sheets, "Tin", tin]]:
		var figure: MeshInstance3D = part[0].place(self, part[1], part[2])
		figure.visibility_range_begin = from_m - early_m
		# Nothing that far away casts a shadow (Sun.directional_shadow_max_distance).
		figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var whole: Array[GeometryInstance3D] = []
	for parent: Node3D in near:
		for figure: Node in parent.find_children("*", "GeometryInstance3D", true, false):
			var drawn: GeometryInstance3D = figure
			if drawn.visibility_range_end <= 0.0 or drawn.visibility_range_end > from_m:
				drawn.visibility_range_end = from_m
				if drawn is MeshInstance3D and not loose.has(parent):
					whole.append(drawn)
	_join_shadows(whole)


## One shadow for all that is drawn as far as `from_m`. What ends sooner, being
## small, takes its own shadow along.
func _join_shadows(figures: Array[GeometryInstance3D]) -> void:
	var farm: Node3D = get_parent_node_3d()
	var mesh: ArrayMesh = JoinedShadow.joined(figures, farm)
	if mesh == null:
		return
	var shadow: JoinedShadow = JoinedShadow.instead_of(figures, mesh)
	shadow.visibility_range_end = from_m
	shadow.transform = transform.affine_inverse()
	add_child(shadow)


func triangle_count() -> int:
	var count: int = 0
	for figure: MeshInstance3D in find_children("*", "MeshInstance3D", false, false):
		if figure is JoinedShadow:
			continue
		count += figure.mesh.surface_get_array_index_len(0) / 3
	return count


func _build_walls(by: FarmMesh) -> void:
	by.tint = MORTAR
	by.ash = 0.7
	var byre: AABB = _plan.box("Byre/Walls/West").merge(_plan.box("Byre/Walls/East"))
	for path: String in _plan.names("Yard/Walls") + _plan.names("Byre/Walls"):
		by.burn = 0.25 if byre.has_point(_plan.box(path).get_center()) else 0.0
		_solid(by, _plan.box(path))
	by.burn = 0.0
	for title: String in ["NorthMiddle", "NorthEast", "South", "East", "West", "Chimney", "NorthByDoor"]:
		by.burn = 0.3 if title == "East" else 0.0
		_solid(by, _plan.box("House/Walls/" + title))
	by.burn = 0.0
	for path: String in _plan.names("Gateposts/Posts"):
		_solid(by, _plan.box(path))


func _solid(by: FarmMesh, room: AABB) -> void:
	var inside: AABB = room.grow(-INSIDE)
	by.box(inside.get_center(), inside.size, Basis.IDENTITY, 0.0, [3])


func _build_house_roof(tiles: FarmMesh, walls: FarmMesh) -> void:
	tiles.ash = 0.6
	tiles.tint = Color(0.8, 0.76, 0.74)
	for path: String in ["House/Roof/North", "House/Roof/South", "Byre/Roof/SlidDown"]:
		var at: Transform3D = _plan.frame(path)
		tiles.box(at.origin, _plan.size(path) - Vector3.ONE * INSIDE, at.basis)
	# The yard's tiles are a dark red patch from the ridge.
	var yard: AABB = _plan.box("Yard/Tiles/Ground")
	tiles.tint = Color(0.62, 0.58, 0.56)
	tiles.quad(
		Vector3(yard.position.x, 0.02, yard.position.z), Vector3(yard.end.x, 0.02, yard.position.z),
		Vector3(yard.end.x, 0.02, yard.end.z), Vector3(yard.position.x, 0.02, yard.end.z),
	)
	var eaves: float = _plan.box("House/Walls/East").end.y
	var top: float = _plan.frame("House/Roof/North").origin.y + 1.38
	for x: float in [8.3, 19.7]:
		var from: Vector3 = Vector3(x, eaves, -11.4)
		var to: Vector3 = Vector3(x, eaves, -4.6 if x > 10.0 else -8.0)
		var peak: Vector3 = Vector3(x, top, -8.0)
		walls.quad(peak, peak, to, from)
		walls.quad(peak, peak, from, to)


func _build_tin(by: FarmMesh) -> void:
	by.ash = 0.6
	by.tint = Color(0.78, 0.7, 0.64)
	_solid(by, _plan.box("Barn/Tin/Shed"))
	_solid(by, _plan.box("WaterHouse/Tin/House"))
	var tank: AABB = _plan.box("WaterHouse/Tin/Tank")
	by.turned(tank.get_center() - Vector3.UP * tank.size.y * 0.5, [
		Vector2(0.01, tank.size.y), Vector2(tank.size.x * 0.48, tank.size.y), Vector2(tank.size.x * 0.48, 0.0),
	], 8)
	for path: String in ["Barn/Tin/RoofNorth", "Barn/Tin/RoofSouth"]:
		var at: Transform3D = _plan.frame(path)
		var size: Vector3 = _plan.size(path)
		var room: Vector3 = Vector3(size.x - INSIDE, 0.1, size.z - INSIDE)
		by.box(at.origin + at.basis.y * (size.y * 0.5 - 0.1), room, at.basis)
	var shed: AABB = _plan.box("Barn/Tin/Shed")
	var peak_y: float = FarmBarn.ridge_height(_plan) - 0.15
	for x: float in [shed.position.x + INSIDE, shed.end.x - INSIDE]:
		var from: Vector3 = Vector3(x, shed.end.y - INSIDE, shed.position.z)
		var to: Vector3 = Vector3(x, shed.end.y - INSIDE, shed.end.z)
		var peak: Vector3 = Vector3(x, peak_y, shed.get_center().z)
		by.quad(peak, peak, to, from)
		by.quad(peak, peak, from, to)
