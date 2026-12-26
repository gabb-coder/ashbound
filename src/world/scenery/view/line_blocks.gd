class_name LineBlocks
extends RefCounted
## What is drawn from afar of the pieces ropeways and tramways are made of:
## plain blocks, and the round half arches, without which a viaduct is a
## fence. By the hundred each is a single draw.

## Out to where a post is as thin as a pixel, and beyond: there a tower is only
## its largest beams, drawn stouter than they are.
const NEARER: StringName = &"line_nearer"
const FURTHER: StringName = &"line_further"
const ARCH: StringName = &"line_arch"
const FIGURES: Array[StringName] = [NEARER, FURTHER, ARCH]
const LARGEST: AABB = AABB(Vector3(-6.0, -2.0, -6.0), Vector3(12.0, 20.0, 12.0))
## So many blocks of a piece, those that show most, nearer and further off.
const MOST: Vector2i = Vector2i(12, 7)
## No block is thinner from far off, m.
const STOUT: float = 0.5
## None that covers less of the sky than this is worth its triangles, m2.
const LEAST: Vector2 = Vector2(0.1, 0.3)
const ARCH_PARTS: int = 5
const INSET: float = 0.04
## Lower than this nothing is seen from far off, m.
const LOW: float = 0.4
const BAND: float = 0.5


## Adds the instances for `piece`, canonical, to the lists of the figures.
static func add(piece: SceneryPiece, lists: Dictionary[StringName, PackedFloat32Array]) -> void:
	if KitLinesViaduct.ARCHES.has(piece.module):
		_add_arched(piece, lists)
		return
	var plains: Array[ScenerySolid] = SceneryKit.plains(piece)
	var whole: float = ScenerySolid.height_of(plains, piece.at.origin.y)
	for index: int in mini(plains.size(), MOST.x):
		var solid: ScenerySolid = plains[index]
		var shown: float = SceneryKit.shows(solid)
		var tint: Color = SceneryKit.far_tint(piece, solid.surface)
		if shown >= LEAST.x:
			lists[NEARER].append_array(_block(
				solid.at, solid.half - Vector3.ONE * INSET, whole, tint
			))
		if index < MOST.y and shown >= LEAST.y and solid.half.y > LOW * 0.5:
			var half: Vector3 = solid.half.maxf(STOUT * 0.5)
			lists[FURTHER].append_array(_block(solid.at, half, whole, tint))


## A pier, its half arches and the band of the deck over them.
static func _add_arched(
	piece: SceneryPiece, lists: Dictionary[StringName, PackedFloat32Array]
) -> void:
	var tint: Color = SceneryKit.far_tint(piece, KitWork.STONE)
	var high: float = piece.size.y
	var arches: Vector2i = KitLinesViaduct.ARCHES[piece.module]
	var from: float = -KitLinesViaduct.PIER
	if piece.module == &"viaduct_abutment":
		from = -KitLinesViaduct.BAY * 0.5
	var low: float = -KitWork.FOUNDATION
	var pier: Vector3 = Vector3(KitLinesViaduct.PIER - from, high - low, piece.size.z)
	var ends: Vector2 = Vector2(from, KitLinesViaduct.PIER)
	if arches.x == 1:
		ends.x = -KitLinesViaduct.BAY * 0.5
	if arches.y == 1:
		ends.y = KitLinesViaduct.BAY * 0.5
	var band: Vector3 = Vector3(ends.y - ends.x, BAND, piece.size.z)
	var frames: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(
			(from + KitLinesViaduct.PIER) * 0.5, (high + low) * 0.5, 0.0
		)),
		Transform3D(Basis.IDENTITY, Vector3((ends.x + ends.y) * 0.5, high + BAND * 0.5 - INSET, 0.0)),
	]
	var halves: Array[Vector3] = [pier * 0.5, band * 0.5]
	var whole: float = pier.y + BAND
	for index: int in frames.size():
		var one: PackedFloat32Array = _block(
			piece.at * frames[index], halves[index] - Vector3.ONE * INSET, whole, tint
		)
		lists[NEARER].append_array(one)
		lists[FURTHER].append_array(one)
	for side: int in 2:
		if arches[side] == 0:
			continue
		# The mesh is of the half towards +x: the other is it turned round.
		var turn: Basis = Basis.IDENTITY if side == 1 else Basis(Vector3.UP, PI)
		lists[ARCH].append_array(_instance(
			piece.at * Transform3D(turn, Vector3.UP * (high - KitLinesViaduct.SPRING)), whole, tint
		))


static func empty() -> Dictionary[StringName, PackedFloat32Array]:
	return {
		NEARER: PackedFloat32Array(), FURTHER: PackedFloat32Array(), ARCH: PackedFloat32Array(),
	}


## A block of 1 m each way round its middle.
static func block_mesh() -> ArrayMesh:
	var by: KitMesh = KitMesh.new(0)
	by.ash = 0.6
	by.box(Vector3.ZERO, Vector3.ONE, Basis.IDENTITY, KitMesh.Cut.SHARP, false, FarLook.SMOOTH)
	return _commit(by)


## Half an arch from where it springs up to the deck, both faces and what is
## seen from below.
static func arch_mesh() -> ArrayMesh:
	var by: KitMesh = KitMesh.new(0)
	by.ash = 0.3
	var top: float = KitLinesViaduct.SPRING - INSET
	var z: float = KitLinesViaduct.WIDE * 0.5 - INSET
	for part: int in ARCH_PARTS:
		var a: Vector2 = KitLinesViaduct.under(PI * 0.5 * part / ARCH_PARTS, KitLinesViaduct.SPRING)
		var b: Vector2 = KitLinesViaduct.under(
			PI * 0.5 * (part + 1) / ARCH_PARTS, KitLinesViaduct.SPRING
		)
		a.y += INSET
		b.y += INSET
		for face: float in [1.0, -1.0]:
			var row: Array[Vector3] = [
				Vector3(a.x, top, z * face), Vector3(b.x, top, z * face),
				Vector3(b.x, b.y, z * face), Vector3(a.x, a.y, z * face),
			]
			if face < 0.0:
				row = [row[1], row[0], row[3], row[2]]
			by.quad(row[0], row[1], row[2], row[3])
		by.quad(
			Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(b.x, b.y, -z), Vector3(a.x, a.y, -z)
		)
	return _commit(by)


static func _commit(by: KitMesh) -> ArrayMesh:
	var made: ArrayMesh = ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, by.arrays())
	return made


## `whole`: how high the piece is that it is a block of, m.
static func _block(
	at: Transform3D, half: Vector3, whole: float, tint: Color
) -> PackedFloat32Array:
	var size: Vector3 = (half * 2.0).maxf(INSET)
	return _instance(Transform3D(at.basis * Basis.from_scale(size), at.origin), whole, tint)


static func _instance(at: Transform3D, whole: float, tint: Color) -> PackedFloat32Array:
	var along: Basis = at.basis
	return PackedFloat32Array([
		along.x.x, along.y.x, along.z.x, at.origin.x,
		along.x.y, along.y.y, along.z.y, at.origin.y,
		along.x.z, along.y.z, along.z.z, at.origin.z,
		tint.r, tint.g, tint.b, 0.0, 0.0, 0.0, 0.0, whole,
	])
