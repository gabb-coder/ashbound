class_name BuildingSpec
extends Resource
## What one building was and what is left of it, in numbers: walls round a
## rectangle, their openings, the ends of its roof. In its own frame: its
## middle at the origin, x along `footprint.x`, y 0 the ground.

## Which way the ridge runs. The gables stand across it.
enum Ridge { ALONG_X, ALONG_Z }
enum Roof {
	GONE,
	TRUSSES,  ## Only the trusses in `trusses` still stand, with their purlins.
	RAFTERS,  ## Rafters over `roof_from` to `roof_to`, nothing on them.
	SHEETS,  ## The same, some of its sheets still on.
}

## How much more the near side of it burnt than its middle.
const BURN_FALL: float = 0.8
## A way out is at least this wide: monsters have to come through it, m.
const WAY_OUT: float = 2.0

@export_group("Walls")
## What they are built of: one of SceneryMaterials.ids().
@export var material: StringName = SceneryMaterials.MASONRY
## Outside, along x and along z, m.
@export var footprint: Vector2 = Vector2(6.0, 4.4)
@export var wall_height: float = 2.4
@export var wall_thickness: float = 0.6
## The height of the north, east, south and west wall at its west or north end
## (x) and at its other one (y), m, where it is not `wall_height`. Empty for
## none; 0 for a side that is open.
@export var wall_tops: PackedVector2Array = PackedVector2Array()
@export var openings: Array[BuildingOpening] = []
## Whether its corners and openings are of dressed stone.
@export var is_dressed: bool = true

@export_group("Roof")
@export var ridge: Ridge = Ridge.ALONG_X
## How high the peak of a whole gable is, m. No higher than the walls: none.
@export var gable_height: float = 0.0
## Share of the gable's peak still standing at the west or north end (x) and
## at the other one (y).
@export var gable_left: Vector2 = Vector2.ONE
@export var roof: Roof = Roof.GONE
## Where trusses still stand, along the ridge from its west or north end, m.
@export var trusses: PackedFloat32Array = PackedFloat32Array()
## The piece of the roof that is still up, along the ridge likewise, m.
@export var roof_from: float = 0.0
@export var roof_to: float = 0.0

@export_group("What it has seen")
@export_range(0.0, 1.0) var burn: float = 0.5
## Which way the fire came from, across the ground (x, z): that side is worst.
@export var burnt_from: Vector2 = Vector2(-0.707, -0.707)
@export var from_seed: int = 1


## All of it, in its own frame: its walls (BuildingWalls), then what is left
## of its roof (BuildingRoof).
func pieces() -> Array[SceneryPiece]:
	return BuildingWalls.pieces(self) + BuildingRoof.pieces(self)


## How many ways there are into it that a monster can take. With less than two
## somebody would be cornered in there.
func ways_out() -> int:
	var ways: int = 0
	for side: BuildingOpening.Wall in BuildingOpening.Wall.values():
		var long: float = BuildingWalls.length(self, side)
		if maxf(BuildingWalls.top_at(self, side, 0.0), BuildingWalls.top_at(self, side, long)) <= 0.0:
			ways += 1
	for opening: BuildingOpening in openings:
		if opening.to - opening.from >= WAY_OUT and opening.sill < KitWork.SOLID_FROM:
			ways += 1
	return ways


## How burnt what stands at `at` is: worst toward where the fire came from.
func burn_at(at: Vector3) -> float:
	var out: Vector2 = Vector2(at.x, at.z) / maxf(footprint.length() * 0.5, 1.0)
	return clampf(burn * (1.0 + BURN_FALL * out.dot(burnt_from.normalized())), 0.0, 1.0)


## A piece of it: `variant` tells pieces of one module apart, the stone is the
## same for all.
func piece(
	module: StringName, where: Transform3D, measures: Vector3, variant: int
) -> SceneryPiece:
	var stone: int = posmod(from_seed, KitWork.STONE_TINTS.size())
	var shape: int = posmod(from_seed + variant, KitWork.SHAPES)
	return SceneryPiece.make(
		module, where, measures, stone * KitWork.SHAPES + shape, burn_at(where.origin)
	)
