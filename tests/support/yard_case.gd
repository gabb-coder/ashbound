class_name YardCase
extends GutTest
## Shared by the tests of the works yard: the real sandbox with everything
## solid that belongs in the yard, and the ground monsters walk there. One of
## each for all the tests of a script.
##
## The solids are those of the yard's own scene; while that has none, those
## worked out from its plan (YardGreybox).

const SANDBOX_SCENE: PackedScene = preload("res://src/world/sandbox.tscn")
const PLAN: SceneryArrangement = preload("res://src/world/yard/yard_plan.tres")
const SETTINGS: NavBakeSettings = preload("res://src/world/default_nav_bake.tres")
const WORKS: NodePath = ^"YardWorks"
## The dens, the vents, and the animals' way in through the arch, canonical.
const DEN_EAST: Vector3 = Vector3(52.0, 0.0, 34.0)
const DEN_NORTH: Vector3 = Vector3(0.0, 0.0, -86.0)
const VENTS: Array[Vector3] = [
	Vector3(6.5, 0.0, -17.0), Vector3(-7.0, 0.0, -20.0), Vector3(15.0, 0.0, -3.0),
	Vector3(-15.0, 0.0, 3.0), Vector3(1.0, 0.0, 11.0), Vector3(-20.0, 0.0, -38.0),
	Vector3(24.0, 0.0, -44.0),
]
## How high up somebody is out of an animal's reach, m (test_byre_walls.gd).
const OUT_OF_REACH: float = 1.3
## Physics frames a bake may take before a test gives up on it.
const FRAME_LIMIT: int = 600

var level: Node3D
var baker: NavBaker
var bake_frames: int = 0


func before_all() -> void:
	WorldOrigin.reset()
	level = SANDBOX_SCENE.instantiate()
	fill(level)
	add_child(level)
	baker = NavBaker.new()
	add_child(baker)
	baker.start(level, SETTINGS.default_bounds)
	while not baker.is_ready() and bake_frames < FRAME_LIMIT:
		await get_tree().physics_frame
		bake_frames += 1


func after_all() -> void:
	baker.free()
	level.free()
	WorldOrigin.reset()


## Gives `sandbox` the yard's solids, unless its own scene has them.
static func fill(sandbox: Node3D) -> void:
	var works: Node3D = sandbox.get_node(WORKS)
	var has_solids: bool = not works.find_children("*", "SceneryPlace", true, false).is_empty()
	if works is SceneryPlace or has_solids:
		return
	for body: StaticBody3D in SceneryBodies.make(YardGreybox.solids(PLAN)):
		works.add_child(body)


## Every solid box of the yard, canonical, as its bodies have it.
func solids() -> Array[ScenerySolid]:
	var all: Array[ScenerySolid] = []
	for node: Node in level.get_node(WORKS).find_children("*", "StaticBody3D", true, false):
		var body: StaticBody3D = node as StaticBody3D
		var surface: SurfaceMaterial = body.get_meta(SurfaceMaterial.META_KEY)
		for holder: int in body.get_shape_owners():
			for index: int in body.shape_owner_get_shape_count(holder):
				var box: BoxShape3D = body.shape_owner_get_shape(holder, index)
				var placed: Transform3D = (
					body.global_transform * body.shape_owner_get_transform(holder)
				)
				placed.origin = WorldOrigin.to_world(placed.origin)
				all.append(ScenerySolid.make(placed, box.size * 0.5, surface))
	return all


## The way from `from` to `to`, m; INF when it does not get there.
func way_length(from: Vector3, to: Vector3, short_of: float = 0.8) -> float:
	var way: PackedVector3Array = baker.find_path(from, to)
	if way.is_empty() or way[0].distance_to(from) > short_of or way[-1].distance_to(to) > short_of:
		return INF
	var length: float = 0.0
	for index: int in range(1, way.size()):
		length += way[index].distance_to(way[index - 1])
	return length


## The corners of `solid` on the ground, seen from above.
static func outline(solid: ScenerySolid) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in 8:
		var corner: Vector3 = solid.at * (solid.half * Vector3(
			1.0 if index & 1 else -1.0, 1.0 if index & 2 else -1.0, 1.0 if index & 4 else -1.0
		))
		points.append(Vector2(corner.x, corner.z))
	return Geometry2D.convex_hull(points)


## The lowest and the highest point of `solid`, m.
static func span(solid: ScenerySolid) -> Vector2:
	var up: Vector3 = Vector3(solid.at.basis.x.y, solid.at.basis.y.y, solid.at.basis.z.y).abs()
	var reach: float = up.dot(solid.half)
	return Vector2(solid.at.origin.y - reach, solid.at.origin.y + reach)
