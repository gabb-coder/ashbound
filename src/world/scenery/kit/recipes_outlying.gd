class_name RecipesOutlying
extends RefCounted
## What stands by itself on a brow or a hillside and is known from afar: the
## stump of a windmill, a fold in the lee of a cottage's last gable, a crag, a
## heaped stone man, a few dead trees that held on. All but the second keep
## small feet, so that a hillside will do where no house could stand.

const BURNS: Vector2 = Vector2(0.0, 0.28)
## A crag's rocks reach this far into the hill, m.
const BEDDED: float = 1.4
## How many sides a fold on a hill has, how far out its wall stands, m, and how
## deep the foot of a stone man is let into the slope, m.
const FOLD_SIDES: int = 8
const FOLD_OUT: float = 4.3
const LET_IN: float = 0.55


static func build(place: KitPlace, kind: StringName) -> void:
	place.burn = place.rng.randf_range(BURNS.x, BURNS.y)
	match kind:
		&"tower_stump": _tower_stump(place)
		&"gable_fold": _gable_fold(place)
		&"crag": _crag(place)
		&"hill_fold": _hill_fold(place)
		&"stone_man": _stone_man(place)
		&"dead_stand": _dead_stand(place)


## What came down lies on the side it came down to.
static func _tower_stump(place: KitPlace) -> void:
	var wide: float = place.rng.randf_range(5.0, 5.6)
	place.put(
		&"tower_torn", 0.0, 0.0, place.rng.randi_range(0, 7) * 45.0,
		Vector3(wide, place.rng.randf_range(6.8, 8.6), wide)
	)
	place.put(&"rubble_heap", 3.5, 1.4, place.rng.randf_range(0.0, 90.0), Vector3(2.2, 0.8, 1.8))
	place.put(&"rubble", 2.6, -3.0, place.rng.randf_range(0.0, 90.0), Vector3(2.2, 0.28, 1.6))
	place.put(&"block_rough", -3.4, 2.3, place.rng.randf_range(0.0, 90.0), Vector3(1.2, 0.6, 0.8))


## The end of a cottage that still stands, and the fold a shepherd built onto
## it with the stones of the rest.
static func _gable_fold(place: KitPlace) -> void:
	var house: HamletHouse = RecipesHamlet.home(place, 0)
	house.state = HamletHouse.State.CORNER
	house.bays = 2
	house.storeys = 2
	house.has_porch = false
	house.hand = 1
	house.is_home = false
	place.stand(house.pieces(), -2.1, 0.0, 0.0)
	var front: float = 2.7
	place.field_wall(Vector2(0.5, front), Vector2(3.3, front))
	place.field_wall(Vector2(5.55, front), Vector2(5.55, 1.2))
	place.field_wall(Vector2(5.55, -1.4), Vector2(5.55, -front))
	place.field_wall(Vector2(5.55, -front), Vector2(0.5, -front))
	place.put(&"hurdle_down", 4.3, 3.3, place.rng.randf_range(-12.0, 12.0))


## Beds of the bedrock that come up out of the hill one behind the other, all
## dipping the same way, their broken ends to the front, the middle one highest.
## They lean out over what is behind them; there a long low one stands
## upright all along, so that nobody walking down the hill gets in under the
## others or into the corners between them.
static func _crag(place: KitPlace) -> void:
	var dip: float = place.rng.randf_range(12.0, 20.0)
	var lean: float = place.rng.randf_range(12.0, 20.0)
	var high: float = place.rng.randf_range(4.0, 5.2)
	# Along the hill, how high of the highest, up it; and how long.
	var beds: Array[Vector4] = [
		Vector4(0.3, 1.0, -0.2, 3.4), Vector4(-1.3, 0.62, 0.7, 3.2), Vector4(1.6, 0.74, -0.7, 2.9),
		Vector4(1.35, 0.4, 1.2, 3.7),
	]
	for bed: Vector4 in beds:
		var tall: float = high * bed.y * place.rng.randf_range(0.9, 1.1)
		place.put(
			&"rock", bed.x, bed.z, place.rng.randf_range(-7.0, 7.0),
			Vector3(bed.w * place.rng.randf_range(0.9, 1.08), tall + BEDDED, lerpf(1.8, 3.6, bed.y)),
			-BEDDED, Vector2(-dip, lean + place.rng.randf_range(-5.0, 5.0))
		)
	var turned: float = place.rng.randf_range(-3.0, 3.0)
	for side: float in [-1.0, 1.0]:
		place.put(
			&"rock", side * 1.45, -1.8, turned,
			Vector3(4.4, high * (0.4 - side * 0.04) + BEDDED, 3.0), -BEDDED,
			Vector2(0.0, lean * 0.2)
		)
	# One that broke off lies in the corner between the two at the front.
	place.put(&"rock", -0.55, 2.4, 6.0, Vector3(1.8, 1.3, 1.3), -0.35, Vector2(8.0, 0.0))
	# What frost broke off lies along its foot, and the ash has drifted in.
	place.put(&"rubble", 1.5, 3.0, 12.0, Vector3(1.9, 0.4, 0.95))
	place.put(&"rubble", -3.0, 2.9, -24.0, Vector3(1.2, 0.34, 0.7))
	place.put(&"ash_drift", 0.4, 2.5, 6.0, Vector3(5.4, 0.42, 1.7))
	place.put(&"ash_drift", -3.3, 0.2, 80.0, Vector3(3.4, 0.3, 1.2))


