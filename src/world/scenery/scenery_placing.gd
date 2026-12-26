class_name SceneryPlacing
extends RefCounted
## One chunk while it is being filled: the cell so far, what is taken already
## and what may still go where. Whoever puts something down asks here first.

## The chunk's own frame: its lowest corner, x and z.
var corner: Vector2
var cell: SceneryCell
var plan: SceneryPlan
## Where something stands that is at least SceneryRules.least_height high.
var tall: PackedVector2Array = PackedVector2Array()
## Where a tree stands that is at least SceneryRules.least_upright high.
var upright: PackedVector2Array = PackedVector2Array()

## What is taken: a disc each, x and z, its radius.
var _taken: PackedVector3Array = PackedVector3Array()


func _init(of_plan: SceneryPlan, coord: Vector2i) -> void:
	plan = of_plan
	corner = Vector2(coord * TerrainSettings.CHUNK_SIZE)
	cell = SceneryCell.new()
	cell.coord = coord


## The place in the chunk that is `share` of the way across it (0 to 1, x and
## z), counting only where something that reaches `reach` m stays inside.
func spot(share: Vector2, reach: float) -> Vector2:
	return corner + Vector2.ONE * reach + share * (TerrainSettings.CHUNK_SIZE - 2.0 * reach)


## Whether something that reaches `reach` m stays wholly inside the chunk.
func holds(at: Vector2, reach: float) -> bool:
	var rim: Rect2 = Rect2(corner, Vector2.ONE * TerrainSettings.CHUNK_SIZE).grow(-reach)
	return rim.has_point(at)


## The nearest point to `at` from where something that reaches `reach` m stays
## inside the chunk.
func nearest_inside(at: Vector2, reach: float) -> Vector2:
	var rim: Vector2 = Vector2.ONE * reach
	return at.clamp(corner + rim, corner + Vector2.ONE * TerrainSettings.CHUNK_SIZE - rim)


## Whether nothing else that is taken is nearer to a disc of `reach` m round
## `at` than `apart` m.
func is_free(at: Vector2, reach: float, apart: float) -> bool:
	for disc: Vector3 in _taken:
		var least: float = disc.z + reach + apart
		var off_x: float = at.x - disc.x
		var off_z: float = at.y - disc.y
		if off_x * off_x + off_z * off_z < least * least:
			return false
	return true


func take(at: Vector2, reach: float) -> void:
	_taken.append(Vector3(at.x, at.y, reach))


## Puts one figure of the scatter down at `at` if it may stand there. `what`
## is as in SceneryClearing.allows(). Returns whether it stands.
func stand(
	figure: StringName, size: int, at: Vector2, turned: Vector2, apart: float, what: int,
	draw: RandomNumberGenerator
) -> bool:
	var reach: float = ScatterStand.reach_of(figure, size)
	if not holds(at, reach) or not is_free(at, reach, apart):
		return false
	var ground: float = plan.ground.ground_height(at.x, at.y)
	var top: float = ScatterStand.top_of(figure, size)
	if not plan.clearing.allows(at, reach, ground, top, what):
		return false
	take(at, reach)
	put(figure, size, Vector3(at.x, ground, at.y), turned, draw)
	return true


## Puts it down without asking.
func put(
	figure: StringName, size: int, at: Vector3, turned: Vector2, draw: RandomNumberGenerator
) -> void:
	ScatterStand.put(cell, plan, figure, size, at, turned, draw)
	# A tenth of a metre may be in the ground.
	if ScatterStand.top_of(figure, size) >= plan.rules.least_height:
		tall.append(Vector2(at.x, at.z))
	if ScatterKit.layer_of(figure) == ScatterKit.TREES:
		var high: float = ScatterKit.BODY[figure].y * ScatterKit.scale_of(figure, size)
		if high >= plan.rules.least_upright:
			upright.append(Vector2(at.x, at.z))


## Puts a place down, with `pieces` as ScenerySite.pieces() gives them.
func add_site(site: ScenerySite, pieces: Array[SceneryPiece]) -> void:
	cell.sites.append(site)
	take(Vector2(site.at.origin.x, site.at.origin.z), site.radius)
	var stood: Array[SceneryPiece] = []
	for piece: SceneryPiece in pieces:
		stood.append(piece.moved(site.at))
	add_pieces(stood, site.at.origin.y)


## Adds the solids of pieces that are canonical by now. `ground`: how high it
## is under them, for telling what is tall. Of a piece put down by hand that
## reaches over the border only what touches this chunk: the next has the same
## boxes too, so that each stands wholly in whichever is loaded.
func add_pieces(pieces: Array, ground: float) -> void:
	var here: Rect2 = Rect2(corner, Vector2.ONE * TerrainSettings.CHUNK_SIZE)
	for piece: SceneryPiece in pieces:
		for solid: ScenerySolid in SceneryKit.solids(piece):
			var across: Vector3 = extent(solid)
			var at: Vector2 = Vector2(solid.at.origin.x, solid.at.origin.z)
			var half: Vector2 = Vector2(across.x, across.z)
			if not here.intersects(Rect2(at - half, half * 2.0)):
				continue
			cell.add_solid(solid)
			if solid.at.origin.y + across.y - ground >= plan.rules.least_height:
				tall.append(at)


## Half the size of the upright box round a solid, m.
static func extent(solid: ScenerySolid) -> Vector3:
	var basis: Basis = solid.at.basis
	return (
		basis.x.abs() * solid.half.x + basis.y.abs() * solid.half.y + basis.z.abs() * solid.half.z
	)
