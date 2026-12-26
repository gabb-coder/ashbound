class_name RecipesWildPlaces
extends RefCounted
## Places in the open land that nobody walled in: rock, cuttings, burnt trees,
## what broke down or came down from the sky.

## How high the foot of a pump's fallen wheel is, m, and how far that leans back,
## degrees: on its rim and the end of its tail, both a little in the ground.
const WHEEL_LIES: float = -0.06
const WHEEL_OVER: float = -26.0


static func build(place: KitPlace, kind: StringName) -> void:
	match kind:
		&"tor": _tor(place)
		&"wind_pump": _wind_pump(place)
		&"quarry": _quarry(place)
		&"peat_cutting": _peat_cutting(place)
		&"charcoal_clamp": _charcoal_clamp(place)
		&"dead_giant": _dead_giant(place)
		&"cart_wreck": _cart_wreck(place)
		&"supply_drop": _supply_drop(place)


## Bedrock the wind has cut into beds, and what has slid off it. What leans on
## it stands well into it and the rest a good way off: nobody is to fall into a
## cleft between two of them and stay there.
static func _tor(place: KitPlace) -> void:
	var beds: Array[Vector3] = [
		Vector3(4.6, 2.5, 4.0), Vector3(3.9, 1.6, 3.2), Vector3(4.2, 1.4, 3.4), Vector3(3.0, 1.5, 2.6),
		Vector3(2.7, 1.2, 2.1),
	]
	var top: float = -0.2
	for index: int in beds.size():
		var size: Vector3 = beds[index] * place.rng.randf_range(0.94, 1.06)
		if index == beds.size() - 1 and place.state == KitPlace.State.RUIN:
			# The last of them has slid off: another tree stands for its height.
			place.put(&"rock", -4.7, 4.4, 50.0, size, 0.0, Vector2(9.0, -14.0))
			place.snag(4.6, 4.2, 8.2)
			break
		place.put(
			&"rock", place.rng.randf_range(-0.3, 0.3), place.rng.randf_range(-0.25, 0.25),
			index * 23.0 + place.rng.randf_range(-18.0, 18.0) * minf(index + 0.25, 1.0), size, top,
			Vector2(place.rng.randf_range(-3.0, 3.0), 2.0)
		)
		top += size.y - 0.14
	place.put(&"rock", 2.7, 0.3, 3.0, Vector3(3.4, 1.7, 2.3))
	place.put(&"rock", 2.4, 0.3, 87.0, Vector3(2.0, 1.2, 2.9), 1.55, Vector2(0.0, 5.0))
	place.put(&"rock", -2.6, -0.1, -3.0, Vector3(2.9, 1.6, 2.4))
	place.put(&"rock", 1.0, 4.1, 70.0, Vector3(1.7, 1.0, 1.3), 0.0, Vector2(8.0, 0.0))
	place.put(&"rock", -1.9, -4.5, 5.0, Vector3(1.9, 1.1, 1.4))
	place.put(&"rock", 6.1, -1.9, 30.0, Vector3(1.4, 0.9, 1.1), 0.0, Vector2(0.0, 12.0))
	place.put(&"rubble", -0.6, 5.3, 20.0, Vector3(3.0, 0.28, 1.6))


## Its wheel has lost half its blades; no water has come up for long.
static func _wind_pump(place: KitPlace) -> void:
	place.put(&"pump_tower", 0.0, 0.0)
	if place.state == KitPlace.State.RUIN:
		place.put(&"pump_wheel", 3.1, -1.3, -20.0, Vector3.ONE, WHEEL_LIES, Vector2(WHEEL_OVER, 0.0))
	else:
		place.put(&"pump_wheel", 0.0, 0.62, 0.0, Vector3.ONE, 7.35)
	place.put(&"trough", 2.9, 1.2, 84.0, Vector3(2.6, 0.6, 0.9))
	place.put(&"fence_posts", -0.6, -3.4, 6.0, Vector3(6.4, 1.1, 0.12))
	place.put(&"fence_posts", -3.8, -0.2, 96.0, Vector3(6.4, 1.1, 0.12))
	place.put(&"flags", 1.8, 0.4, 0.0, Vector3(3.0, 0.05, 2.6))


## Rock faces in an arc, cut blocks before them, and the three legs that
## lifted those.
static func _quarry(place: KitPlace) -> void:
	place.put(&"rock", -3.1, -3.7, 8.0, Vector3(5.4, 3.9, 3.0))
	place.put(&"rock", 0.2, -4.4, -4.0, Vector3(4.4, 5.2, 3.0))
	place.put(&"rock", 3.6, -3.9, -12.0, Vector3(4.8, 2.9, 3.2))
	place.put(&"rock", -6.0, -1.4, 24.0, Vector3(2.8, 2.3, 3.6))
	place.put(&"rock", 6.3, -1.8, 40.0, Vector3(2.0, 1.4, 2.4))
	place.put(&"rubble_heap", -2.6, -1.3, 0.0, Vector3(3.2, 0.9, 2.0))
	if place.state == KitPlace.State.RUIN:
		place.put(&"poles_down", 3.2, 2.9, 24.0, Vector3(3.2, 0.28, 1.4))
	place.put(&"three_legs", 0.5, 1.7, 20.0, Vector3(3.6, 7.3, 3.6))
	if place.state != KitPlace.State.RUIN:
		place.put(&"block_rough", 0.5, 1.7, 14.0, Vector3(1.7, 0.7, 0.95))
	place.put(&"block_sawn", 4.6, 1.8, 28.0, Vector3(1.9, 0.8, 1.1))
	place.put(&"block_rough", 3.6, 4.6, -12.0, Vector3(1.9, 0.85, 1.1))
	place.put(&"block_rough", -4.2, 3.4, 44.0, Vector3(1.8, 0.8, 1.2))
	place.put(&"rubble", 2.2, -1.2, 10.0, Vector3(3.6, 0.28, 2.0))