## A ring of dry wall that kept the sheep out of the wind, open downhill, and
## come down on one side more.
static func _hill_fold(place: KitPlace) -> void:
	var down: int = place.rng.randi_range(2, FOLD_SIDES - 2)
	for side: int in range(1, FOLD_SIDES):
		var from: Vector2 = _on_fold(side - 0.5)
		var to: Vector2 = _on_fold(side + 0.5)
		if side == down:
			place.line(&"field_wall_tumbled", from, to, 0.28, 1.3)
		elif place.rng.randf() < place.by_state(0.1, 0.25, 0.5):
			place.line(&"field_wall_low", from, to, 0.8, 0.5)
		else:
			place.line(&"field_wall", from, to, 1.25, 0.5)
	place.put(&"hurdle_down", 1.6, FOLD_OUT, place.rng.randf_range(-14.0, 14.0))
	place.put(&"stump", -1.4, -0.8, place.rng.randf_range(0.0, 90.0))


## The corner between two sides of it; the first looks downhill (+z).
static func _on_fold(side: float) -> Vector2:
	return Vector2.DOWN.rotated(TAU * side / FOLD_SIDES) * FOLD_OUT


## A stone man that shepherds heaped up to find their way in snow by, and what
## was left over beside it.
static func _stone_man(place: KitPlace) -> void:
	var wide: float = place.rng.randf_range(2.3, 2.7)
	place.put(
		&"cairn_pile", 0.0, 0.0, place.rng.randf_range(0.0, 90.0),
		Vector3(wide, place.by_state(3.1, 2.7, 2.2) + LET_IN, wide), -LET_IN
	)
	place.put(&"rubble", 0.7, 0.9, 40.0, Vector3(3.0, 0.24, 2.6))
	place.put(&"marker_stone", 3.2, 0.6, place.rng.randf_range(0.0, 180.0))
	place.put(&"block_rough", -2.6, 1.6, place.rng.randf_range(0.0, 90.0), Vector3(1.1, 0.6, 0.8))


## What is left of a clump of fir that held on up here, round two old ones whose
## tops the wind took: three or four still stand, one lies.
static func _dead_stand(place: KitPlace) -> void:
	place.put(
		&"snag_split", -0.5, -0.2, place.rng.randf_range(0.0, 360.0),
		Vector3(0.84, place.rng.randf_range(8.2, 9.0), 0.84), 0.0, Vector2.ZERO, 0.9
	)
	place.put(
		&"snag_split", 2.4, -1.5, place.rng.randf_range(0.0, 360.0),
		Vector3(0.78, place.rng.randf_range(6.4, 7.4), 0.78), 0.0, Vector2.ZERO, 0.9
	)
	place.snag(-2.9, -1.9, 7.2)
	if place.state != KitPlace.State.RUIN:
		place.snag(3.3, 1.4, 5.6)
	place.put(&"trunk_down", 0.6, 3.3, place.rng.randf_range(-18.0, 18.0), Vector3(5.0, 0.55, 0.46))
	place.put(&"stump", -3.4, 1.4, place.rng.randf_range(0.0, 90.0))
