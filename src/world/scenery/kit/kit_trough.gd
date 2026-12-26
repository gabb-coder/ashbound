class_name KitTrough
extends RefCounted
## A trough of four slabs and a floor (KitStock has its measure), whole or
## with one end gone.

## How thick its sides are, and how much lower than the highest one of
## them may be and how far it may lean (radians): no two were cut alike.
const WALL: float = 0.17
const WORN: Vector2 = Vector2(0.045, 0.03)
## The long ones do not reach quite to its corners: rough as they are, they
## would stand out of what is solid.
const SHORTER: float = 0.95


## Cut from one stone. Dry, with a line where the water stood; a broken one
## has lost an end.
static func build(work: KitWork, is_broken: bool) -> void:
	var half: Vector3 = work.size * 0.5
	var wall: float = WALL
	var long: float = work.size.x * (0.72 if is_broken else 1.0)
	var middle: float = (long - work.size.x) * 0.5
	work.solid(
		Vector3(middle, half.y - 0.1, 0.0), Vector3(long, work.size.y + 0.2, work.size.z),
		KitWork.STONE
	)
	for side: float in [-1.0, 1.0]:
		_side(
			work, Vector3(middle, half.y - 0.1, side * (half.z - wall * 0.5)),
			Vector3(long, work.size.y + 0.2, wall), side
		)
		if side < 0.0 or not is_broken:
			_side(
				work, Vector3(side * (half.x - wall * 0.5), half.y - 0.1, 0.0),
				Vector3(wall, work.size.y + 0.2, work.size.z - wall), side * 2.0
			)
	work.dressed(
		Vector3(middle, 0.1, 0.0), Vector3(long, 0.2, work.size.z - wall), Basis.IDENTITY, false
	)
	KitGround.bank(work, Vector3(middle, 0.14, 0.0), Vector3(long * 0.9, 0.2, work.size.z * 0.8))
	if is_broken:
		work.dressed(
			Vector3(half.x - 0.1, 0.1, 0.2), Vector3(0.5, 0.2, 0.4),
			Basis.from_euler(Vector3(0.2, 0.7, 0.3)), false, true
		)
		work.stone(Vector3(half.x - 0.3, 0.05, -0.3), Vector3(0.24, 0.18, 0.2))


## One of its four sides, `which` of them tells how it was cut: as rough as it
## came off the bed, lower than the next, and out of the level.
static func _side(work: KitWork, centre: Vector3, measure: Vector3, which: float) -> void:
	work.reach(centre, measure)
	if not work.is_drawn:
		return
	var luck: Vector2 = Vector2(sin(work.shape * 1.9 + which * 2.3), sin(work.shape * 3.1 + which))
	var lower: float = WORN.x * (0.5 + 0.5 * luck.x)
	var is_long: bool = measure.x > measure.z
	if is_long:
		measure.x *= SHORTER
	var lean: float = WORN.y * luck.y
	var by: KitMesh = work.mesh(KitWork.DRESSED)
	var first: int = by.corner_count()
	KitCutStone.colour(work, by)
	by.box(
		centre + Vector3.DOWN * lower, measure,
		Basis(Vector3.BACK, lean * 0.4) if is_long else Basis(Vector3.RIGHT, lean),
		KitMesh.Cut.HEWN
	)
	KitCutStone.stand_in_wet(work, by, first, centre.y - measure.y * 0.5)
