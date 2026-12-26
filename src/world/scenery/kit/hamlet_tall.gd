class_name HamletTall
extends RefCounted
## What a hamlet is known by from afar: the tower of its windmill, an engine
## house, a granary up on its stones, the hall.


## The windmill's, `x` and `z` its middle, most of them with broken sails.
static func tower(place: KitPlace, x: float, z: float, yaw: float) -> void:
	var parts: Array[SceneryPiece] = []
	var high: float = place.rng.randf_range(9.6, 11.6)
	var number: int = place.stone() * KitWork.SHAPES + place.rng.randi() % KitWork.SHAPES
	parts.append(SceneryPiece.make(
		&"mill_tower", Transform3D.IDENTITY, Vector3(6.2, high, 6.2), number, place.burn
	))
	if place.rng.randf() < 0.7:
		var spread: float = place.rng.randf_range(7.6, 8.8)
		parts.append(SceneryPiece.make(
			&"mill_sails", Transform3D(Basis.IDENTITY, Vector3(0.0, high - 0.5 - spread * 0.5, 3.7)),
			Vector3(spread, spread, 0.5), number, place.burn
		))
	if place.rng.randf() < 0.6:
		parts.append(SceneryPiece.make(
			&"mill_cap", Transform3D(Basis.IDENTITY, Vector3(0.0, high, 0.0)),
			Vector3(4.5, 1.8, 4.5), number, place.burn
		))
	for piece: SceneryPiece in parts:
		piece.building = 0
	place.stand(parts, x, z, yaw)


## Three storeys with nothing in them.
static func engine_house(place: KitPlace) -> HamletHouse:
	var house: HamletHouse = RecipesHamlet.home(place, 0)
	house.state = HamletHouse.State.OPEN
	house.bays = 3
	house.storeys = 3
	house.rise = place.rng.randf_range(2.4, 3.0)
	house.has_porch = false
	house.is_home = false
	house.has_chimney = false
	return house


## The loft on its stones with the roof over it.
static func loft(place: KitPlace, x: float, z: float, yaw: float) -> void:
	var size: Vector3 = Vector3(5.4, place.rng.randf_range(4.7, 5.2), 3.9)
	var rise: float = place.rng.randf_range(2.3, 2.7)
	var run: float = size.z * 0.5 + 0.3
	var steep: float = rise / (size.z * 0.5)
	var number: int = place.stone() * KitWork.SHAPES + place.rng.randi() % KitWork.SHAPES
	var parts: Array[SceneryPiece] = [
		SceneryPiece.make(&"granary_loft", Transform3D.IDENTITY, size, number, place.burn)
	]
	for side: float in [-1.0, 1.0]:
		parts.append(SceneryPiece.make(
			&"slated_torn" if place.is_old else &"slated", Transform3D(
				Basis(Vector3.UP, 0.0 if side > 0.0 else PI),
				Vector3(0.0, size.y - 0.3 * steep, side * run * 0.5)
			),
			Vector3(size.x + 0.5, run * steep, run), number, place.burn
		))
		parts.append(SceneryPiece.make(
			&"gable_boards", Transform3D(
				Basis(Vector3.UP, PI * 0.5 * side), Vector3(side * (size.x * 0.5 - 0.06), size.y, 0.0)
			),
			Vector3(size.z, rise, 0.1), number, place.burn
		))
	for piece: SceneryPiece in parts:
		piece.building = 0
	place.stand(parts, x, z, yaw)


## Long and high, its gables in steps.
static func hall(place: KitPlace) -> HamletHouse:
	var house: HamletHouse = RecipesHamlet.home(place, 0)
	house.state = HamletHouse.State.OPEN
	house.bays = 4
	house.storeys = 2
	house.rise = place.rng.randf_range(3.6, 4.2)
	house.has_steps = true
	house.is_home = false
	house.has_chimney = false
	house.has_porch = false
	return house
