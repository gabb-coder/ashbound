class_name RecipesYard
extends RefCounted
## The plant, the stock and the gates of the stone works. Nothing here is
## higher than a metre and lower than two and a half where a monster could
## stand on it.

static func build(place: KitPlace, kind: StringName) -> void:
	match kind:
		&"stone_derrick": _stone_derrick(place)
		&"water_tank": _water_tank(place)
		&"weighbridge": _weighbridge(place)
		&"loading_gantry": _loading_gantry(place)
		&"sheerlegs": _sheerlegs(place)
		&"block_row": _block_row(place)
		&"kerb_stock": _kerb_stock(place)
		&"banker_row": _banker_row(place)
		&"spoil_tip": _spoil_tip(place)
		&"weathering_rack": _weathering_rack(place)
		&"cart_stand": _cart_stand(place)
		&"baulk_rack": _baulk_rack(place)
		&"tile_stack": _tile_stack(place)
		&"oil_drums": _oil_drums(place)
		&"gate_pier": _gate_pier(place)


static func _stone_derrick(place: KitPlace) -> void:
	place.put(&"derrick", 0.0, 0.0)
	place.put(&"derrick_jib", 3.4, 3.2, 38.0)


static func _water_tank(place: KitPlace) -> void:
	place.put(&"tank", 0.0, 0.0)
	place.put(&"trough", 4.6, 0.8, 90.0, Vector3(2.6, 0.6, 0.9))
	place.put(&"flags", 3.6, 1.2, 0.0, Vector3(3.4, 0.05, 2.6))


static func _weighbridge(place: KitPlace) -> void:
	place.put(&"weigh_plate", 0.0, 0.0)
	place.put(&"weigh_post", 0.0, 2.6, 0.0)


static func _loading_gantry(place: KitPlace) -> void:
	place.put(&"gantry", 0.0, 0.0)
	place.put(&"hung_slab", -1.56, 0.0, 20.0, Vector3(2.2, 6.0, 1.1), 3.3)


static func _sheerlegs(place: KitPlace) -> void:
	place.put(&"three_legs", 0.0, 0.0)
	place.put(&"block_rough", 0.0, 0.0, 10.0, Vector3(1.8, 0.9, 1.1))
	place.put(&"block_sawn", 3.8, -1.6, -8.0, Vector3(2.4, 0.9, 1.2))
	place.put(&"block_rough", -3.9, 1.4, 14.0, Vector3(2.2, 0.9, 1.2))
	place.put(&"rubble", 1.4, 2.8, 20.0, Vector3(2.4, 0.24, 1.4))


## Four, two metres and more apart, one of them perhaps taken.
static func _block_row(place: KitPlace) -> void:
	var taken: int = place.rng.randi() % 8
	for index: int in 4:
		if index == taken:
			place.put(
				&"beam", (index - 1.5) * 4.8, 0.0, 90.0, Vector3(1.6, 0.14, 0.14), 0.0,
				Vector2.ZERO, 0.6
			)
			continue
		var module: StringName = &"block_sawn" if place.rng.randf() < 0.6 else &"block_rough"
		place.put(
			module, (index - 1.5) * 4.8, 0.0, place.rng.randf_range(-3.0, 3.0),
			Vector3(2.6, 0.9, 1.3)
		)


static func _kerb_stock(place: KitPlace) -> void:
	place.put(&"kerb_stack", 0.0, 0.0, 0.0, Vector3(2.8, 0.56, 3.9))
	place.put(&"kerb", 2.4, 0.6, 84.0, Vector3(3.3, 0.16, 0.28))


static func _banker_row(place: KitPlace) -> void:
	var spots: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0), Vector3(-3.4, 2.4, 20.0), Vector3(3.3, 1.2, -16.0)
	]
	for spot: Vector3 in spots:
		place.put(&"banker", spot.x, spot.y, spot.z)


## Three mounds run together, walked up from every side.
static func _spoil_tip(place: KitPlace) -> void:
	place.put(&"mound", 0.0, 0.0, 0.0, Vector3(10.4, 2.0, 9.6))
	place.put(&"mound", 5.2, 2.4, 40.0, Vector3(7.6, 1.2, 7.0))
	place.put(&"mound", -5.0, 2.2, 80.0, Vector3(7.6, 1.2, 7.0))
	place.put(&"rubble", 1.2, 4.2, 0.0, Vector3(4.0, 0.28, 1.8))


static func _weathering_rack(place: KitPlace) -> void:
	place.put(&"slab_stack", -2.6, 0.4, -4.0, Vector3(2.4, 0.9, 1.3))
	place.put(&"slab_stack", 1.8, 0.4, 3.0, Vector3(2.6, 0.9, 1.4))
	for x: float in [-4.6, 0.0, 4.6]:
		var is_short: bool = place.state == KitPlace.State.RUIN and x > 0.0
		place.put(&"post", x, -1.6, 0.0, Vector3(0.28, 3.1 if not is_short else 0.8, 0.28))
	place.put(&"beam_up", -2.3, -1.6, 0.0, Vector3(5.0, 0.24, 0.24), 3.0)


static func _cart_stand(place: KitPlace) -> void:
	place.put(&"cart_big", -0.4, 1.1, 12.0)
	place.put(&"cart_small", 0.6, -2.4, -14.0)


static func _baulk_rack(place: KitPlace) -> void:
	place.put(&"baulk_stack", 0.0, 0.0, 0.0, Vector3(5.0, 0.95, 1.7))
	place.put(&"poles_down", 0.6, 2.4, 6.0)


static func _tile_stack(place: KitPlace) -> void:
	place.put(&"tiles", 0.0, -1.3, 90.0, Vector3(2.6, 0.9, 1.2))
	place.put(&"tiles", 0.0, 1.9, 90.0, Vector3(2.2, 0.6, 1.2))
	place.put(&"slates_down", 1.9, 0.6, 20.0)


## Stood close together, so that nobody has to squeeze between them.
static func _oil_drums(place: KitPlace) -> void:
	place.put(&"drums", 0.0, 0.3, 12.0)
	place.put(&"drum_down", 1.2, 0.95, place.rng.randf_range(10.0, 50.0))


static func _gate_pier(place: KitPlace) -> void:
	if place.state == KitPlace.State.RUIN:
		place.put(&"pier_broken", 0.0, 0.0, 0.0, Vector3(1.5, 2.6, 1.5))
		place.put(&"rubble", 1.0, 1.3, 30.0, Vector3(2.2, 0.28, 1.6))
	else:
		place.put(&"pier", 0.0, 0.0, 0.0, Vector3(1.5, 5.0, 1.5))