## A black face cut into the hollow, the turves still set out before it.
static func _peat_cutting(place: KitPlace) -> void:
	for index: int in 2:
		place.put(
			&"peat_face", -2.9 + index * 5.8, -4.3 + index * 0.5, 4.0 - index * 9.0,
			Vector3(5.9, 1.05, 1.7)
		)
	var highs: PackedFloat32Array = [0.9, 0.6, 1.0]
	for row: int in 2:
		for column: int in 4:
			var luck: float = place.rng.randf()
			var x: float = -4.6 + column * 3.0 + row * 0.7
			var z: float = -0.2 + row * 3.0
			var yaw: float = column * 7.0 - row * 9.0 + place.rng.randf_range(-6.0, 6.0)
			if luck < place.by_state(0.0, 0.2, 0.45):
				place.put(&"peat_strewn", x, z, yaw)
			else:
				place.put(&"peat_stack", x, z, yaw, Vector3(2.1, highs[(row + column) % 3], 0.9))
	place.put(&"barrow", 2.6, 5.3, 34.0)
	place.snag(-7.2, -2.6, 8.8)
	place.snag(-6.4, 3.4, 7.2)
	place.put(&"stump", 6.8, 3.0, 0.0)


## A charcoal burner's mound that was never opened in time, in the ring of the
## trees that shut him in.
static func _charcoal_clamp(place: KitPlace) -> void:
	place.put(&"clamp", 0.0, 0.0, 0.0, Vector3(4.2, place.by_state(2.2, 2.1, 1.5), 4.2))
	var trees: int = 9
	for index: int in trees:
		var angle: float = index * 0.7 + place.rng.randf_range(-0.1, 0.1)
		var out: float = 6.3 + (index % 2) * 0.8
		if index == 3:
			place.put(&"stump", cos(angle) * out, sin(angle) * out)
		else:
			place.snag(cos(angle) * out, sin(angle) * out, 6.6 + (index * 37 % 50) / 11.0)
	place.put(&"poles_down", 4.4, -1.8, 62.0)
	place.put(&"poles_down", 4.0, 1.6, 84.0, Vector3(2.4, 0.26, 1.2))
	place.put(&"trunk_down", -4.5, -0.4, 80.0, Vector3(5.0, 0.55, 0.46))
	place.put(&"barrow", 1.4, 4.4, 140.0)


## One great tree, split down by lightning long before the fire.
static func _dead_giant(place: KitPlace) -> void:
	if place.state == KitPlace.State.RUIN:
		place.put(&"snag_split", 0.0, 0.0, 0.0, Vector3(1.15, 8.6, 1.15), 0.0, Vector2.ZERO, 0.9)
		place.put(&"trunk_down", 4.2, 2.2, -28.0, Vector3(7.0, 0.8, 0.72), 0.0, Vector2.ZERO, 0.85)
	else:
		place.put(
			&"snag", 0.0, 0.0, place.rng.randf_range(0.0, 360.0), Vector3(1.0, 14.0, 1.0), 0.0,
			Vector2.ZERO, 0.85
		)
		place.put(&"trunk_down", 3.9, 2.4, -24.0, Vector3(6.0, 0.55, 0.46), 0.0, Vector2.ZERO, 0.8)
	place.put(&"limb_down", -3.0, 2.8, 50.0, Vector3(4.0, 0.28, 0.9))
	place.put(&"limb_down", -1.6, -3.2, 170.0, Vector3(3.2, 0.26, 0.9))
	place.put(&"rock", 2.0, -2.4, 20.0, Vector3(1.7, 0.75, 1.1))


## It got this far. The sacks are where they were thrown off to lighten it.
static func _cart_wreck(place: KitPlace) -> void:
	place.put(
		&"cart_small_broken" if place.state != KitPlace.State.WHOLE else &"cart_small", 0.0, 0.0,
		8.0
	)
	place.put(&"wheel_down", 1.5, 2.2, 30.0)
	place.put(&"sacks_burst" if place.state == KitPlace.State.RUIN else &"sacks", -2.7, 1.6, 24.0)
	place.put(&"sacks_burst", 0.4, -2.0, -40.0)
	place.put(&"crate_broken", 3.6, -1.6, 34.0)
	place.snag(-3.6, -3.0, 7.6)


## "Dropped Day 9", and torn open before anybody came. Nothing is left in it.
static func _supply_drop(place: KitPlace) -> void:
	place.put(&"torn_box", 0.0, 0.0, 15.0, Vector3(2.0, 0.9, 1.2), 0.0, Vector2.ZERO, 0.15)
	place.put(&"box_lid", 1.7, 2.0, 40.0, Vector3.ONE, 0.0, Vector2.ZERO, 0.15)
	var tree: Vector2 = Vector2(-2.9, -3.0)
	place.put(&"snag", tree.x, tree.y, 40.0, Vector3(0.5, 9.4, 0.5), 0.0, Vector2.ZERO, 0.9)
	place.put(
		&"canopy", tree.x + 0.9, tree.y + 0.35, 14.0, Vector3(3.8, 3.5, 1.6),
		place.by_state(3.4, 3.0, 2.2), Vector2.ZERO, 0.2
	)
	place.put(&"canopy_down", 2.6, -1.9, 70.0, Vector3.ONE, 0.0, Vector2.ZERO, 0.2)
	place.put(&"limb_down", -0.6, -2.4, 24.0)
