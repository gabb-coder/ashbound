extends Node3D
## SCAFFOLDING for valley_walk.gd, not part of the game: plain boxes where
## the story's places are to stand, so that the way between them can be
## walked and looked at before anything is built. Its place is the canonical
## origin. Every peer puts up the same.

const Way: GDScript = preload("res://tests/manual/valley_way.gd")
const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
const METAL: SurfaceMaterial = preload("res://src/world/surfaces/metal.tres")
const WOOD: SurfaceMaterial = preload("res://src/world/surfaces/wood.tres")
## A Standing Man, m.
const MAN: Vector3 = Vector3(0.45, 1.9, 0.45)
const GREY: Color = Color(0.32, 0.31, 0.3)
const RUST: Color = Color(0.35, 0.2, 0.12)
const PALE: Color = Color(0.55, 0.52, 0.47)


func _ready() -> void:
	add_child(OriginShiftFollower.new())
	global_position = WorldOrigin.to_local(Vector3.ZERO)
	for line: PackedVector2Array in Way.LINES.values():
		for man: Vector2 in line:
			if not ChunkManager.active.terrain.pad.has_point(man):
				_box(man, MAN, 0.0, GREY, METAL)
	for box: Array in Way.BOXES:
		_box(box[0], box[1], box[2], {"stone": GREY, "metal": RUST, "wood": PALE}[box[3]],
			{"stone": STONE, "metal": METAL, "wood": WOOD}[box[3]])


## A box of `size` m that stands on the ground at `at` (canonical x and z).
func _box(at: Vector2, size: Vector3, yaw: float, color: Color, surface: SurfaceMaterial) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	body.set_meta(SurfaceMaterial.META_KEY, surface)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var holder: CollisionShape3D = CollisionShape3D.new()
	holder.shape = shape
	body.add_child(holder)
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	mesh.material = material
	var figure: MeshInstance3D = MeshInstance3D.new()
	figure.mesh = mesh
	body.add_child(figure)
	add_child(body)
	var ground: float = ChunkManager.active.generator.ground_height(at.x, at.y)
	body.position = Vector3(at.x, ground + size.y / 2.0, at.y)
	body.rotation.y = deg_to_rad(yaw)
