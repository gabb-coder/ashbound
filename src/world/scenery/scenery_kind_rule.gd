class_name SceneryKindRule
extends Resource
## What ground one kind of place likes. How often it comes is in
## SceneryRules.kind_order.

enum Wish {
	ANY,  ## The highest spot; the ground may be uneven.
	FLAT,  ## The highest of the level spots.
	RIDGE,  ## The highest spot there is.
	HOLLOW,  ## The lowest spot.
	BY_A_WAY,  ## The nearest to a worn way of those not too steep.
}

## One of SceneryRecipes.HILL_KINDS.
@export var kind: StringName = &""
@export var wish: Wish = Wish.ANY
## The same kind never stands nearer to itself than this, m.
@export var apart: float = 350.0
## Whether its own +z looks down the slope, so that its x runs along the
## contour: for what is built into a hillside, and for what has walls that go
## on as field walls. Any other is turned at random.
@export var looks_downhill: bool = false
## How far the ground under it may rise and fall, m, where that is not for the
## rules to say: a large place has more of a slope under it, and houses have
## foundations. 0: as the rules say.
@export var most_relief: float = 0.0
## Whether two field walls lead off from it.
@export var has_field_walls: bool = false
