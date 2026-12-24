class_name FarmPlan
extends RefCounted
## Where Cold Acre's solids are, for whatever is drawn over them: so what is
## seen is where a round stops, also after a wall has been moved. Everything
## in the farm's frame, m.

var _solids: Node3D


func _init(solids: Node3D) -> void:
	_solids = solids


## A solid's own frame (`House/Roof/North`), its middle at (0, 0, 0).
func frame(path: String) -> Transform3D:
	var at: Transform3D = Transform3D.IDENTITY
	var node: Node3D = _solids.get_node(path)
	while node != _solids:
		at = node.transform * at
		node = node.get_parent() as Node3D
	return at


func size(path: String) -> Vector3:
	var shape: Shape3D = (_solids.get_node(path) as CollisionShape3D).shape
	if shape is CylinderShape3D:
		var tank: CylinderShape3D = shape
		return Vector3(tank.radius * 2.0, tank.height, tank.radius * 2.0)
	return (shape as BoxShape3D).size


## The room one that stands straight takes up.
func box(path: String) -> AABB:
	var middle: Vector3 = frame(path).origin
	return AABB(middle - size(path) * 0.5, size(path))


## The room taken up together by all solids of one body whose names begin
## with `prefix` (`House/Walls`, `Hearth`).
func around(body: String, prefix: String) -> AABB:
	var room: AABB = AABB()
	for path: String in names(body):
		if path.get_file().begins_with(prefix):
			room = room.merge(box(path)) if room.has_volume() else box(path)
	return room


## The names of all solids of one body (`Yard/Walls`).
func names(body: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for holder: Node in _solids.get_node(body).get_children():
		found.append("%s/%s" % [body, holder.name])
	return found
