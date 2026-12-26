class_name KitWork
extends RefCounted
## One module being built. The same calls say where it is solid and, where it
## is to be seen, draw it: so what is drawn and what is solid cannot drift
## apart, and a server without a screen asks for the solids alone.
##
## The module stands on its own y 0. Only what reaches SOLID_FROM over it is
## solid: a part under that is stepped over, not into. A raised module stands
## on or hangs from something else and is solid wherever it is.

const SOLID_FROM: float = 0.5
## What is not solid lies no higher than this over the ground, m.
const FLAT_TO: float = 0.3
## Walls and piers are drawn, and are solid, this far down: the ground falls
## away under them.
const FOUNDATION: float = 1.5
## Dressed and sawn stone is of one bed with its grain in it, unlike the
## photographed masonry. Its tints are for a photo with about twice the light of
## the walls': new-sawn stone is that much paler than weathered.
const DRESSED: StringName = SceneryMaterials.DRESSED
const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
const WOOD: SurfaceMaterial = preload("res://src/world/surfaces/wood.tres")
const METAL: SurfaceMaterial = preload("res://src/world/surfaces/metal.tres")
const DIRT: SurfaceMaterial = preload("res://src/world/surfaces/dirt.tres")
## Whole places are of one stone or another.
const STONE_TINTS: Array[Color] = [
	Color(0.94, 0.94, 0.94), Color(0.95, 0.88, 0.80), Color(0.80, 0.83, 0.87),
]
## Iron drawn with the wood's photo, so that a cart needs no second material.
const RUST_ON_WOOD: Color = Color(0.42, 0.30, 0.23)
## A module comes in so many shapes, and each of them in every tint.
const SHAPES: int = 8

var module: StringName
var size: Vector3
var shape: int
var burn: float
var ash: float
var is_drawn: bool
var is_raised: bool
## Which part of it is to be drawn now, for a module with PARTS: `build` is
## called once for each. Where it is solid is asked for all at once.
var part: int = 0
var stone_tint: Color
## What small ironwork is drawn with. A cart or a barrel has so little of it
## that it is not worth a material of its own: there the grey wood does.
var fittings: StringName = SceneryMaterials.IRON
## What the shape is decided by. Asked for the same numbers whether it is
## drawn or not; a KitMesh has another for its looks.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var solids: Array[ScenerySolid] = []
## What stands for it from far off and casts its shadow, where the solids do
## not show what it is like.
var plains: Array[ScenerySolid] = []
## Round everything, drawn or solid.
var bounds: AABB = AABB()

var _meshes: Dictionary[StringName, KitMesh] = {}
var _seed: int


func _init(piece: SceneryPiece, drawn: bool, raised: bool) -> void:
	module = piece.module
	size = piece.size
	shape = posmod(piece.variety, SHAPES)
	stone_tint = STONE_TINTS[posmod(piece.variety, SHAPES * STONE_TINTS.size()) / SHAPES]
	burn = piece.burn
	ash = piece.ash
	is_drawn = drawn
	is_raised = raised
	_seed = hash([piece.module, shape])
	rng.seed = _seed


## Only what is drawn is in parts: each says anew where all of it is solid,
## and by the same chances.
func begin_part(which: int) -> void:
	part = which
	solids.clear()
	plains.clear()
	bounds = AABB()
	rng.seed = _seed


## The surface it is drawn with; only where is_drawn.
func mesh(id: StringName) -> KitMesh:
	if not _meshes.has(id):
		_meshes[id] = KitMesh.new(_seed + _meshes.size() + 1)
	var into: KitMesh = _meshes[id]
	into.tint = Color.WHITE
	into.ash = ash
	into.burn = burn
	into.gloss = 0.0
	return into


## The one of `ids` it is drawn with already, or the first of them.
func one_of(ids: Array[StringName]) -> KitMesh:
	for id: StringName in ids:
		if _meshes.has(id):
			return mesh(id)
	return mesh(ids[0])


