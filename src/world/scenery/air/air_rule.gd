class_name AirRule
extends Resource
## Which piece of a place the wind moves, or hangs something on.

enum Mover {
	SWAYING,  ## The piece itself, on its rope or its hinge.
	WHEEL,  ## The piece itself, about its hub.
	CLOTH,  ## The piece itself, hung by its upper edge.
	SHEET,  ## A loose iron sheet on it.
	LINE,  ## A line with rags across it.
}

## The module (SceneryKit) this is about.
@export var module: StringName
@export var mover: Mover = Mover.SWAYING
## About what it swings, or where a sheet or a line begins, as shares of the
## piece's size from its middle on the ground.
@export var pivot: Vector3 = Vector3(0.0, 1.0, 0.0)
## And from there, m.
@export var offset: Vector3 = Vector3.ZERO
## Which way a sheet lies down from there, as shares of the piece's size.
@export var down: Vector3 = Vector3(0.0, -1.0, 1.0)
## How long a line is, a share of the piece's length.
@export var long: float = 1.0
## No more than this many in one place.
@export var most: int = 1
@export var tune: AirMoverTune


## Whether the piece itself moves, and is not to be drawn with the rest.
func takes_piece() -> bool:
	return mover in [Mover.SWAYING, Mover.WHEEL, Mover.CLOTH]


## What `piece` measures, the usual where it does not say.
static func measure(piece: SceneryPiece) -> Vector3:
	return SceneryKit.usual_size(piece.module) if piece.size == Vector3.ONE else piece.size


## About what it moves, in the frame `piece.at` is in.
func pivot_of(piece: SceneryPiece) -> Transform3D:
	var size: Vector3 = measure(piece)
	return piece.at * Transform3D(Basis.IDENTITY, size * pivot + offset)


## Where a sheet on `piece` is hinged: down along its +z.
func slope_of(piece: SceneryPiece) -> Transform3D:
	var way: Vector3 = (measure(piece) * down).normalized()
	var along: Vector3 = Vector3.UP.cross(way).normalized()
	return pivot_of(piece) * Transform3D(Basis(along, way.cross(along), way), Vector3.ZERO)
