class_name SceneryPiece
extends RefCounted
## One thing the kit can build, where it stands and what it has been through:
## a length of wall, a beam, a cart wheel. Says nothing of how it is drawn or
## where it is solid (SceneryKit does), so it costs next to nothing where
## nothing is drawn.

## Which one of SceneryKit.modules().
var module: StringName = &""
## Where the middle of its foot stands: a module's own y 0 is the ground, or
## what it lies on. Never scaled. In the frame of whatever gave it: the site's
## from a recipe, canonical in a SceneryCell.
var at: Transform3D = Transform3D.IDENTITY
## Length (along its own x), height and thickness (along z), m, of a module
## that can be made to measure; ONE for every other.
var size: Vector3 = Vector3.ONE
## Which of its variants it is. Any number: the kit takes the rest of a
## division by how many it has.
var variety: int = 0
## How burnt it is, 0 to 1.
var burn: float = 0.0
## How much ash may lie on what faces up, 0 to 1.
var ash: float = 1.0
## Which building of its place it is a part of: all of one stands on one level
## (SceneryFooting). -1: a thing by itself.
var building: int = -1
## How high the ground is where it stands, m, in the frame `at` is in. A recipe's
## is level at 0; a place on a slope has another for each piece (SceneryFooting).
var ground: float = 0.0


static func make(
	which: StringName, where: Transform3D, measures: Vector3 = Vector3.ONE,
	variant: int = 0, burnt: float = 0.0, ashes: float = 1.0
) -> SceneryPiece:
	var piece: SceneryPiece = SceneryPiece.new()
	piece.module = which
	piece.at = where
	piece.size = measures
	piece.variety = variant
	piece.burn = burnt
	piece.ash = ashes
	return piece


## The same piece seen from the frame that `frame` stands in, which is upright.
func moved(frame: Transform3D) -> SceneryPiece:
	var there: SceneryPiece = make(module, frame * at, size, variety, burn, ash)
	there.building = building
	there.ground = frame.origin.y + ground
	return there
