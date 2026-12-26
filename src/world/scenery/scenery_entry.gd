class_name SceneryEntry
extends Resource
## One thing somebody has put down by hand: a single module, a whole recipe or
## a building. In the frame of its SceneryArrangement.

## One of SceneryKit.modules() or of SceneryRecipes.kinds(). Not read where
## there is a `building`.
@export var kind: StringName = &""
@export var building: BuildingSpec
## x and z, and how high above the ground there its foot stands, m.
@export var at: Vector3 = Vector3.ZERO
## Turned about the upright, degrees; seen from above, more is further to the
## left.
@export_range(-360.0, 360.0) var yaw_deg: float = 0.0
## Then tipped about its own x and its own z, degrees: for what has fallen.
@export var tilt_deg: Vector2 = Vector2.ZERO
## What looks like chance in it: the seed of a recipe, the variant of a module.
@export var from_seed: int = 0
## Of a recipe with houses in it: they were left a lifetime ago, and none of
## them is whole any more (KitPlace.is_old).
@export var is_old: bool = false
@export_group("A single module")
## As SceneryPiece.size.
@export var size: Vector3 = Vector3.ONE
@export_range(0.0, 1.0) var burn: float = 0.0
@export_range(0.0, 1.0) var ash: float = 1.0


## What it is made of, with its foot at `ground` (m) under it.
func pieces(ground: float) -> Array[SceneryPiece]:
	var frame: Transform3D = frame_on(ground)
	var own: Array[SceneryPiece] = []
	if building != null:
		own = building.pieces()
	elif SceneryKit.has(kind):
		own = [SceneryPiece.make(kind, Transform3D.IDENTITY, size, from_seed, burn, ash)]
	elif SceneryRecipes.kinds().has(kind):
		own = SceneryRecipes.make(kind, from_seed, is_old)
	else:
		push_warning("Nothing can be built that is called '%s'" % kind)
	var stood: Array[SceneryPiece] = []
	for piece: SceneryPiece in own:
		stood.append(piece.moved(frame))
		# Its frame may be raised, and tilted.
		stood[-1].ground = ground
	return stood


## Where it stands with its foot at `ground` (m) under it.
func frame_on(ground: float) -> Transform3D:
	var turn: Basis = Basis.from_euler(
		Vector3(deg_to_rad(tilt_deg.x), deg_to_rad(yaw_deg), deg_to_rad(tilt_deg.y))
	)
	return Transform3D(turn, Vector3(at.x, ground + at.y, at.z))
