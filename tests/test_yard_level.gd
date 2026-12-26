extends GutTest
## The level's own blocks are solid by themselves; the yard only faces them
## with stone. That stone has to lie where they do, stand out from them by no
## more than a hand's breadth, and leave none of them bare.

const LEVEL: PackedScene = preload("res://src/world/sandbox.tscn")
const PLAN: SceneryArrangement = preload("res://src/world/yard/yard_plan.tres")
const LITTER: SceneryArrangement = preload("res://src/world/yard/yard_litter.tres")
## What is only drawn can be walked through, so it is no higher than this, m.
const FLAT_TO: float = 0.3
const GROUND: StringName = &"Ground"
## What faces a block from its foot up. An arch's pier has the stones its
## lintel lies on over that.
const FACINGS: Array[StringName] = [
	&"stone_tower", &"arch_lintel", &"works_wall", &"slab_faced", &"planks_faced", &"plate_faced",
]
const PAD: float = 0.55
const NEAR: float = 0.02
## How far stone may stand out where somebody can touch it, m.
const HAND: float = 0.101

var _level: Node
var _blocks: Array[CSGBox3D] = []


func before_all() -> void:
	_level = LEVEL.instantiate()
	add_child(_level)
	for block: CSGBox3D in _level.find_children("*", "CSGBox3D", true, false):
		if block.name != GROUND:
			_blocks.append(block)


func after_all() -> void:
	_level.free()


func test_every_block_of_the_level_is_faced_where_it_stands() -> void:
	assert_eq(_blocks.size(), 18)
	for block: CSGBox3D in _blocks:
		var facing: SceneryEntry = _facing(block)
		assert_not_null(facing, block.name)
		if facing == null:
			continue
		var frame: Transform3D = facing.frame_on(0.0)
		assert_lt(frame.basis.x.angle_to(block.global_basis.x), NEAR, block.name)
		assert_lt(frame.basis.y.angle_to(block.global_basis.y), NEAR, block.name)
		var over: Vector3 = block.size - facing.size
		assert_almost_eq(Vector2(over.x, over.z), Vector2.ZERO, Vector2.ONE * NEAR)
		assert_between(over.y, -NEAR, PAD + NEAR, block.name)


func test_what_faces_a_block_stands_out_no_further_than_a_hand() -> void:
	for block: CSGBox3D in _blocks:
		var facing: SceneryEntry = _facing(block)
		var piece: SceneryPiece = facing.pieces(0.0)[0]
		assert_eq(SceneryKit.solids(piece).size(), 0, "the block itself is what is solid")
		var room: AABB = AABB(facing.size * Vector3(-0.5, 0.0, -0.5), facing.size).grow(HAND)
		var arrays: Dictionary[StringName, Array] = SceneryKit.arrays(piece)
		for id: StringName in arrays:
			var points: PackedVector3Array = arrays[id][Mesh.ARRAY_VERTEX]
			var out: PackedVector3Array = PackedVector3Array()
			for point: Vector3 in points:
				# What goes into the ground does not stand out.
				if not room.has_point(Vector3(point.x, maxf(point.y, 0.0), point.z)):
					out.append(point)
			assert_eq(out, PackedVector3Array(), "%s of %s" % [id, block.name])


func test_what_lies_about_is_flat_and_nowhere_solid() -> void:
	for piece: SceneryPiece in LITTER.pieces():
		assert_true(SceneryKit.solids(piece).is_empty(), piece.module)
		assert_almost_eq(piece.at.origin.y, 0.0, 0.001, piece.module)
		assert_lte(piece.size.y, FLAT_TO + 0.001, piece.module)


func _facing(block: CSGBox3D) -> SceneryEntry:
	var foot: Vector3 = block.global_position - block.global_basis.y * block.size.y * 0.5
	for resource: Resource in PLAN.entries:
		var entry: SceneryEntry = resource as SceneryEntry
		if FACINGS.has(entry.kind) and entry.frame_on(0.0).origin.distance_to(foot) < NEAR:
			return entry
	return null
