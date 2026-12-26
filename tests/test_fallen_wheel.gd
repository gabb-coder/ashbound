extends GutTest
## The wheel that has come off a ruined wind pump lies on the ground, let in a
## little, and not in the air over it.

const NUMBERS: int = 60
## How far its lowest point may be over the ground and under it, m.
const HANGS: float = 0.0
const LET_IN: float = 0.2


func test_the_wheel_of_a_ruined_pump_lies_on_the_ground() -> void:
	var fallen: int = 0
	for number: int in NUMBERS:
		var place: KitPlace = SceneryRecipes.begin(&"wind_pump", number, number % 2 == 1)
		while place.build_more():
			pass
		if place.state != KitPlace.State.RUIN:
			continue
		for piece: SceneryPiece in SceneryRecipes.finish(place):
			if piece.module == &"pump_wheel":
				fallen += 1
				assert_between(_lowest(piece), -LET_IN, HANGS, "pump %d" % number)
	assert_gt(fallen, 5)


func _lowest(piece: SceneryPiece) -> float:
	var least: float = INF
	var arrays: Dictionary[StringName, Array] = SceneryKit.arrays(piece)
	for material: StringName in arrays:
		for point: Vector3 in arrays[material][Mesh.ARRAY_VERTEX]:
			least = minf(least, (piece.at * point).y)
	return least