func arrays() -> Dictionary[StringName, Array]:
	var made: Dictionary[StringName, Array] = {}
	for id: StringName in _meshes:
		if _meshes[id].triangle_count() > 0:
			made[id] = _meshes[id].arrays()
	return made


## Something reaches this far, solid or not.
func reach(centre: Vector3, measure: Vector3, turn: Basis = Basis.IDENTITY) -> void:
	var round_it: AABB = Transform3D(turn, centre) * AABB(measure * -0.5, measure)
	bounds = round_it if bounds.size == Vector3.ZERO else bounds.merge(round_it)


## A solid box, if it stands high enough to be one.
func solid(
	centre: Vector3, measure: Vector3, made_of: SurfaceMaterial, turn: Basis = Basis.IDENTITY
) -> void:
	reach(centre, measure, turn)
	var top: float = centre.y + (
		absf(turn.x.y) * measure.x + absf(turn.y.y) * measure.y + absf(turn.z.y) * measure.z
	) * 0.5
	if is_raised or top >= SOLID_FROM - 0.001:
		solids.append(ScenerySolid.make(Transform3D(turn, centre), measure * 0.5, made_of))


## A bar of its plain shape between two points, where the solids do not do.
func plain(from: Vector3, to: Vector3, thick: float, made_of: SurfaceMaterial) -> void:
	var turn: Basis = Basis(Quaternion(Vector3.UP, (to - from).normalized()))
	var half: Vector3 = Vector3(thick, from.distance_to(to), thick) * 0.5
	plains.append(ScenerySolid.make(Transform3D(turn, (from + to) * 0.5), half, made_of))


## How sooted stone is, `up` of the way (0 to 1) to where the fire was.
func soot(up: float) -> float:
	return burn * lerpf(0.1, 0.52, up)


## A rough stone as it came out of the ground or off a wall. Drawn only,
## unless it is said to be solid.
func stone(
	centre: Vector3, measure: Vector3, turn: Basis = Basis.IDENTITY, is_solid: bool = false,
	is_closed: bool = false
) -> void:
	if is_solid:
		solid(centre, measure, STONE, turn)
	else:
		reach(centre, measure, turn)
	if not is_drawn:
		return
	var by: KitMesh = mesh(SceneryMaterials.MASONRY)
	by.tint = stone_tint * by.rng.randf_range(0.74, 1.0)
	by.burn = burn * by.rng.randf_range(0.0, 0.5)
	by.box(centre, measure, turn, KitMesh.Cut.HEWN, is_closed, KitPhoto.stone(by.rng))


## A stone somebody cut to measure.
func dressed(
	centre: Vector3, measure: Vector3, turn: Basis = Basis.IDENTITY, is_solid: bool = true,
	is_closed: bool = false
) -> void:
	if is_solid:
		solid(centre, measure, STONE, turn)
	else:
		reach(centre, measure, turn)
	if not is_drawn:
		return
	var by: KitMesh = mesh(DRESSED)
	var first: int = by.corner_count()
	KitCutStone.colour(self, by)
	by.box(centre, measure, turn, KitMesh.Cut.WORN, is_closed)
	KitCutStone.stand_in_wet(self, by, first, centre.y - measure.y * 0.5)


