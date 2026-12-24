class_name TestFarm
extends Node3D
## A farm in plain boxes for the tests of a place away from the arena, set
## out as Cold Acre is planned: a house, a byre, a walled yard with a gate, a
## shut tin barn and a water tank. Its (0, 0, 0) is the middle, at the
## ground; everything goes well into it, for the ground is not quite level.

## Where it stands in the world of seed 77, canonical: ground that rises
## and falls 3.5 m in the 80 m round it, 800 m from the arena.
const SEED: int = 77
const AT: Vector2 = Vector2(-780.0, -160.0)
const HALF: int = 80
const DEPTH: float = 4.0
const TIN: SurfaceMaterial = preload("res://src/world/surfaces/metal.tres")
const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
## Name, middle (x, z), size (x, z), height, surface.
const SOLIDS: Array[Array] = [
	["House", Vector2(14, -8), Vector2(12, 7), 2.6, STONE],
	["Byre", Vector2(-4, -17), Vector2(20, 5), 1.8, STONE],
	["Barn", Vector2(-20, 20), Vector2(14, 9), 4.2, TIN],
	["Tank", Vector2(2, -33), Vector2(1.6, 1.6), 5.0, TIN],
	["WestWall", Vector2(-18.2, -6), Vector2(0.4, 16), 1.1, STONE],
	["SouthWallWest", Vector2(-12, 2.2), Vector2(12, 0.4), 1.1, STONE],
	["SouthWallEast", Vector2(2.5, 2.2), Vector2(9, 0.4), 1.1, STONE],
]
const BARN: Vector2 = Vector2(-20, 20)
const YARD: Vector2 = Vector2(-5.5, -6)


func _init() -> void:
	for solid: Array in SOLIDS:
		var body: StaticBody3D = StaticBody3D.new()
		body.name = solid[0]
		body.collision_layer = PhysicsLayers.WORLD
		body.collision_mask = 0
		body.set_meta(&"surface", solid[4])
		var box: BoxShape3D = BoxShape3D.new()
		var across: Vector2 = solid[2]
		box.size = Vector3(across.x, float(solid[3]) + DEPTH, across.y)
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = box
		body.add_child(shape)
		var middle: Vector2 = solid[1]
		body.position = Vector3(middle.x, (float(solid[3]) - DEPTH) * 0.5, middle.y)
		add_child(body)


## Its middle, on the ground, canonical.
static func middle() -> Vector3:
	return Vector3(AT.x, GroundFixtures.ground(SEED).ground_height(AT.x, AT.y), AT.y)


## The point of the ground at `offset` (x, z) from its middle, canonical.
static func ground_at(offset: Vector2) -> Vector3:
	var at: Vector2 = AT + offset
	return Vector3(at.x, GroundFixtures.ground(SEED).ground_height(at.x, at.y), at.y)