## A squared timber (or an iron bar) between two points: `width`
## across `side`, `depth` the other way. `burns` at either end: one that is
## burnt through is eaten down to a stub.
func beam(
	from: Vector3, to: Vector3, width: float, depth: float, side: Vector3 = Vector3.RIGHT,
	burns: Vector2 = Vector2(-1.0, -1.0), is_solid: bool = true, is_iron: bool = false
) -> void:
	var up: Vector3 = (to - from).normalized()
	var across: Vector3 = side - up * side.dot(up)
	if across.length_squared() < 0.01:
		across = Vector3.BACK - up * up.z
	across = across.normalized()
	var turn: Basis = Basis(across, up, across.cross(up))
	var long: float = from.distance_to(to)
	var measure: Vector3 = Vector3(width, long, depth)
	if is_solid:
		solid((from + to) * 0.5, measure, METAL if is_iron else WOOD, turn)
	else:
		reach((from + to) * 0.5, measure, turn)
	if not is_drawn:
		return
	var by: KitMesh = mesh(fittings if is_iron else SceneryMaterials.TIMBER)
	var singe: Vector2 = Vector2(burn, burn) if burns.x < 0.0 else burns
	by.tint = iron_tint() if is_iron else Color.WHITE
	by.tint *= by.rng.randf_range(0.7, 1.0)
	var window: Rect2 = Rect2()
	if by == _meshes.get(SceneryMaterials.TIMBER):
		window = KitPhoto.board(by.rng, maxf(width, depth), long)
	var ends: Array[Vector3] = [from, to]
	for end: int in 2:
		if singe[end] < 0.75 or long < 1.0 or is_iron:
			continue
		# Eaten away: the last of it is thin and crooked.
		var stub: float = by.rng.randf_range(0.18, 0.4)
		var way: Vector3 = up if end == 1 else -up
		var root: Vector3 = ends[end] - way * stub
		by.burn = 1.0
		by.box(
			root + way * stub * 0.45 + across * width * by.rng.randf_range(-0.15, 0.15),
			Vector3(width * 0.55, stub * 0.95, depth * 0.55), turn, KitMesh.Cut.HEWN, true
		)
		ends[end] = root
	by.box(
		(ends[0] + ends[1]) * 0.5, Vector3(width, ends[0].distance_to(ends[1]), depth), turn,
		KitMesh.Cut.WORN, true, window, singe
	)


## A bar, a strap or a plate of iron.
func iron(
	from: Vector3, to: Vector3, width: float, depth: float, side: Vector3 = Vector3.RIGHT,
	is_solid: bool = true
) -> void:
	beam(from, to, width, depth, side, Vector2(burn, burn) * 0.4, is_solid, true)


## Iron has its own colour; on wood it has to be given one.
func iron_tint() -> Color:
	return Color.WHITE if fittings == SceneryMaterials.IRON else RUST_ON_WOOD


## A pole, round and never quite straight, thinner at `to`. `id`: what it is
## of; `burns` at either end.
func pole(
	from: Vector3, to: Vector3, thick: float, thin: float, burns: Vector2 = Vector2(-1.0, -1.0),
	is_solid: bool = true, id: StringName = SceneryMaterials.TIMBER, sides: int = 6
) -> void:
	var way: Vector3 = (to - from).normalized()
	var turn: Basis = Basis(
		Quaternion(Vector3.UP, way)
	) if way.y > -0.999 else Basis(Vector3.RIGHT, PI)
	var measure: Vector3 = Vector3(
		thick + thin, from.distance_to(to), thick + thin
	) * Vector3(0.9, 1.0, 0.9)
	if is_solid:
		solid((from + to) * 0.5, measure, METAL if id == SceneryMaterials.IRON else WOOD, turn)
	else:
		reach((from + to) * 0.5, measure, turn)
	if not is_drawn:
		return
	var by: KitMesh = mesh(id)
	by.tint = Color.WHITE * by.rng.randf_range(0.65, 0.95)
	var singe: Vector2 = Vector2(burn, burn) if burns.x < 0.0 else burns
	var path: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	var burnt: PackedFloat32Array = PackedFloat32Array()
	var cuts: int = clampi(roundi(measure.y / 1.4), 1, 4)
	for cut: int in cuts + 1:
		var share: float = float(cut) / cuts
		var stray: Vector3 = turn.x * by.rng.randf_range(-1.0, 1.0) + turn.z * by.rng.randf_range(-1.0, 1.0)
		path.append(
			from.lerp(to, share) + stray * (0.0 if cut == 0 or cut == cuts else thick * 0.3)
		)
		radii.append(lerpf(thick, thin, share))
		burnt.append(lerpf(singe.x, singe.y, share))
	# The end is seen: rounded off, not open.
	path.append(to + way * thin * 0.35)
	radii.append(thin * 0.08)
	burnt.append(maxf(singe.y, 0.25))
	by.tube(path, radii, sides, burnt)
